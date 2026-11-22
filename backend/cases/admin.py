from django.contrib import admin
from .models import Case, Evidence, CaseHistory, Assignment
from ai_engine.models import AIResult
from ai_engine.admin import AIResultForm


class AIResultInline(admin.StackedInline):
    model = AIResult
    form = AIResultForm
    can_delete = False
    extra = 0
    readonly_fields = ('xai_formula_breakdown', 'created_at')
    fields = ('xai_formula_breakdown', 'risk_score', 'risk_level', 'toxicity_score', 'sentiment_score', 'keyword_score', 'frequency_score', 'history_score', 'recommendation')

    def xai_formula_breakdown(self, obj):
        from ai_engine.admin import AIResultAdmin
        admin_instance = AIResultAdmin(AIResult, admin.site)
        return admin_instance.xai_formula_breakdown(obj)
    xai_formula_breakdown.short_description = "Bảng minh chứng tính điểm XAI"


class EvidenceInline(admin.TabularInline):
    model = Evidence
    extra = 0


@admin.register(Case)
class CaseAdmin(admin.ModelAdmin):
    list_display = ('id', 'incident_type', 'priority', 'status', 'ai_risk_display', 'created_at', 'report_id')
    list_filter = ('status', 'priority', 'incident_type', 'created_at')
    search_fields = ('description', 'incident_type', 'location')
    date_hierarchy = 'created_at'
    inlines = [AIResultInline, EvidenceInline]

    def ai_risk_display(self, obj):
        ai = getattr(obj, 'ai_result', None)
        if not ai:
            return "-"
        color_map = {
            'Khẩn cấp': '#ef4444',
            'Cao': '#f97316',
            'Trung bình': '#f59e0b',
            'Thấp': '#10b981',
        }
        color = color_map.get(ai.risk_level, '#10b981')
        from django.utils.safestring import mark_safe
        return mark_safe(f'<span style="background: {color}; color: #ffffff; padding: 2px 7px; border-radius: 4px; font-weight: bold; font-size: 11px;">{ai.risk_level} ({ai.risk_score})</span>')
    ai_risk_display.short_description = "Đánh giá AI"


admin.site.register(CaseHistory)
admin.site.register(Assignment)
