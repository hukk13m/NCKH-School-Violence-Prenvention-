import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Kết quả của một lần ghi âm bằng chứng.
///
/// - Trên mobile: [path] là đường dẫn file tạm để gửi multipart.
/// - Trên web: [blobUrl] là URL blob để nghe lại và đọc bytes khi gửi.
class RecordedAudio {
  const RecordedAudio({required this.name, this.path, this.blobUrl});

  final String name;
  final String? path;
  final String? blobUrl;
}

/// Ghi âm bằng chứng dùng chung cho Android/iOS và web.
///
/// Sử dụng encoder AAC (`.m4a`) để dung lượng nhỏ, dễ gửi kèm báo cáo.
class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();

  bool _recording = false;
  String _fileName = '';

  bool get isRecording => _recording;

  /// Bắt đầu ghi âm. Trả về `false` nếu người dùng chưa cấp quyền micro.
  Future<bool> start() async {
    if (_recording) return true;

    final granted = await _recorder.hasPermission();
    if (!granted) return false;

    final stamp = DateTime.now().millisecondsSinceEpoch;
    // Chrome chỉ hỗ trợ WebM/Opus, còn Android/iOS dùng AAC trong .m4a.
    final extension = kIsWeb ? 'webm' : 'm4a';
    _fileName = 'ghi_am_$stamp.$extension';

    var targetPath = _fileName;
    if (!kIsWeb) {
      final dir = await getTemporaryDirectory();
      targetPath = '${dir.path}/$_fileName';
    }

    await _recorder.start(
      RecordConfig(
        encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc,
        bitRate: 96000,
        sampleRate: 44100,
        numChannels: 1,
        echoCancel: true,
        noiseSuppress: true,
      ),
      path: targetPath,
    );
    _recording = true;
    return true;
  }

  /// Dừng ghi âm và trả về file vừa tạo.
  Future<RecordedAudio?> stop() async {
    if (!_recording) return null;
    _recording = false;

    final savedPath = await _recorder.stop();
    if (savedPath == null || savedPath.trim().isEmpty) return null;

    if (kIsWeb) {
      return RecordedAudio(name: _fileName, blobUrl: savedPath);
    }
    return RecordedAudio(name: _fileName, path: savedPath);
  }

  /// Hủy bản ghi đang thực hiện mà không lưu.
  Future<void> cancel() async {
    if (!_recording) return;
    _recording = false;
    try {
      await _recorder.cancel();
    } catch (_) {
      // Bỏ qua lỗi hủy, không ảnh hưởng UI.
    }
  }

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } catch (_) {
      // Bỏ qua lỗi khi widget đã bị hủy.
    }
  }
}
