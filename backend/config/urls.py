"""
URL configuration for config project.

The `urlpatterns` list routes URLs to views. For more information please see:
    https://docs.djangoproject.com/en/5.2/topics/http/urls/
"""
from django.contrib import admin
from django.urls import path, re_path
from django.conf import settings
from django.shortcuts import render
from django.views.static import serve
from cases.views import (dashboard_stats, api_create_case, api_list_cases, api_update_case_status, api_evidence_file,
                         api_review_case, api_review_queue, api_ai_accuracy)
from users.views import api_login, api_logout, api_register, api_search_people
from communications.views import api_my_notifications, api_mark_notifications_read

FLUTTER_WEB_DIR = settings.BASE_DIR.parent / 'front-end' / 'build' / 'web'

def serve_flutter_web(request, path=''):
    # no-cache: trình duyệt vẫn hỏi lại server mỗi lần (nên luôn có bản build mới nhất),
    # nhưng file không đổi thì server trả 304 và không phải tải lại vài MB như no-store.
    file_path = FLUTTER_WEB_DIR / path
    if path and file_path.exists() and file_path.is_file():
        response = serve(request, path, document_root=FLUTTER_WEB_DIR)
    else:
        response = render(request, 'index.html')
    response['Cache-Control'] = 'no-cache'
    return response

# Override default pagination for all tables
admin.ModelAdmin.list_per_page = 50

from django.views.generic.base import RedirectView

urlpatterns = [
    # Tự động chuyển hướng /admin sang /admin/
    path('admin', RedirectView.as_view(url='/admin/', permanent=False)),
    path('admin/dashboard_stats/', dashboard_stats, name='dashboard_stats'),
    path('admin/', admin.site.urls),
    
    # REST API endpoints kết nối với Flutter client
    path('api/users/login/', api_login, name='api_login'),
    path('api/users/register/', api_register, name='api_register'),
    path('api/users/logout/', api_logout, name='api_logout'),
    path('api/users/search/', api_search_people, name='api_search_people'),
    path('api/cases/create/', api_create_case, name='api_create_case'),
    path('api/cases/list/', api_list_cases, name='api_list_cases'),
    path('api/cases/<int:case_id>/status/', api_update_case_status, name='api_update_case_status'),
    path('api/cases/<int:case_id>/review/', api_review_case, name='api_review_case'),
    path('api/cases/review-queue/', api_review_queue, name='api_review_queue'),
    path('api/ai/accuracy/', api_ai_accuracy, name='api_ai_accuracy'),
    path('api/evidences/<int:evidence_id>/file/', api_evidence_file, name='api_evidence_file'),
    path('api/notifications/', api_my_notifications, name='api_my_notifications'),
    path('api/notifications/read/', api_mark_notifications_read, name='api_mark_notifications_read'),

    # Phục vụ mọi file tĩnh của Flutter Web và fallback về index.html (loại trừ admin và api)
    re_path(r'^(?!(admin|api))(?P<path>.*)$', serve_flutter_web, name='flutter_web'),
]

# Không phục vụ /media công khai: tệp minh chứng tải qua /api/evidences/<id>/file/ (có kiểm tra quyền).
