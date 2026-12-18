import 'package:flutter/material.dart';

import '../data/sos_settings_store.dart';
import '../services/cadebot_voice_service.dart';

/// Màn hình giới thiệu và bật/tắt tính năng SOS tự động.
///
/// Cấu hình được lưu cục bộ và đồng bộ xuống service nền Android để cả phần
/// lắc máy lẫn nhận diện giọng nói đều tôn trọng lựa chọn của người dùng.
class SosAutoSettingsScreen extends StatefulWidget {
  const SosAutoSettingsScreen({super.key});

  @override
  State<SosAutoSettingsScreen> createState() => _SosAutoSettingsScreenState();
}

class _SosAutoSettingsScreenState extends State<SosAutoSettingsScreen> {
  final SosSettingsStore _store = SosSettingsStore();

  SosSettings _settings = const SosSettings();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final settings = await _store.load();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _loading = false;
    });
  }

  Future<void> _update(SosSettings next) async {
    setState(() => _settings = next);
    await _store.save(next);
    await CadeBotVoiceService().applyAutoSettings(
      autoEnabled: next.autoSosEnabled,
      shakeEnabled: next.autoShakeEnabled,
      voiceEnabled: next.autoVoiceEnabled,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B3B7A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'SOS tự động',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildIntroCard(),
                    const SizedBox(height: 18),
                    _buildMasterSwitch(),
                    const SizedBox(height: 10),
                    _buildChannelSwitches(),
                    const SizedBox(height: 18),
                    _buildNote(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B6EDB), Color(0xFF0B3B7A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.auto_mode_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'SOS tự động là gì?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Khi gặp nguy hiểm mà không kịp mở ứng dụng, hệ thống có thể tự '
            'kích hoạt SOS và gửi vị trí, thông tin khẩn cấp đến trung tâm hỗ trợ.',
            style: TextStyle(
              color: Color(0xFFE4F0FF),
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          const _IntroBullet(
            icon: Icons.vibration_rounded,
            text: 'Lắc điện thoại liên tục 6 lần trong 3,5 giây.',
          ),
          const SizedBox(height: 8),
          const _IntroBullet(
            icon: Icons.mic_rounded,
            text: 'Nói rõ câu lệnh khẩn cấp như "cứu tôi", "nguy hiểm", "help me".',
          ),
          const SizedBox(height: 8),
          const _IntroBullet(
            icon: Icons.notifications_active_rounded,
            text: 'Hệ thống sẽ hét còi báo động và mở ứng dụng SOS ngay lập tức.',
          ),
        ],
      ),
    );
  }

  Widget _buildMasterSwitch() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SwitchListTile.adaptive(
        value: _settings.autoSosEnabled,
        onChanged: (value) => _update(
          _settings.copyWith(autoSosEnabled: value),
        ),
        activeTrackColor: const Color(0xFF0B6EDB),
        title: const Text(
          'Bật SOS tự động',
          style: TextStyle(
            color: Color(0xFF0A2F5D),
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: const Text(
          'Tắt để ứng dụng không tự kích hoạt SOS khi không có thao tác của bạn.',
          style: TextStyle(color: Color(0xFF6683AA), fontSize: 12.5),
        ),
        secondary: const Icon(
          Icons.power_settings_new_rounded,
          color: Color(0xFF0B6EDB),
        ),
      ),
    );
  }

  Widget _buildChannelSwitches() {
    final enabled = _settings.autoSosEnabled;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          SwitchListTile.adaptive(
            value: enabled && _settings.autoShakeEnabled,
            onChanged: enabled
                ? (value) => _update(
                    _settings.copyWith(autoShakeEnabled: value),
                  )
                : null,
            activeTrackColor: const Color(0xFF1AA06A),
            title: const Text(
              'Kích hoạt bằng cách lắc máy',
              style: TextStyle(
                color: Color(0xFF0A2F5D),
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text(
              'Lắc 6 lần liên tiếp trong 3,5 giây.',
              style: TextStyle(color: Color(0xFF6683AA), fontSize: 12.5),
            ),
            secondary: const Icon(
              Icons.vibration_rounded,
              color: Color(0xFF1AA06A),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE9F1FC)),
          SwitchListTile.adaptive(
            value: enabled && _settings.autoVoiceEnabled,
            onChanged: enabled
                ? (value) => _update(
                    _settings.copyWith(autoVoiceEnabled: value),
                  )
                : null,
            activeTrackColor: const Color(0xFF0B6EDB),
            title: const Text(
              'Kích hoạt bằng giọng nói',
              style: TextStyle(
                color: Color(0xFF0A2F5D),
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text(
              'Nghe câu lệnh khẩn cấp với độ chính xác cao.',
              style: TextStyle(color: Color(0xFF6683AA), fontSize: 12.5),
            ),
            secondary: const Icon(
              Icons.mic_rounded,
              color: Color(0xFF0B6EDB),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE2AE)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFFB7791F), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hệ thống đã được tinh chỉnh để giảm kích hoạt nhầm. Nếu vẫn thấy '
              'quá nhạy, bạn có thể tắt riêng kênh lắc máy hoặc giọng nói.',
              style: TextStyle(
                color: Color(0xFF8A5A12),
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroBullet extends StatelessWidget {
  const _IntroBullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF9CCBFF), size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFFD6E8FF),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
