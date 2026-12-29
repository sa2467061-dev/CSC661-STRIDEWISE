import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:stridewise/screens/progress_screen.dart';
import 'package:stridewise/algorithms/workout_analytics.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/state/stride_state.dart';

final now = DateTime(2026, 12, 30, 12); // Wednesday, local time.
WorkoutSession row(
  int daysAgo, {
  double km = 2,
  int seconds = 900,
  int? active,
  String quality = 'good',
  bool demo = false,
}) => WorkoutSession(
  id: '$daysAgo-$km-$seconds',
  title: 'Workout',
  shortDateLabel: '',
  dayTimeLabel: '',
  recordedAt: DateTime(2026, 12, 30 - daysAgo, 8),
  activity: ActivityType.jog,
  distanceKm: km,
  durationSeconds: seconds,
  activeDurationSeconds: active,
  trackingQuality: quality,
  isDemo: demo,
  splits: const [],
);
WorkoutAnalytics stats(List<WorkoutSession> rows, {bool includeDemo = false}) =>
    WorkoutAnalytics(sessions: rows, now: now, includeDemo: includeDemo);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('empty data has zero totals and no invented pace or streak', () {
    final a = stats([]);
    expect(a.currentStreak, 0);
    expect(a.longestStreak, 0);
    expect(WorkoutAnalytics.totalDistance(a.sessions), 0);
    expect(WorkoutAnalytics.averagePace(a.sessions), isNull);
  });
  test('week begins Monday and excludes previous Sunday', () {
    final a = stats([row(0), row(2), row(3), row(10)]);
    expect(a.forRange(ProgressRange.week).length, 2);
    expect(a.startOf(ProgressRange.week), DateTime.utc(2026, 12, 28));
    expect(WorkoutAnalytics.totalDistance(a.forRange(ProgressRange.week)), 4);
  });
  test('month and all use distinct calendar ranges', () {
    final a = stats([row(0), row(29), row(30)]);
    expect(a.forRange(ProgressRange.month).length, 2);
    expect(a.forRange(ProgressRange.all).length, 3);
  });
  test('future records and demo history excluded by default', () {
    final a = stats([row(-1), row(0, demo: true), row(1)]);
    expect(a.sessions.length, 1);
    expect(stats([row(0, demo: true)], includeDemo: true).sessions.length, 1);
  });
  test('weighted pace uses active time, not arithmetic mean', () {
    final a = stats([
      row(0, km: 1, seconds: 1000, active: 600),
      row(1, km: 3, seconds: 1200),
    ]);
    expect(WorkoutAnalytics.averagePace(a.sessions), 450);
    expect(WorkoutAnalytics.totalSeconds(a.sessions), 1800);
  });
  test('poor degraded and unknown GPS pace excluded', () {
    final a = stats([
      row(0, km: 2, seconds: 900),
      row(1, quality: 'poor'),
      row(2, quality: 'degraded'),
      row(3, quality: 'unknown'),
      row(4, km: 0.01),
    ]);
    expect(WorkoutAnalytics.averagePace(a.sessions), 450);
    expect(WorkoutAnalytics.averagePace([row(0, quality: 'poor')]), isNull);
    expect(WorkoutAnalytics.totalDistance(a.sessions), closeTo(8.01, 0.00001));
  });
  test('zero active duration does not count as workout', () {
    final a = stats([row(0, seconds: 0), row(1)]);
    expect(WorkoutAnalytics.recordedCount(a.sessions), 1);
    expect(a.currentStreak, 1);
  });
  test('multiple sessions same day count once for streak', () {
    final a = stats([row(0), row(0, km: 3), row(1), row(2)]);
    expect(a.currentStreak, 3);
    expect(WorkoutAnalytics.recordedCount(a.sessions), 4);
  });
  test('yesterday keeps current streak, old gap breaks it', () {
    expect(stats([row(1), row(2)]).currentStreak, 2);
    expect(stats([row(2), row(3)]).currentStreak, 0);
  });
  test('longest historical streak remains after a break', () {
    final a = stats([row(0), for (var i = 10; i < 17; i++) row(i)]);
    expect(a.currentStreak, 1);
    expect(a.longestStreak, 7);
  });
  test('daily buckets preserve empty dates and exact totals', () {
    final a = stats([row(0, km: 3), row(2, km: 2)]);
    final b = a.buckets(ProgressRange.week);
    expect(b.length, 3);
    expect(b[0].distanceKm, 2);
    expect(b[1].distanceKm, 0);
    expect(b[1].averagePaceSecPerKm, isNull);
    expect(b[2].distanceKm, 3);
  });
  test('month and all buckets never double count distance', () {
    final a = stats([row(0), row(8), row(29), row(200)]);
    final month = a.buckets(ProgressRange.month);
    final all = a.buckets(ProgressRange.all);
    expect(month.length, 5);
    expect(all.length, lessThanOrEqualTo(7));
    expect(month.fold<double>(0, (sum, b) => sum + b.distanceKm), 6);
    expect(all.fold<double>(0, (sum, b) => sum + b.distanceKm), 8);
  });
  test(
    'state starts empty and counts two workouts on one day once for streak',
    () async {
      final state = StrideState(now: () => now);
      addTearDown(state.dispose);
      expect(state.streakDays, 0);
      expect(state.weeklyAvgPaceSecPerKm, isNull);
      for (var i = 0; i < 2; i++) {
        state.finishActiveSession(
          elapsedSeconds: 900,
          distanceKm: 2,
          activity: ActivityType.jog,
          trackingQuality: 'good',
        );
      }
      expect(state.sessions.map((s) => s.id).toSet().length, 2);
      expect(state.completedSessionsThisWeek, 2);
      expect(state.weeklyMinutes, 30);
      expect(state.weeklyDistanceKm, 4);
      expect(state.weeklyAvgPaceSecPerKm, 450);
      expect(state.streakDays, 1);
      await state.flushSessionHistory();
      final restored = StrideState(now: () => now);
      addTearDown(restored.dispose);
      await restored.loadPersistedSessions();
      expect(restored.streakDays, 1);
      expect(restored.weeklyDistanceKm, 4);
    },
  );
  testWidgets('progress and history share the actual selected range', (
    tester,
  ) async {
    var clock = DateTime(2026, 11, 30, 8);
    final state = StrideState(now: () => clock);
    addTearDown(state.dispose);
    state.finishActiveSession(
      elapsedSeconds: 2400,
      distanceKm: 4,
      activity: ActivityType.jog,
      trackingQuality: 'good',
    );
    clock = now;
    state.finishActiveSession(
      elapsedSeconds: 900,
      distanceKm: 2,
      activity: ActivityType.jog,
      trackingQuality: 'good',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<StrideState>.value(
          value: state,
          child: Scaffold(body: ProgressScreen(onOpenSummary: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2.00 km'), findsOneWidget);
    expect(find.text('7:30 min/km'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('6.00 km'), findsOneWidget);
    expect(find.text('9:10 min/km'), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Jog session'), findsNWidgets(2));
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Jog session'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('empty progress shows zero distance and unavailable pace', (
    tester,
  ) async {
    final state = StrideState(now: () => now);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<StrideState>.value(
          value: state,
          child: Scaffold(body: ProgressScreen(onOpenSummary: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0.00 km'), findsOneWidget);
    expect(find.text('--:--'), findsOneWidget);
    expect(find.text('No reliable pace data in this period.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
