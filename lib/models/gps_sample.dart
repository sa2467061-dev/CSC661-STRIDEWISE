class GpsSample {
  const GpsSample({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.horizontalAccuracyMeters = 999,
  });

  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final double horizontalAccuracyMeters;

  bool get isValid {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180 &&
        horizontalAccuracyMeters.isFinite &&
        horizontalAccuracyMeters >= 0;
  }

  Map<String, dynamic> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'timestamp': timestamp.toIso8601String(),
    'accuracy': horizontalAccuracyMeters,
  };

  factory GpsSample.fromJson(Map<String, dynamic> json) => GpsSample(
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    timestamp: DateTime.parse(json['timestamp'] as String),
    horizontalAccuracyMeters: (json['accuracy'] as num?)?.toDouble() ?? 999,
  );
}
