import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stridewise/models/workout_tracking_snapshot.dart';
import 'package:stridewise/screens/active_screen.dart';
import 'package:stridewise/services/acceleration_source.dart';
import 'package:stridewise/services/workout_tracking_service.dart';
import 'package:stridewise/state/stride_state.dart';

import 'widget_test.dart' show FakeLocationService, FakeMotionSource;
import 'workout_tracking_test.dart' show ManualStopwatch;

class FakeAccelerationSource implements AccelerationSource {
  final controller = StreamController<AccelerationReading>.broadcast();
  @override
  Stream<AccelerationReading> get readings => controller.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('auto-pause freezes clock and auto-resume restarts it', (
    tester,
  ) async {
    await exercise(tester, manualOverride: false);
  });
  testWidgets('manual pause takes ownership and blocks automatic resume', (
    tester,
  ) async {
    await exercise(tester, manualOverride: true);
  });
}

Future<void> exercise(
  WidgetTester tester, {
  required bool manualOverride,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = StrideState();
  final gps = FakeLocationService();
  final motion = FakeMotionSource();
  final acceleration = FakeAccelerationSource();
  final activeClock = ManualStopwatch();
  final tracking = WorkoutTrackingService(stopwatch: activeClock);
  var time = Duration.zero;
  final origin = DateTime.utc(2026, 1, 1);
  addTearDown(state.dispose);
  addTearDown(gps.dispose);
  addTearDown(motion.controller.close);
  addTearDown(acceleration.controller.close);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(
    ChangeNotifierProvider<StrideState>.value(
      value: state,
      child: MaterialApp(
        home: ActiveScreen(
          onFinish: () {},
          onDiscard: () {},
          locationService: gps,
          motionSource: motion,
          trackingService: tracking,
          accelerationSource: acceleration,
          autoPauseClock: () => time,
          sensorWallClock: () => origin.add(time),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tracking.state, TrackingState.recording);
  motion.controller.add(1000);
  await tester.pump();

  Future<void> seconds(int count, {required bool moving}) async {
    for (var i = 0; i < count * 10; i++) {
      const delta = Duration(milliseconds: 100);
      time += delta;
      activeClock.advance(delta);
      acceleration.controller.add(
        AccelerationReading(moving ? 1 : 0.1, origin.add(time)),
      );
      if (time.inMilliseconds % 1000 == 0) {
        gps.emitPosition(
          Position(
            latitude: 3,
            longitude: 101,
            timestamp: origin.add(time),
            accuracy: 5,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: moving ? 1.2 : 0.1,
            speedAccuracy: 0.2,
          ),
        );
      }
      // Deliver sensor events before the timer evaluates the current tick.
      await tester.pump();
      await tester.pump(delta);
    }
  }

  await seconds(13, moving: false);
  expect(tracking.state, TrackingState.paused);
  expect(find.text('Auto-paused'), findsOneWidget);
  final pausedTime = tracking.elapsedActiveSeconds;
  final pausedDistance = tracking.distanceMeters;
  if (manualOverride) {
    await tester.tap(find.text('Options'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    await seconds(6, moving: true);
    expect(tracking.state, TrackingState.paused);
    expect(tracking.elapsedActiveSeconds, pausedTime);
    expect(tracking.distanceMeters, pausedDistance);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
  } else {
    await seconds(2, moving: false);
    expect(tracking.elapsedActiveSeconds, pausedTime);
    expect(tracking.distanceMeters, pausedDistance);
    await seconds(6, moving: true);
  }
  expect(tracking.state, TrackingState.recording);
  expect(find.text('Auto-paused'), findsNothing);
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}
