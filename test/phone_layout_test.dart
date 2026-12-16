import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/widgets/overview_cards.dart';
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
  // These are about the screens with a heart-rate device chosen.
  setUp(() => heartRateOn.value = true);
  tearDown(() => heartRateOn.value = false);

  for (final scale in [1.0, 1.25, 1.3]) {
    testWidgets('Insights empty state fits a phone at ${scale}x text (#82)',
        (tester) async {
      await _pump(
          tester,
          ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 380),
              child: InsightsEmptyState.noSessions(() {})),
          scale);
      expect(tester.takeException(), isNull);
      expect(_cutText(tester), isEmpty);
      // The box grows with its content, so the button is not scrolled out of view.
      final box = tester.getRect(find.byType(InsightsEmptyState));
      final button = tester.getRect(find.ancestor(
          of: find.text('Start New Session'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)));
      expect(button.bottom, lessThanOrEqualTo(box.bottom));
    });

    testWidgets(
        'Session details date and times are not cut off at ${scale}x (#82)',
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
      // Not shrunk to fit either: #68 keeps text at 12 px or more.
      expect(find.byType(FittedBox), findsNothing);
      for (final t in ['15 Nov 2026', '10:40:41 AM', '10:52:46 AM']) {
        expect(find.text(t), findsOneWidget);
      }
    });

    testWidgets('Home overview values are not cut off at ${scale}x (#82)',
        (tester) async {
      // avgStress 2.5 reads 'Moderate', the longest level ("Moder..." on the Mi 11).
      await _pump(
          tester,
          const OverviewCards(
              sessions: 22, avgHr: 72, emotion: 'Surprise', stress: 2.5),
          scale);
      expect(tester.takeException(), isNull);
      // Values only: the test font's square glyphs make labels wider than on a
      // phone, and the same rule can't bound the shrunk size (~16 px on the Mi 11).
      final cut = _cutText(tester);
      for (final t in ['Moderate', 'Surprise', '72']) {
        expect(cut.where((c) => c.contains(t)), isEmpty, reason: t);
        expect(
            find.ancestor(
                of: find.textContaining(t, findRichText: true),
                matching: find.byType(FittedBox)),
            findsOneWidget,
            reason: t);
      }
    });
  }
}
