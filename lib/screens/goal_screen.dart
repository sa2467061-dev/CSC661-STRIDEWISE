import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class ChooseGoalScreen extends StatefulWidget {
  const ChooseGoalScreen({
    super.key,
    required this.onBack,
    required this.onConfirm,
    this.isOnboarding = true,
  });

  final VoidCallback onBack;
  final VoidCallback onConfirm;
  final bool isOnboarding;

  @override
  State<ChooseGoalScreen> createState() => _ChooseGoalScreenState();
}

class _ChooseGoalScreenState extends State<ChooseGoalScreen> {
  late TrainingGoal _selected;

  @override
  void initState() {
    super.initState();
    _selected = context.read<StrideState>().profile.goal;
  }

  IconData _iconForGoal(TrainingGoal goal) {
    return switch (goal) {
      TrainingGoal.stamina => Icons.show_chart_rounded,
      TrainingGoal.endurance => Icons.favorite_border_rounded,
      TrainingGoal.paceSpeed => Icons.bolt_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  StrideBackButton(onTap: widget.onBack),
                  Text(
                    widget.isOnboarding ? 'Step 2 of 2' : 'Update Goal',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.inkMuted,
                    ),
                  ),
                ],
              ),
              if (widget.isOnboarding) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: 1.0,
                    minHeight: 4,
                    backgroundColor: colors.border,
                    valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ],
              const SizedBox(height: 26),
              const EyebrowText('CHOOSE A DIRECTION'),
              const SizedBox(height: 6),
              Text(
                'What is your focus?',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'You can change this anytime as your goals evolve.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(height: 24),
              ...TrainingGoal.values.map((goal) {
                final selected = _selected == goal;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GestureDetector(
                    onTap: () => setState(() => _selected = goal),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected ? goal.color : colors.border,
                          width: 1.5,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: goal.color.withValues(alpha: 0.14),
                                  blurRadius: 22,
                                  offset: const Offset(0, 8),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: goal.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              _iconForGoal(goal),
                              size: 27,
                              color: goal.color,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  goal.label,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: colors.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  goal.description,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: colors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: goal.color,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.softBlue,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.bolt_rounded, color: AppColors.blue, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Smart adaptation',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: colors.isDark
                                  ? AppColors.blueLight
                                  : AppColors.blueDeep,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Your plan adjusts after every session.',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              StrideButton(
                onPressed: () {
                  context.read<StrideState>().setGoal(_selected);
                  widget.onConfirm();
                },
                child: const Text('Confirm Goal'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
