import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/insights_data.dart';

import 'package:meds_flutter_no_python/screens/home_screen.dart';
import 'package:meds_flutter_no_python/widgets/weekly_trend_chart.dart';

void main() {
  test('the weekly chart grows to fit a heart rate above 100', () {
    expect(weeklyChartTop(const []), 100);
    expect(weeklyChartTop(const [72, 100]), 100);
    expect(weeklyChartTop(const [101]), 120);
    expect(weeklyChartTop(const [72, 150]), 160);
  });

  testWidgets('Insights trend: each stress level is labelled once', (t) async {
    // It showed "Low" twice and "Mod" wrapped onto two lines on a phone.
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WeeklyTrendChart(
          points: const [TrendPoint(label: 'Sun', stress: 1)],
          granularity: TrendGranularity.daily,
          onGranularityChanged: (_) {},
        ),
      ),
    ));
    for (final l in ['Low', 'Mod', 'Elev']) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
  });
}
