import '../models/gps_sample.dart';

class GpsFilterConfig {
  const GpsFilterConfig({
    this.horizontalAccuracyThresholdMeters = 20,
    this.maximumPlausibleSpeedMps = 10,
    this.substantialGapSeconds = 15,
    this.stationaryDistanceMeters = 3,
    this.stationaryWindowSeconds = 8,
  });

  final double horizontalAccuracyThresholdMeters;
  final double maximumPlausibleSpeedMps;
  final int substantialGapSeconds;
  final double stationaryDistanceMeters;
  final int stationaryWindowSeconds;
}

class GpsFilter {
  GpsFilter({this.config = const GpsFilterConfig()});

  final GpsFilterConfig config;

  GpsSample? _anchor;
  DateTime? _lastAcceptedTimestamp;

  GpsSample? get anchor => _anchor;

  GpsFilterResult add(GpsSample sample, double distanceBetweenMeters) {
    if (!sample.isValid) {
      return const GpsFilterResult.rejected('Invalid GPS sample');
    }

    if (sample.horizontalAccuracyMeters >
        config.horizontalAccuracyThresholdMeters) {
      return const GpsFilterResult.rejected('Poor GPS accuracy');
    }

    if (!distanceBetweenMeters.isFinite || distanceBetweenMeters < 0) {
      return const GpsFilterResult.rejected('Invalid distance');
    }

    final previousTimestamp = _lastAcceptedTimestamp;

    if (previousTimestamp != null) {
      final sampleInterval =
          sample.timestamp.difference(previousTimestamp).inMilliseconds /
          1000.0;

      if (sampleInterval <= 0) {
        return const GpsFilterResult.rejected(
          'Duplicate or out-of-order timestamp',
        );
      }

      if (sampleInterval > config.substantialGapSeconds) {
        _anchor = sample;
        _lastAcceptedTimestamp = sample.timestamp;

        return GpsFilterResult.accepted(sample, 0, gapReset: true);
      }
    }

    final previousAnchor = _anchor;

    if (previousAnchor == null) {
      _anchor = sample;
      _lastAcceptedTimestamp = sample.timestamp;

      return GpsFilterResult.accepted(sample, 0);
    }

    final anchorInterval =
        sample.timestamp.difference(previousAnchor.timestamp).inMilliseconds /
        1000.0;

    if (anchorInterval <= 0) {
      return const GpsFilterResult.rejected('Invalid movement interval');
    }

    final speed = distanceBetweenMeters / anchorInterval;

    if (speed > config.maximumPlausibleSpeedMps) {
      return const GpsFilterResult.rejected('Unrealistic movement speed');
    }

    _lastAcceptedTimestamp = sample.timestamp;

    if (distanceBetweenMeters < config.stationaryDistanceMeters) {
      // Retain the previous movement anchor.
      // Small genuine movements may accumulate
      // until they exceed the distance threshold.
      return GpsFilterResult.accepted(sample, 0);
    }

    _anchor = sample;

    return GpsFilterResult.accepted(sample, distanceBetweenMeters);
  }

  void reset() {
    _anchor = null;
    _lastAcceptedTimestamp = null;
  }
}

class GpsFilterResult {
  const GpsFilterResult.accepted(
    this.sample,
    this.acceptedDistanceMeters, {
    this.gapReset = false,
  }) : reason = null;

  const GpsFilterResult.rejected(this.reason)
    : sample = null,
      acceptedDistanceMeters = 0,
      gapReset = false;

  final GpsSample? sample;
  final double acceptedDistanceMeters;
  final String? reason;
  final bool gapReset;

  bool get accepted => sample != null;
}
