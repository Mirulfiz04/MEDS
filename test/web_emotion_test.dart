import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/emotion_labels.dart';
import 'package:meds_flutter_no_python/widgets/mobile_only_screen.dart';

void main() {
  test('labels.txt lines become display labels, CRLF and indices included', () {
    expect(parseEmotionLabels('angry\r\nsuprise\r\n\n3 happy\n'),
        ['Angry', 'Surprise', 'Happy']);
  });

  test('probabilities are normalised; garbage gives none', () {
    expect(normaliseProbabilities([0.2, 0.2, 0.6]), [0.2, 0.2, 0.6]);
    expect(normaliseProbabilities([1, double.nan, -1, 1]), [0.5, 0, 0, 0.5]);
    expect(normaliseProbabilities([0, 0]), isEmpty);
  });

  testWidgets('web without a camera explains how to allow it', (tester) async {
    int? tab;
    await tester.pumpWidget(MaterialApp(
        home: MobileOnlyScreen(noCamera: true, onOpenTab: (i) => tab = i)));

    expect(find.text('No camera available'), findsOneWidget);
    expect(find.textContaining('Allow camera access'), findsOneWidget);
    await tester.tap(find.text('View my sessions'));
    expect(tab, 1);
  });
}
