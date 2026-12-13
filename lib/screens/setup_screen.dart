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
        ? '${state.setupTargetValue.round().toString().padLeft(2, '0')}:00'
        : state.setupTargetValue.toStringAsFixed(1);
    final unitLabel = isTime
        ? 'minutes'
        : (state.settings.distanceUnit == DistanceUnit.kilometres
            ? 'kilometres'
            : 'miles');

    final suggested = state.nextPlannedSession;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                          '${suggested.title} · ${suggested.meta}',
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
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formattedTarget,
                      style: const TextStyle(
                        fontSize: 37,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        color: AppColors.navy,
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
                _StepperButton(
                  key: const ValueKey('target-plus'),
                  icon: Icons.add_rounded,
                  onTap: () => state.adjustSetupTarget(step),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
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
                _OptionRow(
                  icon: Icons.pause_rounded,
                  title: 'Auto-pause',
                  subtitle: 'Pause when you stop',
                  value: state.setupAutoPause,
                  onToggle: state.toggleSetupAutoPause,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.25),
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text.rich(
                          overflow: TextOverflow.ellipsis,
                          TextSpan(
                            text: 'GPS signal: ',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.slate500,
                            ),
                            children: [
                              TextSpan(
                                text: 'Strong',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Accuracy 4 m',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.slate400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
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
