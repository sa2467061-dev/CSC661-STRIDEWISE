import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' hide ActivityType;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../algorithms/auto_pause_engine.dart';
import '../algorithms/motion_metrics.dart';
import '../algorithms/pace_coaching_engine.dart';
import '../models/stride_models.dart';
import '../models/training_recommendation.dart';
import '../models/workout_tracking_snapshot.dart';
import '../services/acceleration_source.dart';
import '../services/coaching_service.dart';
import '../services/location_service.dart';
import '../services/motion_service.dart';
import '../services/workout_tracking_service.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/recorded_route.dart';
import '../widgets/stride_widgets.dart';

class ActiveScreen extends StatefulWidget {
  const ActiveScreen({
    super.key,
    required this.onFinish,
    required this.onDiscard,
    this.locationService,
    this.trackingService,
    this.motionSource,
    this.accelerationSource,
    this.autoPauseClock,
    this.sensorWallClock,
  });

  final VoidCallback onFinish;
  final VoidCallback onDiscard;

  // Optional dependency injection for testing.
  final LocationService? locationService;

  final WorkoutTrackingService? trackingService;
  final MotionSource? motionSource;
  final AccelerationSource? accelerationSource;
  final Duration Function()? autoPauseClock;
  final DateTime Function()? sensorWallClock;

  @override
  State<ActiveScreen> createState() => _ActiveScreenState();
}

