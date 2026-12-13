import 'package:material_ui/material_ui.dart';
import 'screens/goal_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/splash_screen.dart';
import 'state/stride_state.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const StrideWiseApp());
}

enum _EntryStage { splash, onboarding, profile, goal, shell }

class StrideWiseApp extends StatefulWidget {
  const StrideWiseApp({super.key, this.startInShell = false});

  final bool startInShell;

  @override
  State<StrideWiseApp> createState() => _StrideWiseAppState();
}

class _StrideWiseAppState extends State<StrideWiseApp> {
  final StrideState _state = StrideState();
  late _EntryStage _stage;

  @override
  void initState() {
    super.initState();
    _stage = widget.startInShell ? _EntryStage.shell : _EntryStage.splash;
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
                onContinue: () =>
                    setState(() => _stage = _EntryStage.onboarding),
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
                onConfirm: () => setState(() => _stage = _EntryStage.shell),
              ),
            _EntryStage.shell => const MainShell(
                key: ValueKey('shell'),
              ),
          },
        ),
      ),
    );
  }
}
