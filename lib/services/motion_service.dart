import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

import '../algorithms/motion_metrics.dart';

/// Optional sensor provider. Inject a fake for tests instead of native plugins.
abstract class MotionSource {
  Future<bool> requestAccess();
  Stream<int> get counts;
}

class AndroidMotionSource implements MotionSource {
  @override
  Future<bool> requestAccess() async {
    // iOS motion permission configuration is not included in this phase.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }

  @override
  Stream<int> get counts =>
      Pedometer.stepCountStream.map((event) => event.steps);
}

/// One instance per workout. GPS remains independent of motion permission.
class MotionService {
  MotionService({required MotionSource source}) : _source = source;

  final MotionSource _source;
  final SessionStepCounter _counter = SessionStepCounter();
  StreamSubscription<int>? _subscription;
  bool _started = false;
  bool _closed = false;
  bool _unavailable = false;

  int? get observedSteps => _counter.hasData ? _counter.steps : null;
  bool get unavailable => _unavailable;

  Future<void> start() async {
    if (_started || _closed) return;
    _started = true;
    _counter.resume();
    try {
      final granted = await _source.requestAccess();
      if (_closed) return;
      if (!granted) {
        _unavailable = true;
        return;
      }
      _subscription = _source.counts.listen(
        (count) {
          if (!_closed) _counter.addCount(count);
        },
        onError: (Object error) {
          if (!_closed) {
            _unavailable = true;
            _counter.pause();
          }
        },
        onDone: () {
          if (!_closed) {
            _unavailable = true;
            _counter.pause();
          }
        },
        cancelOnError: true,
      );
    } catch (_) {
      if (!_closed) {
        _unavailable = true;
        _counter.pause();
      }
    }
  }

  void pause() => _counter.pause();

  void resume() {
    if (_started && !_closed && !_unavailable) _counter.resume();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _counter.pause();
    try {
      await _subscription?.cancel();
    } catch (_) {
      // A sensor cancellation failure must not prevent workout completion.
    }
  }
}
