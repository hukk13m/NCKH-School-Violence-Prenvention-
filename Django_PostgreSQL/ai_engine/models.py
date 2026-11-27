from django.conf import settings
from django.db import models

from cases.models import Case


class RiskLevel(models.TextChoices):
    LOW = "low", "Thấp"
    MEDIUM = "medium", "Trung bình"
    HIGH = "high", "Cao"
    URGENT = "urgent", "Khẩn cấp"


class AIResult(models.Model):
    """Kết quả AI cho một Case (mục 6.1 - AIResult trong đề tài)."""

    case = models.OneToOneField(Case, on_delete=models.CASCADE, related_name='ai_result')

    # RiskScore = 0.35T + 0.20S + 0.15K + 0.15F + 0.15H
    risk_score = models.FloatField()
    risk_level = models.CharField(max_length=10, choices=RiskLevel.choices, default=RiskLevel.LOW)
    toxic_score = models.FloatField(default=0.0, help_text="T: Toxicity/Threat")
    sentiment_score = models.FloatField(default=0.0, help_text="S: Sentiment negativity")
    keyword_score = models.FloatField(default=0.0, help_text="K: Keyword severity")
    frequency_score = models.FloatField(default=0.0, help_text="F: Frequency")
    history_score = models.FloatField(default=0.0, help_text="H: Historical incidents")

    predicted_label = models.CharField(max_length=50, blank=True, default="")
    label_confidence = models.FloatField(default=0.0)
    label_probs = models.JSONField(default=dict, blank=True)
    # [{"phrase": "đánh mày", "category": "violence", "weight": 0.9}, ...]
    highlights = models.JSONField(default=list, blank=True)
    # Lý do mức cảnh báo bị nâng (SOS, tự hại, ...) - rỗng nếu không có
    override_reason = models.CharField(max_length=255, blank=True, default="")
    explanation = models.TextField(blank=True, default="")
    recommendation = models.TextField(blank=True, null=True)
    model_version = models.CharField(max_length=100, blank=True, default="")

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        verbose_name = "AI Result"
        verbose_name_plural = "AI Results"

    def __str__(self):
        return f"AI Result for Case #{self.case_id}"


class ModelAudit(models.Model):
    """
    Mỗi lần mô hình dự đoán sinh một bản ghi; người có thẩm quyền có thể xem lại
    và gán nhãn đúng (reviewed_label). Dữ liệu này dùng để đánh giá lại mô hình
    và hiệu chỉnh trọng số RiskScore (mục 6.1 - ModelAudit).
    """

    ai_result = models.ForeignKey(AIResult, on_delete=models.CASCADE, related_name='audits')
    model_version = models.CharField(max_length=100)
    input_hash = models.CharField(max_length=64, help_text="SHA-256 của văn bản đầu vào")
    prediction = models.JSONField(default=dict, help_text="T,S,K,F,H, risk_score, risk_level, label")
    confidence = models.FloatField(default=0.0)
    created_at = models.DateTimeField(auto_now_add=True)

    reviewed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True,
        related_name='model_audits',
    )
    reviewed_label = models.CharField(max_length=50, blank=True, default="")
    reviewed_risk_level = models.CharField(max_length=10, choices=RiskLevel.choices, blank=True, default="")
    review_comment = models.TextField(blank=True, default="")
    reviewed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-created_at']
        verbose_name = "Model Audit"
        verbose_name_plural = "Model Audits"

    def __str__(self):
        return f"Audit {self.model_version} - Case #{self.ai_result.case_id}"
