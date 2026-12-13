from django.db import models
from django.contrib.auth.models import AbstractUser

class Role(models.Model):
    role_name = models.CharField(max_length=50, unique=True)
    class Meta:
        verbose_name_plural = "Roles"
    def __str__(self): return self.role_name

class Department(models.Model):
    department_name = models.CharField(max_length=100)
    class Meta:
        verbose_name_plural = "​Departments"
    def __str__(self): return self.department_name

class Class(models.Model):
    class_name = models.CharField(max_length=50)
    class Meta:
        verbose_name_plural = "​​Class"
    def __str__(self): return self.class_name

class User(AbstractUser):
    role = models.ForeignKey(Role, on_delete=models.SET_NULL, null=True, blank=True)
    department = models.ForeignKey(Department, on_delete=models.SET_NULL, null=True, blank=True)
    assigned_class = models.ForeignKey(Class, on_delete=models.SET_NULL, null=True, blank=True)
    full_name = models.CharField(max_length=255, blank=True, null=True)

    @property
    def student_class(self):
        return self.assigned_class

    @student_class.setter
    def student_class(self, val):
        self.assigned_class = val
    status = models.CharField(max_length=20, default='active')

    # Vai trò dùng cho phân quyền API: admin | teacher | student
    ADMIN, TEACHER, STUDENT = 'admin', 'teacher', 'student'
    _STAFF_ROLE_KEYWORDS = ('teacher', 'giảng viên', 'cố vấn', 'counselor', 'student affairs', 'ctsv')

    @property
    def app_role(self) -> str:
        name = (self.role.role_name if self.role else '').lower()
        if self.is_superuser or self.is_staff or 'admin' in name or 'quản trị' in name:
            return self.ADMIN
        if any(k in name for k in self._STAFF_ROLE_KEYWORDS):
            return self.TEACHER
        return self.STUDENT

    @property
    def is_case_handler(self) -> bool:
        """Cán bộ / giáo viên / admin: được xử lý (đổi trạng thái) vụ việc."""
        return self.app_role in (self.ADMIN, self.TEACHER)

    class Meta:
        verbose_name_plural = "​​​Users"
    def __str__(self): return self.full_name or self.username
