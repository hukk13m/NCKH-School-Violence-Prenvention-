from django.contrib import admin
from django import forms
from django.utils.safestring import mark_safe
from .models import AIResult, Audit


class ScoreWithEvidenceWidget(forms.NumberInput):
    """
    Widget displaying the original number input box (identical to standard Django form)
    alongside a styled Explainable AI (XAI) evidence card explaining WHY that score was produced.
    """
    def __init__(self, metric_type, *args, **kwargs):
        self.metric_type = metric_type
        super().__init__(*args, **kwargs)

    def render(self, name, value, attrs=None, renderer=None):
        if attrs is None:
            attrs = {}
        attrs['style'] = 'width: 120px; font-weight: bold; font-size: 14px; height: 38px;'
        attrs['step'] = '0.0001'
        input_html = super().render(name, value, attrs, renderer)

        try:
            val = float(value) if value is not None else 0.0
        except (ValueError, TypeError):
            val = 0.0

        if self.metric_type == 'toxicity':
            pct = round(val * 100, 2)
            if val <= 0.20:
                color, bg, border = '#15803d', '#f0fdf4', '#22c55e'
                desc = f'Mô hình PhoBERT NLP: Xác suất ngôn từ độc hại/thù ghét là {pct}% (Mức độ An toàn, ngôn từ chuẩn mực, không phát hiện công kích hay đe dọa).'
            elif val <= 0.50:
                color, bg, border = '#b45309', '#fffbeb', '#f59e0b'
                desc = f'Mô hình PhoBERT NLP: Xác suất độc hại {pct}% (Sắc thái bức xúc/bực bội nhẹ, chưa đạt ngưỡng độc hại).'
            elif val <= 0.75:
                color, bg, border = '#b91c1c', '#fef2f2', '#ef4444'
                desc = f'Mô hình PhoBERT NLP: Xác suất độc hại {pct}% (CẢNH BÁO: Phát hiện ngôn từ mang tính công kích, xúc phạm hoặc đe dọa).'
            else:
                color, bg, border = '#7f1d1d', '#fef2f2', '#991b1b'
                desc = f'Mô hình PhoBERT NLP: Xác suất độc hại {pct}% (NGUY CẤP: Ngôn từ cực kỳ thù địch, đe dọa bạo lực tính mạng/thể chất).'
            label = 'Độ độc hại / Đe dọa (Toxicity - Trọng số 35%)'

        elif self.metric_type == 'sentiment':
            pct = round(val * 100, 2)
            if val <= 0.35:
                color, bg, border = '#15803d', '#f0fdf4', '#22c55e'
                desc = f'Mô hình Phân loại Mức độ Nghiêm trọng: Đạt {pct}% (Mức độ Thấp, va chạm hoặc thắc mắc học đường thông thường).'
            elif val <= 0.65:
                color, bg, border = '#b45309', '#fffbeb', '#f59e0b'
                desc = f'Mô hình Phân loại Mức độ Nghiêm trọng: Đạt {pct}% (Mức độ Trung bình, vụ việc ngữ cảnh căng thẳng cần theo dõi hòa giải).'
            else:
                color, bg, border = '#b91c1c', '#fef2f2', '#ef4444'
                desc = f'Mô hình Phân loại Mức độ Nghiêm trọng: Đạt {pct}% (Mức độ Cao, dấu hiệu hành vi nghiêm trọng/nguy cơ cao).'
            label = 'Mức độ nghiêm trọng (Severity - Trọng số 20%)'

        elif self.metric_type == 'keyword':
            if val == 0.0:
                color, bg, border = '#15803d', '#f0fdf4', '#22c55e'
                desc = 'Đối sánh Từ điển SVPS: Không phát hiện từ khóa hành vi vi phạm (Điểm 0.0).'
            elif val <= 0.3:
                color, bg, border = '#1d4ed8', '#eff6ff', '#3b82f6'
                desc = f'Đối sánh Từ điển SVPS: Khớp nhóm từ khóa cảnh báo thông thường hoặc phản ánh chung ({val}).'
            elif val <= 0.7:
                color, bg, border = '#b45309', '#fffbeb', '#f59e0b'
                desc = f'Đối sánh Từ điển SVPS: Khớp từ khóa vi phạm nội quy, cô lập hoặc quấy rối học đường ({val}).'
            else:
                color, bg, border = '#b91c1c', '#fef2f2', '#ef4444'
                desc = f'Đối sánh Từ điển SVPS: Khớp từ khóa nguy cấp trực tiếp (bạo lực, đánh nhau, tống tiền, vũ khí) ({val}).'
            label = 'Từ khóa vi phạm (Keyword - Trọng số 15%)'

        elif self.metric_type == 'frequency':
            est = int(round(val / 0.2)) if val > 0 else 0
            if val <= 0.2:
                color, bg, border = '#15803d', '#f0fdf4', '#22c55e'
                desc = f'Tần suất tại cùng địa điểm: F = min({est} × 0.2, 1.0) = {val} ({est} vụ việc ghi nhận tại địa điểm này trong 30 ngày qua - Mức bình thường).'
            elif val <= 0.6:
                color, bg, border = '#b45309', '#fffbeb', '#f59e0b'
                desc = f'Tần suất tại cùng địa điểm: F = min({est} × 0.2, 1.0) = {val} (Đã có {est} vụ việc tại địa điểm này trong 30 ngày qua - Cần lưu ý tăng tuần tra).'
            else:
                color, bg, border = '#b91c1c', '#fef2f2', '#ef4444'
                desc = f'Tần suất tại cùng địa điểm: F = min({est} × 0.2, 1.0) = {val} (ĐIỂM NÓNG: Đã có {est} vụ việc lặp lại liên tục tại cùng địa điểm).'
            label = 'Tần suất lặp lại địa điểm (Frequency - Trọng số 15%)'

        else: # history
            est = int(round(val / 0.2)) if val > 0 else 0
            if val == 0.0:
                color, bg, border = '#15803d', '#f0fdf4', '#22c55e'
                desc = 'Tiền sử vi phạm: H = 0.0 (Người dùng chưa từng có tiền sử vi phạm hoặc báo cáo ẩn danh).'
            elif val < 1.0:
                color, bg, border = '#b45309', '#fffbeb', '#f59e0b'
                desc = f'Tiền sử vi phạm: H = min({est} × 0.2, 1.0) = {val} (Đã có {est} vụ việc liên quan trước đây trong hệ thống).'
            else:
                color, bg, border = '#b91c1c', '#fef2f2', '#ef4444'
                desc = f'Tiền sử vi phạm: H = 1.0 (MỨC TỐI ĐA: Đã có từ 5 vụ việc trở lên trong lịch sử hệ thống, mức độ rủi ro tích lũy cao).'
            label = 'Lịch sử vi phạm đối tượng (History - Trọng số 15%)'

        evidence_box = f'''<div style="flex: 1; min-width: 280px; max-width: 800px; background: {bg}; border-left: 4px solid {border}; padding: 7px 12px; border-radius: 4px; font-size: 12.5px; color: {color}; line-height: 1.45;">
            <strong>🔍 Minh chứng đánh giá:</strong> {desc}
        </div>'''

        return mark_safe(f'<div style="display: flex; align-items: center; gap: 14px; flex-wrap: wrap; margin: 3px 0;">{input_html}{evidence_box}</div>')


