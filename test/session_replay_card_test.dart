import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/widgets/session_replay_card.dart';

final _t0 = DateTime(2026, 6, 22, 11, 0, 0);
int _id = 0;

EmotionReading rd(int sec,
        {String emotion = 'Happy',
        double conf = 80,
        int hr = 72,
        String quality = 'GOOD'}) =>
    EmotionReading(
      id: _id++,
      createdAt: _t0.add(Duration(seconds: sec)),
      emotion: emotion,
      confidence: conf,
      hr: hr,
      spo2: 0,
      sensorQuality: quality,
    );

Future<void> pump(WidgetTester t, List<EmotionReading> rs) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 400,
              child: SessionReplayCard(
                readings: rs,
                start: _t0,
                end: _t0.add(const Duration(seconds: 100)),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  group('nearestReadingIndex', () {
    final rs = [rd(0), rd(10), rd(90)];
    final end = _t0.add(const Duration(seconds: 100));

    test('snaps to the closest reading in time', () {
      expect(nearestReadingIndex(rs, _t0, end, 0.0), 0);
      expect(nearestReadingIndex(rs, _t0, end, 0.04), 0);
      expect(nearestReadingIndex(rs, _t0, end, 0.07), 1);
      expect(nearestReadingIndex(rs, _t0, end, 0.6), 2);
      expect(nearestReadingIndex(rs, _t0, end, 1.0), 2);
    });

    test('one reading, or all at the same instant, never fails', () {
      expect(nearestReadingIndex([rd(5)], _t0, _t0, 0.9), 0);
      expect(nearestReadingIndex([rd(5), rd(5)], _t0, _t0, 0.9), isIn([0, 1]));
    });
  });

  testWidgets('no readings: says so, no slider', (t) async {
    await pump(t, const []);
    expect(find.text('No readings to replay'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
  });

  testWidgets('one reading: shows it, no slider', (t) async {
    await pump(t, [rd(10, emotion: 'Sad', conf: 64)]);
    expect(find.byType(Slider), findsNothing);
    expect(find.textContaining('Sad'), findsOneWidget);
    expect(find.textContaining('64%'), findsOneWidget);
  });

  testWidgets('slider moves to the nearest saved reading', (t) async {
    await pump(t, [
      rd(0, emotion: 'Happy', conf: 90, hr: 70),
      rd(50, emotion: 'Angry', conf: 55, hr: 100),
      rd(100, emotion: 'Sad', conf: 61, hr: 0, quality: 'NO FINGER'),
    ]);
    expect(find.textContaining('Happy'), findsOneWidget);
    expect(find.text('70 BPM'), findsOneWidget);

    t.widget<Slider>(find.byType(Slider)).onChanged!(0.45);
    await t.pump();
    expect(find.textContaining('Angry'), findsOneWidget);
    expect(find.text('100 BPM'), findsOneWidget);
    expect(find.textContaining('55%'), findsOneWidget);
  });

  testWidgets('heart rate is "Not available" without a usable reading',
      (t) async {
    await pump(t, [
      rd(0, hr: 0, quality: 'NO FINGER'),
      rd(60, hr: 80, quality: 'POOR'),
    ]);
    expect(find.text('Not available'), findsOneWidget);
    expect(find.text('NO FINGER'), findsOneWidget);
    t.widget<Slider>(find.byType(Slider)).onChanged!(0.6);
    await t.pump();
    // hr > 0 but quality is not GOOD / HOLDING HR
    expect(find.text('Not available'), findsOneWidget);
    expect(find.text('80 BPM'), findsNothing);
  });

  testWidgets('tapping the strip jumps to that reading', (t) async {
    await pump(t, [rd(0, emotion: 'Happy'), rd(100, emotion: 'Fear')]);
    final box = t.getRect(find.byKey(const Key('replay_strip')));
    await t.tapAt(Offset(box.right - 4, box.center.dy));
    await t.pump();
    expect(find.textContaining('Fear'), findsOneWidget);
    await t.tapAt(Offset(box.left + 4, box.center.dy));
    await t.pump();
    expect(find.textContaining('Happy'), findsOneWidget);
  });
}
