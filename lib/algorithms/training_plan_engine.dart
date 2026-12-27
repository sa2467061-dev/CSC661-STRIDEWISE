import 'dart:math' as math;

import '../models/stride_models.dart';
import '../models/training_recommendation.dart';

class TrainingPlanEngine {
  const TrainingPlanEngine();

  static const double progressionRate = 0.05;
  static const double paceImprovementRate = 0.03;
  static const double recoveryReduction = 0.10;

  static const int minimumBaselineSeconds = 60;
  static const double minimumBaselineDistanceKm = 0.1;

  static const int minimumIntervalSeconds = 600;
  static const int historyWindowDays = 28;

  int _activeSeconds(WorkoutSession session) {
    return session.activeDurationSeconds ?? session.durationSeconds;
  }

  bool _isReliable(WorkoutSession session) {
    return !session.isDemo &&
        session.trackingQuality == 'good' &&
        session.distanceKm.isFinite &&
        session.distanceKm >= minimumBaselineDistanceKm &&
        _activeSeconds(session) >= minimumBaselineSeconds;
  }

  bool _hasFeedback(WorkoutSession session) {
    return session.feedbackSubmitted && session.feel != null;
  }

  bool _completedTarget(WorkoutSession session) {
    final ratio = session.completionRatio;

    return ratio != null && ratio.isFinite && ratio >= 1.0;
  }

  double _actualValue(WorkoutSession session, TargetType type) {
    if (type == TargetType.time) {
      return _activeSeconds(session) / 60.0;
    }

    return session.distanceKm;
  }

  double _referenceValue(WorkoutSession session, TargetType type) {
    final actual = _actualValue(session, type);
    final ratio = session.completionRatio;

    // Recover the original physical target
    // from actual performance and completion.
    // This avoids legacy kilometre/mile ambiguity.
    if (session.targetType == type &&
        ratio != null &&
        ratio.isFinite &&
        ratio > 0) {
      final originalTarget = actual / ratio;

      return math.min(actual, originalTarget);
    }

    return actual;
  }

  bool _comparable(
    WorkoutSession first,
    WorkoutSession second,
    TargetType type,
  ) {
    if (first.activity != second.activity) {
      return false;
    }

    if (first.targetType != type || second.targetType != type) {
      return false;
    }

    final firstValue = _actualValue(first, type);
    final secondValue = _actualValue(second, type);

    if (firstValue <= 0 || secondValue <= 0) {
      return false;
    }

    final ratio = secondValue / firstValue;

    // Sessions should be reasonably similar.
    return ratio >= 0.80 && ratio <= 1.25;
  }

