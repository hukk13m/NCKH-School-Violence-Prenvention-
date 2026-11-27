"""
Chạy phân tích AI sau khi Case được tạo mà không làm chậm API gửi phản ánh.

Giai đoạn 1 dùng thread nền (đủ cho demo/1 server). Khi triển khai thật nên chuyển
sang hàng đợi (Celery/RQ) để không mất việc khi server restart; lệnh
`analyze_cases --watch` vẫn quét bù các case chưa có AIResult.
"""
import logging
import threading

from django.conf import settings
from django.db import close_old_connections, transaction

logger = logging.getLogger(__name__)


def _run(case_id: int, in_thread: bool = True) -> None:
    from cases.models import Case
    from ai_engine.services.pipeline import analyze_case

    try:
        case = Case.objects.get(pk=case_id)
        analyze_case(case)
    except Exception:  # noqa: BLE001 - lỗi AI không được làm hỏng luồng phản ánh
        logger.exception("Phân tích AI thất bại cho Case #%s", case_id)
    finally:
        if in_thread:
            close_old_connections()  # thread có kết nối DB riêng, phải tự đóng


def schedule_analysis(case_id: int) -> None:
    if not getattr(settings, "AI_AUTO_ANALYZE", True):
        return
    if getattr(settings, "AI_ANALYZE_ASYNC", True):
        transaction.on_commit(
            lambda: threading.Thread(target=_run, args=(case_id,), daemon=True).start()
        )
    else:
        transaction.on_commit(lambda: _run(case_id, in_thread=False))
