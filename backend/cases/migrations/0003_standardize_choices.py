"""
Chuẩn hóa nhãn: Case.incident_type / priority / status / report_type và Assignment.status lưu MÃ
(xem cases/choices.py). Bỏ cột Case.solution (không dùng, không có dữ liệu).
Bước 1 đổi dữ liệu khi cột còn rộng, bước 2 mới thu hẹp cột + gắn choices.
Bản sao lưu trước khi chạy: backup/db_violation_db_2026-12-11_truoc_chuan_hoa_nhan.dump
"""
from django.db import migrations, models

# Chép cố định từ cases/choices.py tại thời điểm viết migration (migration không được phụ thuộc code thay đổi sau này)
INCIDENT = {
    "phá hoại tài sản công và cơ sở vật chất": "vi_pham_khac",
    "property damage & vandalism": "vi_pham_khac",
    "gian lận thi cử và vi phạm học thuật": "vi_pham_khac",
    "exam cheating & academic violation": "vi_pham_khac",
    "mất an ninh trật tự và gây rối khuôn viên": "vi_pham_khac",
    "vi phạm quy chế": "vi_pham_khac",
    "vi phạm nề nếp và quy định chung": "vi_pham_khac",
    "discipline & general violation": "vi_pham_khac",
    "trộm cắp và chiếm đoạt tài sản": "vi_pham_khac",
    "theft & asset appropriation": "vi_pham_khac",
    "bắt nạt trên mạng và xúc phạm danh dự": "xuc_pham",
    "bắt nạt trực tuyến (cyberbullying)": "xuc_pham",
    "bắt nạt qua mạng": "xuc_pham",
    "cyberbullying": "xuc_pham",
    "bạo lực học đường và đe dọa thể chất": "bao_luc_the_chat",
    "bạo lực học đường": "bao_luc_the_chat",
    "school violence": "bao_luc_the_chat",
    "đánh nhau và gây rối trật tự": "bao_luc_the_chat",
    "fighting & disorder": "bao_luc_the_chat",
    "quấy rối học đường và đe dọa trấn lột": "de_doa",
    "tống tiền / cưỡng đoạt": "de_doa",
    "tống tiền / cưỡng đoạt tài sản": "de_doa",
    "đe dọa và bắt nạt": "de_doa",
}
SOS_INCIDENT = {"tín hiệu cầu cứu khẩn cấp (sos)", "khẩn cấp / sos"}
CODES = {"khong_vi_pham", "xuc_pham", "co_lap", "de_doa", "bao_luc_the_chat", "xam_hai_tinh_duc", "vi_pham_khac"}
LEVEL = {"critical": "critical", "khẩn cấp": "critical", "high": "high", "cao": "high", "nguy cơ cao": "high",
         "medium": "medium", "normal": "medium", "trung bình": "medium", "bình thường": "medium",
         "low": "low", "thấp": "low"}
STATUS = {"new": "new", "in progress": "in_progress", "escalated": "escalated",
          "resolved": "resolved", "closed": "closed"}
ASSIGN = {"pending": "pending", "in progress": "in_progress", "completed": "completed"}


def _n(v):
    return (v or "").strip().lower()


def forward(apps, schema_editor):
    Case = apps.get_model("cases", "Case")
    Assignment = apps.get_model("cases", "Assignment")
    unknown = set()
    for c in Case.objects.all():
        it = _n(c.incident_type)
        rt = _n(c.report_type)
        c.incident_type = it if it in CODES else INCIDENT.get(it)  # SOS / khủng hoảng / tự động -> None
        if it and c.incident_type is None and it not in SOS_INCIDENT and "khủng hoảng" not in it and "tự động" not in it:
            unknown.add(it)
        if rt == "sos" or it in SOS_INCIDENT:
            c.report_type = "sos"
        elif rt == "báo cáo giảng viên":
            c.report_type = "staff_report"
        else:
            c.report_type = "report"  # Đơn tố giác, Phản ánh trực tuyến, Ứng dụng di động, Report, Anonymous
        c.priority = LEVEL.get(_n(c.priority), "medium")
        c.status = STATUS.get(_n(c.status), "new")
        c.save(update_fields=["incident_type", "report_type", "priority", "status"])
    if unknown:
        raise RuntimeError(f"Giá trị incident_type chưa có quy đổi: {sorted(unknown)}")
    for a in Assignment.objects.all():
        a.status = ASSIGN.get(_n(a.status), "pending")
        a.save(update_fields=["status"])


class Migration(migrations.Migration):

    dependencies = [
        ("cases", "0002_initial"),
    ]

    operations = [
        migrations.RunPython(forward, migrations.RunPython.noop),
        migrations.RemoveField(model_name="case", name="solution"),
        migrations.AlterField(
            model_name="case", name="report_type",
            field=models.CharField(choices=[("report", "Phản ánh"), ("sos", "SOS khẩn cấp"),
                                            ("staff_report", "Cán bộ / giáo viên báo cáo")],
                                   default="report", max_length=20),
        ),
        migrations.AlterField(
            model_name="case", name="incident_type",
            field=models.CharField(blank=True, null=True, max_length=30, choices=[
                ("khong_vi_pham", "Không vi phạm"), ("xuc_pham", "Xúc phạm, lăng mạ"),
                ("co_lap", "Cô lập, tẩy chay"), ("de_doa", "Đe dọa, ép buộc"),
                ("bao_luc_the_chat", "Bạo lực thể chất"), ("xam_hai_tinh_duc", "Quấy rối, xâm hại tình dục"),
                ("vi_pham_khac", "Vi phạm nội quy khác")]),
        ),
        migrations.AlterField(
            model_name="case", name="priority",
            field=models.CharField(choices=[("low", "Thấp"), ("medium", "Trung bình"), ("high", "Cao"),
                                            ("critical", "Khẩn cấp")], default="medium", max_length=20),
        ),
        migrations.AlterField(
            model_name="case", name="status",
            field=models.CharField(choices=[("new", "Mới tiếp nhận"), ("in_progress", "Đang thụ lý"),
                                            ("escalated", "Chuyển cấp khẩn cấp"), ("resolved", "Đã giải quyết"),
                                            ("closed", "Đã đóng hồ sơ")], default="new", max_length=20),
        ),
        migrations.AlterField(
            model_name="assignment", name="status",
            field=models.CharField(choices=[("pending", "Chờ nhận"), ("in_progress", "Đang xử lý"),
                                            ("completed", "Hoàn tất")], default="pending", max_length=20),
        ),
    ]
