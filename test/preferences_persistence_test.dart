import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stridewise/main.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/models/training_recommendation.dart';
import 'package:stridewise/services/preference_codec.dart';
import 'package:stridewise/state/stride_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = 'stridewise_preferences_v1';
  setUp(() => SharedPreferences.setMockInitialValues({}));

  StrideState createState() {
    final state = StrideState();
    addTearDown(state.dispose);
    return state;
  }

  test('profile and onboarding completion survive restart', () async {
    final state = createState();
    state.updateProfile(
      name: 'Amin Runner',
      fitnessLevel: FitnessLevel.intermediate,
      preferredActivity: ActivityType.briskWalk,
      ageRange: '18–29',
      weightKg: 65,
      heightCm: 170,
    );
    state.setGoal(TrainingGoal.stamina);
    state.completeOnboarding();
    await state.flushSessionHistory();
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.profile.name, 'Amin Runner');
    expect(restored.profile.fitnessLevel, FitnessLevel.intermediate);
    expect(restored.profile.preferredActivity, ActivityType.briskWalk);
    expect(restored.profile.ageRange, '18–29');
    expect(restored.profile.weightKg, 65);
    expect(restored.profile.heightCm, 170);
    expect(restored.profile.goal, TrainingGoal.stamina);
    expect(restored.setupActivity, ActivityType.briskWalk);
    expect(restored.onboardingCompleted, isTrue);
  });

  test('settings round trip and latest volume wins', () async {
    final state = createState();
    state.toggleSettingsVoice();
    state.setVoiceVolume(0.2);
    state.setVoiceVolume(0.42);
    state.toggleSettingsVibration();
    state.setAlertFrequency('Every 5 min');
    state.setDistanceUnit(DistanceUnit.miles);
    state.toggleReminders();
    state.setReminderTime(const TimeOfDay(hour: 6, minute: 15));
    await state.flushSessionHistory();
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.settings.voiceEnabled, isFalse);
    expect(restored.setupVoice, isFalse);
    expect(restored.settings.voiceVolume, 0.42);
    expect(restored.settings.vibrationEnabled, isFalse);
    expect(restored.setupVibration, isFalse);
    expect(restored.settings.alertFrequency, 'Every 5 min');
    expect(restored.settings.distanceUnit, DistanceUnit.miles);
    expect(restored.settings.remindersEnabled, isFalse);
    expect(
      restored.settings.reminderTime,
      const TimeOfDay(hour: 6, minute: 15),
    );
  });

  test('accepting a baseline restores the actual selected plan', () async {
    final state = createState();
    state.acceptNextPlan();
    final plan = state.setupRecommendation!;
    await state.flushSessionHistory();
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.setupRecommendation?.title, plan.title);
    expect(restored.setupTargetValue, plan.targetValue);
    expect(restored.setupRecommendation?.isBaseline, isTrue);
  });

  test('accepted distance plan restores in display miles', () async {
    final state = createState();
    state.finishActiveSession(
      elapsedSeconds: 1800,
      distanceKm: 4,
      activity: ActivityType.jog,
      trackingQuality: 'good',
      targetType: TargetType.distance,
      targetValue: 4,
    );
    state.setSessionFeel(state.sessions.first.id, SessionFeel.justRight);
    state.setDistanceUnit(DistanceUnit.miles);
    state.acceptNextPlan();
    final plan = state.setupRecommendation!;
    expect(plan.targetType, TargetType.distance);
    await state.flushSessionHistory();
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.setupRecommendation?.targetValue, plan.targetValue);
    expect(
      restored.setupTargetValue,
      closeTo(plan.targetValue / 1.609344, 0.000001),
    );
  });

  test('interval prescription keeps phase order duration and pace', () {
    const plan = TrainingRecommendation(
      title: 'Intervals',
      subtitle: 'Test',
      activity: ActivityType.jog,
      targetType: TargetType.time,
      targetValue: 3,
      whyText: 'Test',
      recoveryNote: 'Easy',
      baselinePaceSecPerKm: 450,
      fastPaceSecPerKm: 437,
      easyPaceSecPerKm: 495,
      phases: [
        TrainingPhase(label: 'WARM UP', durationSeconds: 60),
        TrainingPhase(
          label: 'FAST',
          durationSeconds: 60,
          targetPaceSecPerKm: 437,
        ),
        TrainingPhase(
          label: 'RECOVERY',
          durationSeconds: 60,
          targetPaceSecPerKm: 495,
        ),
      ],
    );
    final restored = PreferenceCodec.planFromJson(
      jsonDecode(jsonEncode(PreferenceCodec.planToJson(plan)))
          as Map<String, dynamic>,
    );
    expect(restored.totalPhaseSeconds, 180);
    expect(restored.phaseAt(60)?.label, 'FAST');
    expect(restored.phaseAt(60)?.targetPaceSecPerKm, 437);
    expect(restored.phaseAt(120)?.targetPaceSecPerKm, 495);
  });

  test('goal change invalidates accepted plan on disk', () async {
    final state = createState();
    state.acceptNextPlan();
    state.setGoal(TrainingGoal.stamina);
    await state.flushSessionHistory();
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.profile.goal, TrainingGoal.stamina);
    expect(restored.setupRecommendation, isNull);
  });

  test('changed history invalidates stale accepted plan', () async {
    final state = createState();
    state.acceptNextPlan();
    await state.flushSessionHistory();
    final prefs = await SharedPreferences.getInstance();
    final stale = prefs.getString(key)!;
    state.finishActiveSession(
      elapsedSeconds: 600,
      distanceKm: 1,
      activity: ActivityType.jog,
      trackingQuality: 'good',
    );
    await state.flushSessionHistory();
    await prefs.setString(key, stale);
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.sessions.length, 1);
    expect(restored.setupRecommendation, isNull);
  });

  test('invalid plan does not discard valid settings', () async {
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'schemaVersion': 1,
        'profile': {'name': 'Saved Runner'},
        'settings': {
          'voiceEnabled': false,
          'voiceVolume': 3,
          'distanceUnit': 'invalid',
        },
        'onboardingCompleted': true,
        'historySignature': '[]',
        'acceptedPlan': {'targetValue': -1},
      }),
    });
    final state = createState();
    await state.restoreAppState();
    expect(state.profile.name, 'Saved Runner');
    expect(state.settings.voiceEnabled, isFalse);
    expect(state.settings.voiceVolume, 1.0);
    expect(state.settings.distanceUnit, DistanceUnit.kilometres);
    expect(state.setupRecommendation, isNull);
    expect(state.onboardingCompleted, isTrue);
  });

  test(
    'malformed preference JSON keeps default onboarding available',
    () async {
      SharedPreferences.setMockInitialValues({key: '{invalid'});
      final state = createState();
      await state.restoreAppState();
      expect(state.onboardingCompleted, isFalse);
      expect(state.profile.name, isEmpty);
    },
  );

  test(
    'clear workout history retains profile and clears accepted plan',
    () async {
      final state = createState();
      state.updateProfile(name: 'Saved Runner');
      state.completeOnboarding();
      state.finishActiveSession(
        elapsedSeconds: 600,
        distanceKm: 1,
        activity: ActivityType.jog,
        trackingQuality: 'good',
      );
      state.acceptNextPlan();
      state.resetAllData();
      await state.flushSessionHistory();
      final restored = createState();
      await restored.restoreAppState();
      expect(restored.sessions, isEmpty);
      expect(restored.setupRecommendation, isNull);
      expect(restored.profile.name, 'Saved Runner');
      expect(restored.onboardingCompleted, isTrue);
    },
  );

  test('neutral profile is separate from the explicit demo profile', () async {
    final state = createState();
    final demo = StrideState(demoMode: true);
    addTearDown(demo.dispose);
    expect(state.profile.name, isEmpty);
    expect(state.profile.firstName, 'Runner');
    expect(demo.profile.name, 'Alex Morgan');
    state.updateProfile(name: 'Amin Runner');
    await state.flushSessionHistory();
    final restored = createState();
    await restored.restoreAppState();
    expect(restored.profile.name, 'Amin Runner');
  });

  testWidgets('returning user bypasses onboarding after splash', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      key: jsonEncode({
        'schemaVersion': 1,
        'profile': {'name': 'Amin Runner', 'goal': 'stamina'},
        'onboardingCompleted': true,
      }),
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StrideWiseApp());
    await tester.tap(find.text('Tap to begin'));
    await tester.pumpAndSettle();
    expect(find.text('Hi, Amin'), findsOneWidget);
    expect(find.text('STAMINA'), findsOneWidget);
    expect(find.text('Record your first session'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
