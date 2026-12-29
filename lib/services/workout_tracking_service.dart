import 'package:geolocator/geolocator.dart' hide ActivityType;

import '../algorithms/gps_filter.dart';
import '../models/gps_sample.dart';
import '../models/stride_models.dart';
import '../models/workout_tracking_snapshot.dart';
import '../utils/pace_calculator.dart';

class TrackingStatus {
  const TrackingStatus({required this.state, required this.quality});

  final TrackingState state;
  final TrackingQuality quality;
}

class _DistanceSample {
  const _DistanceSample({
    required this.distanceMeters,
    required this.timestamp,
  });

  final double distanceMeters;
  final DateTime timestamp;
}

class WorkoutTrackingService {
  WorkoutTrackingService({
    GpsFilter? gpsFilter,
    Stopwatch? stopwatch,
    Stopwatch? totalStopwatch,
  }) : _gpsFilter = gpsFilter ?? GpsFilter(),
       _stopwatch = stopwatch ?? Stopwatch(),
       _totalStopwatch = totalStopwatch ?? Stopwatch();

  static const int paceWindowSeconds = 15;
  static const int minimumPaceWindowSeconds = 5;
  static const int staleGpsSeconds = 15;

  static const double minimumWindowDistance = 5;
  static const double splitDistanceMeters = 1000;

  final GpsFilter _gpsFilter;
  final Stopwatch _stopwatch;
  final Stopwatch _totalStopwatch;

  final List<List<GpsSample>> _routeSegments = [];
  final List<_DistanceSample> _paceSamples = [];
  final List<SplitRecord> _completedSplits = [];

  TrackingState _state = TrackingState.idle;
  TrackingQuality _quality = TrackingQuality.unknown;
  TrackingQuality _finalQuality = TrackingQuality.unknown;

  double _distanceMeters = 0;

  Duration? _lastAcceptedAt;

  Duration _fixWaitStartedAt = Duration.zero;
  bool _hadQualityIssue = false;
  bool _hasAcceptedSample = false;

  double _nextSplitBoundary = splitDistanceMeters;
  double _lastSplitDistance = 0;
  double _lastSplitTimeSeconds = 0;

  double? _previousDistanceMeters;
  double? _previousSampleTimeSeconds;

  TrackingState get state => _state;

  TrackingQuality get quality {
    if (_state == TrackingState.finished) {
      return _finalQuality;
    }

    if (_state == TrackingState.recording) {
      final referenceTime = _lastAcceptedAt ?? _fixWaitStartedAt;

      final age = _stopwatch.elapsed - referenceTime;

      if (age.inSeconds >= staleGpsSeconds) {
        return TrackingQuality.poor;
      }
    }

    return _quality;
  }

  double get distanceMeters => _distanceMeters;

  int get elapsedActiveSeconds => _stopwatch.elapsed.inSeconds;

  /// Time since recording started, including manual and automatic pauses.
  /// GPS acquisition time is excluded. Never report less than active time.
  int get elapsedTotalSeconds {
    final total = _totalStopwatch.elapsed.inSeconds;
    return total < elapsedActiveSeconds ? elapsedActiveSeconds : total;
  }

  double get _activeSeconds => _stopwatch.elapsedMicroseconds / 1000000.0;

  List<List<GpsSample>> get routeSegments {
    return List<List<GpsSample>>.unmodifiable(
      _routeSegments
          .where((segment) => segment.isNotEmpty)
          .map((segment) => List<GpsSample>.unmodifiable(segment)),
    );
  }

