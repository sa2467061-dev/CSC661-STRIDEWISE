import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({
    super.key,
    required this.onStartSession,
    required this.onChangeGoal,
  });

  final VoidCallback onStartSession;
  final VoidCallback onChangeGoal;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final colors = context.colors;
    final sessions = state.weekSessions;
    final doneCount = sessions
        .where((s) => s.status == PlanSessionStatus.done)
        .length;
    final workoutTotal = state.weeklyTargetSessions;
    final ratio = (doneCount / workoutTotal).clamp(0.0, 1.0).toDouble();
    final pct = (ratio * 100).round();
    final start = state.selectedWeekStart;
    final selectedDate = start.add(Duration(days: state.selectedDayIndex));
    final selectedRows = sessions
        .where((row) => row.date == selectedDate)
        .toList();
    final selectedText = selectedRows.isEmpty
        ? 'No workout recorded or planned'
        : selectedRows.length > 1
        ? '${selectedRows.length} recorded workouts'
        : selectedRows.single.title;
    final suggestions = sessions
        .where(
          (row) =>
              row.status == PlanSessionStatus.today ||
              row.status == PlanSessionStatus.upcoming,
        )
        .length;
    final isCurrentWeek = state.selectedWeekOffset == 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowText('YOUR TRAINING'),
                  const SizedBox(height: 4),
                  Text(
                    'Weekly Plan',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.9,
                      color: colors.ink,
                    ),
                  ),
                ],
              ),
              CircleIconButton(
                icon: Icons.calendar_today_rounded,
                onTap: () => state.setWeekOffset(-state.selectedWeekOffset),
                tooltip: 'Jump to current week',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _WeekNavBtn(
                icon: Icons.chevron_left_rounded,
                onTap: () => state.setWeekOffset(-1),
              ),
              Expanded(
                child: Text(
                  state.selectedWeekLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
              _WeekNavBtn(
                icon: Icons.chevron_right_rounded,
                onTap: () => state.setWeekOffset(1),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (i) {
              const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
              final active = state.selectedDayIndex == i;
              final date = start.add(Duration(days: i));
              final done = sessions.any(
                (row) =>
                    row.date == date && row.status == PlanSessionStatus.done,
              );
              final dateNum = date.day;
              return Expanded(
                child: GestureDetector(
                  onTap: () => state.selectDayIndex(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    height: 62,
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: AppColors.primary.withValues(
                                  alpha: 0.24,
                                ),
                                blurRadius: 15,
                                offset: const Offset(0, 7),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          letters[i],
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: active ? Colors.white : colors.inkSubtle,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$dateNum',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : colors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active
                                ? Colors.white
                                : (done
                                      ? AppColors.primary
                                      : colors.border),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Text(
            '${selectedDate.day}/${selectedDate.month}: $selectedText',
            style: TextStyle(fontSize: 12, color: colors.inkMuted),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 100,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$doneCount of $workoutTotal',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                        ),
                      ),
                      Text(
                        'weekly goal',
                        style: TextStyle(
                          fontSize: 10,
                          color: colors.inkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: colors.border,
                      valueColor: const AlwaysStoppedAnimation(
                        AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '$pct%',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  isCurrentWeek ? 'This week' : 'Selected week',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  isCurrentWeek
                      ? '$suggestions suggested'
                      : '$doneCount recorded',
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (isCurrentWeek)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Rolling suggestions, not fixed bookings. Future workouts are reassessed from your history. Only today’s suggestion can be started here.',
                style: TextStyle(fontSize: 11, color: colors.inkMuted),
              ),
            ),
          if (sessions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                state.selectedWeekOffset > 0
                    ? 'Future workouts are planned when the week arrives.'
                    : 'No recorded workouts this week.',
                style: TextStyle(color: colors.inkMuted),
              ),
            ),
          ...sessions.map((s) {
            final isToday = s.status == PlanSessionStatus.today;
            final isDaySelected = s.date == selectedDate;
            final badgeBg = switch (s.status) {
              PlanSessionStatus.done => colors.softPrimary,
              PlanSessionStatus.today => colors.softOrange,
              _ => colors.surfaceMuted,
            };
            final badgeFg = switch (s.status) {
              PlanSessionStatus.done =>
                colors.isDark ? AppColors.primaryLight : AppColors.primaryDark,
              PlanSessionStatus.today => AppColors.orange,
              _ => colors.inkMuted,
            };

            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: GestureDetector(
                onTap: () {
                  if (s.status == PlanSessionStatus.today &&
                      state.loadPlannedIntoSetup(s)) {
                    onStartSession();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: (isToday || isDaySelected)
                          ? AppColors.primary
                          : colors.border,
                      width: isDaySelected && !isToday ? 1.5 : 1,
                    ),
                    boxShadow: isToday && !colors.isDark
                        ? [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 5),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 43,
                        child: Column(
                          children: [
                            Text(
                              s.dayShort,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: colors.inkSubtle,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              s.dateNumber,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 3,
                        height: 44,
                        decoration: BoxDecoration(
                          color: s.accentColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: colors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              s.meta,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.inkSubtle,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (s.status == PlanSessionStatus.done) ...[
                                    Icon(
                                      Icons.check_rounded,
                                      size: 12,
                                      color: badgeFg,
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  Text(
                                    s.status == PlanSessionStatus.done
                                        ? 'Recorded'
                                        : s.status.label,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: badgeFg,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (state.settings.remindersEnabled &&
                          s.status != PlanSessionStatus.done &&
                          s.status != PlanSessionStatus.rest)
                        IconButton(
                          onPressed: () {
                            state.toggleSessionReminder(s.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  s.reminderEnabled ? 'Reminder muted' : 'Reminder enabled — check notification status in Settings',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          icon: Icon(
                            s.reminderEnabled
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            size: 20,
                            color: s.reminderEnabled
                                ? AppColors.primary
                                : AppColors.slate400,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 10),
          StrideButton(
            variant: StrideButtonVariant.outline,
            onPressed: onChangeGoal,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.track_changes_rounded, size: 19),
                SizedBox(width: 7),
                Text('Change Goal'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekNavBtn extends StatelessWidget {
  const _WeekNavBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: colors.border),
        ),
        child: Icon(icon, size: 20, color: colors.ink),
      ),
    );
  }
}
