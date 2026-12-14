import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meds_flutter_no_python/models/ai_insight.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/services/insight_cache.dart';
import 'package:meds_flutter_no_python/widgets/ai_insight_card.dart';
import 'package:meds_flutter_no_python/widgets/insights_ai_card.dart';
import 'package:meds_flutter_no_python/widgets/session_ai_summary_card.dart';

const _insight = AiInsight(
  emotionalSummary: 'You seemed calm.',
  stressLevel: 'Low',
  suggestion: 'Take a short walk.',
  trendAnalysis: 'You got calmer.',
  recommendations: ['Sleep early.'],
);

/// Every card that shows an insight must show the short view.
Future<void> _expectShortView(WidgetTester tester, Widget card) async {
  await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: SingleChildScrollView(child: card))));
  await tester.pumpAndSettle();

  expect(find.text('You seemed calm.'), findsOneWidget);
  expect(find.text('Take a short walk.'), findsOneWidget);
  expect(find.textContaining('not a medical diagnosis'), findsOneWidget);
  expect(find.text('You got calmer.'), findsNothing);
  expect(find.text('Sleep early.'), findsNothing);

  await tester.tap(find.text('More'));
  await tester.pumpAndSettle();
  expect(find.text('You got calmer.'), findsOneWidget);
  expect(find.text('Sleep early.'), findsOneWidget);
  expect(find.text('Take a short walk.'), findsOneWidget);
}

void main() {
  testWidgets('session card', (tester) async {
    await _expectShortView(
        tester,
        SessionAiSummaryCard(
          session: DetectionSession(
            sessionId: 's',
            userId: 'u',
            startTime: DateTime(2026, 1, 1),
            status: 'completed',
            aiSummaryStatus: 'completed',
            aiSummary: _insight,
          ),
        ));
  });

  testWidgets('insights screen card', (tester) async {
    await _expectShortView(
        tester,
        InsightsAiCard(
          enough: true,
          fetchReadings: () async => [
            EmotionReading(
                id: 1,
                createdAt: DateTime(2026, 1, 1),
                emotion: 'Happy',
                confidence: 90,
                hr: 70,
                spo2: 98,
                sensorQuality: 'GOOD')
          ],
          generate: (_) async => _insight,
        ));
  });

  testWidgets('home card (cached insight)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await InsightCache.save('k', insight: _insight, marker: 'old');
    await _expectShortView(
        tester,
        AiInsightCard(
          autoGenerate: true,
          cacheKey: 'k',
          fetchReadings: () async => const [],
        ));
  });

  test('an insight stored before "suggestion" existed still reads well', () {
    final old = AiInsight.fromJson({
      'emotionalSummary': 's',
      'stressLevel': 'Low',
      'trendAnalysis': 't',
      'recommendations': ['first', 'second'],
    });
    expect(old.suggestion, 'first');
    expect(old.moreTips, ['second']);
    expect(old.allTips, ['first', 'second']);
    expect(_insight.allTips, ['Take a short walk.', 'Sleep early.']);
    expect(AiInsight.fromJson(_insight.toJson()).suggestion,
        'Take a short walk.');
  });
}
