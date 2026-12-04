"""
Phân tích một Case và lưu kết quả: AIResult + ModelAudit + CaseHistory + Notification.
"""
import hashlib
import logging
from datetime import timedelta

from django.db import transaction

from cases.models import Case, CaseHistory
from ai_engine.models import AIResult, ModelAudit

from . import notify
from .engine import get_engine

logger = logging.getLogger(__name__)

FREQ_WINDOW_DAYS = 7


def case_text(case: Case) -> str:
    """Nội dung đưa vào AI: mô tả + mô tả các bằng chứng (OCR/STT bổ sung ở giai đoạn 4)."""
    parts = [case.description or ""]
    parts += [e.description for e in case.evidences.all() if e.description]
    return "\n".join(p for p in parts if p.strip())


def _related_cases(case: Case):
    """
    Tập case "liên quan" dùng cho F và H:
      1. Ưu tiên đối tượng cụ thể: cùng người bị phản ánh (accused) hoặc cùng nạn nhân (victim).
      2. Nếu phản ánh không ghi đối tượng: PROXY theo lớp của người gửi, rồi theo địa điểm
         (kèm cùng loại vụ việc).
    Trả về (queryset, basis) với basis in {"subject", "class", "location", None}.
    """
    from django.db.models import Q

    accused_ids = list(case.accused.values_list("id", flat=True)) if case.pk else []
    cond = Q()
    if accused_ids:
        cond |= Q(accused__in=accused_ids)
    if case.victim_id:
        cond |= Q(victim_id=case.victim_id)
    if cond:
        return Case.objects.filter(cond).distinct(), "subject"

    reporter = case.reporter
    if reporter is not None and reporter.student_class_id:
        related, basis = Case.objects.filter(reporter__student_class_id=reporter.student_class_id), "class"
    elif case.location and case.location.strip():
        related, basis = Case.objects.filter(location__iexact=case.location.strip()), "location"
    else:
        return None, None
    if case.incident_type:
        related = related.filter(incident_type=case.incident_type)
    return related, basis


def count_frequency_history(case: Case):
    """
      frequency_count: số case liên quan trong 7 ngày gần nhất (tính cả case này, tối thiểu 1)
      history_count:   số case liên quan trước cửa sổ 7 ngày
    (Bản đầu đếm theo người gửi, khiến nạn nhân báo nhiều lần bị tính là "có lịch sử vi phạm".)
    """
    related, _ = _related_cases(case)
    if related is None:
        return 1, 0
    related = related.filter(created_at__lte=case.created_at)
    window_start = case.created_at - timedelta(days=FREQ_WINDOW_DAYS)
    freq = related.filter(created_at__gte=window_start).count()
    hist = related.filter(created_at__lt=window_start).count()
    return max(freq, 1), hist


def analyze_case(case: Case, engine=None, send_notifications: bool = True) -> AIResult:
    engine = engine or get_engine()
    text = case_text(case)
    freq, hist = count_frequency_history(case)
    out = engine.analyze_text(
        text,
        frequency_count=freq,
        history_count=hist,
        is_sos=(case.report_type or "").strip().upper() == "SOS",
        priority=case.priority or "",
    )
    p = out.parts
    previous_level = getattr(AIResult.objects.filter(case=case).first(), "risk_level", None)

    with transaction.atomic():
        result, _ = AIResult.objects.update_or_create(
            case=case,
            defaults={
                "risk_score": out.decision.score,
                "risk_level": out.decision.level,
                "toxic_score": p["T"],
                "sentiment_score": p.get("S", 0.0),
                "keyword_score": p["K"],
                "frequency_score": p["F"],
                "history_score": p["H"],
                "predicted_label": out.label,
                "label_confidence": out.label_confidence,
                "label_probs": out.label_probs,
                "highlights": out.kw.highlights,
                "override_reason": "; ".join(out.decision.override_reasons),
                "explanation": out.explanation,
                "recommendation": out.recommendation,
                "model_version": out.model_version,
            },
        )
        ModelAudit.objects.create(
            ai_result=result,
            model_version=out.model_version,
            input_hash=hashlib.sha256(out.normalized_text.encode("utf-8")).hexdigest(),
            prediction={
                **p,
                "risk_score": out.decision.score,
                "score_level": out.decision.score_level,
                "risk_level": out.decision.level,
                "label": out.label,
                "override": out.decision.override_reasons,
            },
            confidence=out.label_confidence,
        )
        CaseHistory.objects.create(
            case=case, actor=None, action="AI Analysis",
            description=out.explanation,
        )

    if send_notifications:
        notify.notify_risk(case, result, previous_level)
    return result
