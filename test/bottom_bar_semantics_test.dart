import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/widgets/admin/admin_bottom_navigation.dart';
import 'package:meds_flutter_no_python/widgets/meds_bottom_bar.dart';

void main() {
  Future<void> check(WidgetTester tester, Widget bar, String on, String off) async {
    // At 130% text too: the bars have to grow rather than overflow.
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(home: Scaffold(bottomNavigationBar: bar)));
    expect(tester.getSemantics(find.text(on)),
        containsSemantics(isButton: true, isSelected: true));
    expect(tester.getSemantics(find.text(off)),
        containsSemantics(isButton: true, isSelected: false));
    expect(tester.takeException(), isNull);
    handle.dispose();
  }

  testWidgets('user bar announces the selected tab', (tester) async {
    await check(tester, MedsBottomBar(index: 0, onSelect: (_) {}), 'Home', 'History');
  });

  testWidgets('admin bar announces the selected tab', (tester) async {
    await check(tester, AdminBottomNavigation(index: 1, onSelect: (_) {}), 'Sessions', 'Users');
  });
}
