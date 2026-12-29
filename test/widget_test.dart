import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:stridewise/main.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/services/auth_service.dart';
import 'package:stridewise/services/location_service.dart';
import 'package:stridewise/services/motion_service.dart';
import 'package:stridewise/services/workout_tracking_service.dart';
import 'package:stridewise/state/stride_state.dart';
import 'package:stridewise/theme/app_theme.dart';

import 'workout_tracking_test.dart' show ManualStopwatch;

class _FakeAuthService implements AuthService {
  _FakeAuthService({
    this.signInResult,
    this.signInError,
  });

  AuthUser? signInResult;
  Object? signInError;
  AuthUser? _current;
  final _controller = StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => _current;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<AuthUser?> signInWithGoogle() async {
    if (signInError != null) throw signInError!;
    _current = signInResult;
    _controller.add(_current);
    return _current;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }
}

/// Fake GPS provider for automated testing.
/// Does not access actual device GPS.
class FakeLocationService extends LocationService {
  FakeLocationService({
    this.enabled = true,
    this.permission = LocationPermission.whileInUse,
  });

  final bool enabled;

  final LocationPermission permission;

  @override
  bool get requiresForegroundStart => false;

  final StreamController<Position> _controller =
      StreamController<Position>.broadcast();

  final DateTime _initialTimestamp = DateTime.utc(2026, 1, 1);

  Position createPosition({
    double latitude = 3.0,
    double longitude = 101.0,
    int seconds = 0,
    double accuracy = 5,
  }) {
    return Position(
      latitude: latitude,
      longitude: longitude,
      timestamp: _initialTimestamp.add(Duration(seconds: seconds)),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
      isMocked: true,
    );
  }

  @override
  Future<bool> ensureServiceEnabled() async {
    return enabled;
  }

  @override
  Future<LocationPermission> checkPermission() async {
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    return permission;
  }

  @override
  Future<Position?> getInitialFix() async {
    if (!enabled) return null;

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }

    return createPosition();
  }

  @override
  Stream<Position> startPositionStream({void Function(Object error)? onError}) {
    return _controller.stream;
  }

  void emitPosition(Position position) {
    if (!_controller.isClosed) {
      _controller.add(position);
    }
  }

  @override
  Future<bool> openAppSettings() async {
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    return true;
  }

  @override
  void stop() {
    // ActiveScreen owns the subscription.
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

class FakeMotionSource implements MotionSource {
  final controller = StreamController<int>.broadcast();
  @override
  Future<bool> requestAccess() async => true;
  @override
  Stream<int> get counts => controller.stream;
}

// Helper function for tapping scrollable widgets.
Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);

  await tester.pumpAndSettle();

  await tester.tap(finder);

  await tester.pumpAndSettle();
}

// Standard mobile screen size for widget testing.
void _configureScreenSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);

  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.reset);
}

