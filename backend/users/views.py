import logging

from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.db.models import Q
from rest_framework import status
from rest_framework.decorators import api_view, authentication_classes, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import AnonRateThrottle

from .authentication import issue_token
from .models import Role, User

logger = logging.getLogger(__name__)

ROLE_TAB_MISMATCH = {
    ('teacher', User.STUDENT): 'Tài khoản này là Sinh viên. Vui lòng chuyển sang tab Sinh viên để đăng nhập.',
    ('student', User.TEACHER): 'Tài khoản này là Cán bộ / Giảng viên. Vui lòng chuyển sang tab Giảng viên để đăng nhập.',
    ('student', User.ADMIN): 'Tài khoản này là Cán bộ / Giảng viên. Vui lòng chuyển sang tab Giảng viên để đăng nhập.',
}


class LoginThrottle(AnonRateThrottle):
    """Chống dò mật khẩu: giới hạn số lần đăng nhập theo IP (tốc độ đặt trong settings)."""
    scope = 'login'


class RegisterThrottle(AnonRateThrottle):
    scope = 'register'


def _session_payload(user: User, token_key: str) -> dict:
    class_name = user.assigned_class.class_name if user.assigned_class else ''
    return {
        'userId': str(user.id),
        'fullName': user.full_name or f"{user.first_name} {user.last_name}".strip() or user.username,
        'email': user.email or user.username,
        'role': user.app_role,
        'department': user.department.department_name if user.department else '',
        'assignedClass': class_name,
        'studentClass': class_name,
        'accessToken': token_key,
    }


@api_view(['POST'])
@authentication_classes([])
@permission_classes([AllowAny])
@throttle_classes([LoginThrottle])
def api_login(request):
    try:
        login = (request.data.get('email') or '').strip()
        password = request.data.get('password') or ''
        user = User.objects.filter(Q(email__iexact=login) | Q(username__iexact=login)).first() if login else None

        if not user or not user.is_active or user.status != 'active' or not user.check_password(password):
            return Response({'error': 'Tài khoản hoặc mật khẩu không chính xác'},
                            status=status.HTTP_400_BAD_REQUEST)

        # Bắt buộc khớp vai trò theo tab đăng nhập đã chọn
        requested = (request.data.get('role') or '').lower().strip()
        msg = ROLE_TAB_MISMATCH.get((requested, user.app_role))
        if msg:
            return Response({'error': msg}, status=status.HTTP_403_FORBIDDEN)

        token = issue_token(user)
        return Response(_session_payload(user, token.key), status=status.HTTP_200_OK)
    except Exception:
        logger.exception("Lỗi đăng nhập")
        return Response({'error': 'Lỗi hệ thống, vui lòng thử lại sau.'},
                        status=status.HTTP_500_INTERNAL_SERVER_ERROR)


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def api_logout(request):
    """Thu hồi token hiện tại."""
    if request.auth is not None:
        request.auth.delete()
    return Response({'message': 'Đã đăng xuất'})


SEARCH_MIN_CHARS = 2
SEARCH_LIMIT = 10


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def api_search_people(request):
    """Tìm người để chọn làm nạn nhân / người bị phản ánh khi gửi báo cáo.
    Chỉ trả tên, lớp và vai trò (không trả email, số điện thoại); cần ít nhất 2 ký tự, tối đa 10 kết quả."""
    q = (request.query_params.get('q') or '').strip()
    if len(q) < SEARCH_MIN_CHARS:
        return Response({'results': []})
    users = (User.objects.filter(is_active=True, status='active', is_superuser=False)
             .filter(Q(full_name__icontains=q) | Q(username__istartswith=q))
             .select_related('assigned_class', 'role')
             .order_by('full_name', 'username')[:SEARCH_LIMIT])
    return Response({'results': [{
        'id': u.id,
        'name': u.full_name or u.username,
        'class_name': u.assigned_class.class_name if u.assigned_class_id else '',
        'role': u.app_role,
    } for u in users]})


@api_view(['POST'])
@authentication_classes([])
@permission_classes([AllowAny])
@throttle_classes([RegisterThrottle])
def api_register(request):
    """Tự đăng ký chỉ tạo tài khoản SINH VIÊN. Tài khoản cán bộ/giáo viên do quản trị viên cấp trong admin."""
    try:
        email = (request.data.get('email') or '').strip().lower()
        password = request.data.get('password') or ''
        full_name = (request.data.get('fullName') or '').strip()

        if not email or '@' not in email:
            return Response({'error': 'Email không hợp lệ'}, status=status.HTTP_400_BAD_REQUEST)
        if (request.data.get('role') or 'student').lower() != 'student':
            return Response({'error': 'Tài khoản cán bộ / giảng viên do quản trị viên cấp, '
                                      'không tự đăng ký được.'}, status=status.HTTP_403_FORBIDDEN)
        if User.objects.filter(Q(username__iexact=email) | Q(email__iexact=email)).exists():
            return Response({'error': 'Email đã tồn tại'}, status=status.HTTP_400_BAD_REQUEST)
        try:
            validate_password(password, user=User(username=email, email=email, full_name=full_name))
        except ValidationError as e:
            return Response({'error': ' '.join(e.messages)}, status=status.HTTP_400_BAD_REQUEST)

        role_obj, _ = Role.objects.get_or_create(role_name='Student')
        user = User.objects.create_user(username=email, email=email, password=password,
                                        full_name=full_name, role=role_obj)
        return Response({'userId': str(user.id), 'message': 'Đăng ký thành công'},
                        status=status.HTTP_201_CREATED)
    except Exception:
        logger.exception("Lỗi đăng ký")
        return Response({'error': 'Lỗi hệ thống, vui lòng thử lại sau.'},
                        status=status.HTTP_500_INTERNAL_SERVER_ERROR)
