import 'package:material_ui/material_ui.dart';

import '../services/location_service.dart';
import '../services/motion_service.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

import 'active_screen.dart';
import 'countdown_screen.dart';
import 'goal_screen.dart';
import 'home_screen.dart';
import 'next_plan_screen.dart';
import 'plan_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';
import 'summary_screen.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key, this.locationService, this.motionSource});

  final LocationService? locationService;
  final MotionSource? motionSource;

  void _openGoalPicker(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => ChooseGoalScreen(
          isOnboarding: false,
          onBack: () => Navigator.of(routeCtx).pop(),
          onConfirm: () => Navigator.of(routeCtx).pop(),
        ),
      ),
    );
  }

  void _openSummary(BuildContext context, String sessionId) {
    StrideScope.read(context).selectSummarySession(sessionId);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => SummaryScreen(
          onBack: () => Navigator.of(routeCtx).pop(),
          onSeeNextPlan: () => _openNextPlan(routeCtx, popToShellOnDone: true),
        ),
      ),
    );
  }

  void _openNextPlan(BuildContext context, {bool popToShellOnDone = false}) {
    final state = StrideScope.read(context);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => NextPlanScreen(
          onBack: () => Navigator.of(routeCtx).pop(),

          onAccept: () {
            if (popToShellOnDone) {
              Navigator.of(routeCtx).popUntil((route) => route.isFirst);
            } else {
              Navigator.of(routeCtx).pop();
              state.setTab(0);
            }
          },

          onAdjust: () {
            if (popToShellOnDone) {
              Navigator.of(routeCtx).popUntil((route) => route.isFirst);
            } else {
              Navigator.of(routeCtx).pop();
            }

            state.setTab(2);
          },
        ),
      ),
    );
  }

  void _startCountdownFlow(BuildContext context) {
    final nav = Navigator.of(context);
    final state = StrideScope.read(context);
    if (!state.setupPrescriptionIsCurrent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Training plan changed. Review the current suggestion or edit your target manually.',
          ),
        ),
      );
      return;
    }

    nav.push(
      MaterialPageRoute<void>(
        builder: (countCtx) => CountdownScreen(
          onCancel: () => nav.pop(),

          onFinished: () {
            nav.pushReplacement(
              MaterialPageRoute<void>(
                builder: (activeCtx) => ActiveScreen(
                  locationService: locationService,
                  motionSource: motionSource,

                  onDiscard: () {
                    nav.popUntil((route) => route.isFirst);

                    state.setTab(0);
                  },

                  onFinish: () {
                    nav.pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (summaryCtx) => SummaryScreen(
                          onBack: () {
                            nav.popUntil((route) => route.isFirst);

                            state.setTab(0);
                          },

                          onSeeNextPlan: () =>
                              _openNextPlan(summaryCtx, popToShellOnDone: true),
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = StrideScope.of(context);
    final tab = state.currentTab;

    final pages = [
      HomeScreen(
        onStartSuggested: state.loadSuggestedIntoSetup,
        onViewProgress: () => state.setTab(3),
        onViewSummary: (id) => _openSummary(context, id),
        onOpenSettings: () => state.setTab(4),
      ),

      PlanScreen(
        onStartSession: () => state.setTab(2),
        onChangeGoal: () => _openGoalPicker(context),
      ),

      SetupScreen(
        onOpenNextPlan: () => _openNextPlan(context),
        onStartCountdown: () => _startCountdownFlow(context),
        onOpenSettings: () => state.setTab(4),
      ),

      ProgressScreen(onOpenSummary: (id) => _openSummary(context, id)),

      SettingsScreen(onChangeGoal: () => _openGoalPicker(context)),
    ];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(index: tab, children: pages),
            ),

            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: StrideBottomNav(currentIndex: tab, onSelect: state.setTab),
            ),
          ],
        ),
      ),
    );
  }
}
