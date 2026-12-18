import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class CadeBotVoiceService {
  static final CadeBotVoiceService _instance = CadeBotVoiceService._internal();
  factory CadeBotVoiceService() => _instance;
  CadeBotVoiceService._internal();

  static const MethodChannel _methodChannel = MethodChannel(
    'com.example.flutter_application_mobile/cadebot_voice',
  );
  static const EventChannel _eventChannel = EventChannel(
    'com.example.flutter_application_mobile/cadebot_events',
  );

  Stream<String>? _sosEventStream;

  Stream<String> get onSosTriggered {
    _sosEventStream ??= _eventChannel
        .receiveBroadcastStream()
        .map((event) => event.toString());
    return _sosEventStream!;
  }

  Future<bool> startService() async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>('startService');
      return result ?? false;
    } catch (e) {
      debugPrint('CadeBotVoiceService startService error: $e');
      return false;
    }
  }

  Future<bool> stopService() async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>('stopService');
      return result ?? false;
    } catch (e) {
      debugPrint('CadeBotVoiceService stopService error: $e');
      return false;
    }
  }

  Future<bool> isServiceRunning() async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>('isServiceRunning');
      return result ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> switchLanguage({required bool isEnglish}) async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('switchLanguage', {
        'isEnglish': isEnglish,
      });
    } catch (e) {
      debugPrint('CadeBotVoiceService switchLanguage error: $e');
    }
  }

  Future<bool> stopAlarm() async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>('stopAlarm');
      return result ?? false;
    } catch (e) {
      debugPrint('CadeBotVoiceService stopAlarm error: $e');
      return false;
    }
  }

  /// Tạm dừng Vosk để nhường micro cho ghi âm bằng chứng / quay video.
  ///
  /// Cảm biến lắc và service nền vẫn hoạt động bình thường.
  Future<void> pauseVoiceListening() async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('pauseVoiceListening');
    } catch (e) {
      debugPrint('CadeBotVoiceService pauseVoiceListening error: $e');
    }
  }

  /// Bật lại Vosk sau khi đã ghi âm / quay video xong.
  Future<void> resumeVoiceListening() async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('resumeVoiceListening');
    } catch (e) {
      debugPrint('CadeBotVoiceService resumeVoiceListening error: $e');
    }
  }

  /// Đồng bộ cấu hình SOS tự động xuống service nền Android.
  Future<void> applyAutoSettings({
    required bool autoEnabled,
    required bool shakeEnabled,
    required bool voiceEnabled,
  }) async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('applyAutoSettings', {
        'autoEnabled': autoEnabled,
        'shakeEnabled': shakeEnabled,
        'voiceEnabled': voiceEnabled,
      });
    } catch (e) {
      debugPrint('CadeBotVoiceService applyAutoSettings error: $e');
    }
  }

  /// Lấy (và xóa) trigger SOS đang chờ từ native khi app được mở từ nền.
  Future<PendingSosTrigger?> consumePendingSosTrigger() async {
    if (kIsWeb) return null;
    try {
      final raw = await _methodChannel.invokeMethod<dynamic>(
        'consumePendingSosTrigger',
      );
      if (raw is Map) {
        final triggered = raw['triggered'] == true;
        if (!triggered) return null;
        return PendingSosTrigger(
          reason: (raw['reason'] ?? 'background_sos').toString(),
          autoCountdown: raw['autoCountdown'] != false,
        );
      }
    } catch (e) {
      debugPrint('CadeBotVoiceService consumePendingSosTrigger error: $e');
    }
    return null;
  }
}

class PendingSosTrigger {
  const PendingSosTrigger({required this.reason, required this.autoCountdown});

  final String reason;
  final bool autoCountdown;
}
