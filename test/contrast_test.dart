import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/widgets/ui_kit.dart';

const _palette = [
  MedsColors.green,
  MedsColors.greenDark,
  MedsColors.amber,
  MedsColors.red,
  MedsColors.coral,
  MedsColors.blue,
  MedsColors.teal,
  MedsColors.purple,
  MedsColors.pink,
  MedsColors.accent,
];

void main() {
  test('contrast matches known WCAG values', () {
    expect(MedsColors.contrast(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(MedsColors.contrast(Colors.white, Colors.white), 1);
  });

  for (final bg in [
    Colors.white,
    MedsColors.lightBg,
    MedsColors.darkSurface,
    MedsColors.darkBg,
  ]) {
    test('every palette colour reads at 4.5:1 as text on $bg (#66)', () {
      // textOf picks its reference by theme: the page grey or the dark card.
      final ref = bg.computeLuminance() < 0.5
          ? MedsColors.darkSurface
          : MedsColors.lightBg;
      for (final c in _palette) {
        final t = MedsColors.readableOn(ref, c);
        expect(MedsColors.contrast(t, bg), greaterThanOrEqualTo(4.5),
            reason: '$c -> $t on $bg');
      }
    });
  }

  test('a colour that already passes is kept', () {
    expect(MedsColors.readableOn(Colors.white, MedsColors.lightText),
        MedsColors.lightText);
  });

  for (final dark in [false, true]) {
    testWidgets('Pill text reads at 4.5:1 on its tint (dark: $dark, #66)',
        (tester) async {
      for (final c in [MedsColors.green, MedsColors.amber, MedsColors.red]) {
        await tester.pumpWidget(MaterialApp(
          theme: dark ? buildDarkTheme() : buildLightTheme(),
          home: Scaffold(body: Center(child: Pill(text: 'OK', color: c))),
        ));
        final text = tester.widget<Text>(find.text('OK'));
        final surface = dark ? MedsColors.darkSurface : Colors.white;
        final tint = Color.alphaBlend(c.withValues(alpha: 0.15), surface);
        expect(MedsColors.contrast(text.style!.color!, tint),
            greaterThanOrEqualTo(4.5),
            reason: '$c pill');
      }
    });
  }
}
