import 'dart:math' as math;

/// Decisions are advisory; the screen owns manual pause and the workout clock.
enum AutoPauseDecision { none, pause, resume }

class AutoPauseEngine {
  static const pauseDelay = Duration(seconds: 10);
  static const resumeDelay = Duration(seconds: 3);
  static const gpsMaxAge = Duration(seconds: 3);
  static const _accelWindow = Duration(seconds: 1);
  static const _accelMaxGap = Duration(milliseconds: 350);

  final List<(Duration, double)> _acceleration = [];
  Duration? _gpsAt;
  double? _speed;
  double? _speedAccuracy;
  Duration? _lastEvaluation;
  Duration? _candidateSince;
  bool? _candidatePaused;
  int? _previousSteps;
  Duration? _lastStepsAt;

  void reset() {
    _acceleration.clear();
    _gpsAt = null;
    _speed = null;
    _speedAccuracy = null;
    _lastEvaluation = null;
    _clearCandidate();
    _previousSteps = null;
    _lastStepsAt = null;
  }

  void _clearCandidate() {
    _candidateSince = null;
    _candidatePaused = null;
  }

  void invalidateGps() {
    _gpsAt = null;
    _clearCandidate();
  }

  void invalidateAcceleration() {
    _acceleration.clear();
    _clearCandidate();
  }

  void addGps({
    required Duration now,
    required double speedMps,
    required double speedAccuracyMps,
    required double horizontalAccuracyMeters,
  }) {
    if (!speedMps.isFinite ||
        speedMps < 0 ||
        speedMps > 10 ||
        !speedAccuracyMps.isFinite ||
        speedAccuracyMps <= 0 ||
        speedAccuracyMps > 0.5 ||
        !horizontalAccuracyMeters.isFinite ||
        horizontalAccuracyMeters < 0 ||
        horizontalAccuracyMeters > 10) {
      invalidateGps();
      return;
    }
    final previous = _gpsAt;
    if (previous != null && (now <= previous || now - previous > gpsMaxAge)) {
      _clearCandidate();
    }
    _gpsAt = now;
    _speed = speedMps;
    _speedAccuracy = speedAccuracyMps;
    // A contradictory GPS reading breaks continuity even between ticks.
    if ((_candidatePaused == false && speedMps + speedAccuracyMps > 0.5) ||
        (_candidatePaused == true && speedMps - speedAccuracyMps < 0.65)) {
      _clearCandidate();
    }
  }

  void addAcceleration(Duration now, double magnitude) {
    if (!magnitude.isFinite || magnitude < 0 || magnitude > 100) {
      invalidateAcceleration();
      return;
    }
    if (_acceleration.isNotEmpty) {
      final gap = now - _acceleration.last.$1;
      if (gap <= Duration.zero || gap > _accelMaxGap) {
        invalidateAcceleration();
      }
    }
    _acceleration.add((now, magnitude));
    _acceleration.removeWhere((sample) => now - sample.$1 > _accelWindow);
    // A burst of motion invalidates an in-progress stationary decision.
    if (_candidatePaused == false && magnitude > 0.8) {
      _clearCandidate();
    }
  }

  double? _rms(Duration now) {
    if (_acceleration.length < 5 ||
        now - _acceleration.last.$1 > _accelMaxGap ||
        now < _acceleration.last.$1 ||
        _acceleration.last.$1 - _acceleration.first.$1 <
            const Duration(milliseconds: 600)) {
      return null;
    }
    final sum = _acceleration.fold<double>(
      0,
      (total, s) => total + s.$2 * s.$2,
    );
    return math.sqrt(sum / _acceleration.length);
  }

  AutoPauseDecision evaluate({
    required Duration now,
    required bool enabled,
    required bool recording,
    required bool autoPaused,
    required bool manualPaused,
    int? observedSteps,
  }) {
    if (!enabled ||
        manualPaused ||
        (!recording && !autoPaused) ||
        (recording && autoPaused)) {
      reset();
      return AutoPauseDecision.none;
    }
    final previousEvaluation = _lastEvaluation;
    _lastEvaluation = now;
    if (previousEvaluation != null &&
        (now <= previousEvaluation ||
            now - previousEvaluation > const Duration(milliseconds: 1500))) {
      _clearCandidate();
    }
    if (recording && observedSteps != null && observedSteps >= 0) {
      final previous = _previousSteps;
      if (previous != null && observedSteps > previous) {
        _lastStepsAt = now;
      }
      _previousSteps = observedSteps;
    }
    final gpsAt = _gpsAt;
    final rms = _rms(now);
    if (gpsAt == null ||
        now < gpsAt ||
        now - gpsAt > gpsMaxAge ||
        rms == null) {
      _clearCandidate();
      return AutoPauseDecision.none;
    }
    final recentSteps =
        _lastStepsAt != null &&
        now - _lastStepsAt! <= const Duration(seconds: 5);
    final qualifies = autoPaused
        ? _speed! - _speedAccuracy! >= 0.65 && rms >= 0.6
        : _speed! + _speedAccuracy! <= 0.5 && rms <= 0.25 && !recentSteps;
    if (!qualifies) {
      _clearCandidate();
      return AutoPauseDecision.none;
    }
    if (_candidatePaused != autoPaused) {
      _candidatePaused = autoPaused;
      _candidateSince = now;
    }
    final requiredDelay = autoPaused ? resumeDelay : pauseDelay;
    if (now - _candidateSince! < requiredDelay) return AutoPauseDecision.none;
    reset();
    return autoPaused ? AutoPauseDecision.resume : AutoPauseDecision.pause;
  }
}
