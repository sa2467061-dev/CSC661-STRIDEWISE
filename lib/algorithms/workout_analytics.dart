import 'dart:math' as math;

import '../models/stride_models.dart';
import '../utils/pace_calculator.dart';

/// Calendar calculations use local calendar dates, encoded as UTC day keys
/// so daylight-saving changes cannot introduce missing or duplicate days.
class WorkoutAnalytics {
  WorkoutAnalytics({
    required Iterable<WorkoutSession> sessions,
    required DateTime now,
    bool includeDemo = false,
  }) : today = dayKey(now),
       sessions = List.unmodifiable(
         sessions
             .where(
               (s) => (includeDemo || !s.isDemo) && !s.recordedAt.isAfter(now),
             )
             .toList()
           ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt)),
       );

  final DateTime today;
  final List<WorkoutSession> sessions;

  static DateTime dayKey(DateTime value) {
    final local = value.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  static int activeSeconds(WorkoutSession s) =>
      math.max(0, s.activeDurationSeconds ?? s.durationSeconds);

  static double distance(WorkoutSession s) =>
      s.distanceKm.isFinite && s.distanceKm > 0 ? s.distanceKm : 0.0;

  static double totalDistance(Iterable<WorkoutSession> rows) =>
      rows.fold<double>(0, (sum, s) => sum + distance(s));

  static int totalSeconds(Iterable<WorkoutSession> rows) =>
      rows.fold<int>(0, (sum, s) => sum + activeSeconds(s));

  static int recordedCount(Iterable<WorkoutSession> rows) =>
      rows.where((s) => activeSeconds(s) > 0).length;

  /// Weighted pace: only use sessions with trustworthy GPS metrics.
  /// Demo records may contribute only when explicitly included by the caller.
  static int? averagePace(Iterable<WorkoutSession> rows) {
    final eligible = rows
        .where(
          (s) =>
              (s.trackingQuality == 'good' || s.isDemo) &&
              PaceCalculator.average(
                    activeSeconds: activeSeconds(s),
                    distanceMeters: distance(s) * 1000,
                  ) !=
                  null,
        )
        .toList();
    return PaceCalculator.average(
      activeSeconds: totalSeconds(eligible),
      distanceMeters: totalDistance(eligible) * 1000,
    );
  }

  DateTime startOf(ProgressRange range) => switch (range) {
    ProgressRange.week => today.subtract(Duration(days: today.weekday - 1)),
    ProgressRange.month => DateTime.utc(today.year, today.month),
    ProgressRange.all =>
      sessions.isEmpty ? today : dayKey(sessions.last.recordedAt),
  };

  List<WorkoutSession> forRange(ProgressRange range) {
    final start = startOf(range);
    return List.unmodifiable(
      sessions.where((s) => !dayKey(s.recordedAt).isBefore(start)),
    );
  }

  Set<DateTime> get _workoutDays => sessions
      .where((s) => activeSeconds(s) > 0)
      .map((s) => dayKey(s.recordedAt))
      .toSet();

  /// Yesterday's streak remains active until the end of today.
  int get currentStreak {
    final days = _workoutDays;
    var cursor = today;
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var result = 0;
    while (days.contains(cursor)) {
      result++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return result;
  }

  int get longestStreak {
    final days = _workoutDays.toList()..sort();
    var longest = 0;
    var run = 0;
    DateTime? previous;
    for (final day in days) {
      run = previous != null && day.difference(previous).inDays == 1
          ? run + 1
          : 1;
      longest = math.max(longest, run);
      previous = day;
    }
    return longest;
  }

  /// Week: daily; month: consecutive seven-day groups from day one;
  /// all: up to seven equal-width calendar groups. Last group may be shorter.
  List<AnalyticsBucket> buckets(ProgressRange range) {
    final start = startOf(range);
    final dayCount = today.difference(start).inDays + 1;
    final width = switch (range) {
      ProgressRange.week => 1,
      ProgressRange.month => 7,
      ProgressRange.all => math.max(1, (dayCount / 7).ceil()),
    };
    final rows = forRange(range);
    final result = <AnalyticsBucket>[];
    for (var offset = 0; offset < dayCount; offset += width) {
      final first = start.add(Duration(days: offset));
      final end = start.add(Duration(days: math.min(dayCount, offset + width)));
      final group = rows.where((s) {
        final day = dayKey(s.recordedAt);
        return !day.isBefore(first) && day.isBefore(end);
      }).toList();
      result.add(
        AnalyticsBucket(
          start: first,
          end: end.subtract(const Duration(days: 1)),
          distanceKm: totalDistance(group),
          averagePaceSecPerKm: averagePace(group),
        ),
      );
    }
    return List.unmodifiable(result);
  }
}

class AnalyticsBucket {
  const AnalyticsBucket({
    required this.start,
    required this.end,
    required this.distanceKm,
    required this.averagePaceSecPerKm,
  });
  final DateTime start;
  final DateTime end;
  final double distanceKm;
  final int? averagePaceSecPerKm;
  String get label => '${start.day}/${start.month}';
}
