import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../algorithms/workout_analytics.dart';
import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/recorded_route.dart';
import '../widgets/stride_widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, required this.onOpenSummary});

  final ValueChanged<String> onOpenSummary;

  void _showExportDialog(BuildContext context, StrideState state) {
    final json = state.exportDataJson();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export Progress'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              json,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: json));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Workout history copied to clipboard'),
                ),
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

  void _showAllBadges(BuildContext context, List<BadgeItem> badges) {
    final colors = context.colors;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'All Milestones & Badges',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 14),
              ...badges.map(
                (b) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colors.isDark
                          ? b.color.withValues(alpha: 0.18)
                          : b.softColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(b.icon, color: b.color),
                  ),
                  title: Text(
                    b.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(b.subtitle),
                  trailing: Icon(
                    b.unlocked
                        ? Icons.check_circle_rounded
                        : Icons.lock_outline_rounded,
                    color: b.unlocked ? AppColors.primary : colors.border,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final colors = context.colors;
    final isProgressTab = state.progressSubTab == 0;
    final analytics = state.analytics;
    final sessions = analytics.forRange(state.progressRange);
    final buckets = analytics.buckets(state.progressRange);
    final averagePace = WorkoutAnalytics.averagePace(sessions);
    final totalDistance = WorkoutAnalytics.totalDistance(sessions);
    final totalSeconds = WorkoutAnalytics.totalSeconds(sessions);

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
                  const EyebrowText('YOUR JOURNEY'),
                  const SizedBox(height: 4),
                  Text(
                    'Progress',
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
                icon: Icons.download_rounded,
                onTap: () => _showExportDialog(context, state),
                tooltip: 'Export data',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 42,
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                _TopTabButton(
                  label: 'Progress',
                  active: isProgressTab,
                  onTap: () => state.setProgressSubTab(0),
                ),
                _TopTabButton(
                  label: 'History',
                  active: !isProgressTab,
                  onTap: () => state.setProgressSubTab(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          StrideSegmented<ProgressRange>(
            options: ProgressRange.values,
            value: state.progressRange,
            labelBuilder: (r) => r.label,
            onChanged: state.setProgressRange,
          ),
          const SizedBox(height: 13),
          if (isProgressTab) ...[
            _AnalyticsCard(
              title: 'AVERAGE PACE',
              value: averagePace == null
                  ? '--:--'
                  : '${state.formatPace(averagePace, colon: true)} ${state.settings.distanceUnit.paceLabel}',
              description: averagePace == null
                  ? 'No reliable pace data in this period.'
                  : sessions.any((s) => s.isDemo)
                  ? 'Includes demo data. Higher bars mean slower pace.'
                  : 'Good GPS sessions only. Higher bars mean slower pace.',
              buckets: buckets,
              values: buckets
                  .map((b) => b.averagePaceSecPerKm?.toDouble())
                  .toList(),
              labels: buckets
                  .map(
                    (b) => b.averagePaceSecPerKm == null
                        ? '—'
                        : state.formatPace(b.averagePaceSecPerKm, colon: true),
                  )
                  .toList(),
              tone: AppColors.blue,
            ),
            const SizedBox(height: 13),
            _AnalyticsCard(
              title: 'RECORDED DISTANCE',
              value: state.formatDistanceWithUnit(totalDistance, decimals: 2),
              description:
                  'Recorded distance may be incomplete if GPS was interrupted.',
              buckets: buckets,
              values: buckets.map((b) => b.distanceKm).toList(),
              labels: buckets
                  .map(
                    (b) => state.formatDistanceValue(b.distanceKm, decimals: 1),
                  )
                  .toList(),
              tone: AppColors.primary,
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Badges',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
                if (state.badges.isNotEmpty)
                  GestureDetector(
                    onTap: () => _showAllBadges(context, state.badges),
                    child: const Text(
                      'See all',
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
            if (state.badges.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.workspace_premium_outlined,
                      size: 30,
                      color: colors.inkSubtle,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No badges earned yet',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Complete your first workout to start unlocking milestones.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.inkSubtle,
                      ),
                    ),
                  ],
                ),
              )
            else
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.badges.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 9),
                  itemBuilder: (context, index) {
                    final b = state.badges[index];
                    return Container(
                      width: 112,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: colors.isDark
                                  ? b.color.withValues(alpha: 0.18)
                                  : b.softColor,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(b.icon, color: b.color, size: 22),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            b.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: colors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            b.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              color: b.unlocked
                                  ? (colors.isDark
                                      ? AppColors.primaryLight
                                      : AppColors.primaryDark)
                                  : colors.inkSubtle,
                              fontWeight: b.unlocked
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
              decoration: BoxDecoration(
                color: colors.heroStart,
                borderRadius: BorderRadius.circular(17),
                border: colors.isDark ? Border.all(color: colors.border) : null,
              ),
              child: Row(
                children: [
                  _HistorySummaryCell(
                    value: '${sessions.length}',
                    label: 'Sessions',
                  ),
                  const _DarkDivider(),
                  _HistorySummaryCell(
                    value: state.formatDistanceValue(
                      totalDistance,
                      decimals: 1,
                    ),
                    label: state.settings.distanceUnit.label,
                  ),
                  const _DarkDivider(),
                  _HistorySummaryCell(
                    value: _formatTotalHours(totalSeconds),
                    label: 'Total time',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            if (sessions.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.directions_run_rounded,
                      size: 34,
                      color: colors.inkSubtle,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No sessions in this period',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Choose another range or record a workout.',
                      style: TextStyle(fontSize: 12, color: colors.inkSubtle),
                    ),
                  ],
                ),
              )
            else
              ...sessions.map(
                (s) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: GestureDetector(
                    onTap: () => onOpenSummary(s.id),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        children: [
                          if (s.isDemo)
                            MiniRouteThumb(
                              width: 58,
                              height: 58,
                              variant: s.routeVariant,
                            )
                          else
                            RecordedRoute(
                              width: 58,
                              height: 58,
                              borderRadius: 11,
                              compact: true,
                              segments: s.routeSegments,
                            ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${s.shortDateLabel}${s.isDemo ? ' · DEMO' : ''}',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  s.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: colors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${state.formatDistanceWithUnit(s.distanceKm, decimals: 1)} · ${StrideState.formatDuration(s.activeDurationSeconds ?? s.durationSeconds)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.inkSubtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          RichText(
                            text: TextSpan(
                              text: state.formatPace(
                                s.avgPaceSecPerKm,
                                colon: true,
                              ),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: colors.ink,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      '/${state.settings.distanceUnit.shortUnit}',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: colors.inkSubtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _formatTotalHours(int totalSec) {
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    return '${h}h ${m}m';
  }
}

class _TopTabButton extends StatelessWidget {
  const _TopTabButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: active ? context.colors.ink : context.colors.inkSubtle,
            ),
          ),
        ),
      ),
    );
  }
}

/// A zero-based bar chart with real date buckets and numeric labels.
/// Missing pace data is shown as a dash, not a zero or interpolated value.
class _AnalyticsCard extends StatelessWidget {
  const _AnalyticsCard({
    required this.title,
    required this.value,
    required this.description,
    required this.buckets,
    required this.values,
    required this.labels,
    required this.tone,
  });
  final String title, value, description;
  final List<AnalyticsBucket> buckets;
  final List<double?> values;
  final List<String> labels;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final maximum = values.whereType<double>().fold<double>(
      0,
      (a, b) => math.max(a, b),
    );
    final small = TextStyle(fontSize: 10, color: colors.inkMuted);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: colors.inkMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(description, style: small),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < buckets.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 18,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(labels[i], style: small),
                          ),
                        ),
                        SizedBox(
                          height: 74,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: 19,
                              height: maximum <= 0 || values[i] == null
                                  ? 0
                                  : 74 * (values[i]! / maximum),
                              decoration: BoxDecoration(
                                color: tone,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(buckets[i].label, style: small),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Dates show the start of each period (day/month).',
            style: small,
          ),
        ],
      ),
    );
  }
}

class _HistorySummaryCell extends StatelessWidget {
  const _HistorySummaryCell({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: AppColors.slate400),
          ),
        ],
      ),
    );
  }
}

class _DarkDivider extends StatelessWidget {
  const _DarkDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 32, color: AppColors.slate700);
  }
}
