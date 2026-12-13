import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stridewise/main.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/state/stride_state.dart';

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Full onboarding flow leads to Home screen', (tester) async {
    await tester.pumpWidget(const StrideWiseApp());

    // Splash screen renders
    expect(find.text('StrideWise'), findsOneWidget);
    expect(find.text('Train smarter, step by step.'), findsOneWidget);

    // Tap to skip splash timer immediately
    await tester.tap(find.text('Tap to begin'));
    await tester.pumpAndSettle();

    // Onboarding screen
    expect(find.text('Record your first session'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Profile step
    expect(find.text('Tell us about you'), findsOneWidget);
    await _scrollAndTap(tester, find.text('Continue'));

    // Goal step
    expect(find.text('What is your focus?'), findsOneWidget);
    await _scrollAndTap(tester, find.text('Stamina'));
    await _scrollAndTap(tester, find.text('Confirm Goal'));

    // Home screen with selected goal
    expect(find.text('Hi, Alex'), findsOneWidget);
    expect(find.text('STAMINA'), findsOneWidget);
  });

  testWidgets('Setup, countdown, active workout, and finish flow work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const StrideWiseApp(startInShell: true));
    await tester.pumpAndSettle();

    // Navigate to Record / Setup tab
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(find.text('New Session'), findsOneWidget);
    expect(find.text('30:00'), findsOneWidget);

    // Step target up by 5 min
    await _scrollAndTap(tester, find.byKey(const ValueKey('target-plus')));
    expect(find.text('35:00'), findsOneWidget);

    // Start session -> Countdown
    await _scrollAndTap(tester, find.text('Start Session'));
    expect(find.text('3'), findsOneWidget);

    // Advance countdown 3 -> 2 -> 1 -> GO! -> Active
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    expect(find.text('ELAPSED TIME'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    // Let timer tick 2 seconds
    await tester.pump(const Duration(seconds: 2));

    // Pause and finish session
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);

    await tester.tap(find.text('Finish Session'));
    await tester.pumpAndSettle();

    expect(find.text('SESSION COMPLETE'), findsOneWidget);
    expect(find.text('Great job!'), findsOneWidget);
  });

  testWidgets('Navigation tabs and interactive controls work end-to-end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const StrideWiseApp(startInShell: true));
    await tester.pumpAndSettle();

    // Home tab visible
    expect(find.text('Hi, Alex'), findsOneWidget);
    expect(find.text('5 day streak'), findsOneWidget);

    // Switch to Plan tab
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly Plan'), findsOneWidget);
    expect(find.text('24–30 June'), findsOneWidget);

    // Switch to Progress tab & toggle History
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('AVERAGE PACE'), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Riverside easy run'), findsOneWidget);

    // Open session summary from History
    await tester.tap(find.text('Riverside easy run'));
    await tester.pumpAndSettle();
    expect(find.text('SESSION COMPLETE'), findsOneWidget);
    expect(find.text('How did it feel?'), findsOneWidget);

    // Tap Hard feel and verify adaptive next plan reflects recovery adjustment
    await _scrollAndTap(tester, find.text('Hard'));
    await _scrollAndTap(tester, find.text('See My Next Plan'));
    expect(find.text('Recovery easy jog'), findsOneWidget);

    // Accept plan back to Home
    await _scrollAndTap(tester, find.text('Accept Plan'));
    expect(find.text('Hi, Alex'), findsOneWidget);

    // Switch to Settings tab and toggle unit
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Alex Morgan'), findsOneWidget);
    await _scrollAndTap(tester, find.text('Kilometres'));
    expect(find.text('Miles'), findsOneWidget);
  });

  test('StrideState finishes session and adapts plan', () {
    final state = StrideState();
    final initialCount = state.sessions.length;
    final initialStreak = state.streakDays;

    final session = state.finishActiveSession(
      elapsedSeconds: 1800,
      distanceKm: 5.2,
      activity: ActivityType.run,
    );

    expect(state.sessions.length, initialCount + 1);
    expect(state.streakDays, initialStreak + 1);
    expect(session.distanceKm, 5.2);
    expect(session.splits.length, greaterThanOrEqualTo(5));
    expect(
      state.badges.firstWhere((b) => b.id == 'first_5k').unlocked,
      isTrue,
    );

    state.setSessionFeel(session.id, SessionFeel.hard);
    expect(state.adaptiveNextPlan.title, 'Recovery easy jog');
  });
}
