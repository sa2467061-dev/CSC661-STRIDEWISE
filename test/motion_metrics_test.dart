import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stridewise/algorithms/motion_metrics.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/services/motion_service.dart';
import 'package:stridewise/state/stride_state.dart';

class FakeSource implements MotionSource {
  FakeSource({this.granted = true, this.permission});
  final bool granted;
  final Completer<bool>? permission;
  final controller = StreamController<int>.broadcast(sync: true);
  @override
  Future<bool> requestAccess() async =>
      permission == null ? granted : await permission!.future;
  @override
  Stream<int> get counts => controller.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('first reading is a baseline, not lifetime steps', () {
    final counter = SessionStepCounter()
      ..resume()
      ..addCount(20000);
    expect(counter.hasData, isTrue);
    expect(counter.steps, 0);
    counter.addCount(20014);
    expect(counter.steps, 14);
  });

  test('paused increments and resume baseline are excluded', () {
    final counter = SessionStepCounter()
      ..resume()
      ..addCount(100)
      ..addCount(110);
    counter.pause();
    counter.addCount(150);
    counter.resume();
    counter.addCount(160);
    counter.addCount(170);
    expect(counter.steps, 20);
  });

  test(
    'counter reset cannot subtract steps or count new lifetime baseline',
    () {
      final counter = SessionStepCounter()
        ..resume()
        ..addCount(100)
        ..addCount(110);
      counter.addCount(2);
      counter.addCount(7);
      expect(counter.steps, 15);
    },
  );

  test('negative and duplicate counts are ignored', () {
    final counter = SessionStepCounter()
      ..resume()
      ..addCount(10)
      ..addCount(-1)
      ..addCount(10);
    expect(counter.steps, 0);
    counter.addCount(15);
    expect(counter.steps, 5);
  });

  test('cadence uses observed steps and active duration', () {
    expect(MotionMetrics.averageCadence(steps: 600, activeSeconds: 300), 120);
    expect(
      MotionMetrics.averageCadence(steps: null, activeSeconds: 300),
      isNull,
    );
    expect(MotionMetrics.averageCadence(steps: 10, activeSeconds: 0), isNull);
  });

  test('fixed MET calorie estimate uses actual duration and weight', () {
    expect(
      MotionMetrics.estimateCalories(
        met: 7.8,
        weightKg: 72,
        activeSeconds: 1800,
        distanceKm: 4,
      ),
      295,
    );
  });

  test('no movement or invalid inputs do not invent calories', () {
    expect(
      MotionMetrics.estimateCalories(
        met: 7.8,
        weightKg: 72,
        activeSeconds: 1800,
        distanceKm: 0,
      ),
      isNull,
    );
    expect(
      MotionMetrics.estimateCalories(
        met: 7.8,
        weightKg: double.nan,
        activeSeconds: 1800,
        distanceKm: 4,
      ),
      isNull,
    );
  });

  test('denied permission leaves GPS-independent motion unavailable', () async {
    final source = FakeSource(granted: false);
    final service = MotionService(source: source);
    addTearDown(source.controller.close);
    addTearDown(service.close);
    await service.start();
    expect(service.unavailable, isTrue);
    expect(service.observedSteps, isNull);
    expect(source.controller.hasListener, isFalse);
  });

  test('finish before permission resolves never subscribes', () async {
    final permission = Completer<bool>();
    final source = FakeSource(permission: permission);
    final service = MotionService(source: source);
    addTearDown(source.controller.close);
    final starting = service.start();
    await service.close();
    permission.complete(true);
    await starting;
    expect(source.controller.hasListener, isFalse);
    expect(service.observedSteps, isNull);
  });

  test('service pause resume and close exclude unobserved intervals', () async {
    final source = FakeSource();
    final service = MotionService(source: source);
    addTearDown(source.controller.close);
    addTearDown(service.close);
    await service.start();
    source.controller.add(100);
    source.controller.add(110);
    service.pause();
    source.controller.add(200);
    service.resume();
    source.controller.add(210);
    source.controller.add(215);
    await service.close();
    source.controller.add(300);
    expect(service.observedSteps, 15);
    expect(source.controller.hasListener, isFalse);
  });

  test(
    'stream failure preserves observed steps without counting further events',
    () async {
      final source = FakeSource();
      final service = MotionService(source: source);
      addTearDown(source.controller.close);
      addTearDown(service.close);
      await service.start();
      source.controller.add(100);
      source.controller.add(110);
      source.controller.addError(StateError('sensor unavailable'));
      expect(service.unavailable, isTrue);
      expect(service.observedSteps, 10);
      service.resume();
      source.controller.add(150);
      expect(service.observedSteps, 10);
    },
  );

  test('workout motion metrics survive feedback and persisted JSON', () async {
    final state = StrideState();
    addTearDown(state.dispose);
    final session = state.finishActiveSession(
      elapsedSeconds: 600,
      distanceKm: 1.5,
      activity: ActivityType.jog,
      observedSteps: 1200,
    );
    state.setSessionFeel(session.id, SessionFeel.justRight);
    await state.flushSessionHistory();
    final restored = StrideState();
    addTearDown(restored.dispose);
    await restored.loadPersistedSessions();
    final saved = restored.sessions.single;
    expect(saved.steps, 1200);
    expect(saved.stepDataAvailable, isTrue);
    expect(saved.cadenceSpm, 120);
    expect(saved.estimatedCalories, isTrue);
    expect(saved.calories, 98);
    expect(saved.feel, SessionFeel.justRight);
    final legacy =
        jsonDecode(jsonEncode(saved.toJson())) as Map<String, dynamic>;
    legacy.remove('stepDataAvailable');
    expect(WorkoutSession.fromJson(legacy).stepDataAvailable, isFalse);
  });
}