  void start() {
    if (_state == TrackingState.recording ||
        _state == TrackingState.paused ||
        _state == TrackingState.acquiringGps) {
      return;
    }

    _stopwatch.stop();
    _stopwatch.reset();
    _totalStopwatch.stop();
    _totalStopwatch.reset();

    _gpsFilter.reset();

    _routeSegments.clear();
    _paceSamples.clear();
    _completedSplits.clear();

    _distanceMeters = 0;

    _lastAcceptedAt = null;
    _hadQualityIssue = false;
    _hasAcceptedSample = false;

    _quality = TrackingQuality.unknown;
    _finalQuality = TrackingQuality.unknown;

    _nextSplitBoundary = splitDistanceMeters;
    _lastSplitDistance = 0;
    _lastSplitTimeSeconds = 0;

    _previousDistanceMeters = null;
    _previousSampleTimeSeconds = null;

    _state = TrackingState.acquiringGps;
  }

  void recordingStarted() {
    if (_state != TrackingState.acquiringGps) {
      return;
    }

    _stopwatch.reset();
    _stopwatch.start();
    _totalStopwatch.reset();
    _totalStopwatch.start();

    _fixWaitStartedAt = _stopwatch.elapsed;

    _state = TrackingState.recording;
  }

  void addPosition(Position position) {
    addGpsSample(
      GpsSample(
        latitude: position.latitude,
        longitude: position.longitude,
        timestamp: position.timestamp,
        horizontalAccuracyMeters: position.accuracy,
      ),
    );
  }

  void addGpsSample(GpsSample sample) {
    if (_state != TrackingState.recording) {
      return;
    }

    if (!sample.isValid) {
      _markRejectedSample();
      return;
    }

    final previousAnchor = _gpsFilter.anchor;

    final distance = previousAnchor == null
        ? 0.0
        : Geolocator.distanceBetween(
            previousAnchor.latitude,
            previousAnchor.longitude,
            sample.latitude,
            sample.longitude,
          );

    final result = _gpsFilter.add(sample, distance);

    if (!result.accepted) {
      _markRejectedSample();
      return;
    }

    // Remember stale GPS periods even if the
    // next accepted sample is accurate.
    if (quality == TrackingQuality.poor) {
      _hadQualityIssue = true;
    }

    _hasAcceptedSample = true;
    _lastAcceptedAt = _stopwatch.elapsed;

    if (result.gapReset) {
      _hadQualityIssue = true;
      _quality = TrackingQuality.degraded;

      _paceSamples.clear();

      _startNewRouteSegment();

      _routeSegments.last.add(sample);

      _previousDistanceMeters = _distanceMeters;
      _previousSampleTimeSeconds = _activeSeconds;

      _addPaceSample(sample.timestamp);

      return;
    }

    _quality = sample.horizontalAccuracyMeters <= 10
        ? TrackingQuality.good
        : TrackingQuality.degraded;

    if (_quality == TrackingQuality.degraded) {
      _hadQualityIssue = true;
    }

    if (_routeSegments.isEmpty) {
      _routeSegments.add(<GpsSample>[]);
    }

    if (_routeSegments.last.isEmpty || result.acceptedDistanceMeters > 0) {
      _routeSegments.last.add(sample);
    }

    _distanceMeters += result.acceptedDistanceMeters;

    _recordSplitCrossings(_distanceMeters, _activeSeconds);

    _previousDistanceMeters = _distanceMeters;
    _previousSampleTimeSeconds = _activeSeconds;

    _addPaceSample(sample.timestamp);
  }

  void _markRejectedSample() {
    _quality = TrackingQuality.poor;
    _hadQualityIssue = true;
    _paceSamples.clear();
  }

  void markSignalLost() {
    if (_state != TrackingState.recording) {
      return;
    }

    _markRejectedSample();

    _gpsFilter.reset();

    _lastAcceptedAt = null;

    _previousDistanceMeters = null;
    _previousSampleTimeSeconds = null;

    _startNewRouteSegment();
  }

  void _startNewRouteSegment() {
    if (_routeSegments.isEmpty || _routeSegments.last.isNotEmpty) {
      _routeSegments.add(<GpsSample>[]);
    }
  }

