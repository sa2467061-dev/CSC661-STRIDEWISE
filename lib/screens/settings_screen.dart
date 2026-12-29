import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onChangeGoal});

  final VoidCallback onChangeGoal;

  void _showEditProfileDialog(BuildContext context, StrideState state) {
    final nameCtrl = TextEditingController(text: state.profile.name);
    final weightCtrl = TextEditingController(
      text: state.profile.weightKg.toString(),
    );
    final heightCtrl = TextEditingController(
      text: state.profile.heightCm.toString(),
    );
    var level = state.profile.fitnessLevel;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Personal Information'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: weightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Weight (kg)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: heightCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Height (cm)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Fitness level',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                StrideChipGroup<FitnessLevel>(
                  options: FitnessLevel.values,
                  value: level,
                  labelBuilder: (f) => f.label,
                  onChanged: (f) => setModalState(() => level = f),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                state.updateProfile(
                  name: nameCtrl.text.trim(),
                  weightKg:
                      int.tryParse(weightCtrl.text.trim()) ??
                      state.profile.weightKg,
                  heightCm:
                      int.tryParse(heightCtrl.text.trim()) ??
                      state.profile.heightCm,
                  fitnessLevel: level,
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _pickAlertFrequency(BuildContext context, StrideState state) {
    const options = ['Every 0.5 km', 'Every 1 km', 'Every 2 km', 'Every 5 min'];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Alert Frequency',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            ...options.map(
              (opt) => ListTile(
                title: Text(opt),
                trailing: state.settings.alertFrequency == opt
                    ? const Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () {
                  state.setAlertFrequency(opt);
                  Navigator.of(ctx).pop();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showExportDialog(BuildContext context, StrideState state) {
    final json = state.exportDataJson();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export data as JSON'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'This export contains personal profile information and GPS '
                  'route coordinates. Copy only if you intend to share or '
                  'save them securely. Other apps may access clipboard data '
                  'where the operating system permits.',
                ),
                const SizedBox(height: 12),
                SelectableText(
                  json,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: json));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Data copied to clipboard')),
              );
            },
            child: const Text('Copy JSON'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteData(BuildContext context, StrideState state) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete workout history?'),
        content: const Text(
          'This clears workout history, streaks, accepted plans and session '
          'reminder preferences. Your profile and general settings are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              state.resetAllData();
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All session data cleared')),
              );
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showInfoDialog(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final settings = state.settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowText('MAKE IT YOURS'),
          const SizedBox(height: 4),
          const Text(
            'Settings',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.navy, AppColors.navyMid],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    state.profile.initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.profile.name.trim().isEmpty
                            ? 'Runner'
                            : state.profile.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${state.profile.goal.label} goal · ${state.profile.fitnessLevel.label}',
                        style: const TextStyle(
                          color: AppColors.slate400,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => _showEditProfileDialog(context, state),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _SectionGroup(
            title: 'PROFILE',
            children: [
              _SettingRow(
                icon: Icons.person_outline_rounded,
                title: 'Personal information',
                subtitle:
                    '${state.profile.ageRange} · ${state.profile.weightKg} kg · ${state.profile.heightCm} cm',
                onTap: () => _showEditProfileDialog(context, state),
              ),
              _SettingRow(
                icon: Icons.track_changes_rounded,
                title: 'Training goal',
                subtitle: state.profile.goal.label,
                isLast: true,
                onTap: onChangeGoal,
              ),
            ],
          ),
          _SectionGroup(
            title: 'COACHING',
            children: [
              _SettingRow(
                icon: Icons.volume_up_outlined,
                title: 'Voice coaching',
                trailing: StrideToggle(
                  value: settings.voiceEnabled,
                  onChanged: state.toggleSettingsVoice,
                ),
              ),
              if (settings.voiceEnabled)
                Container(
                  height: 44,
                  padding: const EdgeInsets.fromLTRB(46, 0, 14, 0),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: AppColors.surfaceMuted),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'Voice volume',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.slate500,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 6,
                            ),
                          ),
                          child: Slider(
                            value: settings.voiceVolume,
                            activeColor: AppColors.primary,
                            onChanged: state.setVoiceVolume,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              _SettingRow(
                icon: Icons.vibration_rounded,
                title: 'Vibration cues',
                trailing: StrideToggle(
                  value: settings.vibrationEnabled,
                  onChanged: state.toggleSettingsVibration,
                ),
              ),
              _SettingRow(
                icon: Icons.notifications_none_rounded,
                title: 'Alert frequency',
                subtitle: settings.alertFrequency,
                isLast: true,
                onTap: () => _pickAlertFrequency(context, state),
              ),
            ],
          ),
          _SectionGroup(
            title: 'UNITS',
            children: [
              _SettingRow(
                icon: Icons.route_rounded,
                title: 'Distance',
                trailing: Text(
                  settings.distanceUnit.label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.slate500,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  final next = settings.distanceUnit == DistanceUnit.kilometres
                      ? DistanceUnit.miles
                      : DistanceUnit.kilometres;
                  state.setDistanceUnit(next);
                },
              ),
              _SettingRow(
                icon: Icons.bolt_rounded,
                title: 'Pace',
                isLast: true,
                trailing: Text(
                  settings.distanceUnit.paceLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.slate500,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  final next = settings.distanceUnit == DistanceUnit.kilometres
                      ? DistanceUnit.miles
                      : DistanceUnit.kilometres;
                  state.setDistanceUnit(next);
                },
              ),
            ],
          ),
          _SectionGroup(
            title: 'REMINDERS',
            children: [
              _SettingRow(
                icon: Icons.notifications_none_rounded,
                title: 'Training reminders',
                isLast: !settings.remindersEnabled,
                trailing: StrideToggle(
                  value: settings.remindersEnabled,
                  onChanged: state.toggleReminders,
                ),
              ),
              if (settings.remindersEnabled)
                _SettingRow(
                  icon: Icons.schedule_rounded,
                  title: 'Preferred time',
                  trailing: Text(
                    settings.reminderTime.format(context),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: settings.reminderTime,
                    );
                    if (picked != null) {
                      state.setReminderTime(picked);
                    }
                  },
                ),
              if (settings.remindersEnabled)
                _SettingRow(
                  icon: Icons.notifications_active_outlined,
                  title: 'Notification status',
                  subtitle: state.reminderStatusLabel,
                  isLast: true,
                  onTap: () async {
                    await state.refreshReminders(requestPermission: true);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(state.reminderStatusLabel)),
                    );
                  },
                ),
            ],
          ),
          _SectionGroup(
            title: 'DATA & PRIVACY',
            children: [
              _SettingRow(
                icon: Icons.download_rounded,
                title: 'Export my data',
                subtitle: 'Copy JSON including location data',
                onTap: () => _showExportDialog(context, state),
              ),
              _SettingRow(
                icon: Icons.delete_outline_rounded,
                title: 'Delete workout history',
                danger: true,
                isLast: true,
                onTap: () => _confirmDeleteData(context, state),
              ),
            ],
          ),
          _SectionGroup(
            title: 'ABOUT',
            children: [
              _SettingRow(
                icon: Icons.info_outline_rounded,
                title: 'About StrideWise',
                subtitle: 'Version 0.1.0',
                onTap: () => _showInfoDialog(
                  context,
                  title: 'About StrideWise',
                  body: 'StrideWise helps walkers, joggers, and runners build consistency with adaptive plans, live session tracking, and clear progress metrics.',
                ),
              ),
              _SettingRow(
                icon: Icons.shield_outlined,
                title: 'Safety disclaimer',
                isLast: true,
                onTap: () => _showInfoDialog(
                  context,
                  title: 'Safety Disclaimer',
                  body: 'StrideWise provides general fitness guidance and is not a substitute for professional medical advice. Stop exercising if you feel dizzy or unwell.',
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'StrideWise provides general fitness guidance and is not a substitute for professional medical advice.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: AppColors.slate400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionGroup extends StatelessWidget {
  const _SectionGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 10.5,
                letterSpacing: 1.3,
                fontWeight: FontWeight.w800,
                color: AppColors.slate400,
              ),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderSoft),
              ),
              child: Column(children: children),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.danger = false,
    this.isLast = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool danger;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = danger ? AppColors.danger : AppColors.navy;
    final iconColor = danger ? AppColors.danger : AppColors.slate500;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          border: isLast
              ? null
              : const Border(bottom: BorderSide(color: AppColors.surfaceMuted)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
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
                      color: fg,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.slate400,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            trailing ??
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: AppColors.slate400,
                ),
          ],
        ),
      ),
    );
  }
}
