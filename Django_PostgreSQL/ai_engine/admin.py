from django.contrib import admin
from django.utils import timezone

from .models import AIResult, ModelAudit


class ModelAuditInline(admin.TabularInline):
    model = ModelAudit
    extra = 0
    can_delete = False
    fields = ('created_at', 'model_version', 'confidence', 'reviewed_label',
              'reviewed_risk_level', 'reviewed_by', 'review_comment')
    readonly_fields = ('created_at', 'model_version', 'confidence', 'reviewed_by')


@admin.register(AIResult)
class AIResultAdmin(admin.ModelAdmin):
    list_display = ('case', 'risk_score', 'risk_level', 'predicted_label',
                    'override_reason', 'updated_at')
    list_filter = ('risk_level', 'predicted_label', 'model_version')
    search_fields = ('case__id', 'explanation')
    ordering = ('-risk_score',)
    readonly_fields = ('created_at', 'updated_at')
    fieldsets = (
        (None, {'fields': ('case', 'risk_score', 'risk_level', 'override_reason',
                           'explanation', 'recommendation')}),
        ('Thành phần RiskScore', {'fields': ('toxic_score', 'sentiment_score', 'keyword_score',
                                             'frequency_score', 'history_score')}),
        ('Phân loại', {'fields': ('predicted_label', 'label_confidence', 'label_probs', 'highlights')}),
        ('Hệ thống', {'fields': ('model_version', 'created_at', 'updated_at')}),
    )
    inlines = [ModelAuditInline]

    def save_formset(self, request, form, formset, change):
        # Ghi nhận người review khi gán nhãn lại trong inline ModelAudit
        for obj in formset.save(commit=False):
            if isinstance(obj, ModelAudit) and (obj.reviewed_label or obj.reviewed_risk_level):
                obj.reviewed_by = obj.reviewed_by or request.user
                obj.reviewed_at = obj.reviewed_at or timezone.now()
            obj.save()
        formset.save_m2m()


@admin.register(ModelAudit)
class ModelAuditAdmin(admin.ModelAdmin):
    list_display = ('ai_result', 'model_version', 'confidence', 'reviewed_label',
                    'reviewed_risk_level', 'reviewed_by', 'created_at')
    list_filter = ('model_version', 'reviewed_risk_level')
    readonly_fields = ('ai_result', 'model_version', 'input_hash', 'prediction',
                       'confidence', 'created_at', 'reviewed_by', 'reviewed_at')

    def save_model(self, request, obj, form, change):
        if obj.reviewed_label or obj.reviewed_risk_level:
            obj.reviewed_by = obj.reviewed_by or request.user
            obj.reviewed_at = obj.reviewed_at or timezone.now()
        super().save_model(request, obj, form, change)
