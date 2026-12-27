import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'gps_sample.dart';

enum TrainingGoal {
  stamina('Stamina', 'Build the ability to keep moving longer', AppColors.blue),
  endurance('Endurance', 'Go further, steadily', AppColors.primary),
  paceSpeed('Pace / Speed', 'Run faster with intervals', AppColors.orange);

  const TrainingGoal(this.label, this.description, this.color);
  final String label;
  final String description;
  final Color color;
}

enum ActivityType {
  briskWalk('Brisk Walk', 5.2, 620, 4.3),
  jog('Jog', 8.8, 395, 7.8),
  run('Run', 10.6, 330, 10.5);

  const ActivityType(
    this.label,
    this.defaultSpeedKmh,
    this.defaultPaceSecPerKm,
    this.met,
  );
  final String label;
  final double defaultSpeedKmh;
  final int defaultPaceSecPerKm;
  final double met;
}

enum FitnessLevel {
  beginner('Beginner'),
  intermediate('Intermediate'),
  advanced('Advanced');

  const FitnessLevel(this.label);
  final String label;
}

enum TargetType {
  time('Time'),
  distance('Distance');

  const TargetType(this.label);
  final String label;
}

enum SessionFeel {
  easy('Easy', '◡'),
  justRight('Just right', '•ᴗ•'),
  hard('Hard', '⌒');

  const SessionFeel(this.label, this.face);
  final String label;
  final String face;
}

enum PlanSessionStatus {
  done('Done'),
  today('Today'),
  rest('Rest'),
  upcoming('Upcoming');

  const PlanSessionStatus(this.label);
  final String label;
}

enum DistanceUnit {
  kilometres('Kilometres', 'km', 'min/km'),
  miles('Miles', 'mi', 'min/mi');

  const DistanceUnit(this.label, this.shortUnit, this.paceLabel);
  final String label;
  final String shortUnit;
  final String paceLabel;
}

enum ProgressRange {
  week('Week'),
  month('Month'),
  all('All');

  const ProgressRange(this.label);
  final String label;
}

class UserProfile {
  const UserProfile({
    required this.name,
    required this.fitnessLevel,
    required this.preferredActivity,
    required this.ageRange,
    required this.weightKg,
    required this.heightCm,
    required this.goal,
  });

  final String name;
  final FitnessLevel fitnessLevel;
  final ActivityType preferredActivity;
  final String ageRange;
  final int weightKg;
  final int heightCm;
  final TrainingGoal goal;

  String get firstName {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Runner';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SW';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  UserProfile copyWith({
    String? name,
    FitnessLevel? fitnessLevel,
    ActivityType? preferredActivity,
    String? ageRange,
    int? weightKg,
    int? heightCm,
    TrainingGoal? goal,
  }) {
    return UserProfile(
      name: name ?? this.name,
      fitnessLevel: fitnessLevel ?? this.fitnessLevel,
      preferredActivity: preferredActivity ?? this.preferredActivity,
      ageRange: ageRange ?? this.ageRange,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      goal: goal ?? this.goal,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'fitnessLevel': fitnessLevel.label,
    'preferredActivity': preferredActivity.label,
    'ageRange': ageRange,
    'weightKg': weightKg,
    'heightCm': heightCm,
    'goal': goal.label,
  };
}

class SplitRecord {
  const SplitRecord({
    required this.label,
    this.paceSecPerKm,
    required this.relativeSpeed,
    this.isFastest = false,
    this.distanceMeters = 1000,
    this.durationSeconds,
    this.isComplete = true,
  });

  final String label;
  final int? paceSecPerKm;
  final double relativeSpeed;
  final bool isFastest;
  final double distanceMeters;
  final int? durationSeconds;
  final bool isComplete;
}

class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.title,
    required this.shortDateLabel,
    required this.dayTimeLabel,
    required this.recordedAt,
    required this.activity,
    required this.distanceKm,
    required this.durationSeconds,
    this.avgPaceSecPerKm,
    this.steps = 0,
    this.cadenceSpm = 0,
    this.calories = 0,
    required this.splits,
    this.feel,
    this.routeVariant = 0,
    this.routeName = 'Riverside Loop',
    this.activeDurationSeconds,
    this.totalElapsedSeconds,
    this.routeSegments = const [],
    this.trackingQuality = 'unknown',
    this.isDemo = false,
    this.feedbackSubmitted = false,
    this.targetType,
    this.targetValue,
    this.completionRatio,
    this.trainingGoal,
    this.estimatedCalories = false,
    this.plannedFastPaceSecPerKm,
  });

  final String id;
  final String title;
  final String shortDateLabel;
  final String dayTimeLabel;
  final DateTime recordedAt;
  final ActivityType activity;
  final double distanceKm;
  final int durationSeconds;
  final int? avgPaceSecPerKm;
  final int steps;
  final int cadenceSpm;
  final int calories;
  final List<SplitRecord> splits;
  final SessionFeel? feel;
  final int routeVariant;
  final String routeName;
  final int? activeDurationSeconds;
  final int? totalElapsedSeconds;
  final List<List<GpsSample>> routeSegments;
  final String trackingQuality;
  final bool isDemo;
  final bool feedbackSubmitted;
  final TargetType? targetType;
  final double? targetValue;
  final double? completionRatio;
  final TrainingGoal? trainingGoal;
  final bool estimatedCalories;
  final int? plannedFastPaceSecPerKm;

  WorkoutSession copyWith({SessionFeel? feel, bool? feedbackSubmitted}) {
    return WorkoutSession(
      id: id,
      title: title,
      shortDateLabel: shortDateLabel,
      dayTimeLabel: dayTimeLabel,
      recordedAt: recordedAt,
      activity: activity,
      distanceKm: distanceKm,
      durationSeconds: durationSeconds,
      avgPaceSecPerKm: avgPaceSecPerKm,
      steps: steps,
      cadenceSpm: cadenceSpm,
      calories: calories,
      splits: splits,
      feel: feel ?? this.feel,
      routeVariant: routeVariant,
      routeName: routeName,
      activeDurationSeconds: activeDurationSeconds,
      totalElapsedSeconds: totalElapsedSeconds,
      routeSegments: routeSegments,
      trackingQuality: trackingQuality,
      isDemo: isDemo,
      feedbackSubmitted: feedbackSubmitted ?? this.feedbackSubmitted,
      targetType: targetType,
      targetValue: targetValue,
      completionRatio: completionRatio,
      trainingGoal: trainingGoal,
      estimatedCalories: estimatedCalories,
      plannedFastPaceSecPerKm: plannedFastPaceSecPerKm,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': recordedAt.toIso8601String(),
    'activity': activity.label,
    'distanceKm': distanceKm,
    'durationSeconds': durationSeconds,
    'avgPaceSecPerKm': avgPaceSecPerKm,
    'steps': steps,
    'cadenceSpm': cadenceSpm,
    'calories': calories,
    'feel': feel?.label,
    'feedbackSubmitted': feedbackSubmitted,
    'isDemo': isDemo,
    'activeDurationSeconds': activeDurationSeconds,
    'trackingQuality': trackingQuality,
    'targetType': targetType?.label,
    'targetValue': targetValue,
    'completionRatio': completionRatio,
    'plannedFastPaceSecPerKm': plannedFastPaceSecPerKm,
    'splits': splits
        .map(
          (split) => {
            'label': split.label,
            'pace': split.paceSecPerKm,
            'relativeSpeed': split.relativeSpeed,
            'isFastest': split.isFastest,
          },
        )
        .toList(),
  };
}

