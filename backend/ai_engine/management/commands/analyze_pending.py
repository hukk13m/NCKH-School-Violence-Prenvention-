"""
Chạy AI cho các vụ chưa có kết quả (ví dụ server tắt khi hàng đợi nền còn vụ).

    python manage.py analyze_pending                    # vụ chưa có kết quả AI
    python manage.py analyze_pending --include-fallback # thêm vụ chỉ có kết quả dự phòng
    python manage.py analyze_pending --case 281         # một vụ cụ thể
    python manage.py analyze_pending --include-outdated # thêm vụ đang mang điểm của model cũ
"""
from django.core.management.base import BaseCommand

from ai_engine.tasks import AI_TIMEOUT, analyze_case, fallback_cases, outdated_cases, pending_cases


class Command(BaseCommand):
    help = "Chạy AI (đồng bộ) cho các vụ chưa có kết quả AI."

    def add_arguments(self, parser):
        parser.add_argument("--include-fallback", action="store_true",
                            help="chạy lại cả vụ chỉ có kết quả dự phòng (AI không phản hồi lúc đó)")
        parser.add_argument("--include-outdated", action="store_true",
                            help="chấm lại cả vụ đang mang kết quả của model cũ")
        parser.add_argument("--case", type=int, action="append", help="chỉ chạy vụ có id này (lặp được)")
        parser.add_argument("--limit", type=int, default=None)
        parser.add_argument("--timeout", type=float, default=AI_TIMEOUT)

    def handle(self, *args, **opts):
        if opts["case"]:
            ids = opts["case"]
        else:
            ids = list(pending_cases().values_list("id", flat=True))
            if opts["include_fallback"]:
                ids += [i for i in fallback_cases().values_list("id", flat=True) if i not in ids]
            if opts["include_outdated"]:
                ids += [i for i in outdated_cases().values_list("id", flat=True) if i not in ids]
        if opts["limit"]:
            ids = ids[: opts["limit"]]
        self.stdout.write(f"{len(ids)} vụ cần chạy AI")
        for n, cid in enumerate(ids, 1):
            r = analyze_case(cid, timeout=opts["timeout"])
            if r is None:
                self.stdout.write(f"[{n}/{len(ids)}] vụ #{cid}: không tồn tại")
            else:
                self.stdout.write(f"[{n}/{len(ids)}] vụ #{cid}: {r.risk_level} / {r.category or '-'} ({r.model_version})")
