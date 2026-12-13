from django.contrib import admin
from django.utils.html import format_html, format_html_join

from cases.choices import Level

from .explain import THRESHOLDS, components, escalation_names
from .models import AIResult, ModelAudit

LEVEL_COLORS = {Level.CRITICAL: '#ef4444', Level.HIGH: '#f97316', Level.MEDIUM: '#f59e0b', Level.LOW: '#10b981'}
TONE_STYLE = {  # (chữ, nền, viền)
    'ok': ('#15803d', '#f0fdf4', '#22c55e'),
    'warn': ('#b45309', '#fffbeb', '#f59e0b'),
    'danger': ('#b91c1c', '#fef2f2', '#ef4444'),
}
SCORE_FIELDS = ('toxicity_score', 'sentiment_score', 'keyword_score', 'frequency_score', 'history_score')


def risk_badge_html(result, size=11.5):
    color = LEVEL_COLORS.get(result.risk_level, LEVEL_COLORS[Level.LOW])
    return format_html(
        '<span style="background:{};color:#fff;padding:3px 8px;border-radius:4px;font-weight:bold;'
        'font-size:{}px;">{} ({})</span>', color, size, result.get_risk_level_display(), result.risk_score)


def xai_breakdown_html(result):
    """Bảng giải thích điểm nguy cơ: công thức, đóng góp và nguồn gốc của từng thành phần."""
    if not result or not result.pk:
        return "Chưa có dữ liệu tính toán."
    parts = components(result)
    formula = " + ".join(f"{c.weight}×{c.key}" for c in parts)
    substituted = " + ".join(f"{c.weight}×({c.value})" for c in parts)
    contributions = " + ".join(str(c.contribution) for c in parts)
    rows = format_html_join(
        '', '<tr><td style="padding:4px 8px;font-weight:700;">{}</td>'
            '<td style="padding:4px 8px;text-align:right;">{}</td>'
            '<td style="padding:4px 8px;text-align:right;">{}</td>'
            '<td style="padding:4px 8px;"><div style="background:{};border-left:4px solid {};color:{};'
            'padding:5px 10px;border-radius:4px;">{}</div></td></tr>',
        ((c.name, c.value, c.contribution, TONE_STYLE[c.tone][1], TONE_STYLE[c.tone][2],
          TONE_STYLE[c.tone][0], c.explanation) for c in parts))
    bands = " | ".join(f"≥ {m}: {lv.label}" for m, lv in THRESHOLDS)
    escalated = ""
    if result.escalated_by:
        escalated = format_html(
            '<div style="margin-top:8px;color:#991b1b;font-weight:700;">Mức đã được nâng theo quy tắc an toàn '
            'do: {}</div>', "; ".join(escalation_names(result.escalated_by)))
    return format_html(
        '<div style="border:1.5px solid #cbd5e1;border-radius:8px;padding:14px 18px;max-width:960px;">'
        '<div style="display:flex;justify-content:space-between;margin-bottom:10px;">'
        '<strong style="color:#0a3878;">Giải thích điểm nguy cơ</strong>{}</div>'
        '<div style="font-family:monospace;font-size:12.5px;background:#f8fafc;padding:8px 12px;border-radius:6px;">'
        'RiskScore = {}<br/>= {}<br/>= {} = <strong>{}</strong></div>'
        '<table style="margin-top:10px;width:100%;font-size:12.5px;">'
        '<tr style="color:#64748b;"><th style="text-align:left;padding:4px 8px;">Thành phần</th>'
        '<th style="padding:4px 8px;">Giá trị</th><th style="padding:4px 8px;">Đóng góp</th>'
        '<th style="text-align:left;padding:4px 8px;">Nguồn gốc</th></tr>{}</table>'
        '<div style="margin-top:8px;font-size:12px;color:#475569;">Ngưỡng mức: {}</div>{}</div>',
        risk_badge_html(result, 12.5), formula, substituted, contributions, result.risk_score,
        rows, bands, escalated)


@admin.register(AIResult)
class AIResultAdmin(admin.ModelAdmin):
    list_display = ('case_display', 'risk_badge', 'confidence_display', *SCORE_FIELDS, 'created_at')
    list_filter = ('risk_level', 'needs_review', 'engine', 'model_version', 'created_at')
    search_fields = ('case__description', 'case__incident_type', 'case__location')
    # Điểm do AI tính: chỉ đọc (sửa tay một thành phần không làm điểm tổng đổi theo)
    readonly_fields = ('xai_formula_breakdown', 'created_at', *SCORE_FIELDS, 'risk_score',
                       'level_probabilities', 'confidence', 'probabilities', 'flags', 'escalated_by',
                       'engine', 'model_version')
    fieldsets = (
        ('Hồ sơ vụ việc và tổng quan rủi ro', {
            'fields': ('case', 'xai_formula_breakdown', 'risk_score', 'risk_level', 'category', 'recommendation'),
        }),
        ('Thành phần điểm', {'fields': SCORE_FIELDS, 'classes': ('collapse',)}),
        ('Độ tự tin của AI', {
            'fields': ('level_probabilities', 'confidence', 'needs_review', 'probabilities', 'flags', 'escalated_by'),
            'description': 'level_probabilities: xác suất từng mức nguy cơ; confidence: xác suất của loại hành vi '
                           'AI chọn. Đây là độ chắc chắn của model, không đảm bảo AI đúng.',
        }),
        ('Thông tin kỹ thuật', {'fields': ('engine', 'model_version', 'created_at'), 'classes': ('collapse',)}),
    )

    @admin.display(description="Vụ việc")
    def case_display(self, obj):
        return f"Case #{obj.case.id} - {obj.case.get_incident_type_display() or 'Chưa phân loại'}"

    @admin.display(description="Rủi ro AI")
    def risk_badge(self, obj):
        return risk_badge_html(obj)

    @admin.display(description="AI chắc về mức nguy cơ")
    def confidence_display(self, obj):
        # Ưu tiên độ chắc về MỨC NGUY CƠ (mục tiêu chính); vụ cũ chưa có thì dùng độ chắc về loại hành vi
        c = obj.level_confidence if obj.level_confidence is not None else obj.confidence
        if c is None:
            return "–"
        pct = round(c * 100)
        color = '#16a34a' if pct >= 75 else '#d97706' if pct >= 50 else '#dc2626'
        return format_html('<span style="color:{};font-weight:700;">{}%{}</span>',
                           color, pct, ' ⚠ cần duyệt' if obj.needs_review else '')

    @admin.display(description="Giải thích điểm nguy cơ")
    def xai_formula_breakdown(self, obj):
        return xai_breakdown_html(obj)


@admin.register(ModelAudit)
class ModelAuditAdmin(admin.ModelAdmin):
    list_display = ('case', 'ai_level', 'reviewed_level', 'ai_label', 'reviewed_label', 'reviewer', 'created_at')
    list_filter = ('reviewed_level', 'ai_level', 'reviewed_label', 'created_at')
    # Lịch sử duyệt: không sửa tay, muốn đổi thì duyệt lại vụ
    readonly_fields = [f.name for f in ModelAudit._meta.fields]

    def has_add_permission(self, request):
        return False
