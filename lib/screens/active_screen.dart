import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class ActiveScreen extends StatefulWidget {
  const ActiveScreen({
    super.key,
    required this.onFinish,
    required this.onDiscard,
  });

  final VoidCallback onFinish;
  final VoidCallback onDiscard;

  @override
  State<ActiveScreen> createState() => _ActiveScreenState();
}

class _ActiveScreenState extends State<ActiveScreen> {
  Timer? _timer;
  bool _paused = false;
  bool _sheetOpen = false;
  int _elapsedSeconds = 0;
  double _distanceKm = 0.0;
  late bool _voice;
  late bool _vibrate;
  late ActivityType _activity;
  late TargetType _targetType;
  late double _targetValue;
  String? _coachToast;
  Timer? _toastTimer;
  String _lastIntervalPhase = 'WARM UP';

  @override
  void initState() {
    super.initState();
    final state = StrideScope.read(context);
    _voice = state.setupVoice;
    _vibrate = state.setupVibration;
    _activity = state.setupActivity;
    _targetType = state.setupTargetType;
    _targetValue = state.setupTargetValue;

    _showCue('Session started — find a comfortable rhythm');
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused) return;
      setState(() {
        _elapsedSeconds += 1;
        final speedFactor = _intervalInfo.$3;
        final kmPerSec = (_activity.defaultSpeedKmh * speedFactor) / 3600.0;
        _distanceKm += kmPerSec;

        final currentPhase = _intervalInfo.$1;
        if (currentPhase != _lastIntervalPhase) {
          _lastIntervalPhase = currentPhase;
          if (_vibrate) HapticFeedback.heavyImpact();
          if (_voice) _showCue('Interval cue: $currentPhase');
        }
      });
    });
  }

  void _showCue(String message) {
    if (!_voice) return;
    _toastTimer?.cancel();
    setState(() => _coachToast = message);
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _coachToast = null);
    });
  }

  /// Returns (PhaseLabel, SecondsLeftInPhase, SpeedMultiplier, Color)
  (String, int, double, Color) get _intervalInfo {
    final cyclePos = _elapsedSeconds % 180; // 3-min repeating interval loop
    if (_elapsedSeconds < 60) {
      return ('WARM UP', 60 - _elapsedSeconds, 0.88, AppColors.blueLight);
    }
    if (cyclePos < 90) {
      return ('EASY', 90 - cyclePos, 0.96, AppColors.primary);
    }
    if (cyclePos < 150) {
      return ('FAST', 150 - cyclePos, 1.15, AppColors.orangeLight);
    }
    return ('RECOVER', 180 - cyclePos, 0.90, AppColors.primaryLight);
  }

  double get _targetProgress {
    if (_targetType == TargetType.time) {
      final totalSec = math.max(60, (_targetValue * 60).round());
      return (_elapsedSeconds / totalSec).clamp(0.02, 1.0);
    }
    final targetKm = StrideScope.read(context).settings.distanceUnit ==
            DistanceUnit.kilometres
        ? _targetValue
        : _targetValue / 0.621371;
    return (_distanceKm / math.max(0.2, targetKm)).clamp(0.02, 1.0);
  }

  int get _currentPaceSecPerKm {
    final speedKmh = _activity.defaultSpeedKmh * _intervalInfo.$3;
    return (3600 / speedKmh).round();
  }

  int get _avgPaceSecPerKm {
    if (_distanceKm < 0.02) return _currentPaceSecPerKm;
    return (_elapsedSeconds / _distanceKm).round().clamp(200, 900);
  }

  Future<void> _openPauseSheet() async {
    if (_sheetOpen) return;
    setState(() {
      _paused = true;
      _sheetOpen = true;
    });
    if (_vibrate) HapticFeedback.lightImpact();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: AppColors.slate300,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pause_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Paused',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Elapsed time',
                  style: TextStyle(fontSize: 12, color: AppColors.slate400),
                ),
                const SizedBox(height: 2),
                Text(
                  StrideState.formatDuration(_elapsedSeconds),
                  style: const TextStyle(
                    fontSize: 35,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 18),
                StrideButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_arrow_rounded, size: 22),
                      SizedBox(width: 6),
                      Text('Resume'),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                StrideButton(
                  variant: StrideButtonVariant.danger,
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    _finishSession();
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.flag_rounded, size: 20),
                      SizedBox(width: 6),
                      Text('Finish Session'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    widget.onDiscard();
                  },
                  child: const Text(
                    'Discard session',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.slate400,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (mounted) {
      setState(() {
        _paused = false;
        _sheetOpen = false;
      });
    }
  }

  void _finishSession() {
    _timer?.cancel();
    if (_vibrate) HapticFeedback.mediumImpact();
    // Ensure a meaningful minimum distance if user finishes immediately while testing
    final recordedDistance = _distanceKm < 0.25 ? 0.82 : _distanceKm;
    final recordedSeconds = _elapsedSeconds < 20 ? 310 : _elapsedSeconds;

    StrideScope.read(context).finishActiveSession(
      elapsedSeconds: recordedSeconds,
      distanceKm: recordedDistance,
      activity: _activity,
    );
    widget.onFinish();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _toastTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = StrideScope.of(context);
    final progress = _targetProgress;
    final pct = (progress * 100).round();
    final interval = _intervalInfo;
    final intervalColor = interval.$4;
    final leftLabel = StrideState.formatDuration(interval.$2);

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 4,
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: AppColors.navyMid,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$pct% OF TARGET',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: AppColors.slate400,
                    ),
                  ),
                  Row(
                    children: [
                      const Text(
                        'GPS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppColors.slate400,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 7,
                        height: 7,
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
                    ],
                  ),
                ],
              ),
            ),
            Stack(
              children: [
                RouteMap(
                  height: 245,
                  borderRadius: 0,
                  progress: progress,
                  label: '${_activity.label} · Live GPS',
                ),
                if (_coachToast != null)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navy.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.volume_up_rounded,
                            size: 13,
                            color: AppColors.primaryLight,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _coachToast!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Column(
                  children: [
                    Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      decoration: BoxDecoration(
                        color: intervalColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: intervalColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 18,
                                color: intervalColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                interval.$1,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: intervalColor,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '$leftLabel left',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: intervalColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const Text(
                      'ELAPSED TIME',
                      style: TextStyle(
                        color: AppColors.slate500,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    Text(
                      StrideState.formatDuration(_elapsedSeconds),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 58,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -2.5,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _LiveMetric(
                          value: state.formatDistanceValue(_distanceKm),
                          label:
                              'Distance (${state.settings.distanceUnit.shortUnit})',
                        ),
                        const _MetricDivider(),
                        _LiveMetric(
                          value: state.formatPace(_currentPaceSecPerKm),
                          label: 'Current pace',
                        ),
                        const _MetricDivider(),
                        _LiveMetric(
                          value: state.formatPace(_avgPaceSecPerKm),
                          label: 'Avg pace',
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _ActiveControlButton(
                          icon: Icons.volume_up_rounded,
                          label: 'Voice',
                          enabled: _voice,
                          onTap: () => setState(() => _voice = !_voice),
                        ),
                        GestureDetector(
                          onTap: _openPauseSheet,
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.10),
                                  spreadRadius: 6,
                                ),
                              ],
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.pause_rounded,
                                  size: 32,
                                  color: AppColors.navy,
                                ),
                                Text(
                                  'Pause',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _ActiveControlButton(
                          icon: Icons.vibration_rounded,
                          label: 'Haptics',
                          enabled: _vibrate,
                          onTap: () => setState(() => _vibrate = !_vibrate),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveMetric extends StatelessWidget {
  const _LiveMetric({required this.value, required this.label});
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
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.slate400,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 34, color: AppColors.slate700);
  }
}

class _ActiveControlButton extends StatelessWidget {
  const _ActiveControlButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? AppColors.primary : AppColors.slate500;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 56,
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
