import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:stridewise/services/coaching_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('flutter_tts');

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late CoachingService service;

  setUp(() {
    calls = [];

    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);

      return 1;
    });

    service = CoachingService();
  });

  tearDown(() async {
    await service.stop();

    messenger.setMockMethodCallHandler(channel, null);
  });

  test('configures TTS and submits actual speech', () async {
    await service.configure(voiceEnabled: true, volume: 0.72);

    await service.speak('Slow down a little.');

    expect(
      calls.any((call) => call.method == 'setVolume' && call.arguments == 0.72),
      isTrue,
    );

    expect(
      calls.any(
        (call) =>
            call.method == 'awaitSpeakCompletion' && call.arguments == false,
      ),
      isTrue,
    );

    expect(calls.where((call) => call.method == 'speak').length, 1);
  });

  test('muted voice does not submit speech', () async {
    await service.configure(voiceEnabled: false, volume: 0.72);

    await service.speak('Should not speak');

    expect(calls.where((call) => call.method == 'speak'), isEmpty);
  });

  test('stop invalidates queued speech', () async {
    await service.configure(voiceEnabled: true, volume: 0.72);

    calls.clear();

    final speech = service.speak('Outdated coaching cue');

    final stopped = service.stop();

    await speech;
    await stopped;

    expect(calls.where((call) => call.method == 'speak'), isEmpty);

    expect(calls.any((call) => call.method == 'stop'), isTrue);
  });

  test('disabling voice cancels speech and allows reenable', () async {
    await service.configure(voiceEnabled: true, volume: 0.72);

    await service.setEnabled(false);

    await service.speak('Muted message');

    expect(calls.where((call) => call.method == 'speak'), isEmpty);

    await service.setEnabled(true);

    await service.speak('Voice enabled');

    expect(calls.where((call) => call.method == 'speak').length, 1);
  });

  test('missing native TTS does not throw', () async {
    messenger.setMockMethodCallHandler(channel, null);

    await expectLater(
      service.configure(voiceEnabled: true, volume: 0.72),
      completes,
    );

    await expectLater(service.speak('Test'), completes);

    await expectLater(service.stop(), completes);
  });
}
