"""
Ngữ cảnh của vụ việc cho F (tần suất) và H (lịch sử) trong điểm nguy cơ.

Các vụ "liên quan" được xác định theo thứ tự ưu tiên:
  1. subject:  cùng người bị phản ánh (tài khoản hoặc cùng tên/biệt danh ghi tay) hoặc cùng nạn nhân
  2. class:    vụ không ghi đối tượng -> tạm tính theo lớp của người báo (cùng loại vụ việc nếu đã biết)
  3. location: không có lớp -> theo địa điểm (cùng loại vụ việc nếu đã biết)
  4. none:     không có căn cứ -> F tính riêng vụ này, H = 0

F đếm vụ liên quan trong FREQ_WINDOW_DAYS ngày gần nhất (kể cả vụ này, tối thiểu 1);
H đếm vụ liên quan xảy ra trước cửa sổ đó.
Cách làm theo bản của nhóm (NCKH...--Nhan, ai_engine/services/pipeline.py).
"""
from dataclasses import dataclass
from datetime import timedelta

from django.db.models import Q

from cases.models import Case

FREQ_WINDOW_DAYS = 7

SUBJECT, CLASS, LOCATION, NONE = "subject", "class", "location", "none"
BASIS_LABELS = {
    SUBJECT: "cùng nạn nhân / người bị phản ánh",
    CLASS: "cùng lớp người báo (vụ không ghi đối tượng)",
    LOCATION: "cùng địa điểm (vụ không ghi đối tượng)",
    NONE: "không có căn cứ để so sánh",
}


@dataclass(frozen=True)
class CaseContext:
    frequency_count: int  # số vụ liên quan trong cửa sổ, kể cả vụ này (>= 1)
    history_count: int    # số vụ liên quan trước cửa sổ
    basis: str


def related_cases(case: Case):
    """Trả về (queryset các vụ liên quan, căn cứ) theo thứ tự ưu tiên ở đầu file."""
    cond = Q()
    accused_ids = list(case.accused.values_list("id", flat=True)) if case.pk else []
    if accused_ids:
        cond |= Q(accused__in=accused_ids)
    if case.victim_id:
        cond |= Q(victim_id=case.victim_id)
    desc = (case.accused_description or "").strip()
    if desc:
        cond |= Q(accused_description__iexact=desc)
    if cond:
        return Case.objects.filter(cond).distinct(), SUBJECT

    reporter = case.report_id
    if reporter is not None and reporter.assigned_class_id:
        related, basis = Case.objects.filter(report_id__assigned_class_id=reporter.assigned_class_id), CLASS
    elif case.location and case.location.strip():
        related, basis = Case.objects.filter(location__iexact=case.location.strip()), LOCATION
    else:
        return None, NONE
    if case.incident_type:
        related = related.filter(incident_type=case.incident_type)
    return related, basis


def case_context(case: Case) -> CaseContext:
    related, basis = related_cases(case)
    if related is None:
        return CaseContext(1, 0, NONE)
    related = related.filter(created_at__lte=case.created_at)
    window_start = case.created_at - timedelta(days=FREQ_WINDOW_DAYS)
    freq = related.filter(created_at__gte=window_start).count()
    hist = related.filter(created_at__lt=window_start).count()
    return CaseContext(max(freq, 1), hist, basis)
