# StrideWise tracking and recommendation architecture

## Tracking flow

1. `LocationService` verifies platform location services and permissions.
2. It obtains an initial fix and subscribes to high-accuracy position updates.
3. `GpsFilter` validates coordinates and accuracy, rejects duplicate/out-of-order samples and gaps, and reduces stationary drift.
4. `WorkoutTrackingService` measures active time with a `Stopwatch`, accumulates accepted metres, and generates timestamped cumulative samples.
5. `PaceCalculator` derives average and rolling-window pace values.
6. `WorkoutTrackingService` interpolates split boundary crossings and stores complete and partial splits.
7. `StrideState` stores the real session, target completion, route segments, and tracking quality.

## GPS thresholds

- Horizontal accuracy: 20 metres
- Update distance filter: 3 metres
- Maximum plausible human movement: 10 m/s
- Substantial signal gap: 15 seconds
- Stationary distance threshold: 3 metres
- Current pace window: 15 seconds
- Live average pace minimum: 20 metres

GPS stationary detection is an engineering heuristic. Slow movement, tunnels, poor satellite geometry, and signal multipath can still affect results.

## Units

Internal values are metres, seconds, and seconds per kilometre. One mile is 1609.344 metres. Pace presentation converts to seconds per mile using 1.609344 and changes only presentation.

## Demo separation

`StrideState(demoMode: true)` injects presentation-only demo history. The normal application starts with real or empty history. Demo sessions are excluded from persisted real history and training recommendations.

## Persistence

Real sessions are stored locally with `shared_preferences`. Demo sessions are never persisted as real workout history.

## Recommendations

`TrainingPlanEngine` uses only real, non-demo sessions with feedback and sufficient distance/duration. It requires at least two comparable successful sessions before automatic progression. Stamina prioritises duration, endurance prioritises distance, and pace/speed prioritises interval fast targets.

## Known platform limitations

- GPS accuracy and background tracking require physical device verification.
- Auto-pause and motion-sensor stationary detection are not implemented.
- Screen-off tracking is not configured.
- Treadmill and indoor tracking are outside this MVP.
