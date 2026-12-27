import 'package:flutter_test/flutter_test.dart';
import 'package:stridewise/algorithms/gps_filter.dart';
import 'package:stridewise/models/gps_sample.dart';

void main() {
  test('first GPS sample establishes anchor without distance', () {
    final filter = GpsFilter();
    final sample = GpsSample(
      latitude: 3.0,
      longitude: 101.0,
      timestamp: DateTime.utc(2026),
      horizontalAccuracyMeters: 5,
    );
    final result = filter.add(sample, 0);
    expect(result.accepted, isTrue);
    expect(result.acceptedDistanceMeters, 0);
  });

  test('poor accuracy and duplicate timestamps are rejected', () {
    final filter = GpsFilter();
    final first = GpsSample(
      latitude: 3.0,
      longitude: 101.0,
      timestamp: DateTime.utc(2026),
      horizontalAccuracyMeters: 5,
    );
    filter.add(first, 0);

    expect(
      filter
          .add(
            GpsSample(
              latitude: 3.001,
              longitude: 101.001,
              timestamp: first.timestamp,
              horizontalAccuracyMeters: 5,
            ),
            10,
          )
          .accepted,
      isFalse,
    );
    expect(
      filter
          .add(
            GpsSample(
              latitude: 3.001,
              longitude: 101.001,
              timestamp: first.timestamp.add(const Duration(seconds: 1)),
              horizontalAccuracyMeters: 50,
            ),
            10,
          )
          .accepted,
      isFalse,
    );
  });

  test('stationary drift below threshold adds no distance', () {
    final filter = GpsFilter();
    filter.add(
      GpsSample(
        latitude: 3.0,
        longitude: 101.0,
        timestamp: DateTime.utc(2026),
        horizontalAccuracyMeters: 5,
      ),
      0,
    );
    final result = filter.add(
      GpsSample(
        latitude: 3.00001,
        longitude: 101.00001,
        timestamp: DateTime.utc(2026).add(const Duration(seconds: 2)),
        horizontalAccuracyMeters: 5,
      ),
      1.5,
    );
    expect(result.accepted, isTrue);
    expect(result.acceptedDistanceMeters, 0);
  });

  test('substantial GPS gap reanchors without bridging', () {
    final filter = GpsFilter();
    final first = GpsSample(
      latitude: 3.0,
      longitude: 101.0,
      timestamp: DateTime.utc(2026),
      horizontalAccuracyMeters: 5,
    );
    filter.add(first, 0);
    final result = filter.add(
      GpsSample(
        latitude: 3.1,
        longitude: 101.1,
        timestamp: first.timestamp.add(const Duration(seconds: 30)),
        horizontalAccuracyMeters: 5,
      ),
      15000,
    );
    expect(result.gapReset, isTrue);
    expect(result.acceptedDistanceMeters, 0);
  });
}
