import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show TimeOfDay;

import '../models/stride_models.dart';

/// A single reminder for a calendar-day suggestion, not a repeating alarm.
class WorkoutReminder {
  const WorkoutReminder({required this.id, required this.when});

  final int id;
  final DateTime when;

  static const payloadPrefix = 'stridewise:workout-reminder:v1:';
  String get payload => '$payloadPrefix${when.toUtc().toIso8601String()}';

  static bool owns(String? payload) =>
      payload != null && payload.startsWith(payloadPrefix);

  /// PlannedSession.date is a UTC calendar key, NOT a UTC event instant.
  static List<WorkoutReminder> fromPlan({
    required Iterable<PlannedSession> rows,
    required TimeOfDay time,
    required DateTime now,
    required bool enabled,
  }) {
    if (!enabled) return const [];
    final result = <int, WorkoutReminder>{};
    for (final row in rows) {
      final day = row.date;
      if (day == null ||
          !row.reminderEnabled ||
          (row.status != PlanSessionStatus.today &&
              row.status != PlanSessionStatus.upcoming)) {
        continue;
      }
      // Build local wall-clock time first (the OS handles local offsets).
      final when = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      if (!when.isAfter(now)) continue;
      // Reserve a stable notification ID range for workout reminders.
      final id = 600000000 + day.year * 10000 + day.month * 100 + day.day;
      result[id] = WorkoutReminder(id: id, when: when);
    }
    return List.unmodifiable(
      result.values.toList()..sort((a, b) => a.when.compareTo(b.when)),
    );
  }
}

abstract class ReminderBackend {
  bool get supported;
  Future<void> initialize();
  Future<bool> permissionGranted();
  Future<bool> requestPermission();
  Future<Map<int, String?>> pending();
  Future<void> cancel(int id);
  Future<void> schedule(WorkoutReminder reminder);
}

enum ReminderStatus {
  unavailable,
  off,
  permissionRequired,
  noUpcoming,
  scheduled,
  failed,
}

class ReminderResult {
  const ReminderResult(this.status, {this.count = 0});
  final ReminderStatus status;
  final int count;
}

/// Serial reconciliation prevents rapid setting changes from racing.
/// Only notifications with our payload prefix are managed here.
class ReminderScheduler {
  ReminderScheduler(this.backend, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final ReminderBackend backend;
  final DateTime Function() _now;
  bool _initialized = false;
  Future<ReminderResult> _tail = Future.value(
    const ReminderResult(ReminderStatus.unavailable),
  );

  Future<ReminderResult> sync({
    required bool enabled,
    required List<WorkoutReminder> desired,
    bool requestPermission = false,
  }) {
    final snapshot = List<WorkoutReminder>.of(desired);
    _tail = _tail.then((_) async {
      if (!backend.supported) {
        return const ReminderResult(ReminderStatus.unavailable);
      }
      try {
        if (!_initialized) {
          await backend.initialize();
          _initialized = true;
        }
        var granted = enabled && await backend.permissionGranted();
        if (enabled && !granted && requestPermission) {
          granted = await backend.requestPermission();
        }
        final wanted = <int, WorkoutReminder>{
          if (granted)
            for (final reminder in snapshot)
              if (reminder.when.isAfter(_now())) reminder.id: reminder,
        };
        final existing = await backend.pending();
        for (final entry in existing.entries) {
          if (!WorkoutReminder.owns(entry.value)) continue;
          if (wanted[entry.key]?.payload != entry.value) {
            await backend.cancel(entry.key);
          }
        }
        var count = 0;
        for (final reminder in wanted.values) {
          if (!reminder.when.isAfter(_now())) continue;
          if (existing[reminder.id] != reminder.payload) {
            // Never overwrite another feature's notification ID.
            if (existing.containsKey(reminder.id) &&
                !WorkoutReminder.owns(existing[reminder.id])) {
              throw StateError('Reminder notification ID collision');
            }
            await backend.schedule(reminder);
          }
          count++;
        }
        if (!enabled) return const ReminderResult(ReminderStatus.off);
        if (!granted) {
          return const ReminderResult(ReminderStatus.permissionRequired);
        }
        return count == 0
            ? const ReminderResult(ReminderStatus.noUpcoming)
            : ReminderResult(ReminderStatus.scheduled, count: count);
      } catch (error) {
        debugPrint('StrideWise reminders: $error');
        return const ReminderResult(ReminderStatus.failed);
      }
    });
    return _tail;
  }
}
