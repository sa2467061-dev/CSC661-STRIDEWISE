import 'dart:async';

import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stridewise/models/workout_tracking_snapshot.dart';
import 'package:stridewise/screens/active_screen.dart';
import 'package:stridewise/services/location_service.dart';
import 'package:stridewise/services/workout_tracking_service.dart';
import 'package:stridewise/state/stride_state.dart';

import 'widget_test.dart' show FakeLocationService, FakeMotionSource;
import 'workout_tracking_test.dart' show ManualStopwatch;

class LifecycleLocationService extends FakeLocationService {
  LifecycleLocationService({this.delayedFix}) {
    controller = StreamController<Position>.broadcast(
      onListen: () => starts++,
      onCancel: () => cancellations++,
    );
  }

  final Completer<Position?>? delayedFix;
  late final StreamController<Position> controller;
  int starts = 0;
  int cancellations = 0;
  int fixRequests = 0;

  @override
  bool get requiresForegroundStart => true;

  @override
  Future<Position?> getInitialFix() {
    fixRequests++;
    if (fixRequests == 1 && delayedFix != null) {
      return delayedFix!.future;
    }
    return super.getInitialFix();
  }

  @override
  Stream<Position> startPositionStream({
    void Function(Object error)? onError,
  }) => controller.stream;

  @override
  void emitPosition(Position position) => controller.add(position);

