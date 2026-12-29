import 'package:flutter_test/flutter_test.dart';

import 'package:stridewise/models/gps_sample.dart';
import 'package:stridewise/models/workout_tracking_snapshot.dart';
import 'package:stridewise/services/workout_tracking_service.dart';

class ManualStopwatch implements Stopwatch {
  int _microseconds = 0;
  bool _running = false;

  void advance(Duration duration) {
    if (_running) {
      _microseconds += duration.inMicroseconds;
    }
  }

  @override
  bool get isRunning => _running;

  @override
  int get elapsedMicroseconds => _microseconds;

  @override
  int get elapsedMilliseconds => _microseconds ~/ 1000;

  @override
  int get elapsedTicks => _microseconds;

  @override
  int get frequency => 1000000;

  @override
  Duration get elapsed => Duration(microseconds: _microseconds);

  @override
  void start() {
    _running = true;
  }

  @override
  void stop() {
    _running = false;
  }

  @override
  void reset() {
    _microseconds = 0;
  }
}

GpsSample sample({
  required double latitude,
  required int seconds,
  double accuracy = 5,
}) {
  return GpsSample(
    latitude: latitude,
    longitude: 101.0,
    timestamp: DateTime.utc(2026).add(Duration(seconds: seconds)),
    horizontalAccuracyMeters: accuracy,
  );
}

void main() {
  late WorkoutTrackingService tracking;
  late ManualStopwatch clock;

  setUp(() {
    clock = ManualStopwatch();

    tracking = WorkoutTrackingService(stopwatch: clock);

    tracking.start();
    tracking.recordingStarted();
  });

  tearDown(() {
    tracking.discard();
  });

  test('first GPS point adds no distance', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    expect(tracking.distanceMeters, 0);
    expect(tracking.averagePace, isNull);
  });

  test('real movement adds distance', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    expect(tracking.distanceMeters, greaterThan(20));

    expect(tracking.averagePace, isNotNull);
  });

  test('pause stops active timer', () {
    clock.advance(const Duration(seconds: 10));

    tracking.pause();

    clock.advance(const Duration(seconds: 30));

    expect(tracking.elapsedActiveSeconds, 10);

    tracking.resume();

    clock.advance(const Duration(seconds: 5));

    expect(tracking.elapsedActiveSeconds, 15);
  });

  test('total elapsed clock includes pauses but excludes GPS acquisition', () {
    final active = ManualStopwatch();
    final total = ManualStopwatch();
    final service = WorkoutTrackingService(
      stopwatch: active,
      totalStopwatch: total,
    );
    service.start();
    total.advance(const Duration(seconds: 20));
    expect(service.elapsedTotalSeconds, 0);
    service.recordingStarted();
    active.advance(const Duration(seconds: 10));
    total.advance(const Duration(seconds: 10));
    service.pause();
    active.advance(const Duration(seconds: 30));
    total.advance(const Duration(seconds: 30));
    expect(service.elapsedActiveSeconds, 10);
    expect(service.elapsedTotalSeconds, 40);
    service.resume();
    active.advance(const Duration(seconds: 5));
    total.advance(const Duration(seconds: 5));
    service.finish();
    total.advance(const Duration(seconds: 10));
    expect(service.elapsedActiveSeconds, 15);
    expect(service.elapsedTotalSeconds, 45);
    service.discard();
    expect(service.elapsedTotalSeconds, 0);
  });

  test('movement during pause is not counted', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    final previousDistance = tracking.distanceMeters;

    tracking.pause();

    tracking.addGpsSample(sample(latitude: 3.0005, seconds: 12));

    expect(tracking.distanceMeters, previousDistance);

    tracking.resume();

    clock.advance(const Duration(seconds: 1));

    tracking.addGpsSample(sample(latitude: 3.0007, seconds: 14));

    expect(tracking.distanceMeters, previousDistance);
  });

  test('GPS gap does not create false distance', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 30));

    tracking.addGpsSample(sample(latitude: 3.01, seconds: 30));

    expect(tracking.distanceMeters, 0);

    expect(tracking.quality, TrackingQuality.degraded);
  });

  test('stale GPS makes current pace unavailable', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    expect(tracking.currentPace, isNotNull);

    clock.advance(const Duration(seconds: 16));

    expect(tracking.currentPace, isNull);
    expect(tracking.quality, TrackingQuality.poor);
  });

  test('poor GPS accuracy suppresses current pace', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10, accuracy: 50));

    expect(tracking.distanceMeters, 0);
    expect(tracking.currentPace, isNull);
    expect(tracking.quality, TrackingQuality.poor);
  });

  test('completed splits survive pause and resume', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    for (var i = 1; i <= 24; i++) {
      clock.advance(const Duration(seconds: 10));

      tracking.addGpsSample(
        sample(latitude: 3.0 + i * 0.00045, seconds: i * 10),
      );
    }

    expect(
      tracking.generateSplits().where((split) => split.isComplete).length,
      1,
    );

    tracking.pause();
    tracking.resume();

    clock.advance(const Duration(seconds: 1));

    tracking.addGpsSample(sample(latitude: 3.02, seconds: 250));

    tracking.finish();

    final splits = tracking.generateSplits();

    expect(splits.where((split) => split.isComplete).length, 1);

    expect(splits.where((split) => split.isFastest).length, 1);
  });

  test('finish twice does not reset distance', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    tracking.finish();

    final distance = tracking.distanceMeters;

    tracking.finish();

    expect(tracking.distanceMeters, distance);
    expect(tracking.state, TrackingState.finished);
  });

  test('finish after resume without new GPS is poor', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    tracking.pause();
    tracking.resume();

    tracking.finish();

    expect(tracking.quality, TrackingQuality.poor);
  });

  test('GPS becomes poor while waiting after resume', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    tracking.pause();
    tracking.resume();

    expect(tracking.quality, TrackingQuality.unknown);

    clock.advance(const Duration(seconds: 16));

    expect(tracking.quality, TrackingQuality.poor);
    expect(tracking.currentPace, isNull);
  });

  test('recovered GPS gap remains degraded in final result', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    tracking.pause();
    tracking.resume();

    clock.advance(const Duration(seconds: 16));

    tracking.addGpsSample(sample(latitude: 3.0006, seconds: 26));

    // Live accuracy has recovered.
    expect(tracking.quality, TrackingQuality.good);

    tracking.finish();

    // The earlier signal gap must not be forgotten.
    expect(tracking.quality, TrackingQuality.degraded);
  });

  test('stale GPS remains poor when finishing from pause', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    clock.advance(const Duration(seconds: 16));

    tracking.pause();
    tracking.finish();

    expect(tracking.quality, TrackingQuality.poor);
  });

  test('normal continuous GPS finishes with good quality', () {
    tracking.addGpsSample(sample(latitude: 3.0, seconds: 0));

    clock.advance(const Duration(seconds: 10));

    tracking.addGpsSample(sample(latitude: 3.0003, seconds: 10));

    tracking.finish();

    expect(tracking.quality, TrackingQuality.good);
    expect(tracking.distanceMeters, greaterThan(20));
  });

  test('discard clears workout data', () {
    tracking.discard();

    expect(tracking.distanceMeters, 0);
    expect(tracking.elapsedActiveSeconds, 0);
    expect(tracking.routeSegments, isEmpty);
    expect(tracking.generateSplits(), isEmpty);
  });
}
