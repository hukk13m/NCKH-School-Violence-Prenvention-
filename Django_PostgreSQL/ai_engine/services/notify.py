"""
Cảnh báo theo mức nguy cơ (mục 4.3.8). Giai đoạn 1: chỉ tạo Notification in-app.
Email/push, xác nhận đã nhận và leo thang theo SLA làm ở giai đoạn sau.

Nội dung cảnh báo KHÔNG chứa nội dung phản ánh/bằng chứng - người nhận phải đăng nhập
để xem chi tiết theo quyền.
"""
from communications.models import Notification
from users.models import User

from .risk import LEVEL_VI, LEVELS

# Vai trò nhận cảnh báo theo mức (cộng dồn với giáo viên phụ trách)
ROLE_RECIPIENTS = {
    "medium": [],
    "high": ["Student Affairs", "Admin"],
    "urgent": ["Student Affairs", "Admin", "Counselor"],
}


def recipients_for(case, level: str):
    users = {a.assignee for a in case.assignments.select_related("assignee")}
    reporter = case.reporter
    if reporter is not None and reporter.student_class_id:
        users |= set(User.objects.filter(role__role_name="Teacher",
                                         student_class_id=reporter.student_class_id))
    roles = list(ROLE_RECIPIENTS.get(level, []))
    if not users and "Student Affairs" not in roles:
        roles.append("Student Affairs")  # không có người phụ trách lớp -> chuyển phòng CTSV
    if roles:
        users |= set(User.objects.filter(role__role_name__in=roles))
    return [u for u in users if u.is_active and (reporter is None or u.pk != reporter.pk)]


def build_message(case, result) -> str:
    level = LEVEL_VI[result.risk_level]
    reason = result.override_reason or "theo kết quả phân tích AI"
    deadline = {
        "urgent": "Cần xác nhận và xử lý ngay.",
        "high": "Người phụ trách cần xác minh trong ngày.",
        "medium": "Vui lòng xác minh và cập nhật trạng thái.",
    }[result.risk_level]
    return (f"Vụ việc #{case.pk} được đánh dấu Nguy cơ {level.lower()} "
            f"(RiskScore {result.risk_score:.2f}; {reason}). {deadline} "
            f"Đăng nhập hệ thống để xem chi tiết.")


def notify_risk(case, result, previous_level=None) -> list:
    """Chỉ gửi khi mức >= trung bình và là lần đầu hoặc mức tăng so với lần phân tích trước."""
    level = result.risk_level
    if LEVELS.index(level) < LEVELS.index("medium"):
        return []
    if previous_level in LEVELS and LEVELS.index(level) <= LEVELS.index(previous_level):
        return []
    content = build_message(case, result)
    return Notification.objects.bulk_create([
        Notification(case=case, user=u, notification_type=f"ai_risk_{level}", content=content)
        for u in recipients_for(case, level)
    ])
