import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/screens/app_opening.dart';
import 'package:meds_flutter_no_python/widgets/meds_loader.dart';

const _home =
    Directionality(textDirection: TextDirection.ltr, child: Text('home'));

void main() {
  testWidgets('shows the app after the animation, not before', (tester) async {
    await tester.pumpWidget(AppOpening(ready: Future.value(_home)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('home'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('slow startup: waits for the app, then adds no extra time',
      (tester) async {
    final ready = Completer<Widget>();
    await tester.pumpWidget(AppOpening(ready: ready.future));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('home'), findsNothing);
    expect(find.byType(MedsLoader), findsOneWidget);
    ready.complete(_home);
    await tester.pump();
    await tester.pump();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a tap skips the animation', (tester) async {
    await tester.pumpWidget(AppOpening(ready: Future.value(_home)));
    await tester.pump();
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('reduced motion: no animation', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final ready = Completer<Widget>();
    await tester.pumpWidget(AppOpening(ready: ready.future));
    expect(find.bySemanticsLabel(RegExp('MEDS.*Loading', dotAll: true)), findsOneWidget);
    expect(find.byType(MedsLoader), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    ready.complete(_home);
    await tester.pump();
    await tester.pump();
    expect(find.text('home'), findsOneWidget);
  });
}
