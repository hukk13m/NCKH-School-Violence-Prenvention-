from rest_framework import serializers

from ai_engine.explain import components, level_for

from .models import Case, Evidence


class EvidenceSerializer(serializers.ModelSerializer):
    file_url = serializers.SerializerMethodField()

    class Meta:
        model = Evidence
        fields = ['id', 'file_name', 'file_type', 'file_url']

    def get_file_url(self, obj):
        # Tải qua API có kiểm tra quyền, không trả đường dẫn /media công khai
        return f'/api/evidences/{obj.id}/file/' if obj.file_url else ''


# Trường kết quả AI trả phẳng trong JSON vụ việc: tên trong API -> (thuộc tính AIResult, số chữ số làm tròn,
# giá trị khi AI chưa có kết quả). Giữ tên phẳng để app Flutter không phải đổi.
AI_FIELDS = {
    'toxicity_score': ('toxicity_score', 4, 0.0),
    'sentiment_score': ('sentiment_score', 4, 0.0),
    'keyword_score': ('keyword_score', 2, 0.0),
    'frequency_score': ('frequency_score', 2, 0.0),
    'history_score': ('history_score', 2, 0.0),
    'ai_category': ('category', None, None),
    'model_version': ('model_version', None, ''),
    'ai_confidence': ('confidence', 4, None),
    'ai_level_confidence': ('level_confidence', 4, None),
    'ai_level_probabilities': ('level_probabilities', None, {}),
    'ai_needs_review': ('needs_review', None, False),
    'ai_probabilities': ('probabilities', None, {}),
    'ai_flags': ('flags', None, {}),
    'ai_escalated_by': ('escalated_by', None, []),
    'ai_engine': ('engine', None, ''),
    'ai_context_basis': ('context_basis', None, ''),
    'ai_keywords': ('keyword_highlights', None, []),
}
# Khi AI chưa có kết quả: ước lượng điểm từ mức ưu tiên người báo chọn (chỉ để sắp xếp tạm)
PRIORITY_SCORE = {'critical': 0.88, 'high': 0.72, 'medium': 0.50, 'low': 0.25}
PENDING_RECOMMENDATION = 'AI đang phân tích báo cáo này, kết quả sẽ có sau ít phút.'


class CaseSerializer(serializers.ModelSerializer):
    evidences = EvidenceSerializer(many=True, read_only=True)
    history = serializers.SerializerMethodField()
    created_at = serializers.DateTimeField(format='%Y-%m-%d %H:%M:%S', read_only=True)
    reporter_name = serializers.SerializerMethodField()
    reporter_id = serializers.SerializerMethodField()
    is_anonymous = serializers.SerializerMethodField()
    victim = serializers.SerializerMethodField()
    accused = serializers.SerializerMethodField()
    priority_confirmed = serializers.BooleanField(read_only=True)
    priority_confirmed_by = serializers.SerializerMethodField()
    priority_confirmed_at = serializers.DateTimeField(format='%Y-%m-%d %H:%M:%S', read_only=True)

    class Meta:
        model = Case
        fields = ['id', 'report_type', 'incident_type', 'priority', 'location', 'description', 'status',
                  'created_at', 'reporter_name', 'reporter_id', 'is_anonymous', 'evidences',
                  'victim', 'accused', 'accused_description',
                  # Mức xử lý (priority) do cán bộ xác nhận; AI gợi ý ở risk_level
                  'priority_confirmed', 'priority_confirmed_by', 'priority_confirmed_at', 'history']

    @staticmethod
    def person(user) -> dict:
        return {'id': user.id, 'name': user.full_name or user.username,
                'class_name': user.assigned_class.class_name if user.assigned_class_id else ''}

    def get_history(self, obj):
        """Lịch sử xử lý (mới nhất trước): ghi chú nghiệp vụ, đổi trạng thái, xác nhận mức."""
        if not obj.pk:
            return []
        return [{'action': h.action, 'description': h.description or '',
                 'user': (h.user.full_name or h.user.username) if h.user else '',
                 'created_at': h.created_at.strftime('%Y-%m-%d %H:%M')}
                for h in sorted(obj.history.all(), key=lambda h: h.created_at, reverse=True)]

    def get_priority_confirmed_by(self, obj):
        u = obj.priority_confirmed_by
        return (u.full_name or u.username) if u else ''

    def get_victim(self, obj):
        return self.person(obj.victim) if obj.victim_id else None

    def get_accused(self, obj):
        return [self.person(u) for u in obj.accused.all()] if obj.pk else []

    def get_reporter_name(self, obj):
        return (obj.report_id.full_name or obj.report_id.username) if obj.report_id else 'Ẩn danh'

    def get_reporter_id(self, obj):
        return obj.report_id.username if obj.report_id else ''

    def get_is_anonymous(self, obj):
        return obj.report_id is None

    def to_representation(self, obj):
        data = super().to_representation(obj)
        data.update(self.ai_fields(getattr(obj, 'ai_result', None) if hasattr(obj, 'ai_result') else None,
                                   obj.priority))
        return data

    @staticmethod
    def ai_fields(ai, priority) -> dict:
        """Kết quả AI của vụ (hoặc giá trị chờ khi AI chưa phân tích xong)."""
        if ai is None:
            score = PRIORITY_SCORE.get(priority, 0.45)
            out = {key: default for key, (_, _, default) in AI_FIELDS.items()}
            out.update(ai_status='pending', risk_score=score, risk_level=level_for(score).value,
                       ai_recommendation=PENDING_RECOMMENDATION, ai_score_explanations={})
            return out

        out = {}
        for key, (attr, digits, default) in AI_FIELDS.items():
            value = getattr(ai, attr)
            if value is None:
                out[key] = default
            else:
                out[key] = round(float(value), digits) if digits is not None else value
        out.update(
            # Lời giải thích từng thành phần T, S, K, F, H (cùng nguồn với trang admin)
            ai_score_explanations={c.key: c.explanation for c in components(ai)},
            ai_status='fallback' if (ai.model_version or '').startswith('fallback') else 'done',
            risk_score=round(float(ai.risk_score), 3),
            risk_level=ai.risk_level,
            ai_recommendation=ai.recommendation or 'Cần theo dõi và xác minh thông tin sự việc.',
        )
        return out
