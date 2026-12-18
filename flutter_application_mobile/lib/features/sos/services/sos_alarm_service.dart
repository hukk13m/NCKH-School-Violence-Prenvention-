import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

/// Phát âm thanh SOS lặp lại và rung theo nhịp cho đến khi người dùng dừng.
class SosAlarmService {
  static final SosAlarmService instance = SosAlarmService._internal();
  factory SosAlarmService() => instance;
  SosAlarmService._internal();

  final AudioPlayer _player = AudioPlayer();
  Timer? _vibrationTimer;
  bool _isRunning = false;
  int _sessionToken = 0;

  bool get isRunning => _isRunning;

  Future<void> start() async {
    if (_isRunning) return;
    _isRunning = true;
    final token = ++_sessionToken;

    try {
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: true,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.alarm,
            audioFocus: AndroidAudioFocus.gainTransient,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.duckOthers},
          ),
        ),
      );
      if (!_isRunning || _sessionToken != token) {
        await _stopHardwareOnly();
        return;
      }
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(1);
      if (!_isRunning || _sessionToken != token) {
        await _stopHardwareOnly();
        return;
      }
      await _player.play(AssetSource('audio/sos_alert.mp3'));
    } catch (_) {
      // Nếu thiết bị không phát được âm thanh, vẫn tiếp tục rung và gửi báo cáo.
    }

    if (!_isRunning || _sessionToken != token) {
      await _stopHardwareOnly();
      return;
    }

    _vibrateOnce(token);
    _vibrationTimer?.cancel();
    _vibrationTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!_isRunning || _sessionToken != token) {
        _vibrationTimer?.cancel();
        _vibrationTimer = null;
        return;
      }
      _vibrateOnce(token);
    });
  }

  Future<void> _vibrateOnce(int token) async {
    if (!_isRunning || _sessionToken != token) return;
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (!hasVibrator || !_isRunning || _sessionToken != token) return;
      await Vibration.vibrate(pattern: [0, 700, 350, 700]);
    } catch (_) {
      // Một số thiết bị/trình duyệt không hỗ trợ rung.
    }
  }

  Future<void> _stopHardwareOnly() async {
    _vibrationTimer?.cancel();
    _vibrationTimer = null;
    try {
      await _player.stop();
    } catch (_) {
      // Bỏ qua lỗi dừng âm thanh.
    }
    try {
      await _player.release();
    } catch (_) {
      // Bỏ qua lỗi giải phóng player.
    }
    try {
      await Vibration.cancel();
    } catch (_) {
      // Bỏ qua lỗi hủy rung.
    }
  }

  Future<void> stop() async {
    _isRunning = false;
    _sessionToken++;
    await _stopHardwareOnly();
  }

  Future<void> dispose() => stop();
}
