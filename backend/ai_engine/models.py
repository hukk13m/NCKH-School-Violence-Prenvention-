from django.db import models
from cases.models import Case
from users.models import User
from cases.choices import IncidentType, Level

class AIResult(models.Model):
    case = models.OneToOneField(Case, on_delete=models.CASCADE, related_name='ai_result')
    risk_score = models.FloatField()
    recommendation = models.TextField(blank=True, null=True)
    created_at = models.DateTimeField(auto_now_add=True)

    # Detailed Explainable AI (XAI) metrics from SVPS RiskEngine
    toxicity_score = models.FloatField(default=0.0)      # T (PhoBERT sentiment probability)
    sentiment_score = models.FloatField(default=0.0)     # S (Severity score)
    keyword_score = models.FloatField(default=0.0)       # K (Keyword / Violation flag)
    frequency_score = models.FloatField(default=0.0)     # F (Repetition frequency)
    history_score = models.FloatField(default=0.0)       # H (Historical infractions)
    risk_level = models.CharField(max_length=20, choices=Level.choices, default=Level.LOW)
    category = models.CharField(max_length=30, choices=IncidentType.choices, blank=True, null=True,
                                help_text="Loại hành vi AI chọn (mã, cùng danh sách với Case.incident_type)")
    model_version = models.CharField(max_length=50, default='svps-severity-v1')

    # Engine quyết định kiểu Jev: độ tự tin, phân bố xác suất, cờ khẩn cấp
    confidence = models.FloatField(null=True, blank=True,
                                   help_text="Xác suất của nhãn AI chọn (0-1). Độ chắc chắn của model, không phải xác suất đúng.")
    needs_review = models.BooleanField(default=False,
                                       help_text="AI không chắc chắn (độ tự tin thấp hơn ngưỡng) -> cần người duyệt.")
    probabilities = models.JSONField(default=dict, blank=True,
                                     help_text="Xác suất từng nhãn hành vi theo mã, ví dụ {'de_doa': 0.71, ...}")
    # Cách xác định các vụ liên quan khi tính F/H: subject (cùng nạn nhân / người bị phản ánh),
    # class (cùng lớp người báo), location (cùng địa điểm), none
    context_basis = models.CharField(max_length=20, blank=True, default='')
    # Từ điển từ khóa (ai_engine/keywords.py): cụm từ tìm thấy và phiên bản; rỗng = K tính kiểu cũ
    keyword_highlights = models.JSONField(default=list, blank=True,
                                          help_text="[{'phrase': 'cầm dao', 'category': 'weapon', 'weight': 0.95}, ...]")
    keyword_version = models.CharField(max_length=20, blank=True, default='')
    level_probabilities = models.JSONField(default=dict, blank=True,
                                           help_text="Xác suất từng mức nguy cơ theo mã, ví dụ {'high': 0.72, 'critical': 0.2, ...}")

    @property
    def level_confidence(self):
        """Độ chắc chắn của AI về mức nguy cơ đang hiển thị (None nếu vụ cũ chưa có)."""
        p = (self.level_probabilities or {}).get(self.risk_level)
        return float(p) if p is not None else None
    flags = models.JSONField(default=dict, blank=True,
                             help_text="Cờ khẩn cấp: {'tu_hai': {'name': 'Nguy cơ tự hại', 'prob': 0.93}, ...}")
    escalated_by = models.JSONField(default=list, blank=True,
                                    help_text="Các cờ đã nâng mức rủi ro theo quy tắc an toàn")
    engine = models.CharField(max_length=30, blank=True, default='')

    def __str__(self): return f"AI Result for Case #{self.case.id} ({self.get_risk_level_display()} - {self.risk_score})"

class ModelAudit(models.Model):
    """
    Một lần cán bộ xác nhận / sửa kết quả của vụ, kèm bản chụp gợi ý của AI tại lúc đó
    (AIResult có thể bị ghi đè khi chấm lại). Dùng để đo AI đúng bao nhiêu so với người duyệt
    và làm dữ liệu hiệu chỉnh mô hình. Mỗi vụ có thể duyệt nhiều lần; lần mới nhất là kết luận.
    """
    case = models.ForeignKey(Case, on_delete=models.CASCADE, related_name='audits')
    reviewer = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True,
                                 related_name='model_audits', verbose_name='Người duyệt')
    created_at = models.DateTimeField(auto_now_add=True)
    # Gợi ý của AI lúc duyệt (rỗng nếu AI chưa có kết quả)
    ai_label = models.CharField(max_length=30, choices=IncidentType.choices, blank=True, null=True,
                                verbose_name='Loại hành vi AI')
    ai_level = models.CharField(max_length=20, choices=Level.choices, blank=True, null=True, verbose_name='Mức AI')
    ai_score = models.FloatField(null=True, blank=True)
    ai_model_version = models.CharField(max_length=50, blank=True, default='')
    # Kết luận của người duyệt
    previous_level = models.CharField(max_length=20, choices=Level.choices, verbose_name='Mức trước khi duyệt')
    reviewed_label = models.CharField(max_length=30, choices=IncidentType.choices, blank=True, null=True,
                                      verbose_name='Loại hành vi đúng')
    reviewed_level = models.CharField(max_length=20, choices=Level.choices, verbose_name='Mức xử lý xác nhận')
    note = models.TextField(blank=True, default='', verbose_name='Ghi chú / lý do')

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Duyệt kết quả AI'
        verbose_name_plural = 'Duyệt kết quả AI'

    def __str__(self): return f"Duyệt vụ #{self.case_id}: {self.reviewed_level}"
