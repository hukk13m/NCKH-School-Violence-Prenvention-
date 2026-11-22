from django.db import models
from cases.models import Case
from users.models import User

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
    risk_level = models.CharField(max_length=50, default='Thấp')
    severity_label = models.CharField(max_length=100, blank=True, null=True)
    model_version = models.CharField(max_length=50, default='svps-severity-v1')

    def get_toxicity_evidence(self):
        t = self.toxicity_score
        pct = round(t * 100, 2)
        if t <= 0.20:
            return f"PhoBERT NLP: Xác suất độc hại/thù ghét là {pct}% (Mức độ an toàn, không có ngôn từ công kích hoặc đe dọa)."
        elif t <= 0.50:
            return f"PhoBERT NLP: Xác suất độc hại {pct}% (Sắc thái bức xúc/bực bội nhẹ, chưa đạt ngưỡng độc hại)."
        elif t <= 0.75:
            return f"PhoBERT NLP: Xác suất độc hại {pct}% (CẢNH BÁO: Phát hiện ngôn từ lăng mạ, bôi nhọ hoặc đe dọa đáng kể)."
        else:
            return f"PhoBERT NLP: Xác suất độc hại {pct}% (NGUY CẤP: Ngôn từ cực kỳ thù địch, đe dọa tính mạng/thể chất)."

    def get_sentiment_evidence(self):
        s = self.sentiment_score
        pct = round(s * 100, 2)
        if s <= 0.35:
            return f"Mô hình Phân loại Mức độ Nghiêm trọng: Đạt {pct}% (Mức độ Thấp, va chạm học đường thông thường)."
        elif s <= 0.65:
            return f"Mô hình Phân loại Mức độ Nghiêm trọng: Đạt {pct}% (Mức độ Trung bình, ngữ cảnh căng thẳng cần theo dõi)."
        else:
            return f"Mô hình Phân loại Mức độ Nghiêm trọng: Đạt {pct}% (Mức độ Cao, dấu hiệu hành vi nghiêm trọng/nguy cơ cao)."

    def get_keyword_evidence(self):
        k = self.keyword_score
        if k == 0.0:
            return "Từ điển SVPS: Không phát hiện từ khóa hành vi vi phạm (Điểm 0.0)."
        elif k <= 0.3:
            return f"Từ điển SVPS: Khớp nhóm từ khóa cảnh báo thông thường hoặc phản ánh chung (Điểm {k})."
        elif k <= 0.7:
            return f"Từ điển SVPS: Khớp từ khóa vi phạm nội quy, cô lập hoặc quấy rối học đường (Điểm {k})."
        else:
            return f"Từ điển SVPS: Khớp từ khóa nguy cấp trực tiếp (bạo lực, đánh nhau, tống tiền, vũ khí) (Điểm {k})."

    def get_frequency_evidence(self):
        f = self.frequency_score
        loc = self.case.location if self.case and self.case.location else "khu vực này"
        est_count = int(round(f / 0.2)) if f > 0 else 0
        if f <= 0.2:
            return f"Tần suất tại {loc}: F = min({est_count} × 0.2, 1.0) = {f} (Ghi nhận {est_count} vụ việc trong 30 ngày qua - Mức bình thường)."
        elif f <= 0.6:
            return f"Tần suất tại {loc}: F = min({est_count} × 0.2, 1.0) = {f} (Đã có {est_count} vụ việc trong 30 ngày qua - Cần lưu ý)."
        else:
            return f"Tần suất tại {loc}: F = min({est_count} × 0.2, 1.0) = {f} (ĐIỂM NÓNG: Đã có {est_count} vụ việc lặp lại trong 30 ngày qua)."

    def get_history_evidence(self):
        h = self.history_score
        reporter = self.case.report_id if self.case else None
        user_name = reporter.username if reporter else "người dùng"
        est_count = int(round(h / 0.2)) if h > 0 else 0
        if h == 0.0:
            return f"Lịch sử vi phạm của {user_name}: H = 0.0 (Người dùng chưa từng có tiền sử vi phạm hoặc báo cáo ẩn danh)."
        elif h < 1.0:
            return f"Lịch sử vi phạm của {user_name}: H = min({est_count} × 0.2, 1.0) = {h} (Đã có {est_count} vụ việc liên quan trước đây)."
        else:
            return f"Lịch sử vi phạm của {user_name}: H = 1.0 (MỨC TỐI ĐA: Đã có từ 5 vụ việc trở lên trong lịch sử hệ thống)."

    def __str__(self): return f"AI Result for Case #{self.case.id} ({self.risk_level} - {self.risk_score})"

class Audit(models.Model):
    ai_result = models.ForeignKey(AIResult, on_delete=models.CASCADE, related_name='audits')
    user = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, blank=True)
    reviewed_at = models.DateTimeField(auto_now_add=True)
    audit_result = models.CharField(max_length=50)
    comment = models.TextField(blank=True, null=True)
    def __str__(self): return f"Audit for AIResult #{self.ai_result.id}"
