import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_teacher/features/auth/presentation/auth_screen.dart';
import 'package:web_teacher/features/dashboard/data/case_service.dart';
import 'package:web_teacher/features/dashboard/presentation/dashboard_screen.dart';
import 'package:web_teacher/features/dashboard/presentation/teacher_dashboard_screen.dart';
import 'package:web_teacher/features/portal/data/portal_news_data.dart';
import 'package:web_teacher/features/portal/presentation/portal_home_screen.dart';
import 'package:web_teacher/features/portal/presentation/widgets/counseling_chat_panel.dart';
import 'package:web_teacher/main.dart';

void main() {
  testWidgets('Web portal renders Public Home, Auth, Student and Teacher shells', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MyApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(PortalHomeScreen), findsOneWidget);
    expect(
      find.text('CỔNG THÔNG TIN TIẾP NHẬN VÀ PHÒNG CHỐNG BẠO LỰC HỌC ĐƯỜNG'),
      findsOneWidget,
    );
    expect(find.text('Giới thiệu'), findsOneWidget);
    expect(find.text('Gửi tin báo'), findsOneWidget);
    expect(find.text('Xem các báo cáo cũ'), findsOneWidget);
    expect(find.text('Đăng ký'), findsOneWidget);
    // Đã bỏ Donut Chart & bảng thống kê, đổi sang GỬI TIN BÁO + Tiện ích & Tra cứu
    expect(find.text('TỔNG SỐ PHẢN ÁNH KIẾN NGHỊ'), findsNothing);
    expect(find.text('SỐ LƯỢNG PHẢN ÁNH THEO LĨNH VỰC'), findsNothing);
    expect(find.text('GỬI TIN BÁO'), findsOneWidget);
    expect(find.text('TRA CỨU TIN BÁO ẨN DANH'), findsOneWidget);
    expect(find.text('TIỆN ÍCH AN TOÀN HỌC ĐƯỜNG'), findsOneWidget);
    expect(find.text('Tìm kiếm'), findsOneWidget);
    // Không còn sidebar trái cố định ở trang chủ
    expect(find.text('Tất cả tin báo'), findsNothing);
    // Bấm GỬI TIN BÁO mở trang nội tuyến (KHÔNG pop-up)
    await tester.tap(find.text('GỬI TIN BÁO'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Hướng dẫn gửi tin báo'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    final c = CaseModel.fromJson({
      'id': 10,
      'report_type': 'Report',
      'incident_type': 'threat',
      'priority': 'High',
      'status': 'In Progress',
      'location': 'Cổng A',
      'description': 'Test description',
      'created_at': '2026-12-13T10:00:00Z',
      'is_anonymous': true,
      'anonymous_code': 'ANON-9999',
      'risk_score': 0.78,
      'risk_level': 'high',
      'score_explanations': {'T': 'OK'},
    });
    expect(c.status, 'in_progress');
    expect(c.priority, 'high');
    expect(c.reportType, 'report');
    expect(c.anonymousCode, 'ANON-9999');
    expect(c.scoreExplanations['T'], 'OK');

    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.pump();
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(find.text('Tiếp tục với Google'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CounselingChatPanel())));
    await tester.pump();
    expect(find.text('MỞ PHIÊN TƯ VẤN MỚI'), findsOneWidget);
    expect(find.text('MỞ BẰNG MÃ ẨN DANH ANON'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump();
    expect(find.text('TIN BÁO SOS KHẨN CẤP'), findsOneWidget);
    expect(find.text('Tất cả tin báo'), findsOneWidget);
    expect(find.text('Tin đang xử lý'), findsNothing);
    expect(find.text('Các tin đã xử lý'), findsNothing);

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpWidget(const MaterialApp(home: TeacherDashboardScreen()));
    await tester.pump();
    expect(find.text('Tổng quan điều phối'), findsOneWidget);
    expect(find.text('Hàng chờ SOS'), findsOneWidget);
    expect(find.text('Tin đang xử lý'), findsNothing);
    expect(find.text('Các tin đã xử lý'), findsNothing);
  });

  test('CaseModel parses current_assignment and DispatchCandidatesResult groups', () {
    final c = CaseModel.fromJson({
      'id': 42,
      'report_type': 'SOS',
      'incident_type': 'physical_violence',
      'priority': 'Critical',
      'status': 'New',
      'description': 'SOS test',
      'created_at': '2026-12-13T10:00:00Z',
      'risk_score': 0.91,
      'risk_level': 'critical',
      'alert_labels': ['SOS', 'Urgent'],
      'current_assignment': {
        'id': 5,
        'assignee_id': 9,
        'assignee_name': 'Cán bộ CTSV',
        'assignee_role': 'Student Affairs',
        'assignee_portal_role': 'student_affairs',
        'status': 'Assigned',
        'assignment_type': 'auto',
        'routing_reason': 'Tuyến 3 (SOS) -> Phòng CTSV',
        'is_active': true,
      },
    });
    expect(c.currentAssignment, isNotNull);
    expect(c.currentAssignment!.assigneeName, 'Cán bộ CTSV');
    expect(c.currentAssignment!.assigneePortalRole, 'student_affairs');
    expect(c.currentAssignment!.isAccepted, isFalse);
    expect(c.alertLabels, containsAll(['SOS', 'Urgent']));

    final candidates = DispatchCandidatesResult.fromJson({
      'recommended_assignee_id': 9,
      'recommended_tier': 3,
      'recommended_reason': 'Tuyến 3 (SOS)',
      'groups': {
        'student_affairs': [
          {
            'id': 9,
            'full_name': 'Cán bộ CTSV',
            'role': 'Student Affairs',
            'portal_role': 'student_affairs',
            'active_cases_count': 1,
            'recommended': true,
          },
        ],
        'counselors': [],
        'teachers': [],
        'admins': [],
      },
    });
    expect(candidates.recommendedAssigneeId, 9);
    expect(candidates.studentAffairs.single.recommended, isTrue);

    final counselor = CounselorInfo.fromJson({
      'id': 3,
      'full_name': 'ThS. Minh Tâm',
      'role': 'Counselor',
      'department': 'Tổ Tư vấn Tâm lý',
    });
    expect(counselor.id, 3);
    expect(counselor.fullName, 'ThS. Minh Tâm');

    final room = ChatRoomModel.fromJson({
      'id': 11,
      'case_id': 77,
      'room_name': 'Tư vấn: Tâm lý / Lo âu (#77)',
      'room_type': 'counseling',
      'status': 'Active',
      'case_status': 'In Progress',
      'is_closed': false,
      'topic': 'Tâm lý / Lo âu',
      'is_anonymous': true,
      'counselor_name': 'ThS. Minh Tâm',
      'anonymous_code': 'ANON-AB12',
    });
    expect(room.caseId, 77);
    expect(room.anonymousCode, 'ANON-AB12');
    expect(room.isAnonymous, isTrue);

    final place = PlacePrediction.fromJson({
      'place_id': 'p1',
      'description': 'ĐH Kinh tế - Luật, Linh Xuân, Thủ Đức',
      'lat': 10.8704,
      'lng': 106.7783,
    });
    expect(place.lat, 10.8704);
    expect(PortalNewsRepository.cachedOrFallback, isNotEmpty);
  });
}
