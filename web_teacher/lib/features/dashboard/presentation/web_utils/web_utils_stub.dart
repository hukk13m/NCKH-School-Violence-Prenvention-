import 'dart:typed_data';

void downloadFileWeb(String? blobUrl, String filename) {

}

void captureImageWeb(void Function(String name, int size, Uint8List? bytes) onFile) {

}

Future<bool> startAudioRecordingWeb(
    void Function(String name, String blobUrl) onDone) async {
  return false;
}

void stopAudioRecordingWeb() {

}

Future<String?> getLocationWeb() async {
  return null;
}

Future<({double lat, double lng})?> getCoordinatesWeb() async {
  return null;
}

String? getOfflineSosQueueWeb() => null;
void saveOfflineSosQueueWeb(String json) {}

void openUrl(String url) {}

String? getSavedLocaleWeb() => null;
void saveLocaleWeb(String locale) {}

void registerGMapEmbedView(String viewType, {String initialCoords = '10.870389,106.778278'}) {}
void updateGMapEmbedUrl(String coordsOrQuery) {}
