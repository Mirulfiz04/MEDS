import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/screens/app_opening.dart';
import 'package:meds_flutter_no_python/widgets/meds_loader.dart';
import 'package:meds_flutter_no_python/widgets/opening_logo_target.dart';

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

  glideTests();
}

// The finished logo glides to where the first page draws its own logo.
class _Page extends StatefulWidget {
  final bool withLogo;
  const _Page({required this.withLogo});
  static int created = 0;
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  void initState() {
    super.initState();
    _Page.created++;
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: widget.withLogo
                ? const OpeningLogoTarget(child: SizedBox.square(dimension: 132))
                : const Text('home'),
          ),
        ),
      );
}

Rect _logo(WidgetTester tester) =>
    tester.getRect(find.byKey(const ValueKey('opening-logo')));

Future<void> _untilGliding(WidgetTester tester) async {
  await tester.pumpWidget(AppOpening(ready: Future.value(const _Page(withLogo: true))));
  await tester.pump(const Duration(milliseconds: 2400)); // animation done
  await tester.pump();
  await tester.pump();
}

void glideTests() {
  testWidgets('the logo glides to the first page\'s logo, then hands over',
      (tester) async {
    _Page.created = 0;
    await _untilGliding(tester);
    final start = _logo(tester);
    expect(start.size, const Size.square(AppOpening.tileSize));
    await tester.pump(const Duration(milliseconds: 250));
    final mid = _logo(tester);
    expect(mid.width, greaterThan(AppOpening.tileSize));
    expect(mid.width, lessThan(132));
    expect(mid.top, lessThan(start.top)); // moving up towards the corner
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('opening-logo')), findsNothing);
    // The page's own logo is back, in the place the glide ended.
    expect(find.byType(OpeningLogoTarget), findsOneWidget);
    expect(tester.widget<Opacity>(find.descendant(
        of: find.byType(OpeningLogoTarget),
        matching: find.byType(Opacity))).opacity, 1);
    expect(_Page.created, 1); // the app was never rebuilt from scratch
  });

  testWidgets('a first page with no logo: it shrinks and fades away',
      (tester) async {
    _Page.created = 0;
    await tester.pumpWidget(
        AppOpening(ready: Future.value(const _Page(withLogo: false))));
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final fading = tester.widget<Opacity>(find
        .ancestor(
            of: find.byKey(const ValueKey('opening-logo')),
            matching: find.byType(Opacity))
        .first);
    expect(fading.opacity, lessThan(1));
    expect(find.text('home'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('opening-logo')), findsNothing);
    expect(_Page.created, 1);
  });

  testWidgets('reduced motion: no glide', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(AppOpening(ready: Future.value(const _Page(withLogo: true))));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('opening-logo')), findsNothing);
  });

  testWidgets('waits briefly for a logo that appears a moment later',
      (tester) async {
    await tester.pumpWidget(AppOpening(
      waitForLogo: () => true,
      ready: Future.value(const _Late()),
    ));
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(_logo(tester).size, const Size.square(AppOpening.tileSize)); // waiting
    await tester.pump(const Duration(milliseconds: 100)); // logo has appeared
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(_logo(tester).width, greaterThan(AppOpening.tileSize));
    await tester.pumpAndSettle();
  });
}

class _Late extends StatefulWidget {
  const _Late();
  @override
  State<_Late> createState() => _LateState();
}

class _LateState extends State<_Late> {
  bool shown = false;
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 100))
        .then((_) => mounted ? setState(() => shown = true) : null);
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: shown
              ? const OpeningLogoTarget(child: SizedBox.square(dimension: 132))
              : const SizedBox(),
        ),
      );
}
