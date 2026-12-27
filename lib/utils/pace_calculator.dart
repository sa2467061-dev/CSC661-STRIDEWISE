class PaceCalculator {
  static const double metersPerKm = 1000.0;
  static const double metersPerMile = 1609.344;
  static const double kmPerMile = 1.609344;

  static const double minimumDistanceMeters = 20.0;

  static int? calculate({
    required double elapsedSeconds,
    required double distanceMeters,
  }) {
    if (!elapsedSeconds.isFinite ||
        !distanceMeters.isFinite ||
        elapsedSeconds <= 0 ||
        distanceMeters <= 0) {
      return null;
    }

    final pace = elapsedSeconds * metersPerKm / distanceMeters;

    if (!pace.isFinite || pace <= 0) {
      return null;
    }

    final rounded = pace.round();

    return rounded > 0 ? rounded : null;
  }

  static int? average({
    required int activeSeconds,
    required double distanceMeters,
  }) {
    if (distanceMeters < minimumDistanceMeters) {
      return null;
    }

    return calculate(
      elapsedSeconds: activeSeconds.toDouble(),
      distanceMeters: distanceMeters,
    );
  }

  static int? rollingWindow({
    required int windowSeconds,
    required int elapsedSeconds,
    required double distanceMeters,
  }) {
    if (windowSeconds <= 0 || elapsedSeconds < windowSeconds) {
      return null;
    }

    return calculate(
      elapsedSeconds: elapsedSeconds.toDouble(),
      distanceMeters: distanceMeters,
    );
  }

  static int? kmToMiles(int? paceSecondsPerKm) {
    if (paceSecondsPerKm == null || paceSecondsPerKm <= 0) {
      return null;
    }

    return (paceSecondsPerKm * kmPerMile).round();
  }

  static int? milesToKm(int? paceSecondsPerMile) {
    if (paceSecondsPerMile == null || paceSecondsPerMile <= 0) {
      return null;
    }

    return (paceSecondsPerMile / kmPerMile).round();
  }

  static double? speedKmh(int? paceSecondsPerKm) {
    if (paceSecondsPerKm == null || paceSecondsPerKm <= 0) {
      return null;
    }

    return 3600.0 / paceSecondsPerKm;
  }

  static String format(int? paceSeconds) {
    if (paceSeconds == null || paceSeconds <= 0) {
      return '--:--';
    }

    final minutes = paceSeconds ~/ 60;
    final seconds = paceSeconds % 60;

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
