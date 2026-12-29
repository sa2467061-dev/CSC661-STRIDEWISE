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

  static TrainingGoal fromLabel(String? raw) {
    return TrainingGoal.values.firstWhere(
      (g) => g.label.toLowerCase() == (raw ?? '').trim().toLowerCase(),
      orElse: () => TrainingGoal.endurance,
    );
  }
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

  static ActivityType fromLabel(String? raw) {
    return ActivityType.values.firstWhere(
      (a) => a.label.toLowerCase() == (raw ?? '').trim().toLowerCase(),
      orElse: () => ActivityType.jog,
    );
  }
}

enum FitnessLevel {
  beginner('Beginner'),
  intermediate('Intermediate'),
  advanced('Advanced');

  const FitnessLevel(this.label);
  final String label;

  static FitnessLevel fromLabel(String? raw) {
    return FitnessLevel.values.firstWhere(
      (f) => f.label.toLowerCase() == (raw ?? '').trim().toLowerCase(),
      orElse: () => FitnessLevel.beginner,
    );
  }
}

enum TargetType {
  time('Time'),
  distance('Distance');

  const TargetType(this.label);
  final String label;

  static TargetType fromLabel(String? raw) {
    return TargetType.values.firstWhere(
      (t) => t.label.toLowerCase() == (raw ?? '').trim().toLowerCase(),
      orElse: () => TargetType.time,
    );
  }
}

enum SessionFeel {
  easy('Easy', '◡'),
  justRight('Just right', '•ᴗ•'),
  hard('Hard', '⌒');

  const SessionFeel(this.label, this.face);
  final String label;
  final String face;

  static SessionFeel fromLabel(String? raw) {
    return SessionFeel.values.firstWhere(
      (f) => f.label.toLowerCase() == (raw ?? '').trim().toLowerCase(),
      orElse: () => SessionFeel.justRight,
    );
  }
}

enum PlanSessionStatus {
  done('Done'),
  today('Today'),
  rest('Rest'),
  upcoming('Upcoming');

  const PlanSessionStatus(this.label);
  final String label;

  static PlanSessionStatus fromLabel(String? raw) {
    return PlanSessionStatus.values.firstWhere(
      (s) => s.label.toLowerCase() == (raw ?? '').trim().toLowerCase(),
      orElse: () => PlanSessionStatus.upcoming,
    );
  }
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

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: (json['name'] as String?) ?? 'Alex Morgan',
      fitnessLevel: FitnessLevel.fromLabel(json['fitnessLevel'] as String?),
      preferredActivity:
          ActivityType.fromLabel(json['preferredActivity'] as String?),
      ageRange: (json['ageRange'] as String?) ?? '30–44',
      weightKg: (json['weightKg'] as num?)?.toInt() ?? 72,
      heightCm: (json['heightCm'] as num?)?.toInt() ?? 175,
      goal: TrainingGoal.fromLabel(json['goal'] as String?),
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

class RoutePreset {
  const RoutePreset({
    required this.id,
    required this.name,
    required this.distanceKm,
    required this.elevationGainM,
    required this.surface,
    required this.gpsAccuracyM,
    required this.routeVariant,
  });

  final String id;
  final String name;
  final double distanceKm;
  final int elevationGainM;
  final String surface;
  final int gpsAccuracyM;
  final int routeVariant;

