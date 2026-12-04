"""
API AI (giai đoạn 1). Lưu ý: giống các API hiện có, chưa có xác thực token -
cần bổ sung JWT + phân quyền (chỉ Teacher/Counselor/Student Affairs/Admin được xem
kết quả AI) trước khi triển khai thật. Học sinh không được thấy nhãn nguy cơ.
"""
import json

from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt

from cases.models import Case

from .models import AIResult
from .services.engine import get_engine
from .services.pipeline import analyze_case
from .services.labels import display as label_display
from .services.risk import LEVEL_VI

MAX_TEXT_LEN = 5000


def serialize_result(r: AIResult) -> dict:
    return {
        "case_id": r.case_id,
        "risk_score": r.risk_score,
        "risk_level": r.risk_level,
        "risk_level_label": LEVEL_VI.get(r.risk_level, r.risk_level),
        "components": {
            "T": r.toxic_score, "S": r.sentiment_score, "K": r.keyword_score,
            "F": r.frequency_score, "H": r.history_score,
        },
        "predicted_label": r.predicted_label,
        "predicted_label_display": label_display(r.predicted_label),
        "label_confidence": r.label_confidence,
        "label_probs": r.label_probs,
        "highlights": r.highlights,
        "override_reason": r.override_reason,
        "explanation": r.explanation,
        "recommendation": r.recommendation,
        "model_version": r.model_version,
        "updated_at": r.updated_at.isoformat() if r.updated_at else None,
    }


def case_ai_result_api(request, case_id):
    """GET /api/ai/cases/<id>/"""
    if request.method != "GET":
        return JsonResponse({"error": "Method not allowed"}, status=405)
    result = AIResult.objects.filter(case_id=case_id).first()
    if result is None:
        if not Case.objects.filter(pk=case_id).exists():
            return JsonResponse({"error": "Case not found"}, status=404)
        return JsonResponse({"status": "pending", "case_id": case_id}, status=202)
    return JsonResponse({"status": "done", "result": serialize_result(result)})


@csrf_exempt
def reanalyze_case_api(request, case_id):
    """POST /api/ai/cases/<id>/analyze/ - phân tích lại (đồng bộ)."""
    if request.method != "POST":
        return JsonResponse({"error": "Method not allowed"}, status=405)
    case = Case.objects.filter(pk=case_id).first()
    if case is None:
        return JsonResponse({"error": "Case not found"}, status=404)
    try:
        result = analyze_case(case)
    except Exception as e:  # noqa: BLE001
        return JsonResponse({"error": f"AI analysis failed: {e}"}, status=500)
    return JsonResponse({"status": "done", "result": serialize_result(result)})


@csrf_exempt
def analyze_text_api(request):
    """
    POST /api/ai/analyze/  {"text": "...", "is_sos": false, "priority": "High"}
    Phân tích nhanh một đoạn văn bản, KHÔNG lưu DB (dùng cho demo / thử nghiệm).
    """
    if request.method != "POST":
        return JsonResponse({"error": "Method not allowed"}, status=405)
    try:
        data = json.loads(request.body or b"{}")
    except ValueError:
        return JsonResponse({"error": "Invalid JSON"}, status=400)
    text = (data.get("text") or "").strip()
    if not text:
        return JsonResponse({"error": "text is required"}, status=400)
    if len(text) > MAX_TEXT_LEN:
        return JsonResponse({"error": f"text exceeds {MAX_TEXT_LEN} characters"}, status=400)

    out = get_engine().analyze_text(
        text, is_sos=bool(data.get("is_sos")), priority=str(data.get("priority") or ""),
    )
    return JsonResponse({
        "risk_score": out.decision.score,
        "risk_level": out.decision.level,
        "risk_level_label": LEVEL_VI[out.decision.level],
        "score_level": out.decision.score_level,
        "components": out.parts,
        "predicted_label": out.label,
        "predicted_label_display": label_display(out.label),
        "label_confidence": out.label_confidence,
        "label_probs": out.label_probs,
        "highlights": out.kw.highlights,
        "override_reasons": out.decision.override_reasons,
        "explanation": out.explanation,
        "recommendation": out.recommendation,
        "model_version": out.model_version,
    })
