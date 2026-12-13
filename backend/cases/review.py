"""
Mức xử lý (phương án A): AI chỉ gợi ý, cán bộ xác nhận hoặc đổi mức.

- Chưa xác nhận: Case.priority là mức tạm = cao nhất trong (người báo chọn, luật từ khóa, AI gợi ý).
- Xác nhận: cán bộ chọn mức (và loại hành vi nếu cần sửa). Hạ thấp hơn mức AI gợi ý thì phải ghi lý do.
  Mỗi lần xác nhận lưu một ModelAudit (kèm bản chụp gợi ý AI) để đo AI đúng bao nhiêu so với người duyệt.
- Sau khi xác nhận, AI chấm lại không tự đổi mức xử lý nữa (ai_engine/tasks.py).
"""
from collections import Counter, defaultdict
from dataclasses import dataclass

from django.db import transaction
from django.utils import timezone

from ai_engine.models import ModelAudit
from communications import notify

from .choices import LEVEL_RANK, CaseStatus, IncidentType, Level, to_incident, to_level
from .models import Case, CaseHistory

MIN_NOTE_LENGTH = 5
OPEN_STATUSES = (CaseStatus.NEW, CaseStatus.IN_PROGRESS, CaseStatus.ESCALATED)


class ReviewError(ValueError):
    pass


def ai_of(case):
    return getattr(case, "ai_result", None) if hasattr(case, "ai_result") else None


def suggested_level(case) -> str:
    """Mức để so khi cán bộ hạ mức: gợi ý của AI, hoặc mức tạm hiện tại nếu AI chưa có kết quả."""
    ai = ai_of(case)
    return ai.risk_level if ai else case.priority


def review_case(case: Case, reviewer, level, incident_type=None, note: str = "") -> ModelAudit:
    new_level = to_level(level, default=None)
    if new_level is None:
        raise ReviewError("Mức xử lý phải là một trong: " + ", ".join(Level.values))
    label = case.incident_type
    if incident_type not in (None, ""):
        label = to_incident(incident_type)
        if label is None:
            raise ReviewError("Loại hành vi phải là một trong: " + ", ".join(IncidentType.values))
    note = (note or "").strip()
    suggested = suggested_level(case)
    if LEVEL_RANK[new_level] < LEVEL_RANK[suggested] and len(note) < MIN_NOTE_LENGTH:
        raise ReviewError(f"Mức chọn thấp hơn mức gợi ý ({Level(suggested).label}): cần ghi lý do.")

    ai = ai_of(case)
    previous = case.priority
    with transaction.atomic():
        audit = ModelAudit.objects.create(
            case=case, reviewer=reviewer,
            ai_label=ai.category if ai else None, ai_level=ai.risk_level if ai else None,
            ai_score=ai.risk_score if ai else None, ai_model_version=ai.model_version if ai else "",
            previous_level=previous, reviewed_label=label or None, reviewed_level=new_level, note=note,
        )
        case.priority = new_level
        case.incident_type = label or None
        case.priority_confirmed_by = reviewer
        case.priority_confirmed_at = timezone.now()
        case.save(update_fields=["priority", "incident_type", "priority_confirmed_by", "priority_confirmed_at"])
        ai_txt = f" (AI gợi ý: {Level(ai.risk_level).label})" if ai else " (AI chưa có kết quả)"
        CaseHistory.objects.create(
            case=case, user=reviewer, action="Xác nhận mức xử lý",
            description=f"Mức xử lý: {Level(new_level).label}{ai_txt}. "
                        f"Loại hành vi: {IncidentType(label).label if label else 'chưa phân loại'}."
                        + (f" Ghi chú: {note}" if note else ""))
        if LEVEL_RANK[new_level] > LEVEL_RANK[previous]:
            notify.alert(case, new_level, "Cán bộ xử lý đã nâng mức.", exclude=(reviewer,))
    return audit


def review_queue(qs):
    """Vụ đang mở chưa xác nhận mức xử lý; nguy cơ cao và AI không chắc lên trước, rồi vụ cũ trước."""
    cases = list(qs.filter(priority_confirmed_at__isnull=True, status__in=OPEN_STATUSES)
                 .select_related("ai_result"))

    def key(c):
        ai = ai_of(c)
        top = max(LEVEL_RANK[c.priority], LEVEL_RANK[ai.risk_level] if ai else 0)
        return (-top, not (ai and ai.needs_review), c.created_at)
    return sorted(cases, key=key)


@dataclass
class Agreement:
    total: int = 0
    agree: int = 0

    def as_dict(self):
        return {"total": self.total, "agree": self.agree,
                "rate": round(self.agree / self.total, 3) if self.total else None}


def accuracy(cases_qs) -> dict:
    """
    So gợi ý AI với kết luận người duyệt, dùng lần duyệt mới nhất của mỗi vụ có kết quả AI.
    ai_lower = AI chấm thấp hơn người duyệt (bỏ sót nguy cơ, quan trọng nhất); ai_higher = AI chấm cao hơn.
    """
    latest = (ModelAudit.objects.filter(case__in=cases_qs, ai_level__isnull=False)
              .order_by("case_id", "-created_at").distinct("case_id"))
    level, label = Agreement(), Agreement()
    lower = higher = 0
    by_label = defaultdict(Agreement)
    confusion = Counter()
    for a in latest:
        level.total += 1
        diff = LEVEL_RANK[a.ai_level] - LEVEL_RANK[a.reviewed_level]
        level.agree += diff == 0
        lower += diff < 0
        higher += diff > 0
        confusion[(a.reviewed_level, a.ai_level)] += 1
        if a.reviewed_label:
            label.total += 1
            label.agree += a.ai_label == a.reviewed_label
            by_label[a.reviewed_label].total += 1
            by_label[a.reviewed_label].agree += a.ai_label == a.reviewed_label
    return {
        "reviewed_cases": level.total,
        "level": level.as_dict(),
        "ai_lower": lower,
        "ai_higher": higher,
        "label": label.as_dict(),
        "by_label": {k: v.as_dict() for k, v in sorted(by_label.items())},
        # confusion[mức người duyệt][mức AI] = số vụ
        "level_confusion": {r: {p: confusion[(r, p)] for p in Level.values} for r in Level.values},
    }
