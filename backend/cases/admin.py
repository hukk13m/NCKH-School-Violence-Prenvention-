from django.contrib import admin

from ai_engine.admin import SCORE_FIELDS, risk_badge_html, xai_breakdown_html
from ai_engine.models import AIResult

from .models import Assignment, Case, CaseHistory, Evidence


class AIResultInline(admin.StackedInline):
    model = AIResult
    can_delete = False
    extra = 0
    fields = ('xai_formula_breakdown', 'risk_level', 'category', 'recommendation', *SCORE_FIELDS)
    readonly_fields = ('xai_formula_breakdown', *SCORE_FIELDS)

    @admin.display(description="Giải thích điểm nguy cơ")
    def xai_formula_breakdown(self, obj):
        return xai_breakdown_html(obj)


class EvidenceInline(admin.TabularInline):
    model = Evidence
    extra = 0


@admin.register(Case)
class CaseAdmin(admin.ModelAdmin):
    list_display = ('id', 'incident_type', 'priority', 'confirmed_display', 'status', 'ai_risk_display',
                    'created_at', 'report_id')
    list_filter = ('status', 'priority', ('priority_confirmed_at', admin.EmptyFieldListFilter),
                   'incident_type', 'created_at')
    search_fields = ('description', 'incident_type', 'location')
    date_hierarchy = 'created_at'
    inlines = [AIResultInline, EvidenceInline]
    list_select_related = ('ai_result', 'report_id')
    raw_id_fields = ('report_id', 'victim', 'priority_confirmed_by')
    # Xác nhận mức xử lý qua app (API review) để có lịch sử duyệt; ở đây chỉ xem
    readonly_fields = ('priority_confirmed_by', 'priority_confirmed_at')

    @admin.display(description="Đã xác nhận mức", boolean=True)
    def confirmed_display(self, obj):
        return obj.priority_confirmed
    filter_horizontal = ('accused',)

    @admin.display(description="Đánh giá AI")
    def ai_risk_display(self, obj):
        ai = getattr(obj, 'ai_result', None)
        return risk_badge_html(ai, 11) if ai else "AI đang phân tích"


admin.site.register(CaseHistory)
admin.site.register(Assignment)
