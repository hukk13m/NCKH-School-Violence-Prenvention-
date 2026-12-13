from django.db import models
from users.models import User

from .choices import AssignmentStatus, CaseStatus, IncidentType, Level, ReportType

class CaseQuerySet(models.QuerySet):
    def visible_to(self, user):
        """Các vụ người dùng được xem:
        - admin: tất cả
        - giáo viên/cán bộ: vụ được phân công, vụ mình báo, vụ do sinh viên lớp mình chủ nhiệm báo
        - sinh viên: chỉ vụ mình báo (vụ gửi ẩn danh không gắn người báo nên không hiện lại)
        """
        if user is None or not user.is_authenticated:
            return self.none()
        role = user.app_role
        if role == User.ADMIN:
            return self
        if role == User.TEACHER:
            q = models.Q(assignments__assignee=user) | models.Q(report_id=user)
            if user.assigned_class_id:
                q |= models.Q(report_id__assigned_class_id=user.assigned_class_id)
            return self.filter(q).distinct()
        return self.filter(report_id=user)


class Case(models.Model):
    report_id = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True, related_name='reported_cases')
    report_type = models.CharField(max_length=20, choices=ReportType.choices, default=ReportType.REPORT)
    # null = chưa phân loại (người báo chọn "để AI nhận diện" mà AI chưa có kết quả)
    incident_type = models.CharField(max_length=30, choices=IncidentType.choices, blank=True, null=True)
    # Mức xử lý. Chưa xác nhận: mức tạm = cao nhất trong (người báo chọn, luật từ khóa, AI gợi ý).
    # Cán bộ xác nhận / đổi qua API review (cases/review.py); sau đó AI không tự đổi nữa.
    priority = models.CharField(max_length=20, choices=Level.choices, default=Level.MEDIUM,
                                verbose_name='Mức xử lý')
    priority_confirmed_by = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True,
                                              related_name='confirmed_cases', verbose_name='Người xác nhận mức')
    priority_confirmed_at = models.DateTimeField(null=True, blank=True, verbose_name='Thời điểm xác nhận mức')
    location = models.CharField(max_length=255, blank=True, null=True)
    description = models.TextField()
    created_at = models.DateTimeField(auto_now_add=True)
    status = models.CharField(max_length=20, choices=CaseStatus.choices, default=CaseStatus.NEW)
    # Đối tượng liên quan, dùng để tính F (tần suất) và H (lịch sử) của điểm nguy cơ.
    # Người báo có thể chỉ là người chứng kiến nên nạn nhân lưu riêng.
    victim = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True,
                               related_name='victim_cases', verbose_name='Nạn nhân')
    accused = models.ManyToManyField(User, blank=True, related_name='accused_cases',
                                     verbose_name='Người bị phản ánh')
    # Khi người báo không chọn được tài khoản (chỉ biết tên / biệt danh)
    accused_description = models.CharField(max_length=255, blank=True, default='',
                                           verbose_name='Mô tả người bị phản ánh')

    objects = CaseQuerySet.as_manager()

    @property
    def priority_confirmed(self) -> bool:
        return self.priority_confirmed_at is not None

    class Meta:
        verbose_name_plural = "​​Cases"
    def __str__(self): return f"Case #{self.id}"

class Evidence(models.Model):
    case = models.ForeignKey(Case, on_delete=models.CASCADE, related_name='evidences')
    user = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True)
    file_type = models.CharField(max_length=50, blank=True, null=True)
    file_name = models.CharField(max_length=255, blank=True, null=True)
    file_url = models.FileField(upload_to='evidences/', blank=True, null=True)
    description = models.TextField(blank=True, null=True)
    uploaded_at = models.DateTimeField(auto_now_add=True)
    class Meta:
        verbose_name_plural = "Evidences"
    def __str__(self): return self.file_name or f"Evidence {self.id}"

class CaseHistory(models.Model):
    case = models.ForeignKey(Case, on_delete=models.CASCADE, related_name='history')
    user = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True)
    action = models.CharField(max_length=255)
    description = models.TextField(blank=True, null=True)
    created_at = models.DateTimeField(auto_now_add=True)
    class Meta:
        verbose_name_plural = "​Case History"
    def __str__(self): return f"Case #{self.case.id}"

class Assignment(models.Model):
    case = models.ForeignKey(Case, on_delete=models.CASCADE, related_name='assignments')
    assignee = models.ForeignKey(User, on_delete=models.CASCADE, related_name='tasks')
    assigned_by = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True, related_name='assigned_tasks')
    status = models.CharField(max_length=20, choices=AssignmentStatus.choices, default=AssignmentStatus.PENDING)
    assigned_at = models.DateTimeField(auto_now_add=True)
    class Meta:
        verbose_name_plural = "Assignments"
    def __str__(self): return f"Assignment of Case #{self.case.id}"
