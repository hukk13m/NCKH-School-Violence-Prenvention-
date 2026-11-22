from rest_framework import serializers
from .models import Case, Evidence
from users.models import User

class EvidenceSerializer(serializers.ModelSerializer):
    file_url = serializers.SerializerMethodField()

    class Meta:
        model = Evidence
        fields = ['id', 'file_name', 'file_type', 'file_url']

    def get_file_url(self, obj):
        if obj.file_url:
            return obj.file_url.url
        return ''

class CaseSerializer(serializers.ModelSerializer):
    evidences = EvidenceSerializer(many=True, read_only=True)
    created_at = serializers.DateTimeField(format='%Y-%m-%d %H:%M:%S', read_only=True)
    reporter_name = serializers.SerializerMethodField()
    reporter_id = serializers.SerializerMethodField()
    risk_score = serializers.SerializerMethodField()
    ai_recommendation = serializers.SerializerMethodField()
    is_anonymous = serializers.SerializerMethodField()
    toxicity_score = serializers.SerializerMethodField()
    sentiment_score = serializers.SerializerMethodField()
    keyword_score = serializers.SerializerMethodField()
    frequency_score = serializers.SerializerMethodField()
    history_score = serializers.SerializerMethodField()
    risk_level = serializers.SerializerMethodField()
    severity_label = serializers.SerializerMethodField()
    model_version = serializers.SerializerMethodField()

    class Meta:
        model = Case
        fields = [
            'id', 'report_type', 'incident_type', 'priority',
            'location', 'description', 'status', 'created_at',
            'reporter_name', 'reporter_id', 'risk_score',
            'ai_recommendation', 'is_anonymous', 'evidences',
            'toxicity_score', 'sentiment_score', 'keyword_score',
            'frequency_score', 'history_score', 'risk_level',
            'severity_label', 'model_version'
        ]

    def get_reporter_name(self, obj):
        if obj.report_id:
            return obj.report_id.full_name or obj.report_id.username
        return 'Ẩn danh'

    def get_reporter_id(self, obj):
        if obj.report_id:
            return obj.report_id.username
        return ''

    def get_risk_score(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result and obj.ai_result.risk_score is not None:
            return round(float(obj.ai_result.risk_score), 3)
        priority_map = {'Critical': 0.88, 'High': 0.72, 'Medium': 0.50, 'Low': 0.25}
        return priority_map.get(obj.priority, 0.45)

    def get_ai_recommendation(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result and obj.ai_result.recommendation:
            return obj.ai_result.recommendation
        return 'Cần theo dõi và xác minh thông tin sự việc.'

    def get_is_anonymous(self, obj):
        return obj.report_type == 'Anonymous' or not obj.report_id

    def get_toxicity_score(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return round(float(obj.ai_result.toxicity_score), 4)
        return 0.0

    def get_sentiment_score(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return round(float(obj.ai_result.sentiment_score), 4)
        return 0.0

    def get_keyword_score(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return round(float(obj.ai_result.keyword_score), 2)
        return 0.0

    def get_frequency_score(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return round(float(obj.ai_result.frequency_score), 2)
        return 0.0

    def get_history_score(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return round(float(obj.ai_result.history_score), 2)
        return 0.0

    def get_risk_level(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return obj.ai_result.risk_level
        score = self.get_risk_score(obj)
        if score >= 0.80: return 'Khẩn cấp'
        if score >= 0.65: return 'Cao'
        if score >= 0.35: return 'Trung bình'
        return 'Thấp'

    def get_severity_label(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result and obj.ai_result.severity_label:
            return obj.ai_result.severity_label
        return obj.incident_type or 'Vi phạm quy chế'

    def get_model_version(self, obj):
        if hasattr(obj, 'ai_result') and obj.ai_result:
            return obj.ai_result.model_version
        return 'svps-severity-v1'
