import 'dart:math' as math;

import '../models/stride_models.dart';
import 'workout_analytics.dart';

/// Rolling calendar suggestions, not booked or completed prescriptions.
class WeeklyPlanner {
  const WeeklyPlanner();

  static DateTime weekStart(DateTime now, {int offset = 0}) {
    final today = WorkoutAnalytics.dayKey(now);
    return today.subtract(Duration(days: today.weekday - 1 - offset * 7));
  }

  static String rangeLabel(DateTime start) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final end = start.add(const Duration(days: 6));
    final firstMonth = months[start.month - 1];
    final lastMonth = months[end.month - 1];
    if (start.year != end.year) {
      return '${start.day} $firstMonth ${start.year} – ${end.day} $lastMonth ${end.year}';
    }
    if (start.month != end.month) {
      return '${start.day} $firstMonth – ${end.day} $lastMonth ${end.year}';
    }
    return '${start.day}–${end.day} $lastMonth ${end.year}';
  }

  static List<WorkoutSession> recordsForWeek(
    WorkoutAnalytics analytics,
    DateTime start,
  ) {
    final end = start.add(const Duration(days: 7));
    return analytics.sessions.where((session) {
      final day = WorkoutAnalytics.dayKey(session.recordedAt);
      return WorkoutAnalytics.activeSeconds(session) > 0 &&
          !day.isBefore(start) &&
          day.isBefore(end);
    }).toList()..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
  }

  /// Count actual sessions, then suggest at most the remaining weekly goal.
  /// Leave at least one calendar day between workout suggestions and after
  /// the most recent recorded workout (including the previous week).
  /// Do not backfill missed slots or prescribe beyond the current week.
  List<DateTime> suggestedDays({
    required WorkoutAnalytics analytics,
    required DateTime start,
    required int weeklyTarget,
  }) {
    final today = analytics.today;
    final currentStart = today.subtract(Duration(days: today.weekday - 1));
    if (start != currentStart) return const [];
    final remaining = math.max(
      0,
      weeklyTarget - recordsForWeek(analytics, start).length,
    );
    final end = start.add(const Duration(days: 7));
    var candidate = today;
    for (final session in analytics.sessions) {
      if (WorkoutAnalytics.activeSeconds(session) <= 0) continue;
      final afterRest = WorkoutAnalytics.dayKey(session.recordedAt)
          .add(const Duration(days: 2));
      if (afterRest.isAfter(candidate)) candidate = afterRest;
      break; // Analytics history is sorted newest first.
    }
    final days = <DateTime>[];
    while (candidate.isBefore(end) && days.length < remaining) {
      days.add(candidate);
      candidate = candidate.add(const Duration(days: 2));
    }
    return List.unmodifiable(days);
  }
}
