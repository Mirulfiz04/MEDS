import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/widgets/session_ai_summary_card.dart';

Future<void> pumpFailed(WidgetTester tester, String? error) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionAiSummaryCard(
            session: DetectionSession(
              sessionId: 's1',
              userId: 'u1',
              startTime: DateTime(2026, 1, 1),
              status: 'completed',
              aiSummaryStatus: 'failed',
              aiSummaryError: error,
            ),
          ),
        ),
      ),
    );

const generic = 'AI insight could not be generated. Please try again.';

void main() {
  testWidgets('a failed insight says why', (tester) async {
    await pumpFailed(tester, 'Too many AI requests. Please try again later.');
    expect(find.text('Too many AI requests. Please try again later.'),
        findsOneWidget);
  });

  testWidgets('raw exception text is not shown', (tester) async {
    await pumpFailed(tester, 'PostgrestException(message: x, code: 42501)');
    expect(find.text(generic), findsOneWidget);
  });
}
