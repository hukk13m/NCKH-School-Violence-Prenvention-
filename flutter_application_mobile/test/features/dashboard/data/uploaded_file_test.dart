import 'package:flutter_application_mobile/features/dashboard/data/case_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UploadedFile media kind', () {
    test('detects mp4 as video regardless of extension case', () {
      final file = UploadedFile(name: 'CLIP.MP4', size: '12 MB');

      expect(file.isVideo, isTrue);
    });

    test('detects common video extensions used by the camera', () {
      for (final name in ['clip.3gp', 'clip.m4v', 'clip.mov', 'clip.webm']) {
        expect(
          UploadedFile(name: name, size: '1 MB').isVideo,
          isTrue,
          reason: name,
        );
      }
    });

    test('does not treat photos or documents as video', () {
      for (final name in ['photo.jpg', 'report.pdf', 'ghi_am.webm']) {
        expect(
          UploadedFile(name: name, size: '1 MB', isAudio: name == 'ghi_am.webm').isVideo,
          isFalse,
          reason: name,
        );
      }
    });
  });
}