class _ActiveScreenState extends State<ActiveScreen>
    with WidgetsBindingObserver {
  Timer? _timer;
  final _autoPauseEngine = AutoPauseEngine();
  final _sensorClock = Stopwatch();
  StreamSubscription<AccelerationReading>? _accelerationSubscription;
  late final bool _autoPauseEnabled;
  bool _autoPaused = false;
  bool _foreground = true;
  bool _waitingForForeground = false;
  bool _streamHasFix = false;
  bool _motionStartRequested = false;
  DateTime? _lastAutoGpsTimestamp;
  DateTime? _lastAccelerationTimestamp;

  Duration get _sensorNow =>
      widget.autoPauseClock?.call() ?? _sensorClock.elapsed;
  DateTime get _sensorWallNow =>
      widget.sensorWallClock?.call() ?? DateTime.now();

  StreamSubscription<Position>? _positionSubscription;

  late final LocationService _locationService;

  late final WorkoutTrackingService _trackingService;
  late final MotionService _motionService;

  late final TrainingRecommendation? _plannedWorkout;

  bool _sheetOpen = false;

  bool _sessionEnded = false;

  String _gpsMessage = 'Acquiring GPS...';

  late bool _voice;

  late bool _vibrate;

  late ActivityType _activity;

  late TargetType _targetType;

  late double _targetValue;

  late final DistanceUnit _targetUnit;

  String? _coachToast;

  Timer? _toastTimer;

  late final CoachingService _coachingService;

  late final PaceCoachingEngine _coachingEngine;

  bool _coachingWasReliable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _sensorClock.start();

    _locationService = widget.locationService ?? LocationService();

    _trackingService = widget.trackingService ?? WorkoutTrackingService();
    _motionService = MotionService(
      source: widget.motionSource ?? AndroidMotionSource(),
    );

    final state = context.read<StrideState>();

    _autoPauseEnabled = state.setupAutoPause;
    _voice = state.setupVoice;

    _vibrate = state.setupVibration;

    _activity = state.setupActivity;

    _targetType = state.setupTargetType;

    _targetValue = state.setupTargetValue;

    _targetUnit = state.settings.distanceUnit;

    // Read the actual recommendation applied
    // through the Setup Screen.
    _plannedWorkout = state.setupRecommendation;

    _coachingService = CoachingService();

    _coachingEngine = PaceCoachingEngine(
      alertFrequency: state.settings.alertFrequency,
    );

    unawaited(
      _coachingService.configure(
        voiceEnabled: _voice,
        volume: state.settings.voiceVolume,
      ),
    );

    _trackingService.start();

    // Refresh UI without artificially increasing
    // the actual workout duration.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _sessionEnded) {
        return;
      }

      if (_trackingService.state != TrackingState.recording && !_autoPaused) {
        return;
      }

      _evaluateAutoPause();

      // Refresh elapsed time and metrics.
      setState(() {});

      if (_trackingService.state == TrackingState.recording) {
        _maybeStartMotion();
        _evaluateCoaching();
      }
    });

    _beginGpsTracking();
  }

  // Live workout metrics
  int get _elapsedSeconds => _trackingService.elapsedActiveSeconds;

  double get _distanceKm => _trackingService.distanceMeters / 1000;

  int? get _currentPaceSecPerKm => _trackingService.currentPace;

  int? get _avgPaceSecPerKm => _trackingService.averagePace;

  // Android location foreground services must begin in the foreground.
  // If the screen is locked during permission or initial fix acquisition,
  // wait for the app to be visible and obtain a fresh initial fix again.
  bool _deferGpsStartIfNeeded() {
    if (!_locationService.requiresForegroundStart || _foreground) {
      return false;
    }
    _waitingForForeground = true;
    setState(() {
      _gpsMessage = 'Return to app to start GPS';
    });
    return true;
  }

  void _maybeStartMotion() {
    if (_sessionEnded ||
        _motionStartRequested ||
        _trackingService.state != TrackingState.recording) {
      return;
    }
    // On Android, wait for the location foreground service to deliver a
    // position before opening the Physical Activity permission dialog.
    if (_locationService.requiresForegroundStart &&
        (!_foreground || !_streamHasFix)) {
      return;
    }
    _motionStartRequested = true;
    unawaited(_motionService.start());
  }

  // GPS setup and location tracking
  Future<void> _beginGpsTracking() async {
    if (!mounted ||
        _sessionEnded ||
        _trackingService.state != TrackingState.acquiringGps) {
      return;
    }
    if (_deferGpsStartIfNeeded()) return;
    try {
      final serviceEnabled = await _locationService.ensureServiceEnabled();

      if (!mounted || _sessionEnded) return;

      if (!serviceEnabled) {
        setState(() {
          _gpsMessage = 'Location services are off';

          _trackingService.error();
        });

        return;
      }

      var permission = await _locationService.checkPermission();

      if (!mounted || _sessionEnded) return;

      if (_deferGpsStartIfNeeded()) return;
      if (permission == LocationPermission.denied) {
        permission = await _locationService.requestPermission();
      }

      if (!mounted || _sessionEnded) return;

      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        setState(() {
          _gpsMessage = permission == LocationPermission.deniedForever
              ? 'Allow location in Settings'
              : 'Location permission denied';

          _trackingService.error();
        });

        return;
      }

      if (_deferGpsStartIfNeeded()) return;

      // Obtain an accurate initial GPS fix.
      final initialFix = await _locationService.getInitialFix();

      if (!mounted || _sessionEnded) return;
      if (_deferGpsStartIfNeeded()) return;

      if (initialFix == null) {
        setState(() {
          _gpsMessage = 'No accurate GPS fix';

          _trackingService.error();
        });

        return;
      }

      // Start active workout timer only after
      // receiving the initial GPS position.
      setState(() {
        _trackingService.recordingStarted();

        _trackingService.addPosition(initialFix);

        _gpsMessage = 'GPS ready';
      });

      // Subscribe without another async gap after checking app visibility.
      // Only this subscription owns the Android foreground service.
      _positionSubscription = _locationService.startPositionStream().listen(
        (position) {
          if (!mounted || _sessionEnded) return;

          if (_autoPaused) {
            _observeAutoPauseGps(position);
            return;
          }
          if (_trackingService.state != TrackingState.recording) {
            return;
          }

          setState(() {
            _trackingService.addPosition(position);

            _gpsMessage = switch (_trackingService.quality) {
              TrackingQuality.good => 'GPS recording',
              TrackingQuality.degraded => 'GPS accuracy reduced',
              TrackingQuality.poor => 'GPS unreliable',
              TrackingQuality.unknown => 'Acquiring GPS',
            };
          });

          if (_trackingService.quality == TrackingQuality.good) {
            _streamHasFix = true;
            _maybeStartMotion();
            _observeAutoPauseGps(position);
          } else {
            _autoPauseEngine.invalidateGps();
            _suspendCoaching();
          }
        },

        onError: (Object error) {
          if (!mounted || _sessionEnded) return;

          setState(() {
            _autoPauseEngine.invalidateGps();
            _trackingService.markSignalLost();

            _gpsMessage = 'GPS stream interrupted';
          });

          _suspendCoaching();
        },

        onDone: () {
          if (!mounted || _sessionEnded) return;

          setState(() {
            _autoPauseEngine.invalidateGps();
            _trackingService.markSignalLost();

            _gpsMessage = 'GPS stream closed';
          });

          _suspendCoaching();
        },
      );
      _startAcceleration();
      _maybeStartMotion();
    } catch (_) {
      if (!mounted || _sessionEnded) return;

      _cancelPositionStream();
      _stopAcceleration();
      unawaited(_motionService.close());
      setState(() {
        _gpsMessage = 'GPS unavailable';

        _trackingService.error();
      });

      _suspendCoaching();
    }
  }

  bool get _canObserveMotion =>
      _autoPauseEnabled &&
      _foreground &&
      !_sessionEnded &&
      !_sheetOpen &&
      (_autoPaused || _trackingService.state == TrackingState.recording);

  bool _freshTimestamp(DateTime stamp, Duration maximumAge) {
    final age = _sensorWallNow.difference(stamp);
    return age >= const Duration(milliseconds: -500) && age <= maximumAge;
  }

  void _observeAutoPauseGps(Position position) {
    if (!_canObserveMotion) return;
    final previous = _lastAutoGpsTimestamp;
    if (!_freshTimestamp(position.timestamp, AutoPauseEngine.gpsMaxAge) ||
        (previous != null && !position.timestamp.isAfter(previous)) ||
        !position.latitude.isFinite ||
        position.latitude.abs() > 90 ||
        !position.longitude.isFinite ||
        position.longitude.abs() > 180) {
      _autoPauseEngine.invalidateGps();
      return;
    }
    _lastAutoGpsTimestamp = position.timestamp;
    final age = _sensorWallNow.difference(position.timestamp);
    _autoPauseEngine.addGps(
      now: _sensorNow - (age.isNegative ? Duration.zero : age),
      speedMps: position.speed,
      speedAccuracyMps: position.speedAccuracy,
      horizontalAccuracyMeters: position.accuracy,
    );
  }

  void _startAcceleration() {
    if (!_autoPauseEnabled || _sessionEnded) return;
    try {
      final source = widget.accelerationSource ?? AndroidAccelerationSource();
      _accelerationSubscription = source.readings.listen(
        (sample) {
          if (!_canObserveMotion) return;
          final previous = _lastAccelerationTimestamp;
          if (!_freshTimestamp(sample.timestamp, const Duration(seconds: 1)) ||
              (previous != null && !sample.timestamp.isAfter(previous))) {
            _autoPauseEngine.invalidateAcceleration();
            return;
          }
          _lastAccelerationTimestamp = sample.timestamp;
          _autoPauseEngine.addAcceleration(_sensorNow, sample.magnitude);
        },
        onError: (Object error) => _autoPauseEngine.invalidateAcceleration(),
        onDone: _autoPauseEngine.invalidateAcceleration,
        cancelOnError: true,
      );
    } catch (_) {
      _autoPauseEngine.invalidateAcceleration();
    }
  }

  void _resetAutoPauseEvidence() {
    _autoPauseEngine.reset();
    _lastAutoGpsTimestamp = null;
    _lastAccelerationTimestamp = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _resetAutoPauseEvidence();
    // Keep an already-started GPS stream and active timer running. Automatic
    // pause/resume remains foreground-only because accelerometer delivery is
    // not guaranteed when Android suspends the activity.
    if (!_foreground || !mounted || _sessionEnded) return;
    if (_waitingForForeground) {
      _waitingForForeground = false;
      unawaited(_beginGpsTracking());
    } else {
      _maybeStartMotion();
    }
  }

  void _evaluateAutoPause() {
    if (!_canObserveMotion) return;
    final recording = _trackingService.state == TrackingState.recording;
    if (recording && _trackingService.quality != TrackingQuality.good) {
      _autoPauseEngine.invalidateGps();
    }
    final decision = _autoPauseEngine.evaluate(
      now: _sensorNow,
      enabled: _autoPauseEnabled,
      recording: recording,
      autoPaused: _autoPaused,
      manualPaused: _sheetOpen,
      observedSteps: _motionService.observedSteps,
    );
    if (decision == AutoPauseDecision.pause) {
      _trackingService.pause();
      _motionService.pause();
      _stopCoaching();
      _autoPaused = true;
      _coachToast = null;
      _resetAutoPauseEvidence();
      if (_vibrate) {
        unawaited(HapticFeedback.lightImpact());
      }
    } else if (decision == AutoPauseDecision.resume) {
      _autoPaused = false;
      _trackingService.resume();
      _motionService.resume();
      _gpsMessage = 'Acquiring GPS';
      _resetAutoPauseEvidence();
      if (_vibrate) {
        unawaited(HapticFeedback.lightImpact());
      }
    }
  }

  void _stopAcceleration() {
    _resetAutoPauseEvidence();
    final subscription = _accelerationSubscription;
    _accelerationSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel().catchError((Object error) {}));
    }
  }

  /// Called by the one-second workout timer.
  void _evaluateCoaching() {
    if (!mounted || _sessionEnded) {
      return;
    }

    final elapsedSeconds = _elapsedSeconds;

    final gpsReliable = _trackingService.quality == TrackingQuality.good;

    final phase = _plannedWorkout?.phaseAt(elapsedSeconds);

    final phaseIndex = phase == null
        ? null
        : _plannedWorkout!.phases.indexOf(phase);

    final cue = _coachingEngine.evaluate(
      elapsedSeconds: elapsedSeconds,

      recording: _trackingService.state == TrackingState.recording,

      gpsReliable: gpsReliable,

      paceFresh: _trackingService.hasFreshPaceSample,

      distanceKm: _distanceKm,

      currentPaceSecPerKm: _currentPaceSecPerKm,

      targetPaceSecPerKm: phase?.targetPaceSecPerKm,

      phaseIndex: phaseIndex,

      phaseLabel: phase?.label,

      targetReached: _intervalInfo.$1 == 'TARGET REACHED',
    );

    if (!gpsReliable) {
      _suspendCoaching();
      return;
    }

    _coachingWasReliable = true;

    if (cue == null) {
      return;
    }

    _deliverCue(cue);
  }

  /// Format a progress update using actual
  /// distance and duration.
  String _progressMessage() {
    final distance = _targetUnit == DistanceUnit.kilometres
        ? _distanceKm
        : _distanceKm / 1.609344;

    final distanceUnit = _targetUnit == DistanceUnit.kilometres
        ? 'kilometres'
        : 'miles';

    final minutes = _elapsedSeconds ~/ 60;
    final seconds = _elapsedSeconds % 60;

    return 'Distance ${distance.toStringAsFixed(2)} '
        '$distanceUnit. '
        'Elapsed time $minutes minutes '
        'and $seconds seconds.';
  }

  void _deliverCue(CoachingCue cue) {
    if (!mounted ||
        _sessionEnded ||
        _trackingService.state != TrackingState.recording ||
        _trackingService.quality != TrackingQuality.good) {
      return;
    }

    final message = cue.kind == CoachingCueKind.progress
        ? _progressMessage()
        : cue.message;

    // Haptics work independently of voice, but only while visible.
    if (_vibrate && _foreground) {
      switch (cue.kind) {
        case CoachingCueKind.phase:
        case CoachingCueKind.targetReached:
          unawaited(HapticFeedback.heavyImpact());
          break;

        case CoachingCueKind.tooFast:
        case CoachingCueKind.tooSlow:
          unawaited(HapticFeedback.mediumImpact());
          break;

        case CoachingCueKind.progress:
          unawaited(HapticFeedback.lightImpact());
          break;
      }
    }

    if (_voice) {
      _showCue(message);

      unawaited(_coachingService.speak(message));
    }
  }

  // Visual fallback remains available if the
  // native speech engine is unavailable.
  void _showCue(String message) {
    if (!_voice || !mounted || _sessionEnded) {
      return;
    }

    _toastTimer?.cancel();

    setState(() {
      _coachToast = message;
    });

    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !_sessionEnded) {
        setState(() {
          _coachToast = null;
        });
      }
    });
  }

  /// Suspend coaching when GPS is unreliable.
  void _suspendCoaching() {
    _coachingEngine.interrupt();

    if (!_coachingWasReliable) {
      return;
    }

    _stopCoaching();

    if (mounted && !_sessionEnded) {
      setState(() {
        _coachToast = null;
      });
    }
  }

  /// Stop queued speech and reset any ongoing
  /// pace-deviation assessment.
  void _stopCoaching() {
    _coachingEngine.interrupt();

    _coachingWasReliable = false;

    _toastTimer?.cancel();

    unawaited(_coachingService.stop());
  }

  // Return the actual training phase from
  // the selected recommendation.
  TrainingPhase? get _activeTrainingPhase {
    return _plannedWorkout?.phaseAt(_elapsedSeconds);
  }

  /// Returns:
  /// Phase label,
  /// Remaining phase seconds,
  /// Legacy speed multiplier,
  /// Phase colour.
  (String, int, double, Color) get _intervalInfo {
    final phase = _activeTrainingPhase;

    final plan = _plannedWorkout;

    if (phase != null && plan != null) {
      final remaining = plan.secondsRemainingInPhase(_elapsedSeconds);

      final color = switch (phase.label) {
        'FAST' => AppColors.orangeLight,
        'RECOVERY' => AppColors.primaryLight,
        'WARM UP' => AppColors.blueLight,
        'COOL DOWN' => AppColors.blueLight,
        _ => AppColors.primary,
      };

      return (phase.label, remaining, 1.0, color);
    }

    if (_targetType == TargetType.time) {
      final totalSeconds = (_targetValue * 60).round();

      final remaining = totalSeconds - _elapsedSeconds;

      if (remaining <= 0) {
        return ('TARGET REACHED', 0, 1.0, AppColors.primaryLight);
      }

      return (
        plan?.isRecovery == true ? 'RECOVERY' : 'STEADY',
        remaining,
        1.0,
        AppColors.primary,
      );
    }

    // Distance-based workouts.
    if (_targetProgress >= 1.0) {
      return ('TARGET REACHED', 0, 1.0, AppColors.primaryLight);
    }

    return (
      plan?.isRecovery == true ? 'RECOVERY' : 'STEADY',
      0,
      1.0,
      AppColors.primary,
    );
  }

  // Actual target completion progress.
  double get _targetProgress {
    if (_targetValue <= 0 || !_targetValue.isFinite) {
      return 0;
    }

    if (_targetType == TargetType.time) {
      final totalSeconds = _targetValue * 60;

      return (_elapsedSeconds / totalSeconds).clamp(0.0, 1.0).toDouble();
    }

    final targetKm = _targetUnit == DistanceUnit.kilometres
        ? _targetValue
        : _targetValue * 1.609344;

    return (_distanceKm / targetKm).clamp(0.0, 1.0).toDouble();
  }

  // GPS status helpers
  String get _displayGpsMessage {
    if (_autoPaused) return 'Auto-paused';
    if (_trackingService.state == TrackingState.recording) {
      if (_trackingService.quality == TrackingQuality.poor) {
        return 'GPS signal weak';
      }

      if (_trackingService.quality == TrackingQuality.unknown) {
        return 'Acquiring GPS';
      }
    }

    if (_trackingService.state == TrackingState.paused) {
      return 'GPS paused';
    }

    return _gpsMessage;
  }

  Color get _gpsStatusColor {
    return switch (_trackingService.state) {
      TrackingState.error => Colors.red,

      TrackingState.acquiringGps => Colors.orange,

      TrackingState.recording => switch (_trackingService.quality) {
        TrackingQuality.good => AppColors.primary,
        TrackingQuality.degraded => Colors.orange,
        TrackingQuality.poor => Colors.red,
        TrackingQuality.unknown => Colors.grey,
      },

      _ => Colors.grey,
    };
  }

  // Pause workout
  Future<void> _openPauseSheet() async {
    if (_sheetOpen || _sessionEnded) return;

    // A workout cannot be paused before
    // the GPS recording has actually started.
    if (_trackingService.state == TrackingState.acquiringGps ||
        _trackingService.state == TrackingState.error ||
        _trackingService.state == TrackingState.idle) {
      _sheetOpen = true;

      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('GPS not ready'),

            content: const Text(
              'A reliable GPS connection is required '
              'before starting your workout. '
              'You can close this message or discard '
              'the session and try again.',
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text('Close'),
              ),

              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(true);
                },
                child: const Text('Discard'),
              ),
            ],
          );
        },
      );

      _sheetOpen = false;

      if (!mounted || _sessionEnded) return;

      if (shouldDiscard == true) {
        _discardSession();
      }

      return;
    }

    if (_trackingService.state != TrackingState.recording && !_autoPaused) {
      return;
    }

    // Taking ownership of an automatic pause disables auto-resume in the sheet.
    _autoPaused = false;
    _resetAutoPauseEvidence();
    _trackingService.pause();
    _motionService.pause();

    _stopCoaching();

    _toastTimer?.cancel();

    setState(() {
      _sheetOpen = true;

      _coachToast = null;
    });

    if (_vibrate) {
      HapticFeedback.lightImpact();
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final colors = sheetCtx.colors;
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),

          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),

                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: colors.softPrimary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pause_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),

                const SizedBox(height: 10),
                Text(
                  'Paused',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),

                const SizedBox(height: 10),
                Text(
                  'Active time',
                  style: TextStyle(fontSize: 12, color: colors.inkSubtle),
                ),

                const SizedBox(height: 2),

                Text(
                  StrideState.formatDuration(_elapsedSeconds),
                  style: TextStyle(
                    fontSize: 35,
                    fontWeight: FontWeight.w800,
                    color: colors.ink,
                  ),
                ),

                const SizedBox(height: 18),

                // Resume
                StrideButton(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_arrow_rounded, size: 22),

                      SizedBox(width: 6),

                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Resume'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Finish workout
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

                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Finish Session'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Discard workout
                GestureDetector(
                  onTap: () {
                    Navigator.of(sheetCtx).pop();

                    _discardSession();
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
          ),
        );
      },
    );

    // Resume only if the session has not been
    // finished or discarded.
    if (mounted && !_sessionEnded) {
      _trackingService.resume();
      _motionService.resume();
      _resetAutoPauseEvidence();

      setState(() {
        _sheetOpen = false;

        _gpsMessage = 'Acquiring GPS';
      });
    }
  }

  // Cancel exactly once, including when navigation disposes this screen.
  void _cancelPositionStream() {
    final subscription = _positionSubscription;
    _positionSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel().catchError((Object error) {}));
    }
  }

  // Finish and save the actual workout
  void _finishSession() {
    if (_sessionEnded) return;

    final trackingState = _trackingService.state;

    if (trackingState != TrackingState.recording &&
        trackingState != TrackingState.paused) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A GPS workout has not started yet.')),
      );

      return;
    }

    _sessionEnded = true;

    _stopAcceleration();
    unawaited(_motionService.close());
    _stopCoaching();

    _timer?.cancel();

    _toastTimer?.cancel();

    _cancelPositionStream();

    _trackingService.finish();

    if (_vibrate) {
      HapticFeedback.mediumImpact();
    }

    final state = context.read<StrideState>();

    state.finishActiveSession(
      elapsedSeconds: _trackingService.elapsedActiveSeconds,
      distanceKm: _trackingService.distanceMeters / 1000,
      activity: _activity,
      activeDurationSeconds: _trackingService.elapsedActiveSeconds,
      totalElapsedSeconds: _trackingService.elapsedTotalSeconds,
      routeSegments: _trackingService.routeSegments,
      trackingQuality: _trackingService.quality.name,
      splits: _trackingService.generateSplits(),
      targetType: _targetType,
      targetValue: _targetValue,
      targetDistanceUnit: _targetUnit,
      plannedFastPaceSecPerKm: _plannedWorkout?.fastPaceSecPerKm,
      observedSteps: _motionService.observedSteps,
    );

    widget.onFinish();
  }

  // Discard without saving
  void _discardSession() {
    if (_sessionEnded) return;

    _sessionEnded = true;

    _stopAcceleration();
    unawaited(_motionService.close());
    _stopCoaching();

    _timer?.cancel();

    _toastTimer?.cancel();

    _cancelPositionStream();

    _trackingService.discard();

    widget.onDiscard();
  }

  // Cleanup resources
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sensorClock.stop();
    _sessionEnded = true;

    _stopAcceleration();
    unawaited(_motionService.close());
    _stopCoaching();

    _timer?.cancel();

    _toastTimer?.cancel();

    _cancelPositionStream();

    _locationService.stop();

    if (_trackingService.state != TrackingState.finished) {
      _trackingService.discard();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<StrideState>();

    final steps = _motionService.observedSteps;
    final cadence = MotionMetrics.averageCadence(
      steps: steps,
      activeSeconds: _elapsedSeconds,
    );
    final calories = MotionMetrics.estimateCalories(
      met: _activity.met,
      weightKg: state.profile.weightKg.toDouble(),
      activeSeconds: _elapsedSeconds,
      distanceKm: _distanceKm,
    );
    final progress = _targetProgress;

    final pct = (progress * 100).round();

    final interval = _intervalInfo;

    final intervalColor = interval.$4;

    // Display target pace for the current
    // prescribed training phase.
    final phaseTargetPace = _activeTrainingPhase?.targetPaceSecPerKm;

    final remainingLabel = interval.$1 == 'TARGET REACHED'
        ? 'Target complete'
        : _targetType == TargetType.distance
        ? 'Distance target'
        : '${StrideState.formatDuration(interval.$2)} left';

    final leftLabel = phaseTargetPace == null
        ? remainingLabel
        : '$remainingLabel · '
              '${state.formatPace(phaseTargetPace, colon: true)} '
              '${state.settings.distanceUnit.paceLabel}';

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && mounted && !_sessionEnded && !_sheetOpen) {
          unawaited(_openPauseSheet());
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.navy,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 700 ||
                  constraints.maxWidth < 360 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.2;
              final metrics = Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Column(
                  mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                  children: [
                    // Current training phase
                    Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: intervalColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: intervalColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 18,
                            color: intervalColor,
                          ),

                          const SizedBox(width: 6),

                          Expanded(
                            flex: 2,
                            child: Text(
                              _autoPaused ? 'AUTO-PAUSED' : interval.$1,
                              softWrap: true,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: intervalColor,
                              ),
                            ),
                          ),

                          const SizedBox(width: 8),

                          Expanded(
                            flex: 3,
                            child: Text(
                              leftLabel,
                              textAlign: TextAlign.right,
                              softWrap: true,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: intervalColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (compact) const SizedBox(height: 16) else const Spacer(),

                    // Workout duration
                    const Text(
                      'ACTIVE TIME',
                      style: TextStyle(
                        color: AppColors.slate500,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),

                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                      StrideState.formatDuration(_elapsedSeconds),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 58,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -2.5,
                        height: 1.1,
                      ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Actual recorded metrics
                    Row(
                      children: [
                        _LiveMetric(
                          value: state.formatDistanceValue(_distanceKm),
                          label:
                              'Distance '
                              '(${state.settings.distanceUnit.shortUnit})',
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

                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _LiveMetric(
                          value: steps?.toString() ?? '--',
                          label: 'Observed steps',
                        ),
                        const _MetricDivider(),
                        _LiveMetric(
                          value: cadence?.toString() ?? '--',
                          label: 'Avg spm (est.)',
                        ),
                        const _MetricDivider(),
                        _LiveMetric(
                          value: calories == null ? '--' : '~$calories',
                          label: 'Est. kcal',
                        ),
                      ],
                    ),
                    if (_motionService.unavailable)
                      const Text(
                        'Step sensor unavailable; recorded steps may be incomplete.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          color: AppColors.slate400,
                        ),
                      ),
                    if (compact) const SizedBox(height: 16) else const Spacer(),

                    // Workout controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        // Voice coaching
                        _ActiveControlButton(
                          icon: Icons.volume_up_rounded,
                          label: 'Voice',
                          enabled: _voice,
                          onTap: () {
                            setState(() {
                              _voice = !_voice;

                              if (!_voice) {
                                _coachToast = null;
                              }
                            });

                            if (!_voice) {
                              _toastTimer?.cancel();
                            }

                            unawaited(_coachingService.setEnabled(_voice));
                          },
                        ),

                        // Pause button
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
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _autoPaused
                                      ? Icons.more_horiz_rounded
                                      : Icons.pause_rounded,
                                  size: 32,
                                  color: AppColors.navy,
                                ),

                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                  _autoPaused ? 'Options' : 'Pause',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Haptic feedback
                        _ActiveControlButton(
                          icon: Icons.vibration_rounded,
                          label: 'Haptics',
                          enabled: _vibrate,
                          onTap: () {
                            setState(() {
                              _vibrate = !_vibrate;
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
              final content = Column(
                mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  // Progress indicator
                  SizedBox(
                    height: 4,
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: AppColors.navyMid,
                      valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),

                  // Responsive target and GPS status.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            '$pct% OF TARGET',
                            softWrap: true,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: AppColors.slate400,
                            ),
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          flex: 3,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  _displayGpsMessage,
                                  textAlign: TextAlign.right,
                                  softWrap: true,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: AppColors.slate400,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 6),

                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _gpsStatusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Actual recorded GPS route.
                  Stack(
                    children: [
                      RecordedRoute(
                        height: 185,
                        borderRadius: 0,
                        segments: _trackingService.routeSegments,
                        live: true,
                      ),

                      if (_coachToast != null)
                        Positioned(
                          top: 12,
                          left: 12,
                          right: 12,
                          child: Align(
                            alignment: Alignment.topRight,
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

                                  Flexible(
                                    child: Text(
                                      _coachToast!,
                                      softWrap: true,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),

                  if (compact) metrics else Expanded(child: metrics),
                ],
              );
              return compact ? SingleChildScrollView(child: content) : content;
            },
          ),
        ),
      ),
    );
  }
}

// Live metric display
class _LiveMetric extends StatelessWidget {
  const _LiveMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 3),

          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.slate400, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

// Metric divider
class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 34, color: AppColors.slate700);
  }
}

// Voice and vibration control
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
