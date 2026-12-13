import logging
import os

from django.conf import settings
from django.contrib.admin.views.decorators import staff_member_required
from django.db import transaction
from django.db.models import Count
from django.http import FileResponse, JsonResponse
from django.utils.dateparse import parse_date
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from ai_engine.alerts import instant_alert
from ai_engine.keywords import detect
from ai_engine.tasks import enqueue_analysis
from users.permissions import IsCaseHandler

from .choices import CaseStatus, Level, to_incident, to_level, to_report_type, to_status
from users.models import User

from .models import Case, CaseHistory, Evidence
from .review import ReviewError, accuracy, review_case, review_queue
from .serializers import CaseSerializer

logger = logging.getLogger(__name__)

SERVER_ERROR = {'error': 'Lỗi hệ thống, vui lòng thử lại sau.'}


def _truthy(value) -> bool:
    return str(value or '').strip().lower() in ('1', 'true', 'yes', 'on')


MAX_ACCUSED = 10


def _id_list(data, key):
    """Nhận [1, 2], "1,2" hoặc nhiều trường cùng tên (multipart) -> [1, 2]. Giá trị sai -> ValueError."""
    raw = data.getlist(key) if hasattr(data, 'getlist') else data.get(key)
    if raw in (None, ''):
        return []
    if not isinstance(raw, (list, tuple)):
        raw = [raw]
    ids = []
    for item in raw:
        for part in str(item).split(','):
            if part.strip():
                ids.append(int(part.strip()))
    return list(dict.fromkeys(ids))


def _parse_people(data):
    """Nạn nhân, người bị phản ánh, mô tả người bị phản ánh. Trả về (victim, accused, mô tả, lỗi)."""
    try:
        victim_ids = _id_list(data, 'victim_id')
        accused_ids = _id_list(data, 'accused_ids')
    except ValueError:
        return None, [], '', 'Mã người dùng không hợp lệ.'
    if len(victim_ids) > 1:
        return None, [], '', 'Chỉ chọn một nạn nhân.'
    if len(accused_ids) > MAX_ACCUSED:
        return None, [], '', f'Chỉ chọn tối đa {MAX_ACCUSED} người bị phản ánh.'
    people = {u.id: u for u in User.objects.filter(id__in=victim_ids + accused_ids, is_active=True, status='active')}
    if any(i not in people for i in victim_ids + accused_ids):
        return None, [], '', 'Không tìm thấy người dùng đã chọn.'
    victim = people[victim_ids[0]] if victim_ids else None
    description = (data.get('accused_description') or '').strip()[:255]
    return victim, [people[i] for i in accused_ids], description, None


def _check_evidence(files):
    """Trả về thông báo lỗi nếu có tệp quá lớn hoặc sai định dạng, None nếu hợp lệ."""
    for f in files:
        ext = os.path.splitext(f.name or '')[1].lower()
        if ext not in settings.EVIDENCE_ALLOWED_EXT:
            return f'Định dạng tệp "{f.name}" không được hỗ trợ.'
        if f.size > settings.EVIDENCE_MAX_BYTES:
            return f'Tệp "{f.name}" vượt quá {settings.EVIDENCE_MAX_BYTES // (1024 * 1024)} MB.'
    return None


@staff_member_required
def dashboard_stats(request):
    """Số liệu biểu đồ trang admin Django (dùng phiên đăng nhập admin)."""
    qs = Case.objects.all()
    start, end = parse_date(request.GET.get('start') or ''), parse_date(request.GET.get('end') or '')
    if start:
        qs = qs.filter(created_at__date__gte=start)
    if end:
        qs = qs.filter(created_at__date__lte=end)

    # DB lưu mã; biểu đồ admin hiển thị tên
    priority_data = [{'priority': Level(r['priority']).label if r['priority'] in Level.values else r['priority'],
                      'count': r['count']}
                     for r in qs.values('priority').annotate(count=Count('id'))]
    status_data = [{'status': CaseStatus(r['status']).label if r['status'] in CaseStatus.values else r['status'],
                    'count': r['count']}
                   for r in qs.values('status').annotate(count=Count('id'))]
    return JsonResponse({'priority': priority_data, 'status': status_data, 'total': qs.count()})