class AIResultForm(forms.ModelForm):
    class Meta:
        model = AIResult
        fields = '__all__'
        widgets = {
            'toxicity_score': ScoreWithEvidenceWidget('toxicity'),
            'sentiment_score': ScoreWithEvidenceWidget('sentiment'),
            'keyword_score': ScoreWithEvidenceWidget('keyword'),
            'frequency_score': ScoreWithEvidenceWidget('frequency'),
            'history_score': ScoreWithEvidenceWidget('history'),
        }


@admin.register(AIResult)
class AIResultAdmin(admin.ModelAdmin):
    form = AIResultForm
    list_display = ('case_display', 'risk_badge', 'toxicity_score', 'sentiment_score', 'keyword_score', 'frequency_score', 'history_score', 'created_at')
    list_filter = ('risk_level', 'model_version', 'created_at')
    search_fields = ('case__description', 'case__incident_type', 'case__location')
    readonly_fields = ('xai_formula_breakdown', 'created_at')
    fieldsets = (
        ('Hồ sơ Vụ việc & Tổng quan Rủi ro', {
            'fields': ('case', 'xai_formula_breakdown', 'risk_score', 'risk_level', 'severity_label', 'recommendation')
        }),
        ('Chỉ số Đánh giá XAI Chi tiết (Kèm Minh chứng Đánh giá Kế bên)', {
            'fields': ('toxicity_score', 'sentiment_score', 'keyword_score', 'frequency_score', 'history_score'),
            'description': mark_safe('<p style="color: #0369a1; font-weight: 600;">Mỗi chỉ số bên dưới hiển thị ô nhập liệu nguyên bản đi kèm hộp minh chứng đánh giá nguồn gốc dữ liệu từ PhoBERT, TF-IDF, CSDL tần suất và tiền sử vi phạm.</p>')
        }),
        ('Thông tin Kỹ thuật', {
            'fields': ('model_version', 'created_at'),
            'classes': ('collapse',),
        }),
    )

    def case_display(self, obj):
        return f"Case #{obj.case.id} - {obj.case.incident_type}"
    case_display.short_description = "Vụ việc"

    def risk_badge(self, obj):
        color_map = {
            'Khẩn cấp': '#ef4444',
            'Cao': '#f97316',
            'Trung bình': '#f59e0b',
            'Thấp': '#10b981',
        }
        color = color_map.get(obj.risk_level, '#10b981')
        return mark_safe(f'<span style="background: {color}; color: #ffffff; padding: 3px 8px; border-radius: 4px; font-weight: bold; font-size: 11.5px;">{obj.risk_level} ({obj.risk_score})</span>')
    risk_badge.short_description = "Rủi ro AI"

    def xai_formula_breakdown(self, obj):
        if not obj or not obj.id:
            return "Chưa có dữ liệu tính toán."
        t = obj.toxicity_score
        s = obj.sentiment_score
        k = obj.keyword_score
        f = obj.frequency_score
        h = obj.history_score
        score = obj.risk_score
        level = obj.risk_level

        color_map = {
            'Khẩn cấp': '#ef4444',
            'Cao': '#f97316',
            'Trung bình': '#f59e0b',
            'Thấp': '#10b981',
        }
        badge_color = color_map.get(level, '#10b981')

        html = f"""
        <div style="background: #ffffff; border: 1.5px solid #cbd5e1; border-radius: 8px; padding: 14px 18px; margin: 4px 0 12px 0; max-width: 900px; box-shadow: 0 1px 3px rgba(0,0,0,0.05);">
            <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px; border-bottom: 1px solid #f1f5f9; padding-bottom: 8px;">
                <span style="font-weight: 800; font-size: 14.5px; color: #0a3878;">
                    🔬 Minh chứng Đánh giá Rủi ro Giải thích được (SVPS Explainable AI)
                </span>
                <span style="background: {badge_color}; color: #ffffff; font-weight: 700; font-size: 12.5px; padding: 4px 12px; border-radius: 16px;">
                    {level.upper()} (Điểm: {score})
                </span>
            </div>
            <div style="font-size: 13px; color: #1e293b; line-height: 1.5; margin-bottom: 8px;">
                <strong>Công thức chuẩn hóa:</strong> <code>RiskScore = 0.35×T + 0.20×S + 0.15×K + 0.15×F + 0.15×H</code>
            </div>
            <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 6px; padding: 8px 12px; font-family: monospace; font-size: 12.5px; color: #0f172a; margin-bottom: 8px;">
                = 0.35×({t}) + 0.20×({s}) + 0.15×({k}) + 0.15×({f}) + 0.15×({h})<br/>
                = {round(0.35*t, 4)} + {round(0.20*s, 4)} + {round(0.15*k, 4)} + {round(0.15*f, 4)} + {round(0.15*h, 4)}<br/>
                = <strong>{score}</strong>
            </div>
            <div style="font-size: 12px; color: #475569;">
                📌 <strong>Quy chuẩn ngưỡng phân loại:</strong> 
                <span style="color: #10b981; font-weight: 600;">[0.0 - 0.35): Thấp</span> | 
                <span style="color: #f59e0b; font-weight: 600;">[0.35 - 0.65): Trung bình</span> | 
                <span style="color: #f97316; font-weight: 600;">[0.65 - 0.80): Cao</span> | 
                <span style="color: #ef4444; font-weight: 600;">[0.80 - 1.0]: Khẩn cấp</span>
            </div>
        </div>
        """
        return mark_safe(html)
    xai_formula_breakdown.short_description = "Bảng minh chứng tính điểm XAI"


@admin.register(Audit)
class AuditAdmin(admin.ModelAdmin):
    list_display = ('ai_result', 'user', 'audit_result', 'reviewed_at')
    list_filter = ('audit_result',)
