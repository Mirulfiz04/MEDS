import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/widgets/admin/admin_bottom_navigation.dart';
import 'package:meds_flutter_no_python/widgets/meds_bottom_bar.dart';

void main() {
  Future<void> check(WidgetTester tester, Widget bar, String on, String off,
      {bool byLabel = false}) async {
    Finder f(String t) => byLabel ? find.bySemanticsLabel(t) : find.text(t);
    // At 130% text too: the bars have to grow rather than overflow.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(home: Scaffold(bottomNavigationBar: bar)));
    expect(tester.getSemantics(f(on)),
        containsSemantics(isButton: true, isSelected: true));
    expect(tester.getSemantics(f(off)),
        containsSemantics(isButton: true, isSelected: false));
    expect(tester.takeException(), isNull);
    handle.dispose();
  }

  testWidgets('user bar announces the selected tab', (tester) async {
    await check(tester, MedsBottomBar(index: 0, onSelect: (_) {}), 'Home', 'History',
        byLabel: true); // the bar shows only the selected tab's name
  });

  testWidgets('admin bar announces the selected tab', (tester) async {
    await check(tester, AdminBottomNavigation(index: 1, onSelect: (_) {}), 'Sessions', 'Users');
  });
}
