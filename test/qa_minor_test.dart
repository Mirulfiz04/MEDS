import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/app_notification.dart';

import 'package:meds_flutter_no_python/services/ai_summary_service.dart';
import 'package:meds_flutter_no_python/services/notification_service.dart';
import 'package:meds_flutter_no_python/services/supabase_service.dart';
import 'package:meds_flutter_no_python/widgets/emotion_result_cards.dart';

/// A session with no readings; records the status that gets stored.
class _EmptySession implements SupabaseService {
  String? status;
  String? error;

  @override
  dynamic noSuchMethod(Invocation i) {
    if (i.memberName == #fetchReadingsForSession) {
      return Future.value(<Never>[]);
    }
    if (i.memberName == #setSessionAiStatus) {
      status = i.positionalArguments[1] as String;
      error = i.namedArguments[#error] as String?;
      return Future<void>.value();
    }
    return super.noSuchMethod(i);
  }
}

void main() {
  setUp(notifications.reset);
  tearDown(notifications.reset);

  // #160: retrying cannot succeed, so there is nothing to alert about.
  test('a session with no readings raises no failure alert', () async {
    final db = _EmptySession();
    expect(await AiSummaryService(svc: db).generateForSession('s1'), isNull);
    expect(db.status, 'failed');
    expect(db.error, 'No readings to analyze.');
    expect(
        notifications.items
            .where((n) => n.type == NotificationType.aiSummaryFailed),
        isEmpty);
  });

  // #161: the card beside the camera is narrow on a phone.
  testWidgets('the emotion card shows its label and value whole',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 160,
          child: EmotionResultCards(
              emotion: 'Detecting...', confidence: 0, state: 'Calm'),
        ),
      ),
    ));
    for (final text in ['Detected Emotion', 'Detecting…']) {
      final p = tester.renderObject<RenderParagraph>(find.text(text));
      expect(p.didExceedMaxLines, isFalse, reason: text);
      // Laid out at least as wide as its longest word: nothing is clipped.
      expect(p.size.width, greaterThanOrEqualTo(p.getMinIntrinsicWidth(100)),
          reason: text);
    }
  });
}
