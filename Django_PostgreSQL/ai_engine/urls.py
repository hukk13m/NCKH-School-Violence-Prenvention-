from django.urls import path

from .views import analyze_text_api, case_ai_result_api, reanalyze_case_api

urlpatterns = [
    path('analyze/', analyze_text_api, name='ai_analyze_text'),
    path('cases/<int:case_id>/', case_ai_result_api, name='ai_case_result'),
    path('cases/<int:case_id>/analyze/', reanalyze_case_api, name='ai_case_reanalyze'),
]