@api_view(['POST'])
@permission_classes([IsAuthenticated])
def api_create_case(request):
    """Gửi phản ánh / SOS. Người báo là người đang đăng nhập; anonymous=true thì không gắn người báo."""
    try:
        description = (request.data.get('description') or '').strip()
        if not description:
            return Response({'error': 'Nội dung phản ánh là bắt buộc'}, status=status.HTTP_400_BAD_REQUEST)
        files = request.FILES.getlist('files')
        bad = _check_evidence(files)
        if bad:
            return Response({'error': bad}, status=status.HTTP_400_BAD_REQUEST)

        # Nhận mã chuẩn (cases/choices.py); giá trị cũ dạng chữ Việt/Anh vẫn được quy đổi.
        report_type = to_report_type(request.data.get('report_type'))
        incident_type = to_incident(request.data.get('incident_type'))  # None = để AI nhận diện
        priority = to_level(request.data.get('priority'), default=Level.MEDIUM)
        reporter = None if _truthy(request.data.get('anonymous')) else request.user
        victim, accused, accused_description, bad = _parse_people(request.data)
        if bad:
            return Response({'error': bad}, status=status.HTTP_400_BAD_REQUEST)

        with transaction.atomic():
            new_case = Case.objects.create(
                report_id=reporter,
                description=description,
                location=(request.data.get('location') or '').strip(),
                report_type=report_type,
                incident_type=incident_type,
                priority=priority,
                status=CaseStatus.NEW,
                victim=victim,
                accused_description=accused_description,
            )
            if accused:
                new_case.accused.set(accused)
            # Từ khóa nguy hiểm / SOS: nâng mức và báo ngay, không chờ AI (ai_engine/alerts.py)
            instant_alert(new_case, detect(description, report_type))
            for f in files:
                Evidence.objects.create(case=new_case, user=reporter, file_name=f.name,
                                        file_type=f.content_type, file_url=f)
            # AI chạy nền (ai_engine/tasks.py) sau khi lưu xong; trong lúc chờ API trả ai_status="pending".
            enqueue_analysis(new_case.id)

        return Response({'message': 'Báo cáo thành công', 'case': CaseSerializer(new_case).data},
                        status=status.HTTP_201_CREATED)
    except Exception:
        logger.exception("Lỗi tạo vụ việc")
        return Response(SERVER_ERROR, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def api_list_cases(request):
    """Danh sách vụ việc người đang đăng nhập được xem (xem Case.objects.visible_to)."""
    try:
        qs = _case_list_qs(request.user).order_by('-created_at')
        return Response({'cases': CaseSerializer(qs, many=True).data}, status=status.HTTP_200_OK)
    except Exception:
        logger.exception("Lỗi tải danh sách vụ việc")
        return Response(SERVER_ERROR, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


@api_view(['POST', 'PATCH'])
@permission_classes([IsAuthenticated, IsCaseHandler])
def api_update_case_status(request, case_id):
    """Cán bộ đổi trạng thái vụ việc (kèm ghi chú nghiệp vụ, lưu vào lịch sử vụ); chỉ với vụ họ được xem."""
    try:
        new_status = to_status(request.data.get('status'))
        note = (request.data.get('note') or '').strip()[:2000]
        if not new_status:
            return Response({'error': 'Trường status là bắt buộc và phải là một trong: '
                                      + ', '.join(CaseStatus.values)},
                            status=status.HTTP_400_BAD_REQUEST)

        case = Case.objects.visible_to(request.user).filter(id=case_id).first()
        if not case:
            return Response({'error': 'Không tìm thấy hồ sơ vụ việc'}, status=status.HTTP_404_NOT_FOUND)

        old_status = case.status
        with transaction.atomic():
            case.status = new_status
            case.save(update_fields=['status'])
            if note or old_status != new_status:
                change = (f"{CaseStatus(old_status).label} → {CaseStatus(new_status).label}"
                          if old_status != new_status else f"Giữ trạng thái {CaseStatus(new_status).label}")
                CaseHistory.objects.create(case=case, user=request.user, action='Cập nhật xử lý',
                                           description=change + (f". Ghi chú: {note}" if note else ''))
        # Trả kèm hồ sơ mới (gồm lịch sử) để app chỉ cập nhật vụ này, không phải tải lại cả danh sách
        fresh = _case_list_qs(request.user).get(id=case.id)
        return Response({'message': 'Cập nhật trạng thái thành công', 'id': case.id, 'status': case.status,
                         'case': CaseSerializer(fresh).data}, status=status.HTTP_200_OK)
    except Exception:
        logger.exception("Lỗi cập nhật trạng thái vụ %s", case_id)
        return Response(SERVER_ERROR, status=status.HTTP_500_INTERNAL_SERVER_ERROR)


def _case_list_qs(user):
    return (Case.objects.visible_to(user)
            .select_related('report_id', 'ai_result', 'victim', 'priority_confirmed_by')
            .prefetch_related('evidences', 'accused', 'history__user'))


@api_view(['POST'])
@permission_classes([IsAuthenticated, IsCaseHandler])
def api_review_case(request, case_id):
    """Cán bộ xác nhận / đổi mức xử lý (và loại hành vi). Body: level, incident_type (tùy chọn), note."""
    case = _case_list_qs(request.user).filter(id=case_id).first()
    if not case:
        return Response({'error': 'Không tìm thấy hồ sơ vụ việc'}, status=status.HTTP_404_NOT_FOUND)
    try:
        review_case(case, request.user, request.data.get('level'), request.data.get('incident_type'),
                    request.data.get('note') or '')
    except ReviewError as e:
        return Response({'error': str(e)}, status=status.HTTP_400_BAD_REQUEST)
    except Exception:
        logger.exception("Lỗi xác nhận mức xử lý vụ %s", case_id)
        return Response(SERVER_ERROR, status=status.HTTP_500_INTERNAL_SERVER_ERROR)
    return Response({'message': 'Đã xác nhận mức xử lý', 'case': CaseSerializer(case).data})


@api_view(['GET'])
@permission_classes([IsAuthenticated, IsCaseHandler])
def api_review_queue(request):
    """Vụ đang mở chưa xác nhận mức xử lý, việc cần làm trước xếp trước."""
    return Response({'cases': CaseSerializer(review_queue(_case_list_qs(request.user)), many=True).data})


@api_view(['GET'])
@permission_classes([IsAuthenticated, IsCaseHandler])
def api_ai_accuracy(request):
    """AI đúng bao nhiêu so với người duyệt (trên các vụ người gọi được xem)."""
    return Response(accuracy(Case.objects.visible_to(request.user)))


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def api_evidence_file(request, evidence_id):
    """Tải tệp minh chứng: chỉ người được xem vụ việc mới tải được (thư mục media không mở công khai)."""
    ev = (Evidence.objects.filter(id=evidence_id, case__in=Case.objects.visible_to(request.user))
          .first())
    if not ev or not ev.file_url:
        return Response({'error': 'Không tìm thấy tệp'}, status=status.HTTP_404_NOT_FOUND)
    return FileResponse(ev.file_url.open('rb'), as_attachment=True, filename=ev.file_name or None)
