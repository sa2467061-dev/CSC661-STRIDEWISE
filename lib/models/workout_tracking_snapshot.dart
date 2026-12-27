import 'gps_sample.dart';

enum TrackingState { idle, acquiringGps, recording, paused, finished, error }

enum TrackingQuality { unknown, good, degraded, poor }

class WorkoutTrackingSnapshot {
  const WorkoutTrackingSnapshot({
    required this.trackingState,
    required this.quality,
    required this.elapsedActiveSeconds,
    required this.distanceMeters,
    required this.routeSegments,
    this.currentPaceSecPerKm,
    this.averagePaceSecPerKm,
  });

  final TrackingState trackingState;
  final TrackingQuality quality;
  final int elapsedActiveSeconds;
  final double distanceMeters;
  final List<List<GpsSample>> routeSegments;
  final int? currentPaceSecPerKm;
  final int? averagePaceSecPerKm;
}
