import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:stridewise/algorithms/weekly_planner.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/state/stride_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  late StrideState state;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 1, 4, 12); // Monday, local time.
    state = StrideState(now: () => now);
  });
  tearDown(() async {
    await state.flushSessionHistory();
    state.dispose();
  });

  WorkoutSession record({SessionFeel feel = SessionFeel.easy}) {
    final session = state.finishActiveSession(
      elapsedSeconds: 1800,
      distanceKm: 4,
      activity: ActivityType.jog,
      trackingQuality: 'good',
      targetType: TargetType.time,
      targetValue: 30,
    );
    state.setSessionFeel(session.id, feel);
    return session;
  }

  Iterable<PlannedSession> suggestions() => state.weekSessions.where(
    (s) =>
        s.status == PlanSessionStatus.today ||
        s.status == PlanSessionStatus.upcoming,
  );
  Iterable<PlannedSession> recorded() =>
      state.weekSessions.where((s) => s.status == PlanSessionStatus.done);

  test('week starts Monday and crosses month and year correctly', () {
    final start = WeeklyPlanner.weekStart(DateTime(2027, 1, 1, 12));
    expect(start, DateTime.utc(2026, 12, 28));
    expect(
      WeeklyPlanner.rangeLabel(start),
      '28 December 2026 – 3 January 2027',
    );
    expect(WeeklyPlanner.weekStart(now, offset: -1), start);
  });

  test(
    'empty history suggests spaced sessions without fake completed rows',
    () {
      expect(recorded(), isEmpty);
      expect(suggestions().map((s) => s.date!.day), [4, 6, 8]);
      expect(state.weekSessions.length, 7);
      expect(state.selectedDayIndex, 0);
      expect(suggestions().first.title, state.suggestedRecommendation.title);
      expect(suggestions().last.title, 'Provisional workout');
    },
  );

  test(
    'same day records count individually and suppress same day suggestion',
    () {
      record();
      record();
      expect(recorded().length, 2);
      expect(state.completedSessionsThisWeek, 2);
      expect(suggestions().map((s) => s.date!.day), [6]);
    },
  );

  test('previous Sunday workout leaves Monday for recovery', () {
    now = DateTime(2027, 1, 3, 12);
    record();
    now = DateTime(2027, 1, 4, 12);
    expect(recorded(), isEmpty);
    expect(suggestions().map((s) => s.date!.day), [5, 7, 9]);
  });

  test('weekly goal reached adds no further suggestions', () {
    record();
    record();
    record();
    record();
    expect(recorded().length, 4);
    expect(suggestions(), isEmpty);
    expect(state.weeklyGoalRatio, 1);
  });

  test(
    'past week contains records only and future week has no prescription',
    () {
      now = DateTime(2026, 12, 31, 12);
      final saved = record();
      now = DateTime(2027, 1, 4, 12);
      state.setWeekOffset(-1);
      expect(state.weekSessions.single.id, 'record:${saved.id}');
      expect(suggestions(), isEmpty);
      state.setWeekOffset(2);
      expect(state.weekSessions, isEmpty);
      expect(state.selectedWeekStart, DateTime.utc(2027, 1, 11));
    },
  );

  test('Sunday does not backfill missed workout slots', () {
    now = DateTime(2027, 1, 10, 12);
    expect(suggestions().length, 1);
    expect(suggestions().single.date, DateTime.utc(2027, 1, 10));
  });

  test(
    'calendar starts current recommendation and preserves interval phases',
    () {
      state.setGoal(TrainingGoal.paceSpeed);
      now = DateTime(2026, 12, 30, 12);
      record();
      now = DateTime(2027, 1, 1, 12);
      record();
      now = DateTime(2027, 1, 4, 12);
      final plan = state.suggestedRecommendation;
      expect(plan.hasIntervals, isTrue);
      expect(state.loadPlannedIntoSetup(suggestions().first), isTrue);
      expect(state.currentTab, 2);
      expect(
        state.setupRecommendation?.totalPhaseSeconds,
        plan.totalPhaseSeconds,
      );
      expect(
        state.setupRecommendation?.fastPaceSecPerKm,
        plan.fastPaceSecPerKm,
      );
    },
  );

  test('future and stale suggestions cannot start a workout', () {
    final today = suggestions().first;
    final future = suggestions().last;
    expect(state.loadPlannedIntoSetup(future), isFalse);
    record();
    expect(state.loadPlannedIntoSetup(today), isFalse);
    expect(state.setupRecommendation, isNull);
  });

  test('calendar reminder preference survives rebuilding this state only', () {
    final first = suggestions().first;
    expect(first.reminderEnabled, isTrue);
    state.toggleSessionReminder(first.id);
    expect(suggestions().first.reminderEnabled, isFalse);
    state.setWeekOffset(1);
    state.setWeekOffset(-1);
    expect(suggestions().first.reminderEnabled, isFalse);
  });
}
