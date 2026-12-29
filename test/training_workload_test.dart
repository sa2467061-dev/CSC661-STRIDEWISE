import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stridewise/algorithms/training_plan_engine.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/models/training_recommendation.dart';
import 'package:stridewise/screens/next_plan_screen.dart';
import 'package:stridewise/state/stride_state.dart';

final monday = DateTime(2027, 1, 25, 12);
const engine = TrainingPlanEngine();

WorkoutSession workout(
  String id,
  DateTime date, {
  int minutes = 30,
  double km = 4,
  ActivityType activity = ActivityType.jog,
  TargetType type = TargetType.time,
  SessionFeel feel = SessionFeel.easy,
  String quality = 'good',
  bool demo = false,
}) => WorkoutSession(
  id: id,
  title: 'Workout',
  shortDateLabel: 'Test',
  dayTimeLabel: 'Test',
  recordedAt: date,
  activity: activity,
  distanceKm: km,
  durationSeconds: minutes * 60,
  activeDurationSeconds: minutes * 60,
  avgPaceSecPerKm: km > 0 ? (minutes * 60 / km).round() : null,
  splits: const [],
  feel: feel,
  feedbackSubmitted: true,
  trackingQuality: quality,
  isDemo: demo,
  targetType: type,
  completionRatio: 1.0,
);

List<WorkoutSession> previousWeek({
  TargetType type = TargetType.time,
  ActivityType activity = ActivityType.jog,
}) => [
  workout(
    'previous-a',
    DateTime(2027, 1, 18, 12),
    type: type,
    activity: activity,
  ),
  workout(
    'previous-b',
    DateTime(2027, 1, 20, 12),
    type: type,
    activity: activity,
  ),
];

List<WorkoutSession> consecutiveWeeks(int count) => [
  for (var i = 1; i <= count; i++) ...[
    workout('week-$i-a', monday.subtract(Duration(days: 7 * i))),
    workout('week-$i-b', monday.subtract(Duration(days: 7 * i - 2))),
  ],
];

