import 'package:flutter_test/flutter_test.dart';

import 'package:stridewise/algorithms/pace_coaching_engine.dart';

CoachingCue? tick(
  PaceCoachingEngine engine,
  int seconds, {
  int? pace = 470,
  int? target = 450,
  bool recording = true,
  bool good = true,
  bool fresh = true,
  double distanceKm = 0,
  int? phaseIndex,
  String? phaseLabel,
  bool targetReached = false,
}) {
  return engine.evaluate(
    elapsedSeconds: seconds,
    recording: recording,
    gpsReliable: good,
    paceFresh: fresh,
    distanceKm: distanceKm,
    currentPaceSecPerKm: pace,
    targetPaceSecPerKm: target,
    phaseIndex: phaseIndex,
    phaseLabel: phaseLabel,
    targetReached: targetReached,
  );
}

void main() {
  late PaceCoachingEngine engine;

  setUp(() {
    engine = PaceCoachingEngine();
  });

  test('on-target pace produces no alert', () {
    for (var i = 0; i <= 60; i++) {
      expect(tick(engine, i, pace: 460), isNull);
    }
  });

  test('too slow requires sustained deviation', () {
    for (var i = 0; i < 15; i++) {
      expect(tick(engine, i), isNull);
    }

    final cue = tick(engine, 15);

    expect(cue?.kind, CoachingCueKind.tooSlow);
  });

  test('lower pace value means too fast', () {
    for (var i = 0; i < 15; i++) {
      expect(tick(engine, i, pace: 420), isNull);
    }

    final cue = tick(engine, 15, pace: 420);

    expect(cue?.kind, CoachingCueKind.tooFast);
  });

  test('routine alerts respect thirty-second cooldown', () {
    for (var i = 0; i < 15; i++) {
      tick(engine, i);
    }

    expect(tick(engine, 15)?.kind, CoachingCueKind.tooSlow);

    for (var i = 16; i < 45; i++) {
      expect(tick(engine, i), isNull);
    }

    expect(tick(engine, 45)?.kind, CoachingCueKind.tooSlow);
  });

  test('changing deviation direction resets assessment', () {
    for (var i = 0; i < 10; i++) {
      tick(engine, i);
    }

    for (var i = 10; i < 25; i++) {
      expect(tick(engine, i, pace: 420), isNull);
    }

    expect(tick(engine, 25, pace: 420)?.kind, CoachingCueKind.tooFast);
  });

  test('returning on target resets deviation', () {
    for (var i = 0; i < 10; i++) {
      tick(engine, i);
    }

    expect(tick(engine, 10, pace: 450), isNull);

    for (var i = 11; i < 26; i++) {
      expect(tick(engine, i), isNull);
    }

    expect(tick(engine, 26)?.kind, CoachingCueKind.tooSlow);
  });

  test('unreliable GPS resets deviation', () {
    for (var i = 0; i < 10; i++) {
      tick(engine, i);
    }

    for (var i = 10; i < 30; i++) {
      expect(tick(engine, i, good: false), isNull);
    }

    for (var i = 30; i < 45; i++) {
      expect(tick(engine, i), isNull);
    }

    expect(tick(engine, 45)?.kind, CoachingCueKind.tooSlow);
  });

  test('stale pace cannot trigger pace coaching', () {
    for (var i = 0; i <= 60; i++) {
      expect(tick(engine, i, fresh: false), isNull);
    }
  });

  test('pause resets sustained deviation', () {
    for (var i = 0; i < 10; i++) {
      tick(engine, i);
    }

    expect(tick(engine, 10, recording: false), isNull);

    for (var i = 10; i < 25; i++) {
      expect(tick(engine, i), isNull);
    }

    expect(tick(engine, 25)?.kind, CoachingCueKind.tooSlow);
  });

  test('missing evaluation time resets continuity', () {
    tick(engine, 0);

    expect(tick(engine, 20), isNull);

    for (var i = 21; i < 35; i++) {
      expect(tick(engine, i), isNull);
    }

    expect(tick(engine, 35)?.kind, CoachingCueKind.tooSlow);
  });

  test('phase changes bypass routine cooldown', () {
    final warmup = tick(engine, 0, phaseIndex: 0, phaseLabel: 'WARM UP');

    expect(warmup?.kind, CoachingCueKind.phase);

    final fast = tick(engine, 5, phaseIndex: 1, phaseLabel: 'FAST');

    expect(fast?.kind, CoachingCueKind.phase);

    expect(fast?.message, contains('Fast interval'));

    expect(tick(engine, 6, phaseIndex: 1, phaseLabel: 'FAST'), isNull);
  });

  test('target completion is announced once', () {
    final first = tick(engine, 100, targetReached: true);

    expect(first?.kind, CoachingCueKind.targetReached);

    expect(tick(engine, 101, targetReached: true), isNull);

    expect(tick(engine, 150, targetReached: true), isNull);
  });

  test('distance progress respects configured frequency', () {
    engine = PaceCoachingEngine(alertFrequency: 'Every 0.5 km');

    expect(tick(engine, 10, target: null, distanceKm: 0.49), isNull);

    expect(
      tick(engine, 11, target: null, distanceKm: 0.50)?.kind,
      CoachingCueKind.progress,
    );

    expect(tick(engine, 12, target: null, distanceKm: 0.51), isNull);

    expect(
      tick(engine, 50, target: null, distanceKm: 1.01)?.kind,
      CoachingCueKind.progress,
    );
  });

  test('time-based progress skips unreliable milestones', () {
    engine = PaceCoachingEngine(alertFrequency: 'Every 5 min');

    expect(tick(engine, 300, good: false, target: null), isNull);

    expect(tick(engine, 301, target: null), isNull);

    expect(tick(engine, 600, target: null)?.kind, CoachingCueKind.progress);
  });

  test('manual workout without pace target has no speed cue', () {
    for (var i = 0; i <= 60; i++) {
      expect(tick(engine, i, target: null), isNull);
    }
  });
}
