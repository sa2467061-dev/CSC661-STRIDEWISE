import 'package:flutter_tts/flutter_tts.dart';

class CoachingService {
  CoachingService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  DateTime? _lastAlertAt;

  Future<void> configure({
    required bool voiceEnabled,
    required double volume,
  }) async {
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(volume.clamp(0.0, 1.0));
    if (!voiceEnabled) await _tts.stop();
  }

  Future<void> speak(String message, {required bool voiceEnabled}) async {
    if (!voiceEnabled) return;
    final now = DateTime.now();
    if (_lastAlertAt != null && now.difference(_lastAlertAt!).inSeconds < 30) {
      return;
    }
    _lastAlertAt = now;
    await _tts.stop();
    await _tts.speak(message);
  }

  Future<void> stop() async {
    await _tts.stop();
  }
}
