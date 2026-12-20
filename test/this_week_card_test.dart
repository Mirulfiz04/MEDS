import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/insights_data.dart';
import 'package:meds_flutter_no_python/widgets/this_week_card.dart';

Future<void> pump(WidgetTester t, int sessions, List<EmotionSlice> slices) =>
    t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          child: ThisWeekCard(sessions: sessions, slices: slices),
        ),
      ),
    ));

void main() {
  testWidgets('header names the session count and the main emotion',
      (t) async {
    await pump(t, 3, const [
      EmotionSlice('Sad', 10, 20),
      EmotionSlice('Happy', 40, 80),
    ]);
    expect(find.text('3 sessions · mostly Happy'), findsOneWidget);
  });

  testWidgets('one session is singular', (t) async {
    await pump(t, 1, const [EmotionSlice('Neutral', 5, 100)]);
    expect(find.text('1 session · mostly Neutral'), findsOneWidget);
  });

  testWidgets('bar is split by share, legend lists the top three with %',
      (t) async {
    await pump(t, 4, const [
      EmotionSlice('Happy', 50, 50),
      EmotionSlice('Sad', 25, 25),
      EmotionSlice('Angry', 15, 15),
      EmotionSlice('Fear', 10, 10),
    ]);
    final flex = t
        .widgetList<Expanded>(find.descendant(
            of: find.byKey(const Key('week_bar')),
            matching: find.byType(Expanded)))
        .map((e) => e.flex)
        .toList();
    expect(flex, [50, 25, 15, 10]);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('15%'), findsOneWidget);
    expect(find.text('10%'), findsNothing); // only the top three
  });

  testWidgets('no results this week: says so, no bar', (t) async {
    await pump(t, 0, const []);
    expect(find.text('No sessions with results yet this week'), findsOneWidget);
    expect(find.byKey(const Key('week_bar')), findsNothing);
  });
}
