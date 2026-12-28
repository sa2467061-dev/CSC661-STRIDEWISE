import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:stridewise/algorithms/training_plan_engine.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/state/stride_state.dart';

final testNow = DateTime.utc(2026, 12, 27, 12);

WorkoutSession session({
  required String id,
  SessionFeel? feel = SessionFeel.easy,
  ActivityType activity = ActivityType.jog,
  int durationSeconds = 1800,
  double distanceKm = 4,
  bool demo = false,
  bool feedback = true,
  String quality = 'good',
  double? completion = 1.0,
  TargetType targetType = TargetType.time,
  int daysAgo = 0,
  int? previousFastPace,
}) {
  return WorkoutSession(
    id: id,
    title: 'Test workout',
    shortDateLabel: '27 DEC',
    dayTimeLabel: 'Test',
    recordedAt: testNow.subtract(Duration(days: daysAgo)),
    activity: activity,
    distanceKm: distanceKm,
    durationSeconds: durationSeconds,
    activeDurationSeconds: durationSeconds,
    avgPaceSecPerKm: distanceKm > 0
        ? (durationSeconds / distanceKm).round()
        : null,
    splits: const [],
    feel: feel,
    isDemo: demo,
    feedbackSubmitted: feedback,
    trackingQuality: quality,
    completionRatio: completion,
    targetType: targetType,
    plannedFastPaceSecPerKm: previousFastPace,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const engine = TrainingPlanEngine();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Baseline assessment', () {
    test('empty history produces starter plan', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [],
        now: testNow,
      );

      expect(plan.isBaseline, isTrue);
      expect(plan.isProgression, isFalse);
      expect(plan.targetValue, 10);
    });

    test('demo sessions are excluded', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 'demo1', demo: true),
          session(id: 'demo2', demo: true, daysAgo: 1),
        ],
        now: testNow,
      );

      expect(plan.isBaseline, isTrue);
      expect(plan.isProgression, isFalse);
    });

    test('different activities are excluded', () {
      final plan = engine.recommend(
        goal: TrainingGoal.paceSpeed,
        preferredActivity: ActivityType.run,
        recentSessions: [
          session(id: 'walk1', activity: ActivityType.briskWalk),
          session(id: 'jog1', activity: ActivityType.jog, daysAgo: 1),
        ],
        now: testNow,
      );

      expect(plan.isBaseline, isTrue);
      expect(plan.activity, ActivityType.run);
      expect(plan.fastPaceSecPerKm, isNull);
    });

    test('one valid session does not progress', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [session(id: 's1')],
        now: testNow,
      );

      expect(plan.targetValue, 30);
      expect(plan.isProgression, isFalse);
      expect(plan.baselinePaceSecPerKm, 450);
    });

    test('short valid baseline is preserved', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 'short', durationSeconds: 300, distanceKm: 0.5),
        ],
        now: testNow,
      );

      expect(plan.targetValue, 5);
      expect(plan.isProgression, isFalse);
    });

    test('old sessions do not form a baseline', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [session(id: 'old', daysAgo: 60)],
        now: testNow,
      );

      expect(plan.isBaseline, isTrue);
    });
  });

  group('Stamina recommendation', () {
    test('two Easy sessions increase time by 5%', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1'),
          session(id: 's2', daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.targetType, TargetType.time);
      expect(plan.targetValue, 31.5);
      expect(plan.targetDurationSeconds, 1890);
      expect(plan.isProgression, isTrue);
      expect(plan.fastPaceSecPerKm, isNull);
      expect(plan.phases, isEmpty);
    });

    test('Just right maintains duration', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', feel: SessionFeel.justRight),
          session(id: 's2', daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.targetValue, 30);
      expect(plan.isProgression, isFalse);
    });

    test('Hard reduces duration by 10%', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [session(id: 'hard1', feel: SessionFeel.hard)],
        now: testNow,
      );

      expect(plan.targetValue, 27);
      expect(plan.isRecovery, isTrue);
      expect(plan.isProgression, isFalse);
    });

    test('same-day workouts do not trigger progression', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1'),
          session(id: 's2'),
        ],
        now: testNow,
      );

      expect(plan.targetValue, 30);
      expect(plan.isProgression, isFalse);
    });

    test('recent progression limit prevents compounding', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', durationSeconds: 1890),
          session(id: 's2', durationSeconds: 1800, daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.targetValue, 31.5);
      expect(plan.isProgression, isFalse);
    });
  });

  group('Endurance recommendation', () {
    test('Easy sessions increase distance', () {
      final plan = engine.recommend(
        goal: TrainingGoal.endurance,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', targetType: TargetType.distance),
          session(id: 's2', targetType: TargetType.distance, daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.targetType, TargetType.distance);

      expect(plan.targetValue, closeTo(4.2, 0.001));

      expect(plan.isProgression, isTrue);
    });

    test('Hard reduces distance', () {
      final plan = engine.recommend(
        goal: TrainingGoal.endurance,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(
            id: 's1',
            feel: SessionFeel.hard,
            targetType: TargetType.distance,
          ),
        ],
        now: testNow,
      );

      expect(plan.targetValue, closeTo(3.6, 0.001));

      expect(plan.isRecovery, isTrue);
    });

    test('incomplete target does not progress', () {
      final plan = engine.recommend(
        goal: TrainingGoal.endurance,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', completion: 0.8, targetType: TargetType.distance),
          session(id: 's2', targetType: TargetType.distance, daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.targetValue, 4);
      expect(plan.isProgression, isFalse);
    });
  });

  group('Pace recommendation', () {
    test('fast pace is generated from baseline', () {
      final plan = engine.recommend(
        goal: TrainingGoal.paceSpeed,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1'),
          session(id: 's2', daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.baselinePaceSecPerKm, 450);
      expect(plan.fastPaceSecPerKm, 437);
      expect(plan.easyPaceSecPerKm, 495);
      expect(plan.hasIntervals, isTrue);
      expect(plan.isProgression, isTrue);

      expect(plan.totalPhaseSeconds, plan.targetDurationSeconds);

      expect(plan.phaseAt(0)?.label, 'WARM UP');

      expect(plan.phaseAt(300)?.label, 'FAST');

      expect(plan.phaseAt(360)?.label, 'RECOVERY');
    });

    test('existing fast pace is maintained', () {
      final plan = engine.recommend(
        goal: TrainingGoal.paceSpeed,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', previousFastPace: 437, feel: SessionFeel.justRight),
          session(id: 's2', daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.fastPaceSecPerKm, 437);
      expect(plan.hasIntervals, isTrue);
      expect(plan.isProgression, isFalse);
    });

    test('Hard removes fast intervals', () {
      final plan = engine.recommend(
        goal: TrainingGoal.paceSpeed,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', feel: SessionFeel.hard, previousFastPace: 437),
        ],
        now: testNow,
      );

      expect(plan.isRecovery, isTrue);
      expect(plan.fastPaceSecPerKm, isNull);
      expect(plan.phases, isEmpty);
    });
  });

  group('Recommendation safeguards', () {
    test('poor latest GPS prevents progression', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 'poor', quality: 'poor'),
          session(id: 's1', daysAgo: 1),
          session(id: 's2', daysAgo: 2),
        ],
        now: testNow,
      );

      expect(plan.isBaseline, isTrue);
      expect(plan.isProgression, isFalse);
    });

    test('Hard feedback with poor GPS reduces duration', () {
      final plan = engine.recommend(
        goal: TrainingGoal.endurance,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(
            id: 'hard-poor-gps',
            feel: SessionFeel.hard,
            quality: 'poor',
            durationSeconds: 300,
            distanceKm: 0.05,
          ),
        ],
        now: testNow,
      );

      expect(plan.isRecovery, isTrue);
      expect(plan.isProgression, isFalse);
      expect(plan.targetType, TargetType.time);
      expect(plan.targetValue, 4.5);
      expect(plan.targetDurationSeconds, 270);
      expect(plan.phases, isEmpty);
      expect(plan.fastPaceSecPerKm, isNull);
    });

    test('short unreliable session does not increase duration', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(
            id: 'short-poor-gps',
            quality: 'poor',
            durationSeconds: 300,
            distanceKm: 0.05,
          ),
        ],
        now: testNow,
      );

      expect(plan.isBaseline, isTrue);
      expect(plan.isProgression, isFalse);
      expect(plan.targetValue, 5.0);
    });

    test('Hard feedback without duration prioritises rest', () {
      final plan = engine.recommend(
        goal: TrainingGoal.paceSpeed,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(
            id: 'hard-no-duration',
            feel: SessionFeel.hard,
            quality: 'poor',
            durationSeconds: 0,
            distanceKm: 0,
          ),
        ],
        now: testNow,
      );

      expect(plan.isRecovery, isTrue);
      expect(plan.isProgression, isFalse);
      expect(plan.targetValue, 1.0);
      expect(plan.phases, isEmpty);
      expect(plan.whyText, contains('Rest first'));
    });

    test('missing feedback prevents progression', () {
      final plan = engine.recommend(
        goal: TrainingGoal.paceSpeed,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', feel: null, feedback: false),
          session(id: 's2', daysAgo: 1),
        ],
        now: testNow,
      );

      expect(plan.isProgression, isFalse);
      expect(plan.fastPaceSecPerKm, isNull);
    });

    test('unknown completion prevents progression', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 's1', completion: null),
          session(id: 's2', daysAgo: 1),
        ],
        now: testNow,
      );

      expect(plan.isProgression, isFalse);
    });

    test('duplicate session IDs cannot progress', () {
      final plan = engine.recommend(
        goal: TrainingGoal.stamina,
        preferredActivity: ActivityType.jog,
        recentSessions: [
          session(id: 'same'),
          session(id: 'same', daysAgo: 1),
        ],
        now: testNow,
      );

      expect(plan.isProgression, isFalse);
    });
  });

  group('StrideState integration', () {
    test('accepted endurance plan retains distance target', () async {
      final state = StrideState();

      addTearDown(state.dispose);

      state.setGoal(TrainingGoal.endurance);

      final workout = state.finishActiveSession(
        elapsedSeconds: 1800,
        activeDurationSeconds: 1800,
        distanceKm: 4,
        activity: ActivityType.jog,
        trackingQuality: 'good',
        targetType: TargetType.distance,
        targetValue: 4,
      );

      state.setSessionFeel(workout.id, SessionFeel.justRight);

      expect(state.adaptiveNextPlan.targetType, TargetType.distance);

      state.acceptNextPlan();
      state.loadSuggestedIntoSetup();

      expect(state.setupTargetType, TargetType.distance);

      expect(state.setupTargetValue, 4);
      expect(state.setupRecommendation, isNotNull);

      // Convert distance to miles.
      state.setDistanceUnit(DistanceUnit.miles);

      expect(state.setupTargetValue, closeTo(4 / 1.609344, 0.0001));

      // Convert back without changing
      // the physical distance.
      state.setDistanceUnit(DistanceUnit.kilometres);

      expect(state.setupTargetValue, closeTo(4, 0.0001));

      // Manual editing invalidates
      // the original prescription.
      state.adjustSetupTarget(0.5);

      expect(state.setupRecommendation, isNull);

      expect(state.setupTargetValue, closeTo(4.5, 0.0001));

      await Future<void>.delayed(Duration.zero);
    });
  });
}
