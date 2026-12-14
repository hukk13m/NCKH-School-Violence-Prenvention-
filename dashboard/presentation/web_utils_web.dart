import 'dart:html' as html;
import 'dart:typed_data';

// ─── Download File ──────────────────────────────────────────────
void downloadFileWeb(String? blobUrl, String filename) {
  if (blobUrl == null) return;
  final anchor = html.AnchorElement(href: blobUrl)
    ..setAttribute('download', filename);
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}

// ─── Camera Capture via HTML input[capture] ─────────────────────
void captureImageWeb(void Function(String name, int size, Uint8List? bytes) onFile) {
  final input = html.InputElement(type: 'file')
    ..accept = 'image/*'
    ..setAttribute('capture', 'environment');
  input.onChange.listen((_) {
    final files = input.files;
    if (files == null || files.isEmpty) return;
    final file = files.first;
    final reader = html.FileReader();
    reader.readAsArrayBuffer(file);
    reader.onLoadEnd.listen((_) {
      Uint8List? bytes;
      if (reader.result is Uint8List) {
        bytes = reader.result as Uint8List;
      } else if (reader.result is ByteBuffer) {
        bytes = (reader.result as ByteBuffer).asUint8List();
      }
      onFile(file.name, file.size, bytes);
    });
  });
  input.click();
}

// ─── Audio Recording via MediaRecorder ─────────────────────────
html.MediaRecorder? _recorder;
html.MediaStream? _stream;
final List<html.Blob> _chunks = [];

Future<bool> startAudioRecordingWeb(
    void Function(String name, String blobUrl, Uint8List? bytes) onDone) async {
  try {
    final stream = await html.window.navigator.mediaDevices!.getUserMedia({'audio': true});
    _stream = stream;
    _chunks.clear();

    final recorder = html.MediaRecorder(stream);
    _recorder = recorder;

    recorder.addEventListener('dataavailable', (html.Event event) {
      final dynamic blob = (event as dynamic).data;
      if (blob != null && (blob.size as int) > 0) {
        _chunks.add(blob as html.Blob);
      }
    });

    recorder.addEventListener('stop', (html.Event event) {
      if (_chunks.isEmpty) return;
      final finalBlob = html.Blob(_chunks.toList(), 'audio/webm');
      final url = html.Url.createObjectUrl(finalBlob);
      final name = 'ghi_am_${DateTime.now().millisecondsSinceEpoch}.webm';

      _stream?.getTracks().forEach((t) => t.stop());
      _chunks.clear();
      _recorder = null;
      _stream = null;

      // ĐỌC DỮ LIỆU THẬT TỪ BLOB ĐỂ GỬI ĐI LUÔN
      final reader = html.FileReader();
      reader.readAsArrayBuffer(finalBlob);
      reader.onLoadEnd.listen((_) {
        Uint8List? bytes;
        if (reader.result is Uint8List) {
          bytes = reader.result as Uint8List;
        } else if (reader.result is ByteBuffer) {
          bytes = (reader.result as ByteBuffer).asUint8List();
        }
        onDone(name, url, bytes);
      });
    });

    recorder.start(100);
    return true;
  } catch (e) {
    print('LỖI TRUY CẬP MICROPHONE: $e');
    return false;
  }
}

void stopAudioRecordingWeb() {
  _recorder?.stop();
}

// ─── GPS Geolocation ───────────────────────────────────────────
void getCurrentLocationWeb(
    void Function(double lat, double lng) onSuccess,
    void Function(String err) onError) {
  try {
    final geo = html.window.navigator.geolocation;
    if (geo == null) {
      onError('Trình duyệt không hỗ trợ GPS.');
      return;
    }

    // ✅ Sử dụng dynamic để vá lỗi phiên bản Dart SDK mới
    (geo as dynamic).getCurrentPosition(
          (dynamic pos) {
        try {
          final coords = pos.coords;
          onSuccess(
            (coords.latitude as num).toDouble(),
            (coords.longitude as num).toDouble(),
          );
        } catch (e) {
          onError('Lỗi đọc tọa độ: $e');
        }
      },
          (dynamic e) {
        onError('Chưa cấp quyền truy cập vị trí GPS.');
      },
    );
  } catch (e) {
    onError('Hệ thống không hỗ trợ GPS.');
  }
}