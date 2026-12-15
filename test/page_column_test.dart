import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/admin_dashboard_models.dart';
import 'package:meds_flutter_no_python/models/user_profile.dart';
import 'package:meds_flutter_no_python/screens/admin/admin_dashboard_screen.dart';
import 'package:meds_flutter_no_python/screens/admin/admin_sessions_screen.dart';
import 'package:meds_flutter_no_python/screens/admin/admin_settings_screen.dart';
import 'package:meds_flutter_no_python/screens/admin/admin_users_screen.dart';
import 'package:meds_flutter_no_python/screens/auth/login_screen.dart';
import 'package:meds_flutter_no_python/screens/auth/register_screen.dart';
import 'package:meds_flutter_no_python/screens/connected_devices_screen.dart';
import 'package:meds_flutter_no_python/screens/edit_profile_screen.dart';
import 'package:meds_flutter_no_python/screens/notification_settings_screen.dart';
import 'package:meds_flutter_no_python/screens/privacy_security_screen.dart';
import 'package:meds_flutter_no_python/screens/profile_screen.dart';
import 'package:meds_flutter_no_python/services/profile_repository.dart';
import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/viewmodels/profile_view_model.dart';
import 'package:meds_flutter_no_python/widgets/page_column.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_dashboard_test.dart' show FakeDashboardSource;
import 'admin_sessions_test.dart' show FakeSessionsSource;
import 'admin_users_test.dart' show FakeUsersSource;

// One centred column on wide screens, nothing changed below its width. Every
// screen below is shown at phone, tablet and desktop width with fake data.
const _widths = [390.0, 768.0, 1440.0];

Future<void> _show(WidgetTester tester, double width, Widget home) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildLightTheme(),
    builder: (context, child) => PageColumn(child: child!),
    home: home,
  ));
  await tester.pump(const Duration(seconds: 1));
}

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

  UserProfile person(String role) => UserProfile(
      id: role,
      name: 'Pat',
      email: 'pat@x.com',
      role: role,
      createdAt: DateTime(2026, 1, 1));

  final screens = <String, Widget Function()>{
    'sign in': () => const LoginScreen(),
    'register': () => const RegisterScreen(),
    'profile': () => ProfileScreen(
        repository: SampleProfileRepository(), onSignOut: () async {}),
    'edit profile': () => EditProfileScreen(
        vm: ProfileViewModel(repository: SampleProfileRepository())),
    'notification settings': () => const NotificationSettingsScreen(),
    'connected devices': () => const ConnectedDevicesScreen(),
    'privacy and security': () => const PrivacySecurityScreen(),
    'admin dashboard': () => AdminDashboardScreen(
        source: FakeDashboardSource(
            data: DashboardData.build(
                users: [],
                sessions: [],
                readings: [],
                totalReadings: 0,
                now: DateTime(2026, 6, 21, 14)))),
    'admin sessions': () => AdminSessionsScreen(source: FakeSessionsSource()),
    'admin users': () =>
        AdminUsersScreen(source: FakeUsersSource([person('user')])),
    'admin settings': () =>
        AdminSettingsScreen(profileLoader: () async => person('admin')),
  };

  testWidgets('the page gradient carries on past the column edges',
      (tester) async {
    const g = LinearGradient(colors: [Colors.white, Colors.purple]);
    Gradient? outside() => (tester
            .widget<DecoratedBox>(find
                .descendant(
                    of: find.byType(PageColumn),
                    matching: find.byType(DecoratedBox))
                .first)
            .decoration as BoxDecoration)
        .gradient;
    await _show(tester, 1440,
        const Scaffold(body: PageBackdrop(gradient: g, child: SizedBox.expand())));
    await tester.pump();
    await tester.pump();
    expect(outside(), g);
    await _show(tester, 1440, const Scaffold(body: SizedBox.expand()));
    await tester.pump();
    await tester.pump();
    expect(outside(), isNull);
  });

  for (final entry in screens.entries) {
    for (final width in _widths) {
      testWidgets('${entry.key} stays in the column at ${width.toInt()} wide',
          (tester) async {
        await _show(tester, width, entry.value());
        expect(tester.takeException(), isNull);

        final page = tester.getRect(find.byType(Scaffold).first);
        expect(page.width, width < kPageColumnWidth ? width : kPageColumnWidth);
        expect(page.center.dx, closeTo(width / 2, 0.5)); // centred
        // Nothing inside is wider than the column.
        final column = page.width;
        for (final box in tester.allRenderObjects.whereType<RenderBox>()) {
          if (!box.hasSize || box.size.width >= width) continue;
          expect(box.size.width, lessThanOrEqualTo(column + 0.5),
              reason: '${box.runtimeType} is wider than the column');
        }
      });
    }
  }
}
