import 'package:geolocator/geolocator.dart';

class LocationService {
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

      final age = DateTime.now().difference(position.timestamp);

      if (age.inSeconds > 15 || age.inSeconds < -5) {
        return null;
      }

      return position;
    } catch (_) {
      return null;
    }
  }

  Stream<Position> startPositionStream({void Function(Object error)? onError}) {
    final stream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 0,
      ),
    );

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
