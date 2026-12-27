import 'package:flutter_test/flutter_test.dart';
import 'package:stridewise/utils/pace_calculator.dart';

void main() {
  test('1800 seconds and 4000 metres gives 450 sec/km', () {
    expect(
      PaceCalculator.average(activeSeconds: 1800, distanceMeters: 4000),
      450,
    );
  });

  test('zero and invalid distances are unavailable', () {
    expect(
      PaceCalculator.average(activeSeconds: 1800, distanceMeters: 0),
      isNull,
    );
    expect(
      PaceCalculator.average(activeSeconds: 0, distanceMeters: 4000),
      isNull,
    );
    expect(
      PaceCalculator.average(activeSeconds: -1, distanceMeters: 4000),
      isNull,
    );
  });

  test('mile conversion is accurate', () {
    expect(PaceCalculator.kmToMiles(450), 724);
  });

  test('very slow pace is preserved', () {
    expect(
      PaceCalculator.average(activeSeconds: 3600, distanceMeters: 1000),
      3600,
    );
  });
}
