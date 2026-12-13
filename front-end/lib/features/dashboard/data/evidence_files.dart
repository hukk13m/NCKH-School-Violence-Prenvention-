import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;

import 'case_service.dart';

/// Chọn và chuẩn bị tệp minh chứng (dùng chung cho màn học sinh và giáo viên).
class EvidenceFiles {
  EvidenceFiles._();

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 KB';
    const units = ['B', 'KB', 'MB', 'GB'];
    var size = bytes.toDouble();
    var i = 0;
    while (size >= 1024 && i < units.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(size >= 10 || i == 0 ? 0 : 1)} ${units[i]}';
  }

  /// Mở hộp chọn tệp; trả về danh sách rỗng nếu người dùng hủy.
  static Future<List<UploadedFile>> pick() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true, type: FileType.any, withData: true);
    if (result == null) return const [];
    return result.files
        .where((f) => f.name.isNotEmpty)
        .map((f) => UploadedFile(name: f.name, size: formatBytes(f.size), bytes: f.bytes, path: f.path))
        .toList();
  }

  /// Lấy nội dung các tệp trước khi gửi (bản ghi âm trên web chỉ có blob URL).
  /// Tệp không đọc được bị BỎ QUA và trả về trong [skipped], không gửi tệp giả thay thế.
  static Future<({List<UploadedFile> ready, List<String> skipped})> prepareForUpload(List<UploadedFile> files) async {
    final ready = <UploadedFile>[];
    final skipped = <String>[];
    for (final f in files) {
      Uint8List? bytes = f.bytes;
      if (bytes == null && f.blobUrl != null) {
        try {
          final res = await http.get(Uri.parse(f.blobUrl!));
          if (res.statusCode == 200) bytes = res.bodyBytes;
        } catch (_) {
          // blob đã bị thu hồi -> coi như không đọc được
        }
      }
      final hasPath = f.path != null && f.path!.isNotEmpty;
      if ((bytes == null || bytes.isEmpty) && !hasPath) {
        skipped.add(f.name);
        continue;
      }
      ready.add(
        UploadedFile(name: f.name, size: f.size, bytes: bytes, path: f.path, isAudio: f.isAudio, blobUrl: f.blobUrl),
      );
    }
    return (ready: ready, skipped: skipped);
  }
}
