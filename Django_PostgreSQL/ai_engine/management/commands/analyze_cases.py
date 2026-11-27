"""
Phân tích các Case trong DB và ghi AIResult (dùng chung pipeline với API).

    python manage.py analyze_cases                      # chỉ case chưa có AIResult
    python manage.py analyze_cases --all                # phân tích lại tất cả
    python manage.py analyze_cases --limit 5
    python manage.py analyze_cases --watch 5            # quét bù case mới mỗi 5 giây
    python manage.py analyze_cases --model-dir D:/models --no-notify

Logic T, S, K, F, H và RiskScore nằm ở ai_engine/services/ - không sao chép ở đây.
"""
import time

from django.core.management.base import BaseCommand

from ai_engine.services.engine import get_engine
from ai_engine.services.pipeline import analyze_case
from ai_engine.services.risk import LEVEL_VI
from cases.models import Case


class Command(BaseCommand):
    help = "Phân tích các Case trong DB bằng AI engine và ghi AIResult."

    def add_arguments(self, parser):
        parser.add_argument("--model-dir", default=None,
                            help="Thư mục chứa severity_model.pkl (mặc định settings.AI_MODEL_DIR)")
        parser.add_argument("--all", action="store_true",
                            help="Phân tích lại tất cả (không dùng cùng --watch)")
        parser.add_argument("--limit", type=int, default=None)
        parser.add_argument("--watch", type=int, default=None, metavar="GIAY",
                            help="Chạy liên tục, quét case mới mỗi GIAY giây. Ctrl+C để dừng")
        parser.add_argument("--no-notify", action="store_true",
                            help="Không tạo Notification (hữu ích khi chạy lại hàng loạt)")

    def handle(self, *args, **opts):
        watch = opts["watch"]
        if watch and opts["all"]:
            self.stderr.write("--all không dùng cùng --watch; chỉ quét case chưa phân tích.")
        engine = None
        if watch:
            self.stdout.write(f"Đang theo dõi case mới mỗi {watch}s. Ctrl+C để dừng.")
        try:
            while True:
                qs = Case.objects.order_by("created_at")
                if watch or not opts["all"]:
                    qs = qs.filter(ai_result__isnull=True)
                if opts["limit"]:
                    qs = qs[: opts["limit"]]
                cases = list(qs)

                if cases:
                    if engine is None:
                        engine = get_engine(opts["model_dir"])
                        self.stdout.write(f"Model: {engine.version}")
                    for c in cases:
                        try:
                            r = analyze_case(c, engine, send_notifications=not opts["no_notify"])
                        except Exception as e:  # noqa: BLE001
                            self.stderr.write(f"Case #{c.pk}: lỗi {e}")
                            continue
                        self.stdout.write(
                            f"Case #{c.pk}: {r.risk_score:.3f} ({LEVEL_VI[r.risk_level]}) "
                            f"T={r.toxic_score:.2f} S={r.sentiment_score:.2f} K={r.keyword_score:.2f} "
                            f"F={r.frequency_score:.2f} H={r.history_score:.2f}"
                            + (f" | nâng mức: {r.override_reason}" if r.override_reason else "")
                        )
                elif not watch:
                    self.stdout.write("Không có case cần phân tích.")

                if not watch:
                    break
                time.sleep(watch)
        except KeyboardInterrupt:
            self.stdout.write("Đã dừng.")