  factory RoutePreset.fromJson(Map<String, dynamic> json) {
    return RoutePreset(
      id: (json['id'] as String?) ?? 'r_riverside',
      name: (json['name'] as String?) ?? 'Riverside Loop',
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 4.5,
      elevationGainM: (json['elevationGainM'] as num?)?.toInt() ?? 24,
      surface: (json['surface'] as String?) ?? 'Paved path',
      gpsAccuracyM: (json['gpsAccuracyM'] as num?)?.toInt() ?? 4,
      routeVariant: (json['routeVariant'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'distanceKm': distanceKm,
        'elevationGainM': elevationGainM,
        'surface': surface,
        'gpsAccuracyM': gpsAccuracyM,
        'routeVariant': routeVariant,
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

  factory SplitRecord.fromJson(Map<String, dynamic> json) {
    return SplitRecord(
      label: (json['label'] as String?) ?? '1',
      paceSecPerKm: ((json['paceSecPerKm'] ?? json['pace']) as num?)?.toInt(),
      relativeSpeed: (json['relativeSpeed'] as num?)?.toDouble() ?? 0.8,
      isFastest: (json['isFastest'] as bool?) ?? false,
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 1000,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      isComplete: (json['isComplete'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'paceSecPerKm': paceSecPerKm,
        'relativeSpeed': relativeSpeed,
        'isFastest': isFastest,
        'distanceMeters': distanceMeters,
        'durationSeconds': durationSeconds,
        'isComplete': isComplete,
      };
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
    this.stepDataAvailable = false,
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
    this.targetDistanceUnit,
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
  final bool stepDataAvailable;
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
  /// New distance targets are canonical kilometres; null means unknown legacy
  /// unit (or a time target, whose value is always minutes).
  final DistanceUnit? targetDistanceUnit;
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
      stepDataAvailable: stepDataAvailable,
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
      targetDistanceUnit: targetDistanceUnit,
      completionRatio: completionRatio,
      trainingGoal: trainingGoal,
      estimatedCalories: estimatedCalories,
      plannedFastPaceSecPerKm: plannedFastPaceSecPerKm,
    );
  }

  factory WorkoutSession.fromJson(Map<String, dynamic> json) {
    T? readLabel<T>(
      Iterable<T> values,
      String Function(T value) labelOf,
      Object? stored,
    ) {
      for (final value in values) {
        if (labelOf(value) == stored) {
          return value;
        }
      }

      return null;
    }

    final activity = readLabel(
      ActivityType.values,
      (value) => value.label,
      json['activity'],
    );

    if (activity == null) {
      throw const FormatException('Invalid workout activity');
    }

    final recordedAt = DateTime.parse(json['date'] as String);

    final distanceKm = (json['distanceKm'] as num).toDouble();

    final durationSeconds = (json['durationSeconds'] as num).toInt();

    if (!distanceKm.isFinite || distanceKm < 0 || durationSeconds < 0) {
      throw const FormatException('Invalid workout metrics');
    }

    final feel = readLabel(
      SessionFeel.values,
      (value) => value.label,
      json['feel'],
    );

    final targetType = readLabel(
      TargetType.values,
      (value) => value.label,
      json['targetType'],
    );

    final trainingGoal = readLabel(
      TrainingGoal.values,
      (value) => value.label,
      json['trainingGoal'],
    );

    // Restore exact split details when available.
    final splits = <SplitRecord>[];

    final rawSplits = json['splits'];

    if (rawSplits is List) {
      for (final item in rawSplits) {
        try {
          final split = Map<String, dynamic>.from(item as Map);

          final label = split['label'] as String;

          final parsedLabel = double.tryParse(label);

          // Legacy partial splits used decimal
          // kilometre labels, for example 0.40.
          final legacyPartial =
              label.contains('.') &&
              parsedLabel != null &&
              parsedLabel > 0 &&
              parsedLabel <= 1;

          final isComplete = split['isComplete'] as bool? ?? !legacyPartial;

          final splitDistance =
              (split['distanceMeters'] as num?)?.toDouble() ??
              (legacyPartial ? parsedLabel * 1000 : 1000.0);

          if (!splitDistance.isFinite || splitDistance <= 0) {
            continue;
          }

          splits.add(
            SplitRecord(
              label: label,
              paceSecPerKm: (split['pace'] as num?)?.toInt(),
              relativeSpeed:
                  (split['relativeSpeed'] as num?)?.toDouble() ?? 1.0,
              isFastest: isComplete && (split['isFastest'] as bool? ?? false),
              distanceMeters: splitDistance,
              durationSeconds: (split['durationSeconds'] as num?)?.toInt(),
              isComplete: isComplete,
            ),
          );
        } catch (_) {
          // Ignore malformed split entries.
        }
      }
    }

    // Restore each GPS segment separately.
    // Never connect across damaged segments.
    final routeSegments = <List<GpsSample>>[];

    final rawSegments = json['routeSegments'];

    if (rawSegments is List) {
      for (final rawSegment in rawSegments) {
        try {
          final points = (rawSegment as List)
              .map(
                (item) =>
                    GpsSample.fromJson(Map<String, dynamic>.from(item as Map)),
              )
              .toList();

          if (points.isNotEmpty && points.every((sample) => sample.isValid)) {
            routeSegments.add(List<GpsSample>.unmodifiable(points));
          }
        } catch (_) {
          // Ignore corrupt route segments without
          // inventing replacement GPS coordinates.
        }
      }
    }

    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];

    final dateLabel =
        '${recordedAt.day} '
        '${months[recordedAt.month - 1]}';

    return WorkoutSession(
      id: json['id'] as String,
      title: json['title'] as String? ?? '${activity.label} session',
      shortDateLabel: json['shortDateLabel'] as String? ?? dateLabel,
      dayTimeLabel: 'Saved',
      recordedAt: recordedAt,
      activity: activity,
      distanceKm: distanceKm,
      durationSeconds: durationSeconds,
      avgPaceSecPerKm: (json['avgPaceSecPerKm'] as num?)?.toInt(),
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      stepDataAvailable: json['stepDataAvailable'] as bool? ?? false,
      cadenceSpm: (json['cadenceSpm'] as num?)?.toInt() ?? 0,
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      splits: List<SplitRecord>.unmodifiable(splits),
      feel: feel,
      feedbackSubmitted:
          feel != null && (json['feedbackSubmitted'] as bool? ?? false),
      isDemo: json['isDemo'] as bool? ?? false,
      activeDurationSeconds: (json['activeDurationSeconds'] as num?)?.toInt(),
      totalElapsedSeconds:
          (json['totalElapsedSeconds'] as num?)?.toInt() ?? durationSeconds,
      routeSegments: List<List<GpsSample>>.unmodifiable(routeSegments),
      routeVariant: (json['routeVariant'] as num?)?.toInt() ?? 0,
      routeName: json['routeName'] as String? ?? 'Recorded GPS route',
      trackingQuality: json['trackingQuality'] as String? ?? 'unknown',
      targetType: targetType,
      targetValue: (json['targetValue'] as num?)?.toDouble(),
      targetDistanceUnit: targetType == TargetType.distance
          ? readLabel(DistanceUnit.values, (value) => value.name,
              json['targetDistanceUnit'])
          : null,
      completionRatio: (json['completionRatio'] as num?)?.toDouble(),
      trainingGoal: trainingGoal,
      estimatedCalories: json['estimatedCalories'] as bool? ?? false,
      plannedFastPaceSecPerKm: (json['plannedFastPaceSecPerKm'] as num?)
          ?.toInt(),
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
    'stepDataAvailable': stepDataAvailable,
    'cadenceSpm': cadenceSpm,
    'calories': calories,
    'feel': feel?.label,
    'feedbackSubmitted': feedbackSubmitted,
    'isDemo': isDemo,
    'activeDurationSeconds': activeDurationSeconds,
    'trackingQuality': trackingQuality,
    'targetType': targetType?.label,
    'targetValue': targetValue,
    'targetDistanceUnit': targetDistanceUnit?.name,
    'completionRatio': completionRatio,
    'plannedFastPaceSecPerKm': plannedFastPaceSecPerKm,
    'schemaVersion': 4,
    'shortDateLabel': shortDateLabel,
    'dayTimeLabel': dayTimeLabel,
    'routeVariant': routeVariant,
    'routeName': routeName,
    'totalElapsedSeconds': totalElapsedSeconds,
    'trainingGoal': trainingGoal?.label,
    'estimatedCalories': estimatedCalories,
    'routeSegments': routeSegments
        .map((segment) => segment.map((sample) => sample.toJson()).toList())
        .toList(),
    'splits': splits
        .map(
          (split) => {
            'label': split.label,
            'pace': split.paceSecPerKm,
            'relativeSpeed': split.relativeSpeed,
            'isFastest': split.isFastest,
            'distanceMeters': split.distanceMeters,
            'durationSeconds': split.durationSeconds,
            'isComplete': split.isComplete,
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
    this.dayIndex = 0,
    this.routeId = 'r_riverside',
    this.reminderEnabled = true,
    this.date,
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
  final int dayIndex;
  final String routeId;
  final bool reminderEnabled;

  /// UTC calendar-day key (not an event timestamp).
  final DateTime? date;

  PlannedSession copyWith({
    String? title,
    String? meta,
    PlanSessionStatus? status,
    Color? accentColor,
    ActivityType? activity,
    TargetType? targetType,
    double? targetValue,
    int? dayIndex,
    String? routeId,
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
      dayIndex: dayIndex ?? this.dayIndex,
      routeId: routeId ?? this.routeId,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      date: date,
    );
  }

  factory PlannedSession.fromJson(Map<String, dynamic> json) {
    return PlannedSession(
      id: (json['id'] as String?) ?? 'p1',
      dayIndex: (json['dayIndex'] as num?)?.toInt() ?? 0,
      dayShort: (json['dayShort'] as String?) ?? 'MON',
      dateNumber: (json['dateNumber'] as String?) ?? '24',
      title: (json['title'] as String?) ?? 'Easy jog',
      meta: (json['meta'] as String?) ?? '30 min · 4.0 km',
      status: PlanSessionStatus.fromLabel(json['status'] as String?),
      accentColor: _colorFromHex((json['accentHex'] as String?) ?? '#10B981'),
      activity: ActivityType.fromLabel(json['activity'] as String?),
      targetType: TargetType.fromLabel(json['targetType'] as String?),
      targetValue: (json['targetValue'] as num?)?.toDouble() ?? 30,
      routeId: (json['routeId'] as String?) ?? 'r_riverside',
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? true,
    );
  }

  static Color _colorFromHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse(cleaned, radix: 16) ?? 0x10B981;
    return Color(0xFF000000 | value);
  }
}

class TrainingWeekPlan {
  const TrainingWeekPlan({
    required this.weekOffset,
    required this.weekNumber,
    required this.phaseLabel,
    required this.rangeLabel,
    required this.startDate,
    required this.sessions,
  });

  final int weekOffset;
  final int weekNumber;
  final String phaseLabel;
  final String rangeLabel;
  final DateTime startDate;
  final List<PlannedSession> sessions;

  TrainingWeekPlan copyWith({List<PlannedSession>? sessions}) {
    return TrainingWeekPlan(
      weekOffset: weekOffset,
      weekNumber: weekNumber,
      phaseLabel: phaseLabel,
      rangeLabel: rangeLabel,
      startDate: startDate,
      sessions: sessions ?? this.sessions,
    );
  }

  factory TrainingWeekPlan.fromJson(Map<String, dynamic> json) {
    final rawSessions = (json['sessions'] as List<dynamic>?) ?? const [];
    return TrainingWeekPlan(
      weekOffset: (json['weekOffset'] as num?)?.toInt() ?? 0,
      weekNumber: (json['weekNumber'] as num?)?.toInt() ?? 3,
      phaseLabel: (json['phaseLabel'] as String?) ?? 'WEEK 3 · BUILD',
      rangeLabel: (json['rangeLabel'] as String?) ?? '24–30 June',
      startDate:
          DateTime.tryParse((json['startIsoDate'] as String?) ?? '') ??
              DateTime(2026, 6, 24),
      sessions: rawSessions
          .map((item) => PlannedSession.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PacePoint {
  const PacePoint({
    required this.label,
    required this.normalizedY,
    required this.paceSecPerKm,
  });

  final String label;
  final double normalizedY;
  final int paceSecPerKm;
}

class DailyDistanceBar {
  const DailyDistanceBar({
    required this.dayLetter,
    required this.distanceKm,
    required this.normalizedHeight,
    this.isHighlighted = false,
  });

  final String dayLetter;
  final double distanceKm;
  final double normalizedHeight;
  final bool isHighlighted;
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
    this.darkMode = false,
  });

  final bool voiceEnabled;
  final double voiceVolume;
  final bool vibrationEnabled;
  final bool autoPause;
  final String alertFrequency;
  final DistanceUnit distanceUnit;
  final bool remindersEnabled;
  final TimeOfDay reminderTime;
  final bool darkMode;

  CoachSettings copyWith({
    bool? voiceEnabled,
    double? voiceVolume,
    bool? vibrationEnabled,
    bool? autoPause,
    String? alertFrequency,
    DistanceUnit? distanceUnit,
    bool? remindersEnabled,
    TimeOfDay? reminderTime,
    bool? darkMode,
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
      darkMode: darkMode ?? this.darkMode,
    );
  }
}
