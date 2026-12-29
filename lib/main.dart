import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/goal_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/splash_screen.dart';
import 'services/android_reminder_backend.dart';
import 'services/auth_service.dart';
import 'services/location_service.dart';
import 'services/motion_service.dart';
import 'services/reminder_scheduler.dart';
import 'services/workout_tracking_service.dart';
import 'state/stride_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(
    StrideWiseApp(
      reminderScheduler: ReminderScheduler(AndroidReminderBackend()),
    ),
  );
}

enum _EntryStage { splash, onboarding, auth, profile, goal, shell }

class StrideWiseApp extends StatefulWidget {
  const StrideWiseApp({
    super.key,
    this.startInShell = false,
    this.demoMode = false,
    this.locationService,
    this.motionSource,
    this.trackingServiceFactory,
    this.reminderScheduler,
    this.authService,
  });

  final bool startInShell;
  final bool demoMode;

  // Optional dependency injection for testing.
  // Normal application usage uses real GPS.
  final LocationService? locationService;
  final MotionSource? motionSource;
  final WorkoutTrackingService Function()? trackingServiceFactory;
  final ReminderScheduler? reminderScheduler;
  final AuthService? authService;

  @override
  State<StrideWiseApp> createState() => _StrideWiseAppState();
}

class _StrideWiseAppState extends State<StrideWiseApp>
    with WidgetsBindingObserver {
  late final StrideState _state;
  late _EntryStage _stage;
  late final Future<void> _restore;

  @override
  void initState() {
    super.initState();

    _state = StrideState(
      demoMode: widget.demoMode,
      reminderScheduler: widget.reminderScheduler,
      authService: widget.authService,
    );

    _restore = _restoreState();
    WidgetsBinding.instance.addObserver(this);
    _stage = widget.startInShell && widget.demoMode
        ? _EntryStage.shell
        : _EntryStage.splash;
    if (widget.startInShell && !widget.demoMode) {
      _continueFromSplash();
    }
  }

  Future<void> _restoreState() async {
    await _state.restoreAppState();
    if (mounted) unawaited(_state.refreshReminders());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        _restore.then((_) async {
          if (mounted) await _state.refreshReminders();
        }),
      );
    }
  }

  Future<void> _continueFromSplash() async {
    await _restore;
    if (!mounted || _stage != _EntryStage.splash) return;
    setState(() {
      _stage = widget.startInShell || _state.onboardingCompleted
          ? _EntryStage.shell
          : _EntryStage.onboarding;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<StrideState>.value(
      value: _state,
      child: ListenableBuilder(
        listenable: _state,
        builder: (context, _) => MaterialApp(
          title: 'StrideWise',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _state.settings.darkMode ? ThemeMode.dark : ThemeMode.light,
          scrollBehavior: const NoStretchScrollBehavior(),
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: switch (_stage) {
              _EntryStage.splash => SplashScreen(
                key: const ValueKey('splash'),
                onContinue: _continueFromSplash,
              ),

              _EntryStage.onboarding => OnboardingScreen(
                key: const ValueKey('onboarding'),
                onComplete: () => setState(
                  () => _stage = _state.isSignedIn
                      ? _EntryStage.profile
                      : _EntryStage.auth,
                ),
              ),

              _EntryStage.auth => AuthScreen(
                key: const ValueKey('auth'),
                onSignedIn: () => setState(
                  () => _stage = _state.onboardingCompleted
                      ? _EntryStage.shell
                      : _EntryStage.profile,
                ),
                onSkip: () => setState(
                  () => _stage = _state.onboardingCompleted
                      ? _EntryStage.shell
                      : _EntryStage.profile,
                ),
              ),

              _EntryStage.profile => ProfileScreen(
                key: const ValueKey('profile'),
                onContinue: () => setState(() => _stage = _EntryStage.goal),
              ),

              _EntryStage.goal => ChooseGoalScreen(
                key: const ValueKey('goal'),
                isOnboarding: true,
                onBack: () => setState(() => _stage = _EntryStage.profile),
                onConfirm: () {
                  _state.completeOnboarding();
                  setState(() => _stage = _EntryStage.shell);
                },
              ),

              _EntryStage.shell => MainShell(
                key: const ValueKey('shell'),
                locationService: widget.locationService,
                motionSource: widget.motionSource,
                trackingServiceFactory: widget.trackingServiceFactory,
                onSignedOut: () => setState(() => _stage = _EntryStage.auth),
              ),
            },
          ),
        ),
      ),
    );
  }
}
