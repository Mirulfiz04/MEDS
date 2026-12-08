import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/screens/home_screen.dart';

void main() {
  test('the weekly chart grows to fit a heart rate above 100', () {
    expect(weeklyChartTop(const []), 100);
    expect(weeklyChartTop(const [72, 100]), 100);
    expect(weeklyChartTop(const [101]), 120);
    expect(weeklyChartTop(const [72, 150]), 160);
  });
}
