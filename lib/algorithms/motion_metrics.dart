/// Accumulates only observed counter increments within active segments.
/// The first reading after start/resume is a baseline, never a step count.
class SessionStepCounter {
  int? _previous;
  int _steps = 0;
  bool _active = false;
  bool _hasData = false;

  int get steps => _steps;
  bool get hasData => _hasData;

  void resume() {
    _active = true;
    _previous = null;
  }

  void pause() {
    _active = false;
    _previous = null;
  }

  void addCount(int count) {
    if (!_active || count < 0) return;
    final previous = _previous;
    _previous = count;
    _hasData = true;
    // A decreasing counter indicates a reset. Rebase without inventing steps.
    if (previous == null || count < previous) return;
    _steps += count - previous;
  }
}

class MotionMetrics {
  const MotionMetrics._();

  /// Observed steps per minute of active workout time, not instantaneous cadence.
  static int? averageCadence({
    required int? steps,
    required int activeSeconds,
  }) {
    if (steps == null || steps < 0 || activeSeconds <= 0) return null;
    return (steps * 60 / activeSeconds).round();
  }

  /// Gross energy estimate using the selected activity's fixed MET.
  /// Only estimate for a session with recorded movement and a valid weight.
  static int? estimateCalories({
    required double met,
    required double weightKg,
    required int activeSeconds,
    required double distanceKm,
  }) {
    if (!met.isFinite ||
        met <= 0 ||
        !weightKg.isFinite ||
        weightKg <= 0 ||
        activeSeconds <= 0 ||
        !distanceKm.isFinite ||
        distanceKm <= 0) {
      return null;
    }
    final kcal = met * 3.5 * weightKg / 200 * (activeSeconds / 60);
    return kcal.isFinite ? kcal.round() : null;
  }
}