  bool _sameDay(DateTime a, DateTime b) {
    final first = a.toLocal();
    final second = b.toLocal();

    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  int? _combinedPace(List<WorkoutSession> sessions) {
    var totalSeconds = 0;
    var totalDistanceKm = 0.0;

    for (final session in sessions) {
      if (!_isReliable(session)) continue;

      totalSeconds += _activeSeconds(session);
      totalDistanceKm += session.distanceKm;
    }

    if (totalSeconds <= 0 || totalDistanceKm <= 0) {
      return null;
    }

    return (totalSeconds / totalDistanceKm).round();
  }

  double _normaliseTarget(double value, TargetType type) {
    if (type == TargetType.time) {
      // Preserve seconds instead of rounding
      // everything to whole minutes.
      final seconds = (value * 60 + 1e-8).floor();

      return math.max(1, seconds) / 60.0;
    }

    // Preserve distance to 10-metre resolution.
    return math.max(0.01, (value * 100 + 1e-8).floor() / 100.0);
  }

  double _progressionTarget({
    required double base,
    required TargetType type,
    required WorkoutSession latest,
    required List<WorkoutSession> history,
  }) {
    final proposed = base * (1 + progressionRate);

    final cutoff = latest.recordedAt.subtract(const Duration(days: 7));

    final weeklyComparable = history.where((session) {
      return !session.recordedAt.isBefore(cutoff) &&
          _isReliable(session) &&
          session.targetType == type &&
          _comparable(latest, session, type);
    }).toList();

    if (weeklyComparable.isEmpty) {
      return proposed;
    }

    // History is sorted newest first.
    final earliest = weeklyComparable.last;

    final weeklyReference = _referenceValue(earliest, type);

    final limit = weeklyReference * (1 + progressionRate);

    // Never reduce a valid target merely because
    // the weekly progression limit has been reached.
    return math.max(base, math.min(proposed, limit));
  }

  List<TrainingPhase> _buildIntervals({
    required int totalSeconds,
    required int fastPace,
    required int easyPace,
  }) {
    if (totalSeconds < minimumIntervalSeconds) {
      return const [];
    }

    const warmUpSeconds = 120;
    const coolDownSeconds = 120;
    const fastSeconds = 60;
    const recoverySeconds = 60;

    final phases = <TrainingPhase>[
      const TrainingPhase(label: 'WARM UP', durationSeconds: warmUpSeconds),
    ];

    var remaining = totalSeconds - warmUpSeconds - coolDownSeconds;

    while (remaining >= fastSeconds + recoverySeconds) {
      phases.add(
        TrainingPhase(
          label: 'FAST',
          durationSeconds: fastSeconds,
          targetPaceSecPerKm: fastPace,
        ),
      );

      phases.add(
        TrainingPhase(
          label: 'RECOVERY',
          durationSeconds: recoverySeconds,
          targetPaceSecPerKm: easyPace,
        ),
      );

      remaining -= fastSeconds + recoverySeconds;
    }

    if (remaining > 0) {
      phases.add(
        TrainingPhase(
          label: 'EASY',
          durationSeconds: remaining,
          targetPaceSecPerKm: easyPace,
        ),
      );
    }

    phases.add(
      const TrainingPhase(label: 'COOL DOWN', durationSeconds: coolDownSeconds),
    );

    return List<TrainingPhase>.unmodifiable(phases);
  }

  TrainingRecommendation _starterPlan({
    required ActivityType activity,
    required String reason,
  }) {
    return TrainingRecommendation(
      title: 'Record your baseline',
      subtitle: 'Start with a comfortable effort',
      activity: activity,
      targetType: TargetType.time,
      targetValue: 10,
      whyText: reason,
      recoveryNote:
          'This is a starter estimate, not a '
          'personalised fitness assessment. '
          'Adjust the duration or rest if needed.',
      isBaseline: true,
    );
  }

  TrainingRecommendation recommend({
    required TrainingGoal goal,
    required ActivityType preferredActivity,
    required List<WorkoutSession> recentSessions,
    DateTime? now,
  }) {
    final currentDate = now ?? DateTime.now();

    final cutoff = currentDate.subtract(
      const Duration(days: historyWindowDays),
    );

    final seenIds = <String>{};

    final history =
        recentSessions
            .where(
              (session) =>
                  !session.isDemo &&
                  session.activity == preferredActivity &&
                  !session.recordedAt.isBefore(cutoff) &&
                  !session.recordedAt.isAfter(currentDate),
            )
            .toList()
          ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    history.retainWhere((session) => seenIds.add(session.id));

    if (history.isEmpty) {
      return _starterPlan(
        activity: preferredActivity,
        reason:
            'No recent real workout is available '
            'for this activity. Record a baseline '
            'before increasing training intensity.',
      );
    }

    final latest = history.first;

    // Do not ignore a recent unreliable workout
    // and progress from older successful sessions.
    if (!_isReliable(latest)) {
      return _starterPlan(
        activity: preferredActivity,
        reason:
            'The latest workout does not contain '
            'enough reliable tracking data. '
            'Automatic progression is disabled.',
      );
    }

    final primaryType = goal == TrainingGoal.endurance
        ? TargetType.distance
        : TargetType.time;

    final base = _referenceValue(latest, primaryType);

    final prior = history.length >= 2 ? history[1] : null;

    final comparableHistory = [
      latest,
      ...history
          .skip(1)
          .where(
            (session) =>
                _isReliable(session) &&
                _comparable(latest, session, primaryType),
          )
          .take(2),
    ];

    final baselinePace = _combinedPace(comparableHistory);

    final hasFeedback = _hasFeedback(latest);

    final hard = hasFeedback && latest.feel == SessionFeel.hard;

    final missed = latest.completionRatio != null && !_completedTarget(latest);

    final canProgress =
        prior != null &&
        _isReliable(prior) &&
        _comparable(latest, prior, primaryType) &&
        !_sameDay(latest.recordedAt, prior.recordedAt) &&
        _hasFeedback(latest) &&
        _hasFeedback(prior) &&
        latest.feel == SessionFeel.easy &&
        prior.feel == SessionFeel.easy &&
        _completedTarget(latest) &&
        _completedTarget(prior);

    // Hard sessions take priority over progression.
    if (hard) {
      final target = _normaliseTarget(
        base * (1 - recoveryReduction),
        primaryType,
      );

      return TrainingRecommendation(
        title: 'Recovery session',
        subtitle: 'Reduce the training load',
        activity: preferredActivity,
        targetType: primaryType,
        targetValue: target,
        baselinePaceSecPerKm: baselinePace,
        whyText:
            'Your latest workout was rated Hard. '
            'The next target is reduced by about '
            '10% and fast intervals are removed.',
        recoveryNote:
            'Keep the effort comfortable. '
            'Choose rest instead if you have not recovered.',
        isRecovery: true,
      );
    }

    if (goal == TrainingGoal.paceSpeed) {
      final seconds = (base * 60).round();

      final previousFastPace = latest.plannedFastPaceSecPerKm;

      int? fastPace;
      bool introducedIntervals = false;

      // Maintain a previously prescribed interval
      // pace. Do not progressively increase speed
      // without actual phase-level performance.
      if (previousFastPace != null &&
          previousFastPace > 0 &&
          hasFeedback &&
          _completedTarget(latest)) {
        fastPace = previousFastPace;
      } else if (canProgress && baselinePace != null) {
        fastPace = math.max(
          1,
          (baselinePace * (1 - paceImprovementRate)).round(),
        );

        introducedIntervals = true;
      }

      if (fastPace != null &&
          baselinePace != null &&
          seconds >= minimumIntervalSeconds &&
          !missed) {
        final easyPace = (baselinePace * 1.10).round();

        final phases = _buildIntervals(
          totalSeconds: seconds,
          fastPace: fastPace,
          easyPace: math.max(easyPace, fastPace + 30),
        );

        return TrainingRecommendation(
          title: 'Fast/easy intervals',
          subtitle: 'Controlled speed and recovery',
          activity: preferredActivity,
          targetType: TargetType.time,
          targetValue: seconds / 60.0,
          baselinePaceSecPerKm: baselinePace,
          fastPaceSecPerKm: fastPace,
          easyPaceSecPerKm: math.max(easyPace, fastPace + 30),
          phases: phases,
          whyText: introducedIntervals
              ? 'Two comparable completed workouts '
                    'were rated Easy. Introduce fast '
                    'intervals at a pace approximately '
                    '3% faster in time per kilometre.'
              : 'Maintain the previous fast-interval '
                    'target until interval-level '
                    'performance can be assessed.',
          recoveryNote:
              'Use the recovery intervals to reduce '
              'effort. Do not force the target pace.',
          isProgression: introducedIntervals,
        );
      }

      return TrainingRecommendation(
        title: 'Steady pace session',
        subtitle: 'Build a reliable pace baseline',
        activity: preferredActivity,
        targetType: TargetType.time,
        targetValue: _normaliseTarget(base, TargetType.time),
        baselinePaceSecPerKm: baselinePace,
        whyText: !hasFeedback
            ? 'Difficulty feedback is required '
                  'before increasing speed.'
            : missed
            ? 'The previous target was incomplete. '
                  'Repeat a comfortable session.'
            : 'More comparable successful workouts '
                  'are required before introducing '
                  'fast intervals.',
        recoveryNote: 'Maintain a comfortable, steady effort.',
      );
    }

    var target = base;

    if (canProgress && !missed) {
      target = _progressionTarget(
        base: base,
        type: primaryType,
        latest: latest,
        history: history,
      );
    }

    target = _normaliseTarget(target, primaryType);

    final increased = target > base + 0.00001;

    final variableName = primaryType == TargetType.time
        ? 'duration'
        : 'distance';

    String reason;

    if (!hasFeedback) {
      reason =
          'Difficulty feedback is missing. '
          'Maintain a conservative $variableName.';
    } else if (missed) {
      reason =
          'The previous target was incomplete. '
          'Base the next target on achieved performance.';
    } else if (increased) {
      final percentage = ((target / base - 1) * 100).toStringAsFixed(1);

      reason =
          'Two comparable completed workouts '
          'were rated Easy. Increase $variableName '
          'by $percentage% without increasing speed.';
    } else if (canProgress) {
      reason =
          'The recent per-session progression '
          'limit has been reached. Maintain the '
          'current target.';
    } else if (latest.feel == SessionFeel.justRight) {
      reason =
          'Your latest workout felt appropriate. '
          'Maintain the current $variableName.';
    } else {
      reason =
          'More comparable successful sessions '
          'are needed before increasing '
          '$variableName.';
    }

    return TrainingRecommendation(
      title: goal == TrainingGoal.stamina
          ? 'Steady stamina session'
          : 'Easy endurance session',
      subtitle: goal == TrainingGoal.stamina
          ? 'Build workout duration gradually'
          : 'Build distance at a comfortable effort',
      activity: preferredActivity,
      targetType: primaryType,
      targetValue: target,
      baselinePaceSecPerKm: baselinePace,
      whyText: reason,
      recoveryNote:
          'Maintain a comfortable pace. '
          'Avoid increasing speed and training '
          'volume at the same time.',
      isProgression: increased,
    );
  }
}