  void _addPaceSample(DateTime timestamp) {
    _paceSamples.add(
      _DistanceSample(distanceMeters: _distanceMeters, timestamp: timestamp),
    );

    final cutoff = timestamp.subtract(
      const Duration(seconds: paceWindowSeconds),
    );

    _paceSamples.removeWhere((sample) => sample.timestamp.isBefore(cutoff));
  }

  void pause() {
    if (_state != TrackingState.recording) {
      return;
    }

    // Preserve quality before switching to paused.
    final pausedQuality = quality;

    _quality = pausedQuality;

    if (pausedQuality == TrackingQuality.poor ||
        pausedQuality == TrackingQuality.unknown) {
      _hadQualityIssue = true;
    }

    _stopwatch.stop();

    _state = TrackingState.paused;

    // Only clear temporary current-pace data.
    _paceSamples.clear();

    _gpsFilter.reset();

    _lastAcceptedAt = null;

    _previousDistanceMeters = null;
    _previousSampleTimeSeconds = null;
  }

  void resume() {
    if (_state != TrackingState.paused) {
      return;
    }

    // Never reuse the GPS position from before pause.
    _gpsFilter.reset();

    _paceSamples.clear();

    _lastAcceptedAt = null;
    _quality = TrackingQuality.unknown;

    // Measure how long the resumed workout
    // has been waiting for a new GPS fix.
    _fixWaitStartedAt = _stopwatch.elapsed;

    _previousDistanceMeters = null;
    _previousSampleTimeSeconds = null;

    _startNewRouteSegment();

    _stopwatch.start();
    _state = TrackingState.recording;
  }

  void error() {
    _stopwatch.stop();
    _totalStopwatch.stop();

    _quality = TrackingQuality.poor;
    _hadQualityIssue = true;

    _paceSamples.clear();

    _state = TrackingState.error;
  }

  void setAcquiring() {
    if (_state == TrackingState.idle || _state == TrackingState.error) {
      start();
    }
  }

  void finish() {
    if (_state == TrackingState.finished) {
      return;
    }

    final currentQuality = quality;

    if (!_hasAcceptedSample ||
        currentQuality == TrackingQuality.poor ||
        currentQuality == TrackingQuality.unknown) {
      _finalQuality = TrackingQuality.poor;
    } else if (_hadQualityIssue) {
      _finalQuality = TrackingQuality.degraded;
    } else {
      _finalQuality = TrackingQuality.good;
    }

    _stopwatch.stop();
    _totalStopwatch.stop();

    _paceSamples.clear();

    _state = TrackingState.finished;
  }

  void discard() {
    _stopwatch.stop();
    _stopwatch.reset();
    _totalStopwatch.stop();
    _totalStopwatch.reset();

    _gpsFilter.reset();

    _routeSegments.clear();
    _paceSamples.clear();
    _completedSplits.clear();

    _distanceMeters = 0;

    _lastAcceptedAt = null;

    _nextSplitBoundary = splitDistanceMeters;
    _lastSplitDistance = 0;
    _lastSplitTimeSeconds = 0;

    _previousDistanceMeters = null;
    _previousSampleTimeSeconds = null;

    _hasAcceptedSample = false;
    _hadQualityIssue = false;
    _finalQuality = TrackingQuality.unknown;

    _state = TrackingState.finished;
  }

  int? get averagePace {
    return PaceCalculator.average(
      activeSeconds: elapsedActiveSeconds,
      distanceMeters: _distanceMeters,
    );
  }

  /// Coaching requires a more recent GPS sample
  /// than the ordinary pace display.
  bool get hasFreshPaceSample {
    if (_state != TrackingState.recording || quality != TrackingQuality.good) {
      return false;
    }

    final lastAcceptedAt = _lastAcceptedAt;

    if (lastAcceptedAt == null) {
      return false;
    }

    final age = _stopwatch.elapsed - lastAcceptedAt;

    return !age.isNegative && age <= const Duration(seconds: 3);
  }

