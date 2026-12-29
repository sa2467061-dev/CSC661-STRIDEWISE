import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class NextPlanScreen extends StatelessWidget {
  const NextPlanScreen({
    super.key,
    required this.onBack,
    required this.onAccept,
    required this.onAdjust,
  });

  final VoidCallback onBack;
  final VoidCallback onAccept;
  final VoidCallback onAdjust;

  Color _phaseColor(String label) {
    return switch (label) {
      'FAST' => AppColors.orange,
      'RECOVERY' => AppColors.primaryLight,
      'WARM UP' => AppColors.blueLight,
      'COOL DOWN' => AppColors.blueLight,
      _ => AppColors.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final colors = context.colors;
    final badgeTextColor =
        colors.isDark ? AppColors.primaryLight : AppColors.primaryDark;
    final plan = state.suggestedRecommendation;

    final isTime = plan.targetType == TargetType.time;

    final paceUnit = state.settings.distanceUnit.paceLabel;

    final targetText = plan.isRestDay
        ? 'Rest'
        : isTime
        ? '${StrideState.formatDuration((plan.targetValue * 60).round())} min'
        : state.formatDistanceWithUnit(plan.targetValue, decimals: 2);

    final status = plan.isRestDay
        ? 'REST'
        : plan.isRecovery
        ? 'RECOVERY'
        : plan.isBaseline
        ? 'BASELINE'
        : plan.isProgression
        ? 'PROGRESSION'
        : 'STEADY TRAINING';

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
                  StrideBackButton(onTap: onBack),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: colors.softPrimary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: badgeTextColor,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              const EyebrowText('PERSONALISED FOR YOU'),

              const SizedBox(height: 4),
              Text(
                'Your next session',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                  color: colors.ink,
                ),
              ),

              const SizedBox(height: 6),
              Text(
                'Based on your recorded workouts, '
                'training goal and feedback.',
                style: TextStyle(fontSize: 13.5, color: colors.inkMuted),
              ),

              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.softPrimary,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        state.profile.goal.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: badgeTextColor,
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      plan.title,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: colors.ink,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      plan.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.inkMuted,
                      ),
                    ),

                    const SizedBox(height: 18),

                    _MetricRow(
                      label: 'Activity',
                      value: plan.activity.label,
                      icon: Icons.directions_run_rounded,
                    ),

                    const SizedBox(height: 14),

                    _MetricRow(
                      label: isTime ? 'Duration target' : 'Distance target',
                      value: targetText,
                      icon: isTime
                          ? Icons.schedule_rounded
                          : Icons.route_rounded,
                    ),

                    const SizedBox(height: 14),

                    _MetricRow(
                      label: 'Baseline pace',
                      value: plan.baselinePaceSecPerKm == null
                          ? 'Not established'
                          : '${state.formatPace(plan.baselinePaceSecPerKm, colon: true)} $paceUnit',
                      icon: Icons.speed_rounded,
                    ),

                    if (plan.fastPaceSecPerKm != null) ...[
                      const SizedBox(height: 14),

                      _MetricRow(
                        label: 'Fast interval pace',
                        value:
                            '${state.formatPace(plan.fastPaceSecPerKm, colon: true)} $paceUnit',
                        icon: Icons.bolt_rounded,
                        color: AppColors.orange,
                      ),

                      const SizedBox(height: 14),

                      _MetricRow(
                        label: 'Recovery pace',
                        value:
                            '${state.formatPace(plan.easyPaceSecPerKm, colon: true)} $paceUnit',
                        icon: Icons.favorite_border_rounded,
                      ),
                    ],

                    const SizedBox(height: 20),

                    const Text(
                      'SESSION STRUCTURE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: AppColors.slate400,
                      ),
                    ),

                    const SizedBox(height: 10),

                    if (plan.isRestDay) ...[
                      const Text('No workout prescribed this week.'),
                    ] else if (!plan.hasIntervals) ...[
                      Container(
                        height: 13,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        plan.isRecovery
                            ? 'Comfortable recovery effort'
                            : 'Comfortable steady effort',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.slate500,
                        ),
                      ),
                    ] else ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: SizedBox(
                          height: 14,
                          child: Row(
                            children: [
                              for (final phase in plan.phases)
                                Expanded(
                                  flex: phase.durationSeconds,
                                  child: Container(
                                    color: _phaseColor(phase.label),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      for (final entry in plan.phases.asMap().entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: _phaseColor(entry.value.label),
                                  shape: BoxShape.circle,
                                ),
                              ),

                              const SizedBox(width: 8),

                              Expanded(
                                child: Text(
                                  '${entry.key + 1}. '
                                  '${entry.value.label}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: colors.ink,
                                  ),
                                ),
                              ),

                              Text(
                                StrideState.formatDuration(
                                  entry.value.durationSeconds,
                                ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: colors.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 13),
              _ExplanationCard(
                title: 'Why this plan?',
                description: plan.whyText,
                icon: Icons.bolt_rounded,
                iconColor: AppColors.orange,
                background: colors.softOrange,
              ),

              const SizedBox(height: 12),

              _ExplanationCard(
                title: 'Recovery guidance',
                description: plan.recoveryNote,
                icon: Icons.favorite_border_rounded,
                iconColor: AppColors.primary,
                background: colors.surface,
              ),

              const SizedBox(height: 20),

              if (plan.isRestDay)
                StrideButton(onPressed: onBack, child: const Text('Back'))
              else ...[
                StrideButton(
                  onPressed: () {
                    state.acceptNextPlan();
                    onAccept();
                  },
                  child: const Text('Accept Plan'),
                ),

                const SizedBox(height: 9),

                StrideButton(
                  variant: StrideButtonVariant.outline,
                  onPressed: () {
                    state.loadAdaptivePlanIntoSetup();
                    onAdjust();
                  },
                  child: const Text('Adjust'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.icon,
    this.color = AppColors.primary,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: 22, color: color),

        const SizedBox(width: 11),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: colors.inkSubtle),
              ),

              const SizedBox(height: 3),

              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExplanationCard extends StatelessWidget {
  const _ExplanationCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.background,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color iconColor;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 21),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: colors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
