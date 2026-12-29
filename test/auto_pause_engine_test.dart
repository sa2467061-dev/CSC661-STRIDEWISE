import 'package:flutter_test/flutter_test.dart';
import 'package:stridewise/algorithms/auto_pause_engine.dart';

class Harness {
  final engine = AutoPauseEngine();
  Duration now = Duration.zero;
  AutoPauseDecision second({
    bool enabled = true,
    bool autoPaused = false,
    bool manualPaused = false,
    bool gps = true,
    bool accel = true,
    double speed = 0.1,
    double accuracy = 0.2,
    double horizontal = 5,
    double magnitude = 0.1,
    int? steps,
  }) {
    for (var i = 0; i < 10; i++) {
      now += const Duration(milliseconds: 100);
      if (accel) engine.addAcceleration(now, magnitude);
    }
    if (gps) {
      engine.addGps(
        now: now,
        speedMps: speed,
        speedAccuracyMps: accuracy,
        horizontalAccuracyMeters: horizontal,
      );
    }
    return engine.evaluate(
      now: now,
      enabled: enabled,
      recording: !autoPaused && !manualPaused,
      autoPaused: autoPaused,
      manualPaused: manualPaused,
      observedSteps: steps,
    );
  }
}

void main() {
  late Harness h;
  setUp(() => h = Harness());

  test('stationary evidence must persist for ten full seconds', () {
    for (var i = 0; i < 10; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    expect(h.second(), AutoPauseDecision.pause);
  });
  test('movement resumes only after three full seconds', () {
    for (var i = 0; i < 3; i++) {
      expect(
        h.second(autoPaused: true, speed: 1.2, magnitude: 1),
        AutoPauseDecision.none,
      );
    }
    expect(
      h.second(autoPaused: true, speed: 1.2, magnitude: 1),
      AutoPauseDecision.resume,
    );
  });
  test('slow walking is not stationary', () {
    for (var i = 0; i < 30; i++) {
      expect(h.second(speed: 0.6, magnitude: 0.2), AutoPauseDecision.none);
    }
  });
  test('phone motion alone cannot resume', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(autoPaused: true, magnitude: 2), AutoPauseDecision.none);
    }
  });
  test('GPS movement alone cannot resume', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(autoPaused: true, speed: 2), AutoPauseDecision.none);
    }
  });
  test('missing GPS cannot pause', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(gps: false), AutoPauseDecision.none);
    }
  });
  test('missing accelerometer cannot pause or resume', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(accel: false), AutoPauseDecision.none);
      expect(
        h.second(accel: false, autoPaused: true, speed: 2),
        AutoPauseDecision.none,
      );
    }
  });
  test('unknown or inaccurate GPS speed cannot pause', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(accuracy: 0), AutoPauseDecision.none);
      expect(h.second(accuracy: 0.8), AutoPauseDecision.none);
      expect(h.second(horizontal: 25), AutoPauseDecision.none);
    }
  });
  test('recent observed steps veto otherwise stationary inputs', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(steps: i), AutoPauseDecision.none);
    }
  });
  test('manual pause and disabled setting block decisions', () {
    for (var i = 0; i < 20; i++) {
      expect(h.second(enabled: false), AutoPauseDecision.none);
      expect(
        h.second(manualPaused: true, autoPaused: true, speed: 2, magnitude: 1),
        AutoPauseDecision.none,
      );
    }
  });
  test('GPS loss interrupts accumulated stationary evidence', () {
    for (var i = 0; i < 9; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    h.engine.invalidateGps();
    expect(h.second(gps: false), AutoPauseDecision.none);
    for (var i = 0; i < 10; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    expect(h.second(), AutoPauseDecision.pause);
  });
  test('sensor gap interrupts accumulated stationary evidence', () {
    for (var i = 0; i < 9; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    expect(h.second(accel: false), AutoPauseDecision.none);
    for (var i = 0; i < 10; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    expect(h.second(), AutoPauseDecision.pause);
  });
  test('reset clears evidence across manual and lifecycle transitions', () {
    for (var i = 0; i < 9; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    h.engine.reset();
    for (var i = 0; i < 10; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    expect(h.second(), AutoPauseDecision.pause);
  });
  test('timer gap is not continuous evidence', () {
    for (var i = 0; i < 9; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    h.now += const Duration(seconds: 30);
    for (var i = 0; i < 10; i++) {
      expect(h.second(), AutoPauseDecision.none);
    }
    expect(h.second(), AutoPauseDecision.pause);
  });
}
