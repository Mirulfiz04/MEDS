import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/widgets/desktop_sidebar.dart';
import 'package:meds_flutter_no_python/widgets/meds_bottom_bar.dart';

Widget _sidebar(int index) => MaterialApp(
      home: Scaffold(
        body: DesktopSidebar(
          index: index,
          onSelect: (_) {},
          onLive: () {},
          onSignOut: () {},
        ),
      ),
    );

Widget _bar(int index, [ValueChanged<int>? onSelect]) => MaterialApp(
      home: Scaffold(
        bottomNavigationBar:
            MedsBottomBar(index: index, onSelect: onSelect ?? (_) {}),
      ),
    );

double _highlightTop(WidgetTester t) =>
    t.getTopLeft(find.byKey(const Key('nav_highlight'))).dy;

double _itemTop(WidgetTester t, String label) =>
    t.getTopLeft(find.widgetWithText(InkWell, label)).dy;

void main() {
  group('sidebar highlight', () {
    testWidgets('sits on the selected item', (t) async {
      await t.pumpWidget(_sidebar(2));
      await t.pumpAndSettle();
      expect(_highlightTop(t), _itemTop(t, 'Insights'));
    });

    testWidgets('slides to the new item instead of jumping', (t) async {
      await t.pumpWidget(_sidebar(0));
      await t.pumpAndSettle();
      final from = _highlightTop(t);
      await t.pumpWidget(_sidebar(3));
      await t.pump(const Duration(milliseconds: 80));
      final mid = _highlightTop(t);
      expect(mid, greaterThan(from));
      expect(mid, lessThan(_itemTop(t, 'Profile')));
      await t.pumpAndSettle();
      expect(_highlightTop(t), _itemTop(t, 'Profile'));
    });

    testWidgets('keeps the test ids', (t) async {
      final h = t.ensureSemantics();
      await t.pumpWidget(_sidebar(1));
      for (final id in [
        'nav_home', 'nav_history', 'nav_insights', 'nav_profile', 'nav_live',
        'nav_sign_out'
      ]) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
      }
      h.dispose();
    });
  });

  group('bottom bar', () {
    testWidgets('only the active tab shows its name', (t) async {
      await t.pumpWidget(_bar(1));
      await t.pumpAndSettle();
      expect(find.text('History'), findsOneWidget);
      for (final other in ['Home', 'Insights', 'Profile']) {
        expect(find.text(other), findsNothing, reason: other);
      }
      expect(find.text('Live'), findsOneWidget);
    });

    testWidgets('the active pill is wider than an icon-only tab', (t) async {
      t.view.physicalSize = const Size(390, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(_bar(0));
      await t.pumpAndSettle();
      final pill = t.getSize(find.byKey(const Key('nav_pill_0'))).width;
      final plain = t.getSize(find.byKey(const Key('nav_pill_1'))).width;
      expect(pill, greaterThan(plain));
    });

    testWidgets('tabs still announce their names and ids', (t) async {
      final h = t.ensureSemantics();
      await t.pumpWidget(_bar(0));
      await t.pumpAndSettle();
      for (final (id, label) in [
        ('nav_home', 'Home'),
        ('nav_history', 'History'),
        ('nav_insights', 'Insights'),
        ('nav_profile', 'Profile'),
      ]) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }
      h.dispose();
    });

    testWidgets('tapping an icon-only tab selects its page index', (t) async {
      int? picked;
      await t.pumpWidget(_bar(0, (i) => picked = i));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.person_outline));
      expect(picked, 3);
      await t.tap(find.byIcon(Icons.insights_outlined));
      expect(picked, 2);
    });

    testWidgets('no tab selected (Live screen): no pill, no names', (t) async {
      await t.pumpWidget(_bar(-1));
      await t.pumpAndSettle();
      expect(find.text('Home'), findsNothing);
      expect(find.text('Profile'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('fits a narrow phone at 130% text', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        t.view.reset();
        t.platformDispatcher.clearTextScaleFactorTestValue();
      });
      for (var i = 0; i < 4; i++) {
        await t.pumpWidget(_bar(i));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'tab $i');
      }
    });
  });
}
