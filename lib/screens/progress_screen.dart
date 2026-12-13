import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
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
                const SnackBar(content: Text('Workout history copied to clipboard')),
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
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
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
              const Text(
                'All Milestones & Badges',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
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
                      color: b.softColor,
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
                    color: b.unlocked ? AppColors.primary : AppColors.slate300,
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
    final state = StrideScope.of(context);
    final isProgressTab = state.progressSubTab == 0;
    final sessions = state.sessions;

    final rangeBars = switch (state.progressRange) {
      ProgressRange.week => [0.44, 0.61, 0.53, 0.76, 0.68, 0.94, 0.56],
      ProgressRange.month => [0.50, 0.68, 0.62, 0.84, 0.72, 0.96, 0.66],
      ProgressRange.all => [0.38, 0.52, 0.64, 0.70, 0.82, 0.91, 0.78],
    };

    final pacePoints = switch (state.progressRange) {
      ProgressRange.week => [0.76, 0.68, 0.72, 0.52, 0.58, 0.34, 0.24],
      ProgressRange.month => [0.82, 0.71, 0.74, 0.49, 0.55, 0.31, 0.20],
      ProgressRange.all => [0.90, 0.80, 0.71, 0.60, 0.48, 0.36, 0.22],
    };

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
                  EyebrowText('YOUR JOURNEY'),
                  SizedBox(height: 4),
                  Text(
                    'Progress',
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
                icon: Icons.download_rounded,
                onTap: () => _showExportDialog(context, state),
                tooltip: 'Export data',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 42,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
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
          if (isProgressTab) ...[
            StrideSegmented<ProgressRange>(
              options: ProgressRange.values,
              value: state.progressRange,
              labelBuilder: (r) => r.label,
              onChanged: state.setProgressRange,
            ),
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'AVERAGE PACE',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.slate400,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          RichText(
                            text: TextSpan(
                              text: state.formatPace(
                                state.weeklyAvgPaceSecPerKm,
                              ),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      '/${state.settings.distanceUnit.shortUnit}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slate400,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Text(
                          '↓ 4.2%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 125,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _PaceLinePainter(pacePoints),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('1 Jun', style: _axisStyle),
                      Text('8', style: _axisStyle),
                      Text('15', style: _axisStyle),
                      Text('22', style: _axisStyle),
                      Text('Today', style: _axisStyle),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'WEEKLY DISTANCE',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.slate400,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          RichText(
                            text: TextSpan(
                              text: state.formatDistanceValue(
                                math.max(18.4, state.totalDistanceKm),
                                decimals: 1,
                              ),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      ' ${state.settings.distanceUnit.shortUnit}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slate400,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '+${state.formatDistanceWithUnit(2.8, decimals: 1)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 102,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(7, (i) {
                        const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                        final current = i == 5;
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              width: 18,
                              height: 78 * rangeBars[i],
                              decoration: BoxDecoration(
                                color: current
                                    ? AppColors.primary
                                    : AppColors.primaryBorderLight,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                  bottom: Radius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(days[i], style: _axisStyle),
                          ],
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Badges',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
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
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: b.softColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(b.icon, color: b.color, size: 22),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          b.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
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
                                ? AppColors.primaryDark
                                : AppColors.slate400,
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
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(17),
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
                      state.totalDistanceKm,
                      decimals: 1,
                    ),
                    label: state.settings.distanceUnit.label,
                  ),
                  const _DarkDivider(),
                  _HistorySummaryCell(
                    value: _formatTotalHours(state.totalDurationSeconds),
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.directions_run_rounded,
                      size: 34,
                      color: AppColors.slate300,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No sessions recorded yet',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Tap Record to log your first workout.',
                      style: TextStyle(fontSize: 12, color: AppColors.slate400),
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
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          MiniRouteThumb(
                            width: 58,
                            height: 58,
                            variant: s.routeVariant,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.shortDateLabel,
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
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${state.formatDistanceWithUnit(s.distanceKm, decimals: 1)} · ${StrideState.formatDuration(s.durationSeconds)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slate400,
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
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      '/${state.settings.distanceUnit.shortUnit}',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: AppColors.slate400,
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

  static const _axisStyle = TextStyle(
    fontSize: 10,
    color: AppColors.slate400,
    fontWeight: FontWeight.w500,
  );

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
              color: active ? AppColors.navy : AppColors.slate400,
            ),
          ),
        ),
      ),
    );
  }
}

class _PaceLinePainter extends CustomPainter {
  _PaceLinePainter(this.normalizedPoints);
  final List<double> normalizedPoints;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.surfaceMuted
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = 16 + (size.height - 26) * (i / 3);
      canvas.drawLine(Offset(10, y), Offset(size.width - 10, y), gridPaint);
    }

    final pts = <Offset>[];
    final count = normalizedPoints.length;
    for (var i = 0; i < count; i++) {
      final x = 14 + (size.width - 28) * (i / (count - 1));
      final y = 16 + (size.height - 28) * normalizedPoints[i];
      pts.add(Offset(x, y));
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      line.lineTo(pts[i].dx, pts[i].dy);
    }

    final area = Path.from(line)
      ..lineTo(pts.last.dx, size.height - 10)
      ..lineTo(pts.first.dx, size.height - 10)
      ..close();

    canvas.drawPath(
      area,
      Paint()..color = AppColors.primary.withValues(alpha: 0.08),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < pts.length; i++) {
      final isLast = i == pts.length - 1;
      final r = isLast ? 5.0 : 3.2;
      canvas.drawCircle(pts[i], r, Paint()..color = AppColors.primary);
      canvas.drawCircle(
        pts[i],
        r,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PaceLinePainter oldDelegate) =>
      oldDelegate.normalizedPoints != normalizedPoints;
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
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.slate400,
            ),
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
