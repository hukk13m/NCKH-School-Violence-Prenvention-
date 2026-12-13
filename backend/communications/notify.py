"""
Tạo thông báo trong ứng dụng (bảng Notification). Nội dung KHÔNG chứa lời phản ánh:
người nhận đăng nhập để xem chi tiết theo quyền của mình.

Các loại (Notification.type):
- alert_high / alert_critical: vụ có mức Cao / Khẩn cấp (luật từ khóa lúc gửi, AI chấm xong, cán bộ nâng mức)
- assignment: được phân công xử lý một vụ
- status: vụ mình đã báo đổi trạng thái (gửi người báo)
"""
import contextlib
import contextvars

from cases.choices import CaseStatus, Level
from users.models import User

from .models import Notification

# Vai trò nhận cảnh báo theo mức (cộng thêm người được phân công và giáo viên lớp của người báo)
ROLE_RECIPIENTS = {
    Level.HIGH: ["Student Affairs", "Admin"],
    Level.CRITICAL: ["Student Affairs", "Admin", "Counselor"],
}
ALERT_LEVELS = (Level.HIGH, Level.CRITICAL)

_muted = contextvars.ContextVar("notify_muted", default=False)


@contextlib.contextmanager
def muted():
    """Tắt thông báo trong khối lệnh (ví dụ khi tạo dữ liệu mẫu)."""
    token = _muted.set(True)
    try:
        yield
    finally:
        _muted.reset(token)


def _active(users, exclude=()):
    skip = {u.pk for u in exclude if u is not None}
    return [u for u in users if u.is_active and u.status == "active" and u.pk not in skip]


def send(users, case, type_: str, content: str) -> list[Notification]:
    if _muted.get():
        return []
    return Notification.objects.bulk_create(
        [Notification(case=case, user=u, type=type_, content=content) for u in {u.pk: u for u in users}.values()])


def alert_recipients(case, level: str, exclude=()) -> list[User]:
    users = {a.assignee for a in case.assignments.select_related("assignee")}
    reporter = case.report_id
    if reporter is not None and reporter.assigned_class_id:
        users |= set(User.objects.filter(role__role_name="Teacher", assigned_class_id=reporter.assigned_class_id))
    users |= set(User.objects.filter(role__role_name__in=ROLE_RECIPIENTS.get(level, [])))
    return _active(users, exclude=(reporter, *exclude))


def alert(case, level: str, reason: str, exclude=()) -> list[Notification]:
    """Báo vụ mức Cao / Khẩn cấp cho người cần biết. reason: vì sao (không chứa lời phản ánh)."""
    if level not in ALERT_LEVELS:
        return []
    content = (f"Vụ việc #{case.pk}: mức {Level(level).label}. {reason} "
               f"Đăng nhập hệ thống để xem chi tiết và xử lý.")
    return send(alert_recipients(case, level, exclude), case, f"alert_{level}", content)


def assignment_created(assignment) -> list[Notification]:
    case = assignment.case
    content = (f"Bạn được phân công xử lý vụ việc #{case.pk} (mức xử lý: {Level(case.priority).label}). "
               f"Đăng nhập hệ thống để xem chi tiết.")
    return send(_active([assignment.assignee], exclude=(assignment.assigned_by,)), case, "assignment", content)


def status_changed(case, old_status: str) -> list[Notification]:
    """Báo người báo khi vụ của họ đổi trạng thái (vụ ẩn danh không có người nhận)."""
    if case.report_id is None or old_status == case.status:
        return []
    content = f"Phản ánh #{case.pk} của bạn đã chuyển sang trạng thái: {CaseStatus(case.status).label}."
    return send(_active([case.report_id]), case, "status", content)
