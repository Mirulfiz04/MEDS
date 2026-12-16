import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/screens/auth/login_screen.dart';
import 'package:meds_flutter_no_python/screens/session_readiness_screen.dart';
import 'package:meds_flutter_no_python/widgets/meds_bottom_bar.dart';
import 'package:meds_flutter_no_python/widgets/session_control_buttons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Finder _id(String id) => find.byWidgetPredicate(
    (w) => w is Semantics && w.properties.identifier == id);

void main() {
  // The heart-rate switch only exists with a heart-rate device chosen.
  setUp(() => heartRateOn.value = true);
  tearDown(() => heartRateOn.value = false);

  // LoginScreen needs a Supabase client; this one never touches the network.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  });

  testWidgets('sign-in fields keep their label after typing', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pump(const Duration(seconds: 1));

    // Device flows match the whole label, so the hint must not repeat it.
    expect(tester.getSemantics(_id('login_email')).label, 'Email');
    expect(tester.getSemantics(_id('login_password')).label, 'Password');

    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
    await tester.pumpAndSettle();

    for (final (id, label) in [
      ('login_email', 'Email'),
      ('login_password', 'Password'),
    ]) {
      final node = tester.getSemantics(_id(id));
      expect(node.identifier, id);
      expect(node.label, label, reason: node.toStringDeep());
    }
    // Label and typed text sit on the same node, i.e. on the field itself.
    expect(tester.getSemantics(_id('login_email')).value, 'a@b.com');
    for (final id in ['login_submit', 'login_register']) {
      expect(_id(id), findsOneWidget);
    }
    expect(find.byTooltip('Show password'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('each readiness switch id is a node of its own row',
      (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.devicePixelRatio = 1; // tall enough to build every card
    tester.view.physicalSize = const Size(800, 3000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: SessionReadinessScreen(cameras: const [], onOpenTab: (_) {})));
    await tester.pump(const Duration(seconds: 1));

    for (final (id, title) in [
      ('face_switch', 'Face recognition'),
      ('heart_sensor_switch', 'Heart-rate sensor'),
    ]) {
      final node = tester.getSemantics(_id(id));
      expect(node.identifier, id, reason: node.toStringDeep());
      expect(node.rect.size,
          tester.getSize(find.widgetWithText(SwitchListTile, title)),
          reason: id);
    }

    await tester.pumpWidget(const SizedBox()); // stops the live sensor timers
    await tester.pump(const Duration(seconds: 30));
    handle.dispose();
  });

  testWidgets('nav and session buttons have identifiers', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SessionControlButtons(
            paused: false, onPauseResume: () {}, onStop: () {}),
        bottomNavigationBar: MedsBottomBar(index: 0, onSelect: (_) {}),
      ),
    ));
    for (final id in [
      'nav_home', 'nav_history', 'nav_insights', 'nav_profile',
      'session_pause', 'session_stop',
    ]) {
      expect(_id(id), findsOneWidget, reason: id);
    }
  });
}
