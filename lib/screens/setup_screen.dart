import 'package:material_ui/material_ui.dart';

import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({
    super.key,
    required this.onOpenNextPlan,
    required this.onStartCountdown,
    required this.onOpenSettings,
  });

  final VoidCallback onOpenNextPlan;
  final VoidCallback onStartCountdown;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final state = StrideScope.of(context);

    final isTime = state.setupTargetType == TargetType.time;

    final step = isTime ? 5.0 : 0.5;

    final formattedTarget = isTime
        ? StrideState.formatDuration((state.setupTargetValue * 60).round())
        : state.setupTargetValue.toStringAsFixed(2);

    final unitLabel = isTime
        ? 'minutes'
        : (state.settings.distanceUnit == DistanceUnit.kilometres
              ? 'kilometres'
              : 'miles');

    final suggested = state.nextPlannedSession;

    final appliedPlan = state.setupRecommendation;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  EyebrowText('READY WHEN YOU ARE'),
                  SizedBox(height: 4),
                  Text(
                    'New Session',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
              CircleIconButton(
                icon: Icons.settings_outlined,
                onTap: onOpenSettings,
                tooltip: 'Coaching settings',
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Suggested plan
          GestureDetector(
            onTap: onOpenNextPlan,
            child: Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primaryBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),

                  const SizedBox(width: 11),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Follow suggested plan',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),

                        const SizedBox(height: 2),

                        Text(
                          '${suggested.title} · '
                          '${suggested.meta}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.slate500,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Activity selection
          const Text(
            'Activity',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),

          const SizedBox(height: 8),

          StrideSegmented<ActivityType>(
            options: ActivityType.values,
            value: state.setupActivity,
            labelBuilder: (a) => a.label,
            onChanged: state.setSetupActivity,
          ),

          const SizedBox(height: 18),

          // Target type selection
          const Text(
            'Target type',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),

          const SizedBox(height: 8),

          StrideSegmented<TargetType>(
            options: TargetType.values,
            value: state.setupTargetType,
            labelBuilder: (t) => t.label,
            onChanged: state.setSetupTargetType,
          ),

          const SizedBox(height: 17),

          // Workout target stepper
          Container(
            height: 112,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _StepperButton(
                  key: const ValueKey('target-minus'),
                  icon: Icons.remove_rounded,
                  onTap: () => state.adjustSetupTarget(-step),
                ),

                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formattedTarget,
                          style: const TextStyle(
                            fontSize: 37,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.5,
                            color: AppColors.navy,
                          ),
                        ),
                      ),

                      Text(
                        unitLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.slate400,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                _StepperButton(
                  key: const ValueKey('target-plus'),
                  icon: Icons.add_rounded,
                  onTap: () => state.adjustSetupTarget(step),
                ),
              ],
            ),
          ),

          const SizedBox(height: 17),

          // Personalised plan details
          if (appliedPlan != null) ...[
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primaryBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: AppColors.primary,
                      ),

                      const SizedBox(width: 7),

                      Expanded(
                        child: Text(
                          appliedPlan.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  Text(
                    appliedPlan.hasIntervals
                        ? '${appliedPlan.phases.length} '
                              'training phases'
                        : appliedPlan.isRecovery
                        ? 'Comfortable recovery workout'
                        : 'Steady workout',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate600,
                    ),
                  ),

                  if (appliedPlan.baselinePaceSecPerKm != null) ...[
                    const SizedBox(height: 5),

                    Text(
                      'Baseline pace: '
                      '${state.formatPace(appliedPlan.baselinePaceSecPerKm, colon: true)} '
                      '${state.settings.distanceUnit.paceLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.slate600,
                      ),
                    ),
                  ],

                  if (appliedPlan.fastPaceSecPerKm != null) ...[
                    const SizedBox(height: 5),

                    Text(
                      'Fast pace: '
                      '${state.formatPace(appliedPlan.fastPaceSecPerKm, colon: true)} '
                      '${state.settings.distanceUnit.paceLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.orangeDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      'Recovery pace: '
                      '${state.formatPace(appliedPlan.easyPaceSecPerKm, colon: true)} '
                      '${state.settings.distanceUnit.paceLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  const Text(
                    'Changing the activity or target '
                    'will switch to a manual steady workout.',
                    style: TextStyle(fontSize: 10.5, color: AppColors.slate500),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
          ],

          // Coaching settings
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _OptionRow(
                  icon: Icons.volume_up_outlined,
                  title: 'Voice coaching',
                  subtitle: 'Pace and interval cues',
                  value: state.setupVoice,
                  onToggle: state.toggleSetupVoice,
                ),

                const Divider(height: 1, color: AppColors.surfaceMuted),

                _OptionRow(
                  icon: Icons.vibration_rounded,
                  title: 'Vibration',
                  subtitle: 'Haptic interval alerts',
                  value: state.setupVibration,
                  onToggle: state.toggleSetupVibration,
                ),

                const Divider(height: 1, color: AppColors.surfaceMuted),

                // Auto-pause is not implemented yet.
                Opacity(
                  opacity: 0.55,
                  child: IgnorePointer(
                    child: _OptionRow(
                      icon: Icons.pause_rounded,
                      title: 'Auto-pause',
                      subtitle: 'Not available yet',
                      value: false,
                      onToggle: state.toggleSetupAutoPause,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // GPS information
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 3),
            child: Row(
              children: [
                Icon(
                  Icons.gps_fixed_rounded,
                  color: AppColors.slate500,
                  size: 16,
                ),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'GPS will be checked when '
                    'your workout starts.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.slate500),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Start workout
          StrideButton(
            onPressed: onStartCountdown,
            pulseShadow: true,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.play_arrow_rounded, size: 22),

                SizedBox(width: 8),

                Text('Start Session'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Target adjustment button
class _StepperButton extends StatelessWidget {
  const _StepperButton({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          color: AppColors.surfaceMuted,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 22, color: AppColors.slate600),
      ),
    );
  }
}

// Coaching setting row
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onToggle,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.slate500),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),

                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.slate400,
                  ),
                ),
              ],
            ),
          ),

          StrideToggle(value: value, onChanged: onToggle),
        ],
      ),
    );
  }
}