  int? get currentPace {
    if (_state != TrackingState.recording) {
      return null;
    }

    if (quality == TrackingQuality.poor ||
        quality == TrackingQuality.unknown ||
        _lastAcceptedAt == null) {
      return null;
    }

    if (_paceSamples.length < 2) {
      return null;
    }

    final first = _paceSamples.first;
    final latest = _paceSamples.last;

    final windowDistance = latest.distanceMeters - first.distanceMeters;

    final windowDuration =
        latest.timestamp.difference(first.timestamp).inMilliseconds / 1000.0;

    if (windowDuration < minimumPaceWindowSeconds ||
        windowDistance < minimumWindowDistance) {
      return null;
    }

    return PaceCalculator.calculate(
      elapsedSeconds: windowDuration,
      distanceMeters: windowDistance,
    );
  }

  void _recordSplitCrossings(double currentDistance, double currentTime) {
    final previousDistance = _previousDistanceMeters;
    final previousTime = _previousSampleTimeSeconds;

    if (previousDistance == null || previousTime == null) {
      return;
    }

    final travelled = currentDistance - previousDistance;

    if (travelled <= 0) {
      return;
    }

    while (currentDistance >= _nextSplitBoundary) {
      final fraction = ((_nextSplitBoundary - previousDistance) / travelled)
          .clamp(0.0, 1.0)
          .toDouble();

      final crossingTime =
          previousTime + (currentTime - previousTime) * fraction;

      final splitDuration = crossingTime - _lastSplitTimeSeconds;

      final pace = PaceCalculator.calculate(
        elapsedSeconds: splitDuration,
        distanceMeters: splitDistanceMeters,
      );

      if (pace == null) {
        break;
      }

      _completedSplits.add(
        SplitRecord(
          label: '${_completedSplits.length + 1}',
          paceSecPerKm: pace,
          relativeSpeed: 1,
          distanceMeters: splitDistanceMeters,
          durationSeconds: splitDuration.round(),
          isComplete: true,
        ),
      );

      _lastSplitDistance = _nextSplitBoundary;
      _lastSplitTimeSeconds = crossingTime;

      _nextSplitBoundary += splitDistanceMeters;
    }
  }

  List<SplitRecord> generateSplits() {
    final splits = <SplitRecord>[..._completedSplits];

    final remainingDistance = _distanceMeters - _lastSplitDistance;

    final remainingTime = _activeSeconds - _lastSplitTimeSeconds;

    if (remainingDistance >= PaceCalculator.minimumDistanceMeters) {
      final pace = PaceCalculator.calculate(
        elapsedSeconds: remainingTime,
        distanceMeters: remainingDistance,
      );

      if (pace != null) {
        splits.add(
          SplitRecord(
            label: (remainingDistance / 1000).toStringAsFixed(2),
            paceSecPerKm: pace,
            relativeSpeed: 1,
            distanceMeters: remainingDistance,
            durationSeconds: remainingTime.round(),
            isComplete: false,
          ),
        );
      }
    }

    int? fastestCompletePace;
    int? fastestIndex;

    for (var i = 0; i < splits.length; i++) {
      final split = splits[i];
      final pace = split.paceSecPerKm;

      if (!split.isComplete || pace == null) {
        continue;
      }

      if (fastestCompletePace == null || pace < fastestCompletePace) {
        fastestCompletePace = pace;
        fastestIndex = i;
      }
    }

    return List<SplitRecord>.generate(splits.length, (index) {
      final split = splits[index];
      final pace = split.paceSecPerKm;

      final relativeSpeed =
          fastestCompletePace != null && pace != null && pace > 0
          ? (fastestCompletePace / pace).clamp(0.0, 1.0).toDouble()
          : 1.0;

      return SplitRecord(
        label: split.label,
        paceSecPerKm: pace,
        relativeSpeed: relativeSpeed,
        isFastest: index == fastestIndex,
        distanceMeters: split.distanceMeters,
        durationSeconds: split.durationSeconds,
        isComplete: split.isComplete,
      );
    });
  }
}
