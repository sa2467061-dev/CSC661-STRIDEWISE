import 'package:material_ui/material_ui.dart';

import '../models/stride_models.dart';
import '../models/training_recommendation.dart';

/// Versioned local preferences. Enum names are stable storage identifiers.
class PreferenceCodec {
  static T enumValue<T extends Enum>(
    List<T> values,
    Object? value,
    T fallback,
  ) {
    return values.firstWhere(
      (item) => item.name == value,
      orElse: () => fallback,
    );
  }

  static Map<String, dynamic> profileToJson(UserProfile profile) => {
    ...profile.toJson(),
    'fitnessLevel': profile.fitnessLevel.name,
    'preferredActivity': profile.preferredActivity.name,
    'goal': profile.goal.name,
  };

  static UserProfile profileFromJson(
    Map<String, dynamic> json,
    UserProfile fallback,
  ) {
    String text(Object? value, String original) =>
        value is String ? value : original;
    int positiveInt(Object? value, int original) =>
        value is int && value > 0 ? value : original;
    return fallback.copyWith(
      name: text(json['name'], fallback.name),
      fitnessLevel: enumValue(
        FitnessLevel.values,
        json['fitnessLevel'],
        fallback.fitnessLevel,
      ),
      preferredActivity: enumValue(
        ActivityType.values,
        json['preferredActivity'],
        fallback.preferredActivity,
      ),
      ageRange: text(json['ageRange'], fallback.ageRange),
      weightKg: positiveInt(json['weightKg'], fallback.weightKg),
      heightCm: positiveInt(json['heightCm'], fallback.heightCm),
      goal: enumValue(TrainingGoal.values, json['goal'], fallback.goal),
    );
  }

  static Map<String, dynamic> settingsToJson(CoachSettings settings) => {
    'voiceEnabled': settings.voiceEnabled,
    'voiceVolume': settings.voiceVolume,
    'vibrationEnabled': settings.vibrationEnabled,
    'autoPause': settings.autoPause,
    'alertFrequency': settings.alertFrequency,
    'distanceUnit': settings.distanceUnit.name,
    'remindersEnabled': settings.remindersEnabled,
    'reminderHour': settings.reminderTime.hour,
    'reminderMinute': settings.reminderTime.minute,
    'darkMode': settings.darkMode,
  };

  static CoachSettings settingsFromJson(
    Map<String, dynamic> json,
    CoachSettings fallback,
  ) {
    bool flag(Object? value, bool original) => value is bool ? value : original;
    final volume = json['voiceVolume'];
    final hour = json['reminderHour'];
    final minute = json['reminderMinute'];
    final frequency = json['alertFrequency'];
    return fallback.copyWith(
      voiceEnabled: flag(json['voiceEnabled'], fallback.voiceEnabled),
      voiceVolume: volume is num && volume.isFinite
          ? volume.clamp(0.0, 1.0).toDouble()
          : fallback.voiceVolume,
      vibrationEnabled: flag(
        json['vibrationEnabled'],
        fallback.vibrationEnabled,
      ),
      autoPause: flag(json['autoPause'], fallback.autoPause),
      alertFrequency:
          const [
            'Every 0.5 km',
            'Every 1 km',
            'Every 2 km',
            'Every 5 min',
          ].contains(frequency)
          ? frequency as String
          : fallback.alertFrequency,
      distanceUnit: enumValue(
        DistanceUnit.values,
        json['distanceUnit'],
        fallback.distanceUnit,
      ),
      remindersEnabled: flag(
        json['remindersEnabled'],
        fallback.remindersEnabled,
      ),
      reminderTime:
          hour is int &&
              hour >= 0 &&
              hour < 24 &&
              minute is int &&
              minute >= 0 &&
              minute < 60
          ? TimeOfDay(hour: hour, minute: minute)
          : fallback.reminderTime,
      darkMode: flag(json['darkMode'], fallback.darkMode),
    );
  }

  static Map<String, dynamic> planToJson(TrainingRecommendation plan) => {
    'title': plan.title,
    'subtitle': plan.subtitle,
    'activity': plan.activity.name,
    'targetType': plan.targetType.name,
    'targetValue': plan.targetValue,
    'whyText': plan.whyText,
    'recoveryNote': plan.recoveryNote,
    'baselinePaceSecPerKm': plan.baselinePaceSecPerKm,
    'fastPaceSecPerKm': plan.fastPaceSecPerKm,
    'easyPaceSecPerKm': plan.easyPaceSecPerKm,
    'isBaseline': plan.isBaseline,
    'isRecovery': plan.isRecovery,
    'isProgression': plan.isProgression,
    'phases': plan.phases
        .map(
          (phase) => {
            'label': phase.label,
            'durationSeconds': phase.durationSeconds,
            'targetPaceSecPerKm': phase.targetPaceSecPerKm,
          },
        )
        .toList(),
  };

  static TrainingRecommendation planFromJson(Map<String, dynamic> json) {
    int? pace(Object? value) {
      if (value == null) return null;
      if (value is int && value > 0) return value;
      throw const FormatException('Invalid saved pace');
    }

    final activity = ActivityType.values.byName(json['activity'] as String);
    final type = TargetType.values.byName(json['targetType'] as String);
    final target = (json['targetValue'] as num).toDouble();
    if (!target.isFinite || target <= 0) {
      throw const FormatException('Invalid saved target');
    }
    final phases = (json['phases'] as List).map((item) {
      final phase = Map<String, dynamic>.from(item as Map);
      final seconds = phase['durationSeconds'] as int;
      final label = phase['label'] as String;
      if (seconds <= 0 || label.isEmpty) {
        throw const FormatException('Invalid saved phase');
      }
      return TrainingPhase(
        label: label,
        durationSeconds: seconds,
        targetPaceSecPerKm: pace(phase['targetPaceSecPerKm']),
      );
    }).toList();
    if (phases.isNotEmpty &&
        (type != TargetType.time ||
            phases.fold<int>(0, (sum, phase) => sum + phase.durationSeconds) !=
                (target * 60).round())) {
      throw const FormatException('Saved phase durations do not match target');
    }
    return TrainingRecommendation(
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      activity: activity,
      targetType: type,
      targetValue: target,
      whyText: json['whyText'] as String,
      recoveryNote: json['recoveryNote'] as String,
      baselinePaceSecPerKm: pace(json['baselinePaceSecPerKm']),
      fastPaceSecPerKm: pace(json['fastPaceSecPerKm']),
      easyPaceSecPerKm: pace(json['easyPaceSecPerKm']),
      phases: List.unmodifiable(phases),
      isBaseline: json['isBaseline'] as bool,
      isRecovery: json['isRecovery'] as bool,
      isProgression: json['isProgression'] as bool,
    );
  }
}
