import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/models/insights_data.dart';
import 'package:meds_flutter_no_python/models/session_summary.dart';
import 'package:meds_flutter_no_python/screens/home_screen.dart';
import 'package:meds_flutter_no_python/services/insights_calculator.dart';
import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/viewmodels/history_view_model.dart';
import 'package:meds_flutter_no_python/widgets/history_summary_card.dart';
import 'package:meds_flutter_no_python/widgets/insights_summary_cards.dart';
import 'package:meds_flutter_no_python/widgets/overview_cards.dart';

// Home and Insights show the same four cards; "Sessions" means with results.
final _start = DateTime(2026, 1, 5, 10);

DetectionSession _session(String status) => DetectionSession(
    sessionId: 's', userId: 'u', startTime: _start, status: status);

List<EmotionReading> _faces(int n, {double confidence = 80}) => [
      for (var i = 0; i < n; i++)
        EmotionReading(
          id: i,
          userId: 'u',
          sessionId: 's',
          emotion: 'Happy',
          confidence: confidence,
          hr: 70,
          spo2: 98,
          sensorQuality: 'GOOD',
          createdAt: _start,
        )
    ];

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child))));
}

void main() {
  // These are about the screens with a heart-rate device chosen.
  setUp(() => heartRateOn.value = true);
  tearDown(() => heartRateOn.value = false);

  const names = ['Sessions', 'Heart rate', 'Emotion', 'Stress'];

  testWidgets('four cards, in order, all the same height', (tester) async {
    await _pump(
        tester,
        const OverviewCards(
            sessions: 2,
            avgHr: 72,
            emotion: 'Happy',
            stress: 2.5,
            emotionNote: '62%'));
    final left = [for (final n in names) tester.getTopLeft(find.text(n)).dx];
    expect(left, [...left]..sort());
    final heights = {
      for (final e in find.byType(OverviewCard).evaluate()) e.size!.height
    };
    expect(find.byType(OverviewCard), findsNWidgets(4));
    expect(heights.length, 1);
  });

  testWidgets('Insights uses the same cards, without "vs last"',
      (tester) async {
    await _pump(
        tester,
        const InsightsSummaryCards(
            data: InsightsData(
          validSessions: 3,
          totalValidDetections: 12,
          avgBpm: 74,
          bpmDeltaPct: -12,
          stressIndicator: 2,
          stressDeltaPct: 0,
          dominantEmotion: 'Happy',
          dominantPercent: 62,
          distribution: [],
          trend: [],
          bestDay: null,
          bestDayStress: null,
          highestStress: null,
          emotionalPattern: null,
          enoughForInsight: false,
          aiReadings: [],
        )));
    for (final n in names) {
      expect(find.text(n), findsOneWidget);
    }
    expect(find.textContaining('vs last'), findsNothing);
    expect(tester.widget<Text>(find.text('↓ 12%')).style?.color,
        MedsColors.greenDark);
    expect(find.text('62% of valid'), findsOneWidget);
    expect(find.text('↑ 0%'), findsNothing); // no change: nothing to show
  });

  test('results means completed with three confident face readings', () {
    bool has(String status, List<EmotionReading> rs) =>
        InsightsCalculator.hasResults(_session(status), rs);
    expect(has('completed', _faces(3)), isTrue);
    expect(has('completed', _faces(2)), isFalse);
    expect(has('completed', _faces(3, confidence: 30)), isFalse);
    expect(has('active', _faces(3)), isFalse);
  });

  test('History knows which sessions have results', () {
    SessionSummary sum(int faces) =>
        SessionSummary.fromSession(_session('completed'), _faces(faces));
    expect(sum(3).hasResults, isTrue);
    expect(sum(1).hasResults, isFalse);
  });

  test('Home shows values only from sessions with results', () {
    final now = _start.add(const Duration(hours: 1));
    final none = weekOverview([_session('completed')], _faces(2), now);
    expect(none.validSessions, 0);
    expect(none.avgBpm, 0);
    expect(none.hasData, isFalse);
    final one = weekOverview([_session('completed')], _faces(3), now);
    expect((one.validSessions, one.avgBpm, one.dominantEmotion),
        (1, 70, 'Happy'));
    final lastWeek =
        weekOverview([_session('completed')], _faces(3),
            now.add(const Duration(days: 7)));
    expect(lastWeek.validSessions, 0);
  });

  test('weekly chart uses only this week\'s sessions with results', () {
    final now = _start.add(const Duration(hours: 1));
    final done = [_session('completed')];
    expect(weekReadings(done, _faces(3), now), hasLength(3));
    expect(weekReadings(done, _faces(2), now), isEmpty);
    expect(weekReadings([_session('active')], _faces(3), now), isEmpty);
    expect(
        weekReadings(done, _faces(3), now.add(const Duration(days: 7))), isEmpty);
  });

  testWidgets('History says how many have results', (tester) async {
    Future<void> show(int total, int withResults) => _pump(
        tester,
        HistorySummaryCard(
            summary: HistorySummary(
                totalSessions: total,
                sessionsWithResults: withResults,
                averageBpm: 70,
                topEmotion: 'Happy',
                topEmotionPercent: 100)));
    await show(3, 2);
    expect(find.text('3 sessions · 2 with results'), findsOneWidget);
    expect(find.text('Total Sessions'), findsNothing);
    expect(find.text('Avg. BPM'), findsOneWidget);
    expect(find.text('Most Frequent'), findsOneWidget);
    await show(1, 0);
    expect(find.text('1 session · 0 with results'), findsOneWidget);
  });
}