// Simulate the workout countdown.
Future<void> _advanceCountdown(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 900));
  }

  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Isolate preferences from real device data.
    SharedPreferences.setMockInitialValues({});
  });

  // TEST 1
  testWidgets('Full onboarding flow leads to Home screen', (tester) async {
    await tester.pumpWidget(const StrideWiseApp());

    expect(find.text('StrideWise'), findsOneWidget);

    expect(find.text('Train smarter, step by step.'), findsOneWidget);

    await tester.tap(find.text('Tap to begin'));

    await tester.pumpAndSettle();

    expect(find.text('Record your first session'), findsOneWidget);

    await tester.tap(find.text('Skip'));

    await tester.pumpAndSettle();

    // Auth step (guest skip)
    expect(find.text('Sign in to save your stride'), findsOneWidget);
    await _scrollAndTap(tester, find.text('Continue without account'));

    // Profile step
    expect(find.text('Tell us about you'), findsOneWidget);

    await _scrollAndTap(tester, find.text('Continue'));

    expect(find.text('What is your focus?'), findsOneWidget);

    await _scrollAndTap(tester, find.text('Stamina'));

    await _scrollAndTap(tester, find.text('Confirm Goal'));

    expect(find.text('Hi, Runner'), findsOneWidget);

    expect(find.text('STAMINA'), findsOneWidget);
  });

  // TEST 2
  testWidgets('Setup, countdown, active workout, '
      'and finish flow work', (tester) async {
    _configureScreenSize(tester);

    final locationService = FakeLocationService();

    addTearDown(locationService.dispose);
    final motion = FakeMotionSource();
    final clock = ManualStopwatch();
    addTearDown(motion.controller.close);

    await tester.pumpWidget(
      StrideWiseApp(
        startInShell: true,
        demoMode: true,
        locationService: locationService,
        motionSource: motion,
        trackingServiceFactory: () => WorkoutTrackingService(stopwatch: clock),
      ),
    );

    await tester.pumpAndSettle();

    // Open workout setup.
    await tester.tap(find.text('Record'));

    await tester.pumpAndSettle();

    expect(find.text('New Session'), findsOneWidget);

    expect(find.text('30:00'), findsOneWidget);

    // Increase workout duration.
    await _scrollAndTap(tester, find.byKey(const ValueKey('target-plus')));

    expect(find.text('35:00'), findsOneWidget);

    // Start workout.
    await _scrollAndTap(tester, find.text('Start Session'));

    expect(find.text('3'), findsOneWidget);

    await _advanceCountdown(tester);

    expect(find.text('ACTIVE TIME'), findsOneWidget);

    expect(find.text('Pause'), findsOneWidget);

    // Verify initial GPS fix.
    expect(find.text('GPS ready'), findsOneWidget);
    motion.controller.add(1000);
    motion.controller.add(1012);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Observed steps'), findsOneWidget);

    // A manual workout should not
    // automatically contain fast intervals.
    expect(find.text('STEADY'), findsOneWidget);

    // Advance active workout time independently
    // of Flutter's simulated frame timing.
    clock.advance(const Duration(seconds: 10));

    // Simulate approximately 33 metres
    // of actual GPS movement.
    locationService.emitPosition(
      locationService.createPosition(latitude: 3.0003, seconds: 10),
    );

    await tester.pump(const Duration(seconds: 2));

    expect(find.text('GPS recording'), findsOneWidget);

    // Pause workout.
    await tester.tap(find.text('Pause'));

    await tester.pumpAndSettle();

    expect(find.text('Paused'), findsOneWidget);

    expect(find.text('Resume'), findsOneWidget);

    // Resume workout.
    await tester.tap(find.text('Resume'));

    await tester.pumpAndSettle();

    expect(find.text('Pause'), findsOneWidget);

    // Pause again before finishing.
    await tester.tap(find.text('Pause'));

    await tester.pumpAndSettle();

    expect(find.text('Paused'), findsOneWidget);

    await tester.tap(find.text('Finish Session'));

    await tester.pumpAndSettle();

    expect(find.text('SESSION COMPLETE'), findsOneWidget);

    expect(find.text('Great job!'), findsOneWidget);

    // Verify actual GPS data was
    // transferred to the session model.
    final summaryContext = tester.element(find.text('SESSION COMPLETE'));

    final state = summaryContext.read<StrideState>();

    final session = state.selectedSummarySession;

    expect(session, isNotNull);

    expect(session!.distanceKm, closeTo(0.033, 0.01));

    expect(session.routeSegments, isNotEmpty);
    expect(session.stepDataAvailable, isTrue);
    expect(session.steps, 12);
    expect(session.activeDurationSeconds, 10);
    expect(session.cadenceSpm, 72);
    expect(session.estimatedCalories, isTrue);
    expect(session.calories, greaterThan(0));

    // The recorded session was manual,
    // so there should be no interval target.
    expect(session.plannedFastPaceSecPerKm, isNull);

    // Verify that an incomplete workout
    // is not reported as 100% complete.
    expect(session.completionRatio, isNotNull);

    expect(session.completionRatio!, lessThan(1.0));

    // Dispose widgets before
    // closing the fake GPS stream.
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pumpAndSettle();
  });

  // TEST 3
  testWidgets('Workout cannot start when location '
      'services are disabled', (tester) async {
    _configureScreenSize(tester);

    final locationService = FakeLocationService(enabled: false);

    addTearDown(locationService.dispose);

    await tester.pumpWidget(
      StrideWiseApp(
        startInShell: true,
        demoMode: true,
        locationService: locationService,
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Record'));

    await tester.pumpAndSettle();

    await _scrollAndTap(tester, find.text('Start Session'));

    await _advanceCountdown(tester);

    // Verify the correct GPS error message.
    expect(find.text('Location services are off'), findsOneWidget);

    // Verify there are no layout errors.
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Pause'));

    await tester.pumpAndSettle();

    expect(find.text('GPS not ready'), findsOneWidget);

    expect(find.text('Finish Session'), findsNothing);

    // Discard unavailable GPS session.
    await tester.tap(find.text('Discard'));

    await tester.pumpAndSettle();

    expect(find.text('Hi, Alex'), findsOneWidget);

    final homeContext = tester.element(find.text('Hi, Alex'));

    final state = homeContext.read<StrideState>();

    // No real workout should have been saved.
    expect(state.sessions.where((session) => !session.isDemo).length, 0);

    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pumpAndSettle();
  });

  // TEST 4
  testWidgets('Navigation tabs and interactive '
      'controls work end-to-end', (tester) async {
    _configureScreenSize(tester);

    await tester.pumpWidget(
      const StrideWiseApp(startInShell: true, demoMode: true),
    );

    await tester.pumpAndSettle();

    expect(find.text('Hi, Alex'), findsOneWidget);

    // Demo history uses its actual dates, not a seeded streak.
    final demoState = tester.element(find.text('Hi, Alex')).read<StrideState>();
    expect(find.text('${demoState.streakDays} day streak'), findsOneWidget);

    // Plan tab.
    await tester.tap(find.text('Plan'));

    await tester.pumpAndSettle();

    expect(find.text('Weekly Plan'), findsOneWidget);

    // Calendar follows the current local week.
    expect(find.text(demoState.selectedWeekLabel), findsOneWidget);

    // Progress tab.
    await tester.tap(find.text('Progress'));

    await tester.pumpAndSettle();

    expect(find.text('AVERAGE PACE'), findsOneWidget);

    // History tab.
    await tester.tap(find.text('History'));

    await tester.pumpAndSettle();

    await _scrollAndTap(tester, find.text('All'));
    expect(find.text('Riverside easy run'), findsOneWidget);

    // Open demo session summary.
    await tester.tap(find.text('Riverside easy run'));

    await tester.pumpAndSettle();

    expect(find.text('SESSION COMPLETE'), findsOneWidget);

    expect(find.text('How did it feel?'), findsOneWidget);

    // Provide difficulty feedback.
    await _scrollAndTap(tester, find.text('Hard'));

    // Open the next recommended plan.
    await _scrollAndTap(tester, find.text('See My Next Plan'));

    // The recommendation engine must
    // ignore demo workout history.
    expect(find.text('Record your baseline'), findsOneWidget);

    // Accept baseline recommendation.
    await _scrollAndTap(tester, find.text('Accept Plan'));

    expect(find.text('Hi, Alex'), findsOneWidget);

    final homeContext = tester.element(find.text('Hi, Alex'));

    final state = homeContext.read<StrideState>();

    // Verify the accepted plan is
    // an actual starter recommendation.
    expect(state.suggestedRecommendation.isBaseline, isTrue);

    expect(state.suggestedRecommendation.targetValue, 10);

    // Verify settings and distance units.
    await tester.tap(find.text('Settings'));

    await tester.pumpAndSettle();

    expect(find.text('Alex Morgan'), findsOneWidget);

    await _scrollAndTap(tester, find.text('Kilometres'));

    expect(find.text('Miles'), findsOneWidget);
  });

  // TEST 5
  test('StrideState finishes session and adapts plan', () async {
    final state = StrideState();

    addTearDown(state.dispose);

    final initialCount = state.sessions.length;

    final initialStreak = state.streakDays;

    // Set the intended training goal explicitly.
    state.setGoal(TrainingGoal.endurance);

    // Record a reliable real workout.
    final session = state.finishActiveSession(
      elapsedSeconds: 1800,
      activeDurationSeconds: 1800,
      distanceKm: 5.2,
      activity: ActivityType.jog,
      trackingQuality: 'good',
      targetType: TargetType.time,
      targetValue: 30,
    );

    expect(state.sessions.length, initialCount + 1);

    expect(state.streakDays, initialStreak + 1);

    expect(session.distanceKm, 5.2);

    expect(session.splits.length, 0);

    expect(session.completionRatio, 1.0);

    expect(session.feedbackSubmitted, isFalse);

    // The first 5K badge should unlock.
    expect(
      state.badges.firstWhere((badge) => badge.id == 'first_5k').unlocked,
      isTrue,
    );

    // Submit difficulty feedback.
    state.setSessionFeel(session.id, SessionFeel.hard);

    expect(state.selectedSummarySession?.feedbackSubmitted, isTrue);

    final plan = state.adaptiveNextPlan;

    // Hard feedback should result
    // in a recovery recommendation.
    expect(plan.title, 'Recovery session');

    expect(plan.isRecovery, isTrue);

    // Endurance recommendations must
    // retain distance-based targets.
    expect(plan.targetType, TargetType.distance);

    // 5.2 km reduced by 10% = 4.68 km.
    expect(plan.targetValue, closeTo(4.68, 0.001));

    expect(plan.fastPaceSecPerKm, isNull);

    expect(plan.phases, isEmpty);

    expect(plan.isProgression, isFalse);

    // Accept the recovery plan.
    state.acceptNextPlan();

    state.loadSuggestedIntoSetup();

    expect(state.setupTargetType, TargetType.distance);

    expect(state.setupTargetValue, closeTo(4.68, 0.001));

    expect(state.setupRecommendation?.isRecovery, isTrue);

    // Verify kilometre-to-mile conversion.
    state.setDistanceUnit(DistanceUnit.miles);

    expect(state.setupTargetValue, closeTo(4.68 / 1.609344, 0.001));

    // Convert back to kilometres.
    state.setDistanceUnit(DistanceUnit.kilometres);

    expect(state.setupTargetValue, closeTo(4.68, 0.001));

    // Manual target editing must
    // invalidate the prescribed plan.
    state.adjustSetupTarget(0.5);

    expect(state.setupRecommendation, isNull);

    expect(state.setupTargetValue, closeTo(5.18, 0.001));

    // Allow pending local preference
    // writes to complete.
    await Future<void>.delayed(Duration.zero);
  });

  testWidgets('Google sign-in during onboarding syncs user and reaches Home', (
    tester,
  ) async {
    final fakeAuth = _FakeAuthService(
      signInResult: const AuthUser(
        uid: 'u_123',
        email: 'jane@example.com',
        displayName: 'Jane Doe',
      ),
    );

    await tester.pumpWidget(StrideWiseApp(authService: fakeAuth));
    await tester.tap(find.text('Tap to begin'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google'), findsOneWidget);
    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('google-sign-in-button')),
    );

    expect(find.text('Tell us about you'), findsOneWidget);
    await _scrollAndTap(tester, find.text('Continue'));
    await _scrollAndTap(tester, find.text('Confirm Goal'));

    expect(find.text('Hi, Jane'), findsOneWidget);
  });

  testWidgets('Google sign-in failure shows error and sign-out returns to Auth', (
    tester,
  ) async {
    final fakeAuth = _FakeAuthService(
      signInError: const AuthFailure('Missing SHA-1 configuration'),
    );

    await tester.pumpWidget(StrideWiseApp(authService: fakeAuth));
    await tester.tap(find.text('Tap to begin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('google-sign-in-button')),
    );
    expect(find.text('Missing SHA-1 configuration'), findsOneWidget);

    // Retry with valid account
    fakeAuth.signInError = null;
    fakeAuth.signInResult = const AuthUser(
      uid: 'u_456',
      email: 'runner@example.com',
      displayName: 'Sam Runner',
    );
    await _scrollAndTap(
      tester,
      find.byKey(const ValueKey('google-sign-in-button')),
    );

    expect(find.text('Tell us about you'), findsOneWidget);
    await _scrollAndTap(tester, find.text('Continue'));
    await _scrollAndTap(tester, find.text('Confirm Goal'));

    // Open Settings and verify Google account + Sign out
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('runner@example.com'), findsAtLeastNWidgets(1));

    await _scrollAndTap(tester, find.text('Sign out'));
    await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to save your stride'), findsOneWidget);
  });

  testWidgets('Scrollables do not use StretchingOverscrollIndicator', (
    tester,
  ) async {
    await tester.pumpWidget(const StrideWiseApp(startInShell: true));
    await tester.pumpAndSettle();

    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
    expect(find.byType(GlowingOverscrollIndicator), findsNothing);
  });

  testWidgets('Dark mode toggle under Training goal switches app theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const StrideWiseApp(startInShell: true));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Training goal'), findsOneWidget);
    expect(find.text('Dark mode'), findsOneWidget);

    final trainingGoalY = tester.getTopLeft(find.text('Training goal')).dy;
    final darkModeY = tester.getTopLeft(find.text('Dark mode')).dy;
    expect(darkModeY, greaterThan(trainingGoalY));

    expect(
      Theme.of(tester.element(find.text('Settings').first)).brightness,
      Brightness.light,
    );

    await _scrollAndTap(tester, find.text('Dark mode'));

    final darkContext = tester.element(find.text('Settings').first);
    expect(Theme.of(darkContext).brightness, Brightness.dark);
    expect(darkContext.colors.canvas, StridePalette.dark.canvas);
  });
}
