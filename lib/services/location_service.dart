import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  /// A location foreground service must be started while the app is visible.
  bool get requiresForegroundStart =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Only the active workout stream uses a foreground service. Initial GPS
  /// acquisition stays a normal one-shot location request.
  static LocationSettings workoutSettings({
    required TargetPlatform platform,
    required bool isWeb,
  }) {
    if (!isWeb && platform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'StrideWise workout',
          notificationText:
              'Workout session open. Return to StrideWise to pause or finish.',
          notificationChannelName: 'Active workout',
          enableWakeLock: true,
          enableWifiLock: false,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: 0,
    );
  }

  /// Do not replay old cached locations as fresh background movement.
  static bool isFreshWorkoutPosition(Position position, DateTime now) {
    final age = now.difference(position.timestamp);
    return age >= const Duration(seconds: -5) &&
        age <= const Duration(seconds: 15);
  }

  Future<bool> ensureServiceEnabled() {
    return Geolocator.isLocationServiceEnabled();
  }

  Future<LocationPermission> checkPermission() {
    return Geolocator.checkPermission();
  }

  Future<LocationPermission> requestPermission() {
    return Geolocator.requestPermission();
  }

  Future<Position?> getInitialFix() async {
    if (!await ensureServiceEnabled()) {
      return null;
    }

    final permission = await checkPermission();

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );

      if (!position.accuracy.isFinite ||
          position.accuracy < 0 ||
          position.accuracy > 20) {
        return null;
      }

      if (!isFreshWorkoutPosition(position, DateTime.now())) {
        return null;
      }

      return position;
    } catch (_) {
      return null;
    }
  }

  Stream<Position> startPositionStream({void Function(Object error)? onError}) {
    final stream = Geolocator.getPositionStream(
      locationSettings: workoutSettings(
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
      ),
    ).where((position) => isFreshWorkoutPosition(position, DateTime.now()));

    if (onError == null) {
      return stream;
    }

    return stream.handleError((Object error) {
      onError(error);
    });
  }

  Future<bool> openAppSettings() {
    return Geolocator.openAppSettings();
  }

  Future<bool> openLocationSettings() {
    return Geolocator.openLocationSettings();
  }

  void stop() {
    // ActiveScreen owns and cancels
    // the GPS stream subscription.
  }
}
