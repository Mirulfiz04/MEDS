import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/stress_level.dart';

void main() {
  test('25% is Moderate and 50% is Elevated, from a share or the 1-5 index', () {
    expect(stressLevelOf(0.2499), 'Low');
    expect(stressLevelOf(0.25), 'Moderate');
    expect(stressLevelOf(0.4999), 'Moderate');
    expect(stressLevelOf(0.5), 'Elevated');
    expect(stressLevelOfIndex(2), 'Moderate');
    expect(stressLevelOfIndex(3), 'Elevated');
    expect([1, 2, 3, 4, 5].map(stressAxisLabel), ['Low', 'Mod', 'Elev', '', '']);
  });
}
