import 'package:material_ui/material_ui.dart';

import 'screens/goal_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/splash_screen.dart';
import 'services/location_service.dart';
import 'services/motion_service.dart';
import 'state/stride_state.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const StrideWiseApp());
}

enum _EntryStage { splash, onboarding, profile, goal, shell }

class StrideWiseApp extends StatefulWidget {
  const StrideWiseApp({
    super.key,
    this.startInShell = false,
    this.demoMode = false,
    this.locationService,
    this.motionSource,
  });

  final bool startInShell;
  final bool demoMode;

  // Optional dependency injection for testing.
  // Normal application usage uses real GPS.
  final LocationService? locationService;
  final MotionSource? motionSource;

  @override
  State<StrideWiseApp> createState() => _StrideWiseAppState();
}

class _StrideWiseAppState extends State<StrideWiseApp> {
  late final StrideState _state;
  late _EntryStage _stage;
  late final Future<void> _restore;

  @override
  void initState() {
    super.initState();

    _state = StrideState(demoMode: widget.demoMode);

    _restore = _state.restoreAppState();
    _stage = widget.startInShell && widget.demoMode
        ? _EntryStage.shell
        : _EntryStage.splash;
    if (widget.startInShell && !widget.demoMode) {
      _continueFromSplash();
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
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StrideScope(
      state: _state,
      child: MaterialApp(
        title: 'StrideWise',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_stage) {
            _EntryStage.splash => SplashScreen(
              key: const ValueKey('splash'),
              onContinue: _continueFromSplash,
            ),

            _EntryStage.onboarding => OnboardingScreen(
              key: const ValueKey('onboarding'),
              onComplete: () => setState(() => _stage = _EntryStage.profile),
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
            ),
          },
        ),
      ),
    );
  }
}
