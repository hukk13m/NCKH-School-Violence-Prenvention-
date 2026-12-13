from django.apps import AppConfig


class CasesConfig(AppConfig):
    default_auto_field = 'django.db.models.BigAutoField'
    name = 'cases'

    def ready(self):
        from . import signals  # noqa: F401  (đăng ký thông báo phân công / đổi trạng thái)
