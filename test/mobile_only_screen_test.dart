import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/widgets/mobile_only_screen.dart';

Widget _app(Widget child) => MaterialApp(home: child);

void main() {
  testWidgets('offers the Android download and a way to History', (tester) async {
    int? tab;
    await tester.pumpWidget(_app(MobileOnlyScreen(onOpenTab: (i) => tab = i)));

    expect(find.text('Live detection works in the Android app'), findsOneWidget);
    expect(find.text('Get the Android app'), findsOneWidget);
    expect(find.textContaining('releases/latest'), findsOneWidget);

    await tester.tap(find.text('View my sessions'));
    expect(tab, 1);
  });

  testWidgets('iPhone: no APK button, says Android-only', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(_app(const MobileOnlyScreen()));

      expect(find.text('Get the Android app'), findsNothing);
      expect(find.textContaining('Android-only for now'), findsOneWidget);
      expect(find.text('View my sessions'), findsOneWidget);
    } finally {
      // Must be reset inside the test: Flutter checks it before tearDown runs.
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
