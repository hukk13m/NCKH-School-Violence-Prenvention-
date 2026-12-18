import 'dart:ui_web' as ui_web;
import 'dart:html' as html;
import 'dart:typed_data';

void downloadFileWeb(String? blobUrl, String filename) {
  if (blobUrl == null) return;
  final anchor = html.AnchorElement(href: blobUrl)
    ..setAttribute('download', filename);
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}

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

html.MediaRecorder? _recorder;
html.MediaStream? _stream;
final List<html.Blob> _chunks = [];

Future<bool> startAudioRecordingWeb(
    void Function(String name, String blobUrl) onDone) async {
  try {
    final stream = await html.window.navigator.mediaDevices!
        .getUserMedia({'audio': true});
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
      onDone(name, url);
    });

    recorder.start(100);
    return true;
  } catch (_) {
    return false;
  }
}

void stopAudioRecordingWeb() {
  _recorder?.stop();
}

Future<({double lat, double lng})?> getCoordinatesWeb() async {
  try {
    final geo = html.window.navigator.geolocation;
    final pos = await geo
        .getCurrentPosition(
          timeout: const Duration(seconds: 10),
          maximumAge: const Duration(minutes: 5),
        )
        .timeout(const Duration(seconds: 12));
    final lat = pos.coords?.latitude;
    final lng = pos.coords?.longitude;
    if (lat != null && lng != null) {
      return (lat: lat.toDouble(), lng: lng.toDouble());
    }
  } catch (_) {
    // Trình duyệt từ chối quyền hoặc không có GPS
  }
  return null;
}

Future<String?> getLocationWeb() async {
  final coords = await getCoordinatesWeb();
  if (coords != null) {
    return 'Tọa độ GPS: ${coords.lat.toStringAsFixed(6)}, ${coords.lng.toStringAsFixed(6)}';
  }
  return null;
}

String? getOfflineSosQueueWeb() {
  try {
    return html.window.localStorage['svps_offline_sos_queue'];
  } catch (_) {
    return null;
  }
}

void saveOfflineSosQueueWeb(String json) {
  try {
    html.window.localStorage['svps_offline_sos_queue'] = json;
  } catch (_) {}
}

void openUrl(String url) {
  html.window.open(url, '_blank');
}

String? getSavedLocaleWeb() {
  try {
    return html.window.localStorage['app_locale'];
  } catch (_) {
    return null;
  }
}

void saveLocaleWeb(String locale) {
  try {
    html.window.localStorage['app_locale'] = locale;
  } catch (_) {}
}

bool _gmapViewRegistered = false;
String _currentGMapQuery = '10.870389,106.778278';
html.IFrameElement? _mapIFrameElement;

void registerGMapEmbedView(String viewType, {String initialCoords = '10.870389,106.778278'}) {
  if (_gmapViewRegistered) return;
  _gmapViewRegistered = true;
  _currentGMapQuery = initialCoords;
  ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
    final clean = Uri.encodeComponent(_currentGMapQuery.trim());
    final iframe = html.IFrameElement()
      ..id = 'gmap-interactive-view'
      ..src = 'https://maps.google.com/maps?q=$clean&hl=vi&z=17&output=embed'
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%';
    _mapIFrameElement = iframe;
    return iframe;
  });
}

void updateGMapEmbedUrl(String coordsOrQuery) {
  _currentGMapQuery = coordsOrQuery;
  final clean = Uri.encodeComponent(coordsOrQuery.trim());
  final url = 'https://maps.google.com/maps?q=$clean&hl=vi&z=17&output=embed';
  if (_mapIFrameElement != null) {
    _mapIFrameElement!.src = url;
  }
}
