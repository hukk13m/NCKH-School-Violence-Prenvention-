from rest_framework.permissions import BasePermission


class IsCaseHandler(BasePermission):
    """Chỉ cán bộ / giáo viên / admin."""
    message = "Chỉ cán bộ, giáo viên hoặc quản trị viên được thực hiện thao tác này."

    def has_permission(self, request, view):
        u = request.user
        return bool(u and u.is_authenticated and u.is_case_handler)