TrainingRecommendation recommend(
  List<WorkoutSession> history, {
  TrainingGoal goal = TrainingGoal.stamina,
  FitnessLevel level = FitnessLevel.beginner,
  DateTime? now,
}) => engine.recommend(
  goal: goal,
  preferredActivity: ActivityType.jog,
  recentSessions: history,
  fitnessLevel: level,
  now: now ?? monday,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('fitness levels select different comfortable starter durations', () {
    expect(recommend([]).targetValue, 10);
    expect(recommend([], level: FitnessLevel.intermediate).targetValue, 15);
    expect(recommend([], level: FitnessLevel.advanced).targetValue, 20);
  });

  for (final level in FitnessLevel.values) {
    test('${level.name} caps fast intervals and preserves phase duration', () {
      final plan = recommend(
        [
          workout('a', monday.add(const Duration(days: 3)), minutes: 60, km: 8),
          workout('b', monday.add(const Duration(days: 1)), minutes: 60, km: 8),
        ],
        goal: TrainingGoal.paceSpeed,
        level: level,
        now: monday.add(const Duration(days: 3)),
      );
      final fast = plan.phases.where((p) => p.label == 'FAST').toList();
      final recoveries = plan.phases
          .where((p) => p.label == 'RECOVERY')
          .toList();
      final expected = switch (level) {
        FitnessLevel.beginner => 4,
        FitnessLevel.intermediate => 6,
        FitnessLevel.advanced => 8,
      };
      final recovery = switch (level) {
        FitnessLevel.beginner => 120,
        FitnessLevel.intermediate => 90,
        FitnessLevel.advanced => 60,
      };
      expect(fast.length, expected);
      expect(recoveries.length, expected);
      expect(recoveries.every((p) => p.durationSeconds == recovery), isTrue);
      expect(plan.totalPhaseSeconds, plan.targetDurationSeconds);
      expect(plan.phases.first.durationSeconds, 300);
      expect(plan.phases.last.durationSeconds, 300);
    });
  }

  test(
    'short interval plan never prescribes more than twenty percent fast',
    () {
      final plan = recommend(
        [
          workout('a', monday.add(const Duration(days: 2)), minutes: 10, km: 1),
          workout('b', monday, minutes: 10, km: 1),
        ],
        goal: TrainingGoal.paceSpeed,
        level: FitnessLevel.advanced,
        now: monday.add(const Duration(days: 2)),
      );
      expect(plan.hasIntervals, isTrue);
      final seconds = plan.phases
          .where((p) => p.label == 'FAST')
          .fold<int>(0, (sum, p) => sum + p.durationSeconds);
      expect(seconds, lessThanOrEqualTo(120));
      expect(plan.totalPhaseSeconds, 600);
    },
  );

  test('weekly time limit uses actual active minutes already recorded', () {
    final plan = recommend([
      ...previousWeek(),
      workout('current', monday, minutes: 45, km: 6),
    ]);
    // 60 * 1.05 - 45 = 18 minutes.
    expect(plan.targetValue, 18);
    expect(plan.isRecovery, isTrue);
    expect(plan.isProgression, isFalse);
  });

  test('weekly distance budget caps endurance in canonical km', () {
    final plan = recommend([
      ...previousWeek(type: TargetType.distance),
      workout(
        'current',
        monday,
        minutes: 45,
        km: 7.4,
        type: TargetType.distance,
      ),
    ], goal: TrainingGoal.endurance);
    expect(plan.targetType, TargetType.distance);
    expect(plan.targetValue, closeTo(1.0, 0.0001));
    expect(plan.isProgression, isFalse);
  });

  test('other activities count toward the weekly time budget', () {
    final plan = recommend([
      ...previousWeek(activity: ActivityType.briskWalk),
      workout(
        'current',
        monday,
        minutes: 60,
        km: 5,
        activity: ActivityType.briskWalk,
      ),
    ]);
    expect(plan.targetType, TargetType.time);
    expect(plan.targetValue, 3);
    expect(plan.hasIntervals, isFalse);
  });

  test('exhausted budget recommends non-executable rest', () {
    final plan = recommend([
      ...previousWeek(),
      workout('current', monday, minutes: 63, km: 8.4),
    ]);
    expect(plan.isRestDay, isTrue);
    expect(plan.targetValue, 0);
    expect(plan.hasIntervals, isFalse);
    expect(plan.isProgression, isFalse);
  });

  test('weekly budget ignores duplicate, future and demo records', () {
    final current = workout('current', monday, minutes: 45, km: 6);
    final plan = recommend([
      ...previousWeek(),
      current,
      current,
      workout('demo', monday, demo: true, minutes: 100),
      workout('future', monday.add(const Duration(days: 1)), minutes: 100),
    ]);
    expect(plan.targetValue, 18);
  });

  test(
    'sparse same-day previous history does not establish a weekly budget',
    () {
      final plan = recommend([
        workout('a', DateTime(2027, 1, 18, 12)),
        workout('b', DateTime(2027, 1, 18, 15)),
        workout('current', monday, minutes: 90, km: 12),
      ]);
      expect(plan.isRestDay, isFalse);
      expect(plan.targetValue, 90);
    },
  );

  test('poor GPS workout still consumes actual time budget', () {
    final plan = recommend([
      ...previousWeek(),
      workout('poor', monday, minutes: 63, km: 0, quality: 'poor'),
    ]);
    expect(plan.isRestDay, isTrue);
  });

  test('fourth consecutive active week removes fast intervals', () {
    final plan = recommend(consecutiveWeeks(3), goal: TrainingGoal.paceSpeed);
    expect(plan.title, 'Recovery week session');
    expect(plan.isRecovery, isTrue);
    expect(plan.targetValue, 27);
    expect(plan.fastPaceSecPerKm, isNull);
    expect(plan.isProgression, isFalse);
    expect(plan.phases, isEmpty);
  });

  test('recovery week caps total active time at eighty percent', () {
    final plan = recommend([
      ...consecutiveWeeks(3),
      workout('current', monday, minutes: 45, km: 6),
    ]);
    // 60 * 0.80 - 45 = 3 minutes.
    expect(plan.targetValue, 3);
    expect(plan.isRecovery, isTrue);
  });

  test('fifth continuous week is not another recovery week', () {
    final plan = recommend(consecutiveWeeks(4), goal: TrainingGoal.paceSpeed);
    expect(plan.isRecovery, isFalse);
    expect(plan.hasIntervals, isTrue);
  });

  test('a gap resets the recovery week cycle', () {
    final history = consecutiveWeeks(3)
        .where((s) => s.id != 'week-2-a' && s.id != 'week-2-b')
        .toList();
    final plan = recommend(history, goal: TrainingGoal.paceSpeed);
    expect(plan.isRecovery, isFalse);
    expect(plan.hasIntervals, isTrue);
  });

  test(
    'profile fitness level reaches engine and invalidates accepted plan',
    () async {
      final state = StrideState(now: () => monday);
      addTearDown(state.dispose);
      state.acceptNextPlan();
      expect(state.setupRecommendation?.targetValue, 10);
      state.updateProfile(fitnessLevel: FitnessLevel.advanced);
      expect(state.setupRecommendation, isNull);
      expect(state.suggestedRecommendation.targetValue, 20);
      await state.flushSessionHistory();
    },
  );

  test('week rollover rejects stale accepted and applied plan', () async {
    var now = DateTime(2027, 1, 4, 12);
    final state = StrideState(now: () => now);
    addTearDown(state.dispose);
    state.setGoal(TrainingGoal.stamina);
    for (final day in [4, 6, 11, 13, 18, 20]) {
      now = DateTime(2027, 1, day, 12);
      final s = state.finishActiveSession(
        elapsedSeconds: 1800,
        distanceKm: 4,
        activity: ActivityType.jog,
        trackingQuality: 'good',
        targetType: TargetType.time,
        targetValue: 30,
      );
      state.setSessionFeel(s.id, SessionFeel.easy);
    }
    now = DateTime(2027, 1, 24, 12);
    state.acceptNextPlan();
    expect(state.setupTargetValue, 3);
    expect(state.setupPrescriptionIsCurrent, isTrue);
    await state.flushSessionHistory();
    now = monday;
    expect(state.setupPrescriptionIsCurrent, isFalse);
    expect(state.suggestedRecommendation.title, 'Recovery week session');
    final restored = StrideState(now: () => now);
    addTearDown(restored.dispose);
    await restored.restoreAppState();
    expect(restored.setupRecommendation, isNull);
    expect(restored.suggestedRecommendation.title, 'Recovery week session');
  });

  testWidgets('rest advice cannot be started or accepted through planner', (
    tester,
  ) async {
    var now = DateTime(2027, 1, 18, 12);
    final state = StrideState(now: () => now);
    addTearDown(state.dispose);
    state.setGoal(TrainingGoal.stamina);
    for (final day in [18, 20, 25]) {
      now = DateTime(2027, 1, day, 12);
      final s = state.finishActiveSession(
        elapsedSeconds: day == 25 ? 3780 : 1800,
        distanceKm: day == 25 ? 8.4 : 4,
        activity: ActivityType.jog,
        trackingQuality: 'good',
        targetType: TargetType.time,
        targetValue: day == 25 ? 63 : 30,
      );
      state.setSessionFeel(s.id, SessionFeel.justRight);
    }
    expect(state.suggestedRecommendation.isRestDay, isTrue);
    expect(
      state.weekSessions.where(
        (s) =>
            s.status == PlanSessionStatus.today ||
            s.status == PlanSessionStatus.upcoming,
      ),
      isEmpty,
    );
    state.loadSuggestedIntoSetup();
    state.loadAdaptivePlanIntoSetup();
    state.acceptNextPlan();
    expect(state.setupRecommendation, isNull);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<StrideState>.value(
          value: state,
          child: NextPlanScreen(
            onBack: () {},
            onAccept: () => fail('Rest must not be accepted'),
            onAdjust: () => fail('Rest must not be applied'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Suggested rest day'), findsOneWidget);
    expect(find.text('Accept Plan'), findsNothing);
    expect(find.text('Adjust'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
