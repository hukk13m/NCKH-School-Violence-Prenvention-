"""
Phân tích AI chạy NỀN: API tạo vụ việc lưu hồ sơ và trả về ngay, AI chạy sau rồi ghi AIResult.

- Một luồng làm việc duy nhất (max_workers=1): mô hình chạy trên CPU, chạy song song chỉ làm mọi vụ chậm hơn,
  nên các vụ xếp hàng lần lượt.
- Vụ chưa có AIResult = AI đang phân tích (ai_status = "pending" trong API), không cần thêm cột DB.
- Hàng đợi nằm trong bộ nhớ: tắt server khi còn vụ đang chờ thì chạy lại bằng
  `python manage.py analyze_pending`.
"""
import logging
from concurrent.futures import ThreadPoolExecutor

from django.conf import settings
from django.db import close_old_connections, transaction

from cases.choices import LEVEL_RANK, IncidentType, Level, to_incident, to_level
from cases.models import Case

from communications import notify

from .context import case_context
from .keywords import KEYWORD_VERSION, detect
from .models import AIResult
from .service import analyze_case_risk, generate_recommendation

logger = logging.getLogger(__name__)

# Chạy nền nên được chờ lâu hơn nhiều so với lúc người dùng phải chờ (mô hình CPU ~15-20 s/vụ).
AI_TIMEOUT = float(getattr(settings, "SVPS_AI_BACKGROUND_TIMEOUT", 120.0))

_executor = ThreadPoolExecutor(max_workers=1, thread_name_prefix="svps-ai")


def enqueue_analysis(case_id: int) -> None:
    """Xếp vụ vào hàng đợi AI sau khi transaction lưu vụ đã commit (để luồng nền đọc được vụ)."""
    transaction.on_commit(lambda: _executor.submit(_run_safely, case_id))


def _run_safely(case_id: int) -> None:
    close_old_connections()
    try:
        analyze_case(case_id)
    except Exception:
        logger.exception("Phân tích AI nền thất bại cho vụ #%s", case_id)
    finally:
        close_old_connections()


def analyze_case(case_id: int, timeout: float = AI_TIMEOUT) -> AIResult | None:
    """Gọi AI cho một vụ và ghi (hoặc ghi đè) AIResult. Chạy được cả đồng bộ (lệnh analyze_pending)."""
    case = Case.objects.filter(id=case_id).select_related("report_id").first()
    if case is None:
        return None

    # F, H: vụ liên quan đến cùng nạn nhân / người bị phản ánh (xem ai_engine/context.py)
    ctx = case_context(case)
    # K và mức tối thiểu (SOS, từ khóa nguy hiểm): ai_engine/keywords.py
    kw = detect(case.description, case.report_type)
    ai_data = analyze_case_risk(case.description, frequency_count=ctx.frequency_count,
                                history_count=ctx.history_count, timeout=timeout,
                                keyword_score=kw.score, min_level=kw.min_level, min_level_reasons=kw.rules)
    ai_level = to_level(ai_data.get("risk_level_code") or ai_data.get("risk_level"), default=Level.LOW)
    if ai_data.get("risk_score", 0) >= 0.80:
        ai_level = Level.CRITICAL
    ai_category = to_incident(ai_data.get("category"))

    # Đọc lại vụ ngay trước khi ghi: cán bộ có thể đã sửa vụ trong lúc AI chạy
    case.refresh_from_db(fields=["incident_type", "priority", "priority_confirmed_at"])
    shown = ai_category or case.incident_type
    label = IncidentType(shown).label if shown else None
    rec_text = generate_recommendation(ai_level, label, ai_data.get("risk_score", 0.5))

    with transaction.atomic():
        result, _ = AIResult.objects.update_or_create(case=case, defaults=dict(
            risk_score=ai_data.get("risk_score", 0.5),
            recommendation=rec_text,
            toxicity_score=ai_data.get("T", 0.0),
            sentiment_score=ai_data.get("S", 0.0),
            keyword_score=ai_data.get("K", 0.0),
            frequency_score=ai_data.get("F", 0.0),
            history_score=ai_data.get("H", 0.0),
            risk_level=ai_level,
            category=ai_category,
            model_version=ai_data.get("model_version", ""),
            confidence=ai_data.get("confidence"),
            needs_review=bool(ai_data.get("needs_review", False)),
            probabilities=ai_data.get("probabilities") or {},
            level_probabilities=ai_data.get("level_probabilities") or {},
            flags=ai_data.get("flags") or {},
            escalated_by=ai_data.get("escalated_by") or [],
            engine=ai_data.get("engine", "") or "",
            context_basis=ctx.basis,
            keyword_highlights=kw.highlights,
            keyword_version=KEYWORD_VERSION,
        ))

        update = []
        # Người báo chọn "để AI nhận diện" -> lấy loại hành vi AI chọn
        if case.incident_type is None and ai_category:
            case.incident_type = ai_category
            update.append("incident_type")
        # Mức xử lý chưa được cán bộ xác nhận: AI thấy Cao / Khẩn cấp thì nâng mức tạm (chỉ nâng, không hạ)
        # và báo người cần biết. Đã xác nhận thì AI chỉ gợi ý (cases/review.py).
        raised = (not case.priority_confirmed and ai_level in notify.ALERT_LEVELS
                  and LEVEL_RANK[ai_level] > LEVEL_RANK[case.priority])
        if raised:
            case.priority = ai_level
            update.append("priority")
        if update:
            case.save(update_fields=update)
        if raised:
            notify.alert(case, ai_level, "AI đánh giá nguy cơ cao hơn mức hiện tại.")

    logger.info("AI xong vụ #%s: %s / %s (%s)", case.id, ai_level, ai_category, result.model_version)
    return result


def pending_cases():
    """Vụ chưa có kết quả AI."""
    return Case.objects.filter(ai_result__isnull=True).order_by("created_at")


def outdated_cases():
    """Vụ có kết quả từ model cũ (không phải engine quyết định svps-decision, cũng không phải dự phòng)."""
    return (Case.objects.filter(ai_result__isnull=False)
            .exclude(ai_result__model_version__startswith="svps-decision")
            .exclude(ai_result__model_version__startswith="fallback")
            .order_by("created_at"))


def fallback_cases():
    """Vụ chỉ có kết quả dự phòng (AI không phản hồi lúc chạy)."""
    return Case.objects.filter(ai_result__model_version__startswith="fallback").order_by("created_at")