class PlannedSession {
  const PlannedSession({
    required this.id,
    required this.dayShort,
    required this.dateNumber,
    required this.title,
    required this.meta,
    required this.status,
    required this.accentColor,
    required this.activity,
    required this.targetType,
    required this.targetValue,
    this.reminderEnabled = true,
  });

  final String id;
  final String dayShort;
  final String dateNumber;
  final String title;
  final String meta;
  final PlanSessionStatus status;
  final Color accentColor;
  final ActivityType activity;
  final TargetType targetType;
  final double targetValue;
  final bool reminderEnabled;

  PlannedSession copyWith({
    String? title,
    String? meta,
    PlanSessionStatus? status,
    Color? accentColor,
    ActivityType? activity,
    TargetType? targetType,
    double? targetValue,
    bool? reminderEnabled,
  }) {
    return PlannedSession(
      id: id,
      dayShort: dayShort,
      dateNumber: dateNumber,
      title: title ?? this.title,
      meta: meta ?? this.meta,
      status: status ?? this.status,
      accentColor: accentColor ?? this.accentColor,
      activity: activity ?? this.activity,
      targetType: targetType ?? this.targetType,
      targetValue: targetValue ?? this.targetValue,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
    );
  }
}

class BadgeItem {
  const BadgeItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.unlocked,
    required this.color,
    required this.softColor,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final bool unlocked;
  final Color color;
  final Color softColor;
  final IconData icon;
}

class CoachSettings {
  const CoachSettings({
    this.voiceEnabled = true,
    this.voiceVolume = 0.72,
    this.vibrationEnabled = true,
    this.autoPause = true,
    this.alertFrequency = 'Every 1 km',
    this.distanceUnit = DistanceUnit.kilometres,
    this.remindersEnabled = true,
    this.reminderTime = const TimeOfDay(hour: 7, minute: 30),
  });

  final bool voiceEnabled;
  final double voiceVolume;
  final bool vibrationEnabled;
  final bool autoPause;
  final String alertFrequency;
  final DistanceUnit distanceUnit;
  final bool remindersEnabled;
  final TimeOfDay reminderTime;

  CoachSettings copyWith({
    bool? voiceEnabled,
    double? voiceVolume,
    bool? vibrationEnabled,
    bool? autoPause,
    String? alertFrequency,
    DistanceUnit? distanceUnit,
    bool? remindersEnabled,
    TimeOfDay? reminderTime,
  }) {
    return CoachSettings(
      voiceEnabled: voiceEnabled ?? this.voiceEnabled,
      voiceVolume: voiceVolume ?? this.voiceVolume,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      autoPause: autoPause ?? this.autoPause,
      alertFrequency: alertFrequency ?? this.alertFrequency,
      distanceUnit: distanceUnit ?? this.distanceUnit,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderTime: reminderTime ?? this.reminderTime,
    );
  }
}
