import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/screens/auth/login_screen.dart';
import 'package:meds_flutter_no_python/screens/auth/register_screen.dart';
import 'package:meds_flutter_no_python/screens/privacy_security_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // The sign-in screens need a Supabase client; this one never uses the network.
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

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 6000); // everything built
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('sign-in offers no switch that does nothing', (tester) async {
    await pump(tester, const LoginScreen());
    expect(find.text('Remember me'), findsNothing);
    expect(find.text('Forgot Password?'), findsOneWidget);
  });

  testWidgets('Privacy & Security offers no switch that does nothing',
      (tester) async {
    await pump(tester, const PrivacySecurityScreen());
    expect(find.text('Biometric login'), findsNothing);
    expect(find.text('Store session data'), findsNothing);
  });

  testWidgets('the consent and privacy notice name voice', (tester) async {
    await pump(tester, const RegisterScreen());
    expect(find.textContaining('voice and heart-rate'), findsOneWidget);

    await pump(tester, const PrivacySecurityScreen());
    await tester.tap(find.text('Data privacy notice'));
    await tester.pumpAndSettle();
    expect(find.textContaining('microphone'), findsOneWidget);
  });
}
