enum CoachingCueKind { phase, tooFast, tooSlow, progress, targetReached }

class CoachingCue {
  const CoachingCue(this.kind, this.message);

  final CoachingCueKind kind;
  final String message;
}

class PaceCoachingEngine {
  PaceCoachingEngine({
    this.toleranceSecondsPerKm = 15,
    this.sustainedDeviationSeconds = 15,
    this.cooldownSeconds = 30,
    this.alertFrequency = 'Every 1 km',
  });

  final int toleranceSecondsPerKm;
  final int sustainedDeviationSeconds;
  final int cooldownSeconds;

  final String alertFrequency;

  int? _lastElapsedSeconds;
  int? _lastCueAt;

  int? _lastPhaseIndex;
  int? _previousTargetPace;

  int? _deviationStartedAt;
  CoachingCueKind? _deviationKind;

  int _progressBucket = 0;

  bool _targetAnnounced = false;

  void _clearDeviation() {
    _deviationStartedAt = null;
    _deviationKind = null;
  }

  /// Interrupt pace assessment without losing
  /// completed milestones or cooldown history.
  void interrupt() {
    _clearDeviation();
    _lastElapsedSeconds = null;
  }

  bool _cooldownReady(int elapsedSeconds) {
    final lastCueAt = _lastCueAt;

    return lastCueAt == null || elapsedSeconds - lastCueAt >= cooldownSeconds;
  }

  CoachingCue _emit(CoachingCueKind kind, String message, int elapsedSeconds) {
    _lastCueAt = elapsedSeconds;

    return CoachingCue(kind, message);
  }

  int _calculateProgressBucket({
    required int elapsedSeconds,
    required double distanceKm,
  }) {
    if (alertFrequency == 'Every 5 min') {
      return elapsedSeconds ~/ 300;
    }

    if (!distanceKm.isFinite || distanceKm < 0) {
      return 0;
    }

    final intervalKm = switch (alertFrequency) {
      'Every 0.5 km' => 0.5,
      'Every 2 km' => 2.0,
      _ => 1.0,
    };

    return (distanceKm / intervalKm).floor();
  }

  String _phaseMessage(String label) {
    return switch (label) {
      'WARM UP' => 'Warm up. Begin at a comfortable effort.',

      'FAST' =>
        'Fast interval. Increase your pace gently, '
            'if comfortable.',

      'RECOVERY' => 'Recovery interval. Slow down and recover.',

      'EASY' => 'Easy interval. Maintain a comfortable pace.',

      'COOL DOWN' => 'Cool down. Gradually reduce your effort.',

      _ => 'New training phase. Keep your effort comfortable.',
    };
  }

  CoachingCue? evaluate({
    required int elapsedSeconds,
    required bool recording,
    required bool gpsReliable,
    required bool paceFresh,
    required double distanceKm,
    required int? currentPaceSecPerKm,
    required int? targetPaceSecPerKm,
    int? phaseIndex,
    String? phaseLabel,
    bool targetReached = false,
  }) {
    if (!recording || elapsedSeconds < 0) {
      interrupt();
      return null;
    }

    // Track progress milestones even during
    // unreliable GPS periods to avoid replaying
    // outdated announcements later.
    final bucket = _calculateProgressBucket(
      elapsedSeconds: elapsedSeconds,
      distanceKm: distanceKm,
    );

    final milestoneReached = bucket > _progressBucket;

    if (milestoneReached) {
      _progressBucket = bucket;
    }

    if (!gpsReliable) {
      interrupt();
      return null;
    }

    // A long evaluation gap does not prove
    // that the pace deviation was continuous.
    final previousElapsed = _lastElapsedSeconds;

    if (previousElapsed != null &&
        (elapsedSeconds < previousElapsed ||
            elapsedSeconds - previousElapsed > 2)) {
      _clearDeviation();
    }

    _lastElapsedSeconds = elapsedSeconds;

    // Priority 1: target completion.
    if (_targetAnnounced) {
      return null;
    }

    if (targetReached) {
      _targetAnnounced = true;

      _clearDeviation();

      return _emit(
        CoachingCueKind.targetReached,
        'Workout target reached. '
        'Finish your session when ready.',
        elapsedSeconds,
      );
    }

    // Priority 2: actual phase transitions.
    // Phase transitions are not suppressed
    // by the routine alert cooldown.
    if (phaseIndex != _lastPhaseIndex) {
      _lastPhaseIndex = phaseIndex;

      _clearDeviation();

      _previousTargetPace = targetPaceSecPerKm;

      if (phaseIndex != null && phaseLabel != null) {
        return _emit(
          CoachingCueKind.phase,
          _phaseMessage(phaseLabel),
          elapsedSeconds,
        );
      }
    }

    // Never carry deviation history across
    // different prescribed target paces.
    if (targetPaceSecPerKm != _previousTargetPace) {
      _clearDeviation();

      _previousTargetPace = targetPaceSecPerKm;
    }

    // Priority 3: sustained pace deviation.
    final actualPace = currentPaceSecPerKm;
    final targetPace = targetPaceSecPerKm;

    if (!paceFresh ||
        actualPace == null ||
        targetPace == null ||
        actualPace <= 0 ||
        targetPace <= 0) {
      _clearDeviation();
    } else {
      final difference = actualPace - targetPace;

      CoachingCueKind? direction;

      if (difference < -toleranceSecondsPerKm) {
        direction = CoachingCueKind.tooFast;
      } else if (difference > toleranceSecondsPerKm) {
        direction = CoachingCueKind.tooSlow;
      }

      if (direction == null) {
        _clearDeviation();
      } else {
        // Switching from too fast to too slow
        // starts a new assessment period.
        if (_deviationKind != direction) {
          _deviationKind = direction;

          _deviationStartedAt = elapsedSeconds;
        }

        final deviationDuration =
            elapsedSeconds - (_deviationStartedAt ?? elapsedSeconds);

        if (deviationDuration >= sustainedDeviationSeconds &&
            _cooldownReady(elapsedSeconds)) {
          final message = direction == CoachingCueKind.tooFast
              ? 'Slow down a little. '
                    'You are ahead of your target pace.'
              : 'Increase your pace slightly, '
                    'only if comfortable.';

          return _emit(direction, message, elapsedSeconds);
        }
      }
    }

    // Priority 4: routine progress updates.
    // Do not interrupt a recent important cue.
    if (milestoneReached && _cooldownReady(elapsedSeconds)) {
      return _emit(CoachingCueKind.progress, 'Progress update', elapsedSeconds);
    }

    return null;
  }
}
