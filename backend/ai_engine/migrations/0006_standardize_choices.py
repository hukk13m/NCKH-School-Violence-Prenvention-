"""
AIResult: risk_level lưu mã (low/medium/high/critical); severity_label (tên tiếng Việt) -> category (mã loại
hành vi, cùng danh sách với Case.incident_type); khóa của probabilities đổi sang mã.
"""
from django.db import migrations, models

LEVEL = {"khẩn cấp": "critical", "cao": "high", "nguy cơ cao": "high", "trung bình": "medium", "thấp": "low",
         "critical": "critical", "high": "high", "medium": "medium", "low": "low"}
CATEGORY = {"bạo lực thể chất": "bao_luc_the_chat", "đe dọa": "de_doa", "không liên quan": "khong_vi_pham",
            "bắt nạt tâm lý": "xuc_pham", "xúc phạm, lăng mạ": "xuc_pham", "cô lập, tẩy chay": "co_lap",
            "đe dọa, ép buộc": "de_doa", "quấy rối, xâm hại tình dục": "xam_hai_tinh_duc",
            "xâm hại tình dục": "xam_hai_tinh_duc", "không vi phạm": "khong_vi_pham",
            "vi phạm nội quy khác": "vi_pham_khac", "khác": "vi_pham_khac"}
CODES = set(CATEGORY.values())


def _n(v):
    return (v or "").strip().lower()


def forward(apps, schema_editor):
    AIResult = apps.get_model("ai_engine", "AIResult")
    for r in AIResult.objects.all():
        r.risk_level = LEVEL.get(_n(r.risk_level), "low")
        c = _n(r.category)
        r.category = c if c in CODES else CATEGORY.get(c)  # "Chờ xác minh"... -> None
        if r.probabilities:
            r.probabilities = {(k if _n(k) in CODES else CATEGORY.get(_n(k), k)): v
                               for k, v in r.probabilities.items()}
        r.save(update_fields=["risk_level", "category", "probabilities"])


class Migration(migrations.Migration):

    dependencies = [
        ("ai_engine", "0005_airesult_decision_engine_fields"),
        ("cases", "0003_standardize_choices"),
    ]

    operations = [
        migrations.RenameField(model_name="airesult", old_name="severity_label", new_name="category"),
        migrations.RunPython(forward, migrations.RunPython.noop),
        migrations.AlterField(
            model_name="airesult", name="risk_level",
            field=models.CharField(choices=[("low", "Thấp"), ("medium", "Trung bình"), ("high", "Cao"),
                                            ("critical", "Khẩn cấp")], default="low", max_length=20),
        ),
        migrations.AlterField(
            model_name="airesult", name="category",
            field=models.CharField(blank=True, null=True, max_length=30,
                                   help_text="Loại hành vi AI chọn (mã, cùng danh sách với Case.incident_type)",
                                   choices=[("khong_vi_pham", "Không vi phạm"), ("xuc_pham", "Xúc phạm, lăng mạ"),
                                            ("co_lap", "Cô lập, tẩy chay"), ("de_doa", "Đe dọa, ép buộc"),
                                            ("bao_luc_the_chat", "Bạo lực thể chất"),
                                            ("xam_hai_tinh_duc", "Quấy rối, xâm hại tình dục"),
                                            ("vi_pham_khac", "Vi phạm nội quy khác")]),
        ),
        migrations.AlterField(
            model_name="airesult", name="probabilities",
            field=models.JSONField(blank=True, default=dict,
                                   help_text="Xác suất từng nhãn hành vi theo mã, ví dụ {'de_doa': 0.71, ...}"),
        ),
    ]