  @override
  Future<void> dispose() async {
    await controller.close();
    await super.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Android workout stream configures a location foreground service', () {
    final settings = LocationService.workoutSettings(
      platform: foundation.TargetPlatform.android,
      isWeb: false,
    ) as AndroidSettings;
    expect(settings.accuracy, LocationAccuracy.best);
    expect(settings.distanceFilter, 0);
    expect(settings.intervalDuration, const Duration(seconds: 1));
    final notification = settings.foregroundNotificationConfig!;
    expect(notification.notificationTitle, 'StrideWise workout');
    expect(notification.enableWakeLock, isTrue);
    expect(notification.enableWifiLock, isFalse);
    expect(notification.setOngoing, isTrue);
  });

  test('non-Android workout does not request Android foreground service', () {
    for (final platform in [
      foundation.TargetPlatform.iOS,
      foundation.TargetPlatform.windows,
    ]) {
      expect(
        LocationService.workoutSettings(platform: platform, isWeb: false),
        isNot(isA<AndroidSettings>()),
      );
    }
  });

  test('web on an Android device does not use native service settings', () {
    expect(
      LocationService.workoutSettings(
        platform: foundation.TargetPlatform.android,
        isWeb: true,
      ),
      isNot(isA<AndroidSettings>()),
    );
  });

  test('fresh and slightly delayed GPS timestamps are accepted', () {
    final gps = FakeLocationService();
    addTearDown(gps.dispose);
    final position = gps.createPosition();
    expect(
      LocationService.isFreshWorkoutPosition(position, position.timestamp),
      isTrue,
    );
    expect(
      LocationService.isFreshWorkoutPosition(
        position,
        position.timestamp.add(const Duration(seconds: 15)),
      ),
      isTrue,
    );
  });

  test('stale or implausibly future GPS fixes are rejected', () {
    final gps = FakeLocationService();
    addTearDown(gps.dispose);
    final position = gps.createPosition();
    expect(
      LocationService.isFreshWorkoutPosition(
        position,
        position.timestamp.add(const Duration(milliseconds: 15001)),
      ),
      isFalse,
    );
    expect(
      LocationService.isFreshWorkoutPosition(
        position,
        position.timestamp.subtract(const Duration(seconds: 6)),
      ),
      isFalse,
    );
  });

  testWidgets(
    'recording continues across lifecycle changes and finish cancels GPS',
    (tester) async {
      final gps = LifecycleLocationService();
      final fixture = await mountWorkout(tester, gps);
      expect(gps.starts, 1);
      expect(fixture.tracking.state, TrackingState.recording);

      // First streamed fix confirms startup before requesting motion access.
      gps.emitPosition(gps.createPosition(seconds: 1));
      await tester.pump();
      fixture.motion.controller.add(1000);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      fixture.clock.advance(const Duration(seconds: 10));
      gps.emitPosition(gps.createPosition(latitude: 3.0003, seconds: 10));
      fixture.motion.controller.add(1012);
      await tester.pump();
      expect(fixture.tracking.elapsedActiveSeconds, 10);
      expect(fixture.tracking.distanceMeters, greaterThan(20));
      expect(gps.starts, 1);
      expect(gps.cancellations, 0);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pause'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finish Session'));
      await tester.pumpAndSettle();
      expect(gps.cancellations, 1);
      final session = fixture.state.sessions.first;
      expect(session.activeDurationSeconds, 10);
      expect(session.steps, 12);
      expect(session.distanceKm, greaterThan(0.02));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(gps.cancellations, 1);
    },
  );

  testWidgets('manual pause stays paused while app is backgrounded', (
    tester,
  ) async {
    final gps = LifecycleLocationService();
    final fixture = await mountWorkout(tester, gps);
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    fixture.clock.advance(const Duration(seconds: 10));
    gps.emitPosition(gps.createPosition(latitude: 3.0003, seconds: 10));
    await tester.pump();
    expect(fixture.tracking.state, TrackingState.paused);
    expect(fixture.tracking.elapsedActiveSeconds, 0);
    expect(fixture.tracking.distanceMeters, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard session'));
    await tester.pumpAndSettle();
    expect(gps.cancellations, 1);
    expect(fixture.state.sessions, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'initial GPS completion in background defers startup until resume',
    (tester) async {
      final completer = Completer<Position?>();
      final gps = LifecycleLocationService(delayedFix: completer);
      final fixture = await mountWorkout(tester, gps);
      expect(gps.fixRequests, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      completer.complete(gps.createPosition());
      await tester.pump();
      expect(gps.starts, 0);
      expect(fixture.tracking.state, TrackingState.acquiringGps);
      fixture.clock.advance(const Duration(seconds: 20));
      expect(fixture.tracking.elapsedActiveSeconds, 0);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(gps.fixRequests, 2);
      expect(gps.starts, 1);
      expect(fixture.tracking.state, TrackingState.recording);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(gps.cancellations, 1);
    },
  );

  testWidgets('system Back protects a recording until explicit discard', (tester) async {
    final gps = LifecycleLocationService();
    final fixture = await mountWorkout(tester, gps, pushRoute: true);
    expect(fixture.tracking.state, TrackingState.recording);
    fixture.clock.advance(const Duration(seconds: 10));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ActiveScreen), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(fixture.tracking.state, TrackingState.paused);
    expect(fixture.tracking.elapsedActiveSeconds, 10);
    expect(gps.cancellations, 0);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(fixture.tracking.state, TrackingState.recording);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard session'));
    await tester.pumpAndSettle();
    expect(find.text('Workout launcher'), findsOneWidget);
    expect(gps.cancellations, 1);
    expect(fixture.state.sessions, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('system Back during GPS acquisition requires explicit discard', (tester) async {
    final completer = Completer<Position?>();
    final gps = LifecycleLocationService(delayedFix: completer);
    await mountWorkout(tester, gps, pushRoute: true);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('GPS not ready'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ActiveScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Workout launcher'), findsOneWidget);
    completer.complete(gps.createPosition());
    await tester.pump();
    expect(gps.starts, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('compact workout layout keeps pause controls reachable', (tester) async {
    final gps = LifecycleLocationService();
    await mountWorkout(tester, gps);
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('disposing before initial fix cannot start a GPS service', (
    tester,
  ) async {
    final completer = Completer<Position?>();
    final gps = LifecycleLocationService(delayedFix: completer);
    await mountWorkout(tester, gps);
    await tester.pumpWidget(const SizedBox.shrink());
    completer.complete(gps.createPosition());
    await tester.pump();
    expect(gps.starts, 0);
    expect(tester.takeException(), isNull);
  });
}

Future<
  ({
    StrideState state,
    WorkoutTrackingService tracking,
    ManualStopwatch clock,
    FakeMotionSource motion,
  })
>
mountWorkout(
  WidgetTester tester,
  LifecycleLocationService gps, {
  bool pushRoute = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = StrideState();
  final clock = ManualStopwatch();
  final tracking = WorkoutTrackingService(stopwatch: clock);
  final motion = FakeMotionSource();
  addTearDown(state.dispose);
  addTearDown(gps.dispose);
  addTearDown(motion.controller.close);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final navigatorKey = GlobalKey<NavigatorState>();
  final workout = ActiveScreen(
    onFinish: () {},
    onDiscard: () {
      if (pushRoute) {
        navigatorKey.currentState!.pop();
      }
    },
    locationService: gps,
    trackingService: tracking,
    motionSource: motion,
  );
  await tester.pumpWidget(
    ChangeNotifierProvider<StrideState>.value(
      value: state,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        home: pushRoute
            ? const Scaffold(body: Text('Workout launcher'))
            : workout,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (pushRoute) {
    unawaited(navigatorKey.currentState!.push<void>(
      MaterialPageRoute<void>(builder: (_) => workout),
    ));
    await tester.pumpAndSettle();
  }
  return (state: state, tracking: tracking, clock: clock, motion: motion);
}
