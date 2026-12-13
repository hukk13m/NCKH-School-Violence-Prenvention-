"""
Tạo dữ liệu mẫu vụ việc từ cases/fixtures/seed_cases_v2.json (60 vụ, theo 7 mã loại).

    python manage.py seed_cases            # tạo các vụ chưa có (so theo mô tả), không chạy AI
    python manage.py seed_cases --dry-run  # chỉ in ra sẽ tạo gì

Người báo, địa điểm, ngày, trạng thái, phân công được chọn ngẫu nhiên với seed cố định nên chạy lại cho cùng kết quả.
Chấm AI sau bằng: python manage.py analyze_pending
"""
import json
import random
from datetime import datetime, timedelta
from pathlib import Path

from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from cases.choices import AssignmentStatus, CaseStatus
from communications import notify
from cases.models import Assignment, Case
from users.models import User

DATA = Path(__file__).resolve().parents[2] / "fixtures" / "seed_cases_v2.json"
LOCATIONS = [
    "Phòng 302, Tòa A", "Hành lang Tầng 4, Tòa C", "Sân bóng rổ ngoài trời", "Khuôn viên công viên nội khu",
    "Căn tin trường", "Cổng sau trường học", "Nhà vệ sinh tầng 3", "Nhà xe sinh viên Khu A",
    "Hội trường lớn 600 chỗ", "Tòa A (Giảng đường) (Cầu thang lầu 2)", "Khu tự học Tòa B, Tầng 2",
    "Phòng máy thực hành Tin học A2", "Ký túc xá Khu B ĐHQG TP.HCM", "Trực tuyến (mạng xã hội)",
]
ONLINE_HINTS = ("nhắn", "group", "nhóm chat", "status", "confession", "TikTok", "Telegram", "Messenger",
                "livestream", "tài khoản", "đăng")
# địa điểm nhắc trong mô tả -> dùng đúng địa điểm đó
PLACE_HINTS = [
    ("nhà vệ sinh nữ tầng 3 tòa B", "Nhà vệ sinh nữ tầng 3, Tòa B"), ("nhà vệ sinh tầng 3", "Nhà vệ sinh tầng 3"),
    ("sân bóng rổ", "Sân bóng rổ ngoài trời"), ("căn tin", "Căn tin trường"), ("nhà xe", "Nhà xe sinh viên Khu A"),
    ("cổng sau", "Cổng sau trường học"), ("cầu thang lầu 2 tòa A", "Tòa A (Giảng đường) (Cầu thang lầu 2)"),
    ("hành lang tầng 4", "Hành lang Tầng 4, Tòa C"), ("tầng 4 tòa C", "Hành lang Tầng 4, Tòa C"),
    ("khu tự học", "Khu tự học Tòa B, Tầng 2"), ("ký túc xá", "Ký túc xá Khu B ĐHQG TP.HCM"),
    ("xe buýt", "Xe buýt trường (tuyến về ký túc xá)"), ("phòng kho", "Phòng kho câu lạc bộ"),
    ("giờ thể dục", "Sân thể dục"), ("trong lớp", "Phòng 302, Tòa A"), ("hành lang", "Hành lang Tầng 4, Tòa C"),
]
START, END = datetime(2025, 11, 1, 7), datetime(2026, 11, 8, 21)
ASSIGN_STATUS = {CaseStatus.IN_PROGRESS: AssignmentStatus.IN_PROGRESS, CaseStatus.ESCALATED: AssignmentStatus.IN_PROGRESS,
                 CaseStatus.RESOLVED: AssignmentStatus.COMPLETED, CaseStatus.CLOSED: AssignmentStatus.COMPLETED}


class Command(BaseCommand):
    help = "Tạo 60 vụ việc mẫu theo 7 mã loại vi phạm (không chạy AI)."

    def add_arguments(self, parser):
        parser.add_argument("--dry-run", action="store_true")
        parser.add_argument("--seed", type=int, default=2026)

    def handle(self, *args, **opts):
        rng = random.Random(opts["seed"])
        items = json.loads(DATA.read_text(encoding="utf-8"))
        students = list(User.objects.filter(role__role_name="Student", status="active").order_by("id"))
        handlers = [u for u in User.objects.filter(status="active").order_by("id")
                    if u.is_case_handler and not u.is_superuser]
        admin = User.objects.filter(is_superuser=True).order_by("id").first()
        existing = set(Case.objects.values_list("description", flat=True))
        span = (END - START).total_seconds()
        made = 0
        # Dữ liệu mẫu: không tạo thông báo phân công / đổi trạng thái
        with transaction.atomic(), notify.muted():
            for it in items:
                if it["text"] in existing:
                    continue
                created = timezone.make_aware(START + timedelta(seconds=rng.uniform(0, span)))
                age_days = (timezone.make_aware(END) - created).days
                # vụ cũ thường đã xử lý xong, vụ gần đây còn mới / đang xử lý
                if age_days > 120:
                    status = rng.choice([CaseStatus.RESOLVED, CaseStatus.CLOSED, CaseStatus.RESOLVED, CaseStatus.IN_PROGRESS])
                elif age_days > 30:
                    status = rng.choice([CaseStatus.IN_PROGRESS, CaseStatus.RESOLVED, CaseStatus.NEW])
                else:
                    status = rng.choice([CaseStatus.NEW, CaseStatus.NEW, CaseStatus.IN_PROGRESS])
                if it["priority"] == "critical" and status == CaseStatus.IN_PROGRESS:
                    status = CaseStatus.ESCALATED
                if it["code"] == "khong_vi_pham" and age_days > 60:
                    status = rng.choice([CaseStatus.RESOLVED, CaseStatus.CLOSED])
                low = it["text"].lower()
                hinted = next((place for key, place in PLACE_HINTS if key.lower() in low), None)
                online = any(h.lower() in low for h in ONLINE_HINTS)
                if hinted:
                    location = hinted
                elif online:
                    location = "Trực tuyến (mạng xã hội)"
                else:
                    location = rng.choice(LOCATIONS[:-1])
                reporter = None if rng.random() < 0.1 else rng.choice(students)
                if opts["dry_run"]:
                    self.stdout.write(f"{it['code']:<18} {it['priority']:<8} {status:<12} {created:%Y-%m-%d} {location[:30]:<30} "
                                      f"{'ẩn danh' if reporter is None else reporter.username}")
                    made += 1
                    continue
                case = Case.objects.create(report_id=reporter, report_type=it["type"], incident_type=it["code"],
                                           priority=it["priority"], location=location, description=it["text"], status=status)
                Case.objects.filter(pk=case.pk).update(created_at=created)  # created_at là auto_now_add
                if status in ASSIGN_STATUS:
                    a = Assignment.objects.create(case=case, assignee=rng.choice(handlers), assigned_by=admin,
                                                  status=ASSIGN_STATUS[status])
                    Assignment.objects.filter(pk=a.pk).update(assigned_at=created + timedelta(hours=rng.uniform(1, 48)))
                made += 1
            if opts["dry_run"]:
                transaction.set_rollback(True)
        self.stdout.write(self.style.SUCCESS(f"{'Sẽ tạo' if opts['dry_run'] else 'Đã tạo'} {made} vụ (bỏ qua {len(items) - made} vụ đã có)."))
