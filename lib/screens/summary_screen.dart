import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/recorded_route.dart';
import '../widgets/stride_widgets.dart';

class SummaryScreen extends StatelessWidget {
  const SummaryScreen({
    super.key,
    required this.onBack,
    required this.onSeeNextPlan,
  });

  final VoidCallback onBack;
  final VoidCallback onSeeNextPlan;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();
    final colors = context.colors;
    final session = state.selectedSummarySession;

    if (session == null) {
      return Scaffold(
        backgroundColor: colors.canvas,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('No session data available yet.'),
                const SizedBox(height: 12),
                SizedBox(
                  width: 180,
                  child: StrideButton(
                    onPressed: onBack,
                    child: const Text('Back Home'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final stats = [
      (
        'Distance',
        state.formatDistanceWithUnit(session.distanceKm, decimals: 2),
      ),
      ('Active time', StrideState.formatDuration(
        session.activeDurationSeconds ?? session.durationSeconds,
      )),
      ('Avg pace', state.formatPace(session.avgPaceSecPerKm)),
      (
        'Target',
        session.completionRatio == null
            ? 'Not set'
            : '${(session.completionRatio! * 100).round()}%',
      ),
      ('Tracking', session.trackingQuality),
      ('Observed steps', session.stepDataAvailable ? '${session.steps}' : '--'),
      (
        'Avg spm (est.)',
        session.stepDataAvailable &&
                (session.activeDurationSeconds ?? session.durationSeconds) > 0
            ? '${session.cadenceSpm}'
            : '--',
      ),
      ('Est. kcal', session.estimatedCalories ? '~${session.calories}' : '--'),
    ];

    return Scaffold(
      backgroundColor: colors.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StrideBackButton(onTap: onBack),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowText('SESSION COMPLETE'),
                        const SizedBox(height: 2),
                        Text(
                          'Great job!',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.0,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'A strong finish to ${session.title.toLowerCase()}.',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: colors.softOrange,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.orange,
                      size: 26,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (session.isDemo)
                RouteMap(
                  height: 220,
                  borderRadius: 18,
                  variant: session.routeVariant,
                  label: 'Demo route',
                )
              else
                RecordedRoute(
                  height: 220,
                  borderRadius: 18,
                  segments: session.routeSegments,
                ),
              const SizedBox(height: 13),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: colors.border),
                ),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: stats.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.65,
                  ),
                  itemBuilder: (context, index) {
                    final item = stats[index];
                    final isLastCol = (index + 1) % 3 == 0;
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        border: isLastCol
                            ? null
                            : Border(
                                right: BorderSide(color: colors.surfaceMuted),
                              ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item.$1,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: colors.inkSubtle,
                            ),
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: colors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              if ((session.totalElapsedSeconds ?? 0) >
                  (session.activeDurationSeconds ?? session.durationSeconds))
                Text(
                  'Total elapsed (including pauses): '
                  '${StrideState.formatDuration(session.totalElapsedSeconds!)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.slate500),
                ),
              const Text(
                'Steps may omit delayed sensor readings. Cadence uses observed steps over active time; calories are a fixed-MET estimate.',
                style: TextStyle(fontSize: 11, color: AppColors.slate500),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Splits',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                  Text(
                    '1 km splits',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 26,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 42,
                            child: Text(
                              'KM',
                              style: TextStyle(
                                fontSize: 10,
                                color: colors.inkSubtle,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 120,
                            child: Text(
                              'PACE (${state.settings.distanceUnit.paceLabel})',
                              style: TextStyle(
                                fontSize: 10,
                                color: colors.inkSubtle,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (session.splits.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          'No split data recorded',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.inkSubtle,
                          ),
                        ),
                      )
                    else
                      ...session.splits.asMap().entries.map((entry) {
                      final i = entry.key;
                      final split = entry.value;
                      final isLast = i == session.splits.length - 1;
                      return Container(
                        height: 38,
                        decoration: BoxDecoration(
                          border: isLast
                              ? null
                              : Border(
                                  bottom: BorderSide(
                                    color: colors.surfaceMuted,
                                  ),
                                ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 42,
                              child: Text(
                                split.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.inkMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 120,
                              child: Row(
                                children: [
                                  Text(
                                    state.formatPace(
                                      split.paceSecPerKm,
                                      colon: true,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.ink,
                                    ),
                                  ),
                                  if (split.isFastest) ...[
                                    const SizedBox(width: 5),
                                    const Flexible(
                                      child: Text(
                                        'FASTEST',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Expanded(
                              child: FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: split.relativeSpeed,
                                child: Container(
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: split.isFastest
                                        ? AppColors.orange
                                        : colors.primaryBorder,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.softPrimary,
                  borderRadius: BorderRadius.circular(17),
                  border: colors.isDark
                      ? Border.all(color: colors.primaryBorder)
                      : null,
                ),
                child: Column(
                  children: [
                    Text(
                      'How did it feel?',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Your feedback fine-tunes the next plan.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 13),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: SessionFeel.values.map((feel) {
                        final active = session.feel == feel;
                        final activeColor = colors.isDark
                            ? AppColors.primaryLight
                            : AppColors.primaryDeep;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: GestureDetector(
                            onTap: () => state.setSessionFeel(session.id, feel),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 82,
                              height: 62,
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: active
                                      ? AppColors.primary
                                      : colors.border,
                                  width: active ? 1.5 : 1,
                                ),
                                boxShadow: active && !colors.isDark
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary.withValues(
                                            alpha: 0.12,
                                          ),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    feel.face,
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: active
                                          ? activeColor
                                          : colors.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    feel.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: active
                                          ? activeColor
                                          : colors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              StrideButton(
                onPressed: onSeeNextPlan,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('See My Next Plan'),
                    SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded, size: 22),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
