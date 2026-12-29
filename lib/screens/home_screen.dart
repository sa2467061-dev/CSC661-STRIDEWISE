import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/recorded_route.dart';
import '../widgets/stride_widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onStartSuggested,
    required this.onViewProgress,
    required this.onViewSummary,
    required this.onOpenSettings,
  });

  final VoidCallback onStartSuggested;
  final VoidCallback onViewProgress;
  final ValueChanged<String> onViewSummary;
  final VoidCallback onOpenSettings;

  String _formattedToday() {
    final now = DateTime.now();
    const weekdays = [
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    const months = [
      'JANUARY',
      'FEBRUARY',
      'MARCH',
      'APRIL',
      'MAY',
      'JUNE',
      'JULY',
      'AUGUST',
      'SEPTEMBER',
      'OCTOBER',
      'NOVEMBER',
      'DECEMBER',
    ];
    return '${weekdays[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final colors = context.colors;
    final nextSession = state.nextPlannedSession;
    final last = state.lastSession;
    final completed = state.completedSessionsThisWeek;
    final total = state.weeklyTargetSessions;
    final pct = (state.weeklyGoalRatio * 100).round();
    final remaining = (total - completed).clamp(0, total);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formattedToday(),
                      style: TextStyle(
                        color: colors.inkSubtle,
                        fontSize: 10,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Hi, ${state.profile.firstName}',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.9,
                        color: colors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: onOpenSettings,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.heroStart,
                        borderRadius: BorderRadius.circular(14),
                        border: colors.isDark
                            ? Border.all(color: colors.border)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        state.profile.initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.canvas, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                size: 17,
                color: AppColors.orange,
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: Text(
                  '${state.streakDays} day streak',
                  softWrap: true,
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Text(
                  state.streakDays > 0
                      ? 'Keep it going!'
                      : 'Start your streak today',
                  textAlign: TextAlign.right,
                  softWrap: true,
                  style: TextStyle(
                    color: colors.inkSubtle,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [colors.heroStart, colors.heroEnd],
              ),
              borderRadius: BorderRadius.circular(22),
              border: colors.isDark ? Border.all(color: colors.border) : null,
              boxShadow: colors.isDark
                  ? null
                  : [
                      BoxShadow(
                        color: AppColors.navy.withValues(alpha: 0.16),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                children: [
                  Positioned(
                    right: -95,
                    top: -75,
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          width: 42,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(19),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const EyebrowText('NEXT SESSION', light: true),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.15,
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                state.profile.goal.label.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: AppColors.primaryGlow,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Center(
                            child: ShoeMarkIcon(size: 25, color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 13),
                        Text(
                          nextSession.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: AppColors.slate300,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                nextSession.meta,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.slate300,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        if (!state.suggestedRecommendation.isRestDay)
                          StrideButton(
                            height: 50,
                            onPressed: onStartSuggested,
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.play_arrow_rounded, size: 21),
                                SizedBox(width: 6),
                                Text('Start Now'),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'This week',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              GestureDetector(
                onTap: onViewProgress,
                child: const Text(
                  'View progress',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.route_rounded,
                  value: state.formatDistanceValue(
                    state.weeklyDistanceKm,
                    decimals: 1,
                  ),
                  label: state.settings.distanceUnit.shortUnit,
                  tone: AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatCard(
                  icon: Icons.schedule_rounded,
                  value: '${state.weeklyMinutes}',
                  label: 'minutes',
                  tone: AppColors.blue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: StatCard(
                  icon: Icons.bolt_rounded,
                  value: (state.weeklyAvgPaceSecPerKm ?? 0) > 0
                      ? state.formatPace(state.weeklyAvgPaceSecPerKm)
                      : '--\'--"',
                  label: 'avg pace',
                  tone: AppColors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.borderSoft),
            ),
            child: Row(
              children: [
                ProgressRing(
                  progress: state.weeklyGoalRatio,
                  completed: completed,
                  total: total,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowText('WEEKLY GOAL'),
                      const SizedBox(height: 3),
                      Text(
                        total == 0
                            ? 'No weekly goal set'
                            : (remaining == 0
                                ? 'Weekly target reached!'
                                : '$remaining more to go'),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$pct% of your weekly session goal.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colors.inkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Last session',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
              if (last != null)
                GestureDetector(
                  onTap: () => onViewSummary(last.id),
                  child: const Text(
                    'Details',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (last == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.borderSoft),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.directions_run_rounded,
                      size: 22,
                      color: colors.inkSubtle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No sessions recorded yet',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Your completed workouts will appear here.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colors.inkSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            GestureDetector(
              onTap: () => onViewSummary(last.id),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.borderSoft),
                ),
                child: Row(
                  children: [
                    if (last.isDemo)
                      MiniRouteThumb(variant: last.routeVariant)
                    else
                      RecordedRoute(
                        width: 70,
                        height: 60,
                        borderRadius: 11,
                        compact: true,
                        segments: last.routeSegments,
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            last.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${last.shortDateLabel}${last.isDemo ? ' · DEMO' : ''} · ${state.formatDistanceWithUnit(last.distanceKm, decimals: 1)} · ${StrideState.formatDuration(last.activeDurationSeconds ?? last.durationSeconds)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: colors.inkSubtle,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${state.formatPace(last.avgPaceSecPerKm)} /${state.settings.distanceUnit.shortUnit}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.inkSubtle,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
