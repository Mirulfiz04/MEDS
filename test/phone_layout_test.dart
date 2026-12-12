import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/widgets/insights_empty_state.dart';
import 'package:meds_flutter_no_python/widgets/session_summary_card.dart';

// Xiaomi Mi 11 (#82): 1440x3200 px at 3.67 dpr, about 393 logical px wide.
const _phone = Size(393, 873);

Future<void> _pump(WidgetTester tester, Widget child, double scale) async {
  tester.view.physicalSize = _phone * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildLightTheme(),
    home: MediaQuery(
      data: MediaQueryData(size: _phone, textScaler: TextScaler.linear(scale)),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  ));
}

/// Text that was cut off with an ellipsis or by maxLines.
List<String> _cutText(WidgetTester tester) => tester.allRenderObjects
    .whereType<RenderParagraph>()
    .where((p) => p.didExceedMaxLines)
    .map((p) => p.text.toPlainText())
    .toList();

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('Insights empty state fits a phone at ${scale}x text (#82)',
        (tester) async {
      await _pump(
          tester,
          SizedBox(height: 380, child: InsightsEmptyState.noSessions(() {})),
          scale);
      expect(tester.takeException(), isNull);
      expect(find.text('Start New Session'), findsOneWidget);
      expect(_cutText(tester), isEmpty);
    });

    testWidgets('Session details date and times are not cut off at ${scale}x (#82)',
        (tester) async {
      final start = DateTime(2026, 11, 15, 10, 40, 41);
      await _pump(
          tester,
          SessionSummaryCard(
            session: DetectionSession(
              sessionId: 'abc',
              userId: 'u',
              startTime: start,
              endTime: start.add(const Duration(minutes: 12, seconds: 5)),
              status: 'completed',
            ),
          ),
          scale);
      expect(tester.takeException(), isNull);
      expect(_cutText(tester), isEmpty);
    });
  }
}
