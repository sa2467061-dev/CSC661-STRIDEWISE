import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:stridewise/models/gps_sample.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/state/stride_state.dart';

GpsSample point(double latitude, int seconds) {
  return GpsSample(
    latitude: latitude,
    longitude: 101,
    timestamp: DateTime.utc(2026, 12, 27).add(Duration(seconds: seconds)),
    horizontalAccuracyMeters: 5,
  );
}

WorkoutSession recordWorkout(StrideState state) {
  return state.finishActiveSession(
    elapsedSeconds: 600,
    activeDurationSeconds: 600,
    distanceKm: 1.23456,
    activity: ActivityType.jog,
    trackingQuality: 'good',
    targetType: TargetType.time,
    targetValue: 10,
    plannedFastPaceSecPerKm: 437,
    routeSegments: [
      [point(3.0, 0), point(3.001, 10)],
      [point(3.005, 20), point(3.006, 30)],
    ],
    splits: const [
      SplitRecord(
        label: '1',
        paceSecPerKm: 480,
        relativeSpeed: 1,
        isFastest: true,
        distanceMeters: 1000,
        durationSeconds: 480,
      ),
      SplitRecord(
        label: '0.23',
        paceSecPerKm: 512,
        relativeSpeed: 0.9,
        distanceMeters: 234.56,
        durationSeconds: 120,
        isComplete: false,
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('route and split data survive JSON round trip', () {
    final state = StrideState();

    addTearDown(state.dispose);

    final original = recordWorkout(state);

    final decoded = WorkoutSession.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
    );

    expect(decoded.id, original.id);
    expect(decoded.recordedAt, original.recordedAt);
    expect(decoded.distanceKm, 1.23456);

    expect(decoded.routeSegments.length, 2);
    expect(decoded.routeSegments.first.length, 2);

    expect(decoded.routeSegments.last.last.latitude, 3.006);

    expect(
      decoded.routeSegments.first.first.timestamp,
      original.routeSegments.first.first.timestamp,
    );

    expect(decoded.splits.length, 2);

    expect(decoded.splits.last.distanceMeters, 234.56);

    expect(decoded.splits.last.durationSeconds, 120);
    expect(decoded.splits.last.isComplete, isFalse);

    expect(decoded.trainingGoal, TrainingGoal.endurance);
    expect(decoded.plannedFastPaceSecPerKm, 437);
    expect(decoded.totalElapsedSeconds, 600);
    expect(decoded.completionRatio, 1.0);
  });

  test('new state restores workout and latest feedback', () async {
    final firstState = StrideState();

    addTearDown(firstState.dispose);

    final original = recordWorkout(firstState);

    firstState.setSessionFeel(original.id, SessionFeel.easy);

    firstState.setSessionFeel(original.id, SessionFeel.justRight);

    await firstState.flushSessionHistory();

    final restoredState = StrideState();

    addTearDown(restoredState.dispose);

    await restoredState.loadPersistedSessions();

    expect(restoredState.sessions.length, 1);

    final restored = restoredState.sessions.single;

    expect(restored.id, original.id);
    expect(restored.routeSegments.length, 2);
    expect(restored.splits.last.isComplete, isFalse);
    expect(restored.feel, SessionFeel.justRight);
    expect(restored.feedbackSubmitted, isTrue);
    expect(restored.distanceKm, 1.23456);
  });

  test('legacy history restores without inventing route', () {
    final restored = WorkoutSession.fromJson({
      'id': 'legacy',
      'date': '2026-12-26T08:00:00',
      'activity': 'Jog',
      'distanceKm': 1.4,
      'durationSeconds': 700,
      'splits': [
        {'label': '1', 'pace': 500, 'isFastest': true},
        {'label': '0.40', 'pace': 500},
      ],
    });

    expect(restored.routeSegments, isEmpty);
    expect(restored.shortDateLabel, '26 DEC');

    expect(restored.splits.first.isComplete, isTrue);

    expect(restored.splits.last.isComplete, isFalse);

    expect(restored.splits.last.distanceMeters, closeTo(400, 0.001));

    expect(restored.splits.last.durationSeconds, isNull);
  });

  test('malformed workout does not block valid history', () async {
    final originalState = StrideState();

    addTearDown(originalState.dispose);

    final original = recordWorkout(originalState);

    await originalState.flushSessionHistory();

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      'stridewise_real_sessions',
      jsonEncode([
        {'id': 'corrupt'},
        original.toJson(),
      ]),
    );

    final restoredState = StrideState();

    addTearDown(restoredState.dispose);

    await restoredState.loadPersistedSessions();

    expect(restoredState.sessions.length, 1);
    expect(restoredState.sessions.single.id, original.id);
  });

  test('reset removes persisted workout history', () async {
    final firstState = StrideState();

    addTearDown(firstState.dispose);

    recordWorkout(firstState);

    await firstState.flushSessionHistory();

    firstState.resetAllData();

    await firstState.flushSessionHistory();

    final restoredState = StrideState();

    addTearDown(restoredState.dispose);

    await restoredState.loadPersistedSessions();

    expect(restoredState.sessions, isEmpty);
  });
}
