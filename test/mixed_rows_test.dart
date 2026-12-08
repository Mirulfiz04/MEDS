import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/admin_dashboard_models.dart';
import 'package:meds_flutter_no_python/models/admin_session_detail.dart';
import 'package:meds_flutter_no_python/models/admin_sessions_model.dart';
import 'package:meds_flutter_no_python/models/admin_user_detail.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/services/ai_service.dart';
import 'package:meds_flutter_no_python/services/trend_service.dart';

final _now = DateTime(2026, 6, 20, 10, 10);

final _session = DetectionSession(
  sessionId: 's',
  userId: 'u',
  startTime: DateTime(2026, 6, 20, 10),
  endTime: _now,
  status: 'completed',
  aiSummaryStatus: 'none',
);

EmotionReading _row(int minute, String emotion) => EmotionReading(
      id: minute,
      createdAt: DateTime(2026, 6, 20, 10, minute),
      emotion: emotion,
      confidence: emotion == EmotionReading.noEmotion ? 0 : 90,
      hr: 70,
      spo2: 98,
      sensorQuality: 'GOOD',
      sessionId: 's',
      userId: 'u',
    );

/// Three heart-rate-only rows outnumber the one row that has an emotion.
final _mixed = [
  _row(1, EmotionReading.noEmotion),
  _row(2, 'Sad'),
  _row(8, EmotionReading.noEmotion),
  _row(9, EmotionReading.noEmotion),
];
final _pulseOnly = [_row(1, EmotionReading.noEmotion)];

Future<String> _sentToAi(List<EmotionReading> rows) async {
  var sent = '';
  final ai = AiService(invoke: (name, {body}) async {
    sent = '$body';
    throw Exception('stop here');
  });
  await ai.generateInsight(rows.reversed.toList()).then((_) {},
      onError: (_) {});
  return sent;
}

void main() {
  test('rows without an emotion are never counted as one', () {
    final detail =
        SessionDetailData.build(session: _session, readings: _mixed);
    expect(detail.dominantEmotion, 'Sad');
    expect(detail.finalState, 'Stressed');
    expect(detail.emotionTimeline.map((s) => s.emotion), ['Sad']);

    expect(
        UserDetailStats.build(sessions: [_session], readings: _mixed)
            .dominantEmotion,
        'Sad');
    expect(
        MonitorSessionsData.build(
                users: [], sessions: [_session], readings: _mixed, now: _now)
            .sessions
            .single
            .emotion,
        'Sad');

    final slice = DashboardData.build(
            users: [],
            sessions: [_session],
            readings: _mixed,
            totalReadings: 4,
            now: _now)
        .emotions
        .single;
    expect((slice.emotion, slice.percent), ('Sad', 100));

    expect(SessionStat.fromReadings(_now, _mixed).dominantEmotion, 'Sad');
  });

  test('a pulse-only session has no emotion at all', () {
    final detail =
        SessionDetailData.build(session: _session, readings: _pulseOnly);
    expect(detail.dominantEmotion, '—');
    expect(detail.finalState, '—');
    expect(detail.emotionTimeline, isEmpty);
    expect(SessionStat.fromReadings(_now, _pulseOnly).dominantEmotion, '—');
  });

  test('the AI is not told that a dash is an emotion', () async {
    final mixed = await _sentToAi(_mixed);
    expect(mixed, contains('- Sad: 1 (100%)'));
    expect(mixed, isNot(contains('- —')));
    final pulse = await _sentToAi(_pulseOnly);
    expect(pulse, contains('Emotion: not measured'));
    expect(pulse, isNot(contains('- —')));
  });
}
