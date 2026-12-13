"""Thông báo trong ứng dụng của người đang đăng nhập."""
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from .models import Notification

LIST_LIMIT = 30


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def api_my_notifications(request):
    """30 thông báo mới nhất của tôi và số thông báo chưa đọc."""
    mine = Notification.objects.filter(user=request.user)
    items = mine.order_by('-created_at')[:LIST_LIMIT]
    return Response({
        'unread': mine.filter(is_read=False).count(),
        'notifications': [{
            'id': n.id,
            'case_id': n.case_id,
            'type': n.type or '',
            'content': n.content,
            'is_read': n.is_read,
            'created_at': n.created_at.isoformat(),
        } for n in items],
    })


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def api_mark_notifications_read(request):
    """Đánh dấu đã đọc: {"ids": [1, 2]} hoặc không gửi ids = tất cả. Chỉ đụng tới thông báo của mình."""
    qs = Notification.objects.filter(user=request.user, is_read=False)
    ids = request.data.get('ids')
    if ids:
        try:
            qs = qs.filter(id__in=[int(i) for i in ids])
        except (TypeError, ValueError):
            return Response({'error': 'ids không hợp lệ'}, status=400)
    return Response({'updated': qs.update(is_read=True)})
