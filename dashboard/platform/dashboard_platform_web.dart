// lib/features/dashboard/platform/dashboard_platform_web.dart
import 'dart:html' as html;
import 'dart:typed_data';
import 'dashboard_platform.dart';

class WebDashboardPlatform extends DashboardPlatform {
  const WebDashboardPlatform();

  @override
  void downloadFile(String? blobUrl, String filename) {
    if (blobUrl == null) return;
    final anchor = html.AnchorElement(href: blobUrl)
      ..setAttribute('download', filename);
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
  }

  @override
  void captureImage(
      void Function(String name, int size, Uint8List? bytes) onFile,
      ) {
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

  @override
  void getCurrentLocation(
      void Function(double lat, double lng) onSuccess,
      void Function(String error) onError,
      ) {
    try {
      final geo = html.window.navigator.geolocation;
      if (geo == null) {
        onError('Trình duyệt không hỗ trợ GPS.');
        return;
      }

      // ✅ SỬ DỤNG DYNAMIC: Bỏ qua lỗi compiler cũ, gọi trực tiếp JS API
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
            (dynamic err) {
          final code = err.code;
          onError('Không lấy được GPS (Mã lỗi: $code). Vui lòng cấp quyền vị trí.');
        },
      );
    } catch (e) {
      onError('Lỗi khởi tạo GPS: $e');
    }
  }
}

DashboardPlatform createDashboardPlatform() => const WebDashboardPlatform();