import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:stridewise/models/gps_sample.dart';
import 'package:stridewise/widgets/recorded_route.dart';

GpsSample point(double latitude, double longitude) {
  return GpsSample(
    latitude: latitude,
    longitude: longitude,
    timestamp: DateTime.utc(2026, 12, 27),
    horizontalAccuracyMeters: 5,
  );
}

void main() {
  test('empty route returns no projected coordinates', () {
    final projected = projectGpsSegments([], const Size(300, 200));

    expect(projected, isEmpty);
  });

  test('single GPS point is centred safely', () {
    final projected = projectGpsSegments([
      [point(3, 101)],
    ], const Size(300, 200));

    expect(projected.single.single, const Offset(150, 100));
  });

  test('separate route segments remain separate', () {
    final projected = projectGpsSegments([
      [point(3, 101), point(3.001, 101)],
      [point(3.005, 101), point(3.006, 101)],
    ], const Size(300, 200));

    expect(projected.length, 2);
    expect(projected.first.length, 2);
    expect(projected.last.length, 2);

    expect(projected.first.last.dy, greaterThan(projected.last.first.dy));
  });

  test('route projection maintains north-up orientation', () {
    final projected = projectGpsSegments([
      [point(3, 101), point(3.001, 101.001)],
    ], const Size(300, 200));

    final first = projected.single.first;
    final last = projected.single.last;

    // North moves up; east moves right.
    expect(last.dy, lessThan(first.dy));
    expect(last.dx, greaterThan(first.dx));

    expect(last.dx, lessThanOrEqualTo(288));
    expect(last.dy, greaterThanOrEqualTo(12));
  });

  test('invalid coordinates do not create false routes', () {
    final projected = projectGpsSegments([
      [point(3, 101), point(999, 101)],
    ], const Size(300, 200));

    expect(projected, isEmpty);
  });

  testWidgets('route widget displays empty history state', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RecordedRoute(segments: [])),
      ),
    );

    expect(find.text('No recorded route available'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('route widget renders recorded coordinates', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecordedRoute(
            segments: [
              [point(3, 101), point(3.001, 101.001)],
            ],
          ),
        ),
      ),
    );

    expect(find.text('Recorded GPS route'), findsOneWidget);

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is RecordedRoutePainter,
      ),
      findsOneWidget,
    );

    expect(tester.takeException(), isNull);
  });
}
