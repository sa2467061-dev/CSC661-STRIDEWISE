import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

class AccelerationReading {
  const AccelerationReading(this.magnitude, this.timestamp);
  final double magnitude;
  final DateTime timestamp;
}

abstract class AccelerationSource {
  Stream<AccelerationReading> get readings;
}

/// Gravity-free acceleration. Android only until iOS configuration is added.
class AndroidAccelerationSource implements AccelerationSource {
  @override
  Stream<AccelerationReading> get readings {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const Stream<AccelerationReading>.empty();
    }
    return userAccelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 100),
    ).map(
      (event) => AccelerationReading(
        math.sqrt(event.x * event.x + event.y * event.y + event.z * event.z),
        event.timestamp,
      ),
    );
  }
}
