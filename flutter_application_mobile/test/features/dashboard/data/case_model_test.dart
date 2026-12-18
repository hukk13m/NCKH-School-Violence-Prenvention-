import 'package:flutter_application_mobile/features/dashboard/data/case_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CaseModel AI and anonymous fields parsing', () {
    test('parses riskscore, ai_status, anonymous_code, alert_labels and evidences', () {
      final model = CaseModel.fromJson({
        'id': 12,
        'is_anonymous': true,
        'anonymous_code': 'ANON-AB12CD34',
        'report_type': 'Report',
        'incident_type': 'Cyberbullying',
        'priority': 'High',
        'location': 'Cổng A',
        'description': 'Bị nhắn tin đe dọa',
        'status': 'In Progress',
        'riskscore': 0.825,
        'ai_status': 'done',
        'alert_labels': ['Urgent', 'Cyberbullying'],
        'created_at': '2026-12-02T12:00:00Z',
        'evidences': [
          {
            'id': 1,
            'file_name': 'chat.png',
            'file_type': 'image',
            'file_url': 'http://localhost:8000/media/evidences/chat.png',
            'transcript': '',
            'ocr_text': 'Chiều nay coi chừng tao',
            'ai_meta': {'has_text': true, 'needs_manual_review': false},
          },
          {
            'id': 2,
            'file_name': 'clip.mp4',
            'file_type': 'video',
            'file_url': 'http://localhost:8000/media/evidences/clip.mp4',
            'transcript': 'Đứng lại đó',
            'ai_meta': {'acoustic_alert': true, 'needs_manual_review': false},
          },
        ],
      });

      expect(model.isAnonymous, isTrue);
      expect(model.anonymousCode, 'ANON-AB12CD34');
      expect(model.alertLabels, ['Urgent', 'Cyberbullying']);
      expect(model.riskscore, 0.825);
      expect(model.aiStatus, 'done');
      expect(model.riskLevelLabel(), 'Khẩn cấp');
      expect(model.riskLevelLabel(isEnglish: true), 'Critical');
      expect(model.studentFriendlyStatus(), 'Đã tiếp nhận · Đang xử lý');
      expect(model.hasAcousticAlert, isTrue);
      expect(model.needsManualReview, isFalse);
      expect(model.evidences[0].extractedText, 'Chiều nay coi chừng tao');
      expect(model.evidences[1].extractedText, 'Đứng lại đó');

      final notif = NotificationModel.fromJson({
        'id': 5,
        'case_id': 12,
        'type': 'urgent_alert',
        'content': 'Vụ việc #12 cần xử lý',
        'is_read': false,
        'created_at': '2026-12-09T10:00:00Z',
        'riskscore': 0.825,
        'alert_labels': ['Urgent'],
      });
      expect(notif.caseId, 12);
      expect(notif.isRead, isFalse);
      expect(notif.alertLabels, ['Urgent']);

      final counselor = CounselorInfo.fromJson({
        'id': 3,
        'full_name': 'Minh Tâm',
        'role': 'Counselor',
        'department': 'Phòng CTSV',
      });
      expect(counselor.fullName, 'Minh Tâm');

      final room = ChatRoomModel.fromJson({
        'id': 9,
        'case_id': 12,
        'room_name': 'Tư vấn: Tâm lý / Lo âu (#12)',
        'room_type': 'counseling',
        'status': 'Active',
        'case_status': 'In Progress',
        'is_closed': false,
        'topic': 'Tâm lý / Lo âu',
        'is_anonymous': true,
        'anonymous_code': 'ANON-AB12CD34',
        'counselor_name': 'Minh Tâm',
      });
      expect(room.isClosed, isFalse);
      expect(room.counselorName, 'Minh Tâm');

      final msg = ChatMessageModel.fromJson({
        'id': 1,
        'sender_id': 3,
        'sender_name': 'Minh Tâm',
        'sender_role': 'counselor',
        'content': 'Chào em, cô luôn lắng nghe em.',
        'created_at': '2026-12-10T10:00:00Z',
      });
      expect(msg.isStaff, isTrue);
    });
  });
}
