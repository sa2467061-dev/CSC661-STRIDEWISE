import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// TTS transport for the coaching engine.
///
/// The algorithm controls alert timing.
/// This class controls speech and cancellation.
class CoachingService {
  CoachingService({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;

  bool _enabled = false;

  int _generation = 0;

  Future<void> _pending = Future<void>.value();

  /// Serialise platform commands so that stop
  /// and speak do not race each other.
  Future<void> _enqueue(Future<void> Function() action) {
    _pending = _pending.then<void>((_) async {
      try {
        await action();
      } catch (error) {
        // A missing or unavailable native speech
        // engine must not stop workout tracking.
        debugPrint('StrideWise TTS: $error');
      }
    });

    return _pending;
  }

  Future<void> configure({required bool voiceEnabled, required double volume}) {
    _enabled = voiceEnabled;

    _generation++;

    return _enqueue(() async {
      // Wait only for speech submission,
      // not the entire spoken sentence.
      await _tts.awaitSpeakCompletion(false);

      await _tts.setLanguage('en-US');

      await _tts.setSpeechRate(0.5);

      await _tts.setVolume(volume.clamp(0.0, 1.0).toDouble());

      if (!_enabled) {
        await _tts.stop();
      }
    });
  }

  Future<void> setEnabled(bool enabled) {
    _enabled = enabled;

    if (!enabled) {
      return stop();
    }

    return Future<void>.value();
  }

  Future<void> speak(String message) {
    if (!_enabled || message.trim().isEmpty) {
      return Future<void>.value();
    }

    // New cues replace obsolete queued cues.
    final generation = ++_generation;

    return _enqueue(() async {
      if (!_enabled || generation != _generation) {
        return;
      }

      await _tts.stop();

      // Recheck because voice might have been
      // disabled while the platform was stopping.
      if (!_enabled || generation != _generation) {
        return;
      }

      await _tts.speak(message);
    });
  }

  Future<void> stop() {
    // Invalidate previously queued speech.
    _generation++;

    return _enqueue(() async {
      await _tts.stop();
    });
  }
}
