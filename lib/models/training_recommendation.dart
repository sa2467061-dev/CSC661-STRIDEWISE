import 'stride_models.dart';

class TrainingPhase {
  const TrainingPhase({
    required this.label,
    required this.durationSeconds,
    this.targetPaceSecPerKm,
  });

  final String label;
  final int durationSeconds;
  final int? targetPaceSecPerKm;
}

class TrainingRecommendation {
  const TrainingRecommendation({
    required this.title,
    required this.subtitle,
    required this.activity,
    required this.targetType,
    required this.targetValue,
    required this.whyText,
    required this.recoveryNote,
    this.baselinePaceSecPerKm,
    this.fastPaceSecPerKm,
    this.easyPaceSecPerKm,
    this.phases = const [],
    this.isBaseline = false,
    this.isRecovery = false,
    this.isProgression = false,
  });

  final String title;
  final String subtitle;

  final ActivityType activity;
  final TargetType targetType;

  // Canonical units:
  // Time = minutes.
  // Distance = kilometres.
  final double targetValue;

  final String whyText;
  final String recoveryNote;

  final int? baselinePaceSecPerKm;
  final int? fastPaceSecPerKm;
  final int? easyPaceSecPerKm;

  final List<TrainingPhase> phases;

  final bool isBaseline;
  final bool isRecovery;
  final bool isProgression;

  int? get targetDurationSeconds {
    if (targetType != TargetType.time) {
      return null;
    }

    return (targetValue * 60).round();
  }

  double? get targetDistanceKm {
    if (targetType != TargetType.distance) {
      return null;
    }

    return targetValue;
  }

  /// A zero target is rest advice, not an executable prescription.
  bool get isRestDay => targetValue == 0;

  bool get hasIntervals => phases.isNotEmpty;

  int get totalPhaseSeconds {
    return phases.fold<int>(0, (sum, phase) => sum + phase.durationSeconds);
  }

  TrainingPhase? phaseAt(int elapsedSeconds) {
    if (elapsedSeconds < 0) return null;

    var remaining = elapsedSeconds;

    for (final phase in phases) {
      if (remaining < phase.durationSeconds) {
        return phase;
      }

      remaining -= phase.durationSeconds;
    }

    return null;
  }

  int secondsRemainingInPhase(int elapsedSeconds) {
    if (elapsedSeconds < 0) return 0;

    var remaining = elapsedSeconds;

    for (final phase in phases) {
      if (remaining < phase.durationSeconds) {
        return phase.durationSeconds - remaining;
      }

      remaining -= phase.durationSeconds;
    }

    return 0;
  }
}
