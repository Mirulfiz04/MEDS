import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/main.dart';
import 'package:meds_flutter_no_python/screens/home_screen.dart';
import 'package:meds_flutter_no_python/screens/profile_screen.dart';
import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/widgets/desktop_sidebar.dart';
import 'package:meds_flutter_no_python/widgets/meds_bottom_bar.dart';
import 'package:meds_flutter_no_python/widgets/overview_cards.dart';
import 'package:meds_flutter_no_python/widgets/page_column.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// The signed-in website above 1024 px: a sidebar and Home in two columns.
Future<void> _show(WidgetTester tester, double width,
    {Future<void> Function()? onSignOut}) async {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await _settle(
      tester,
      MaterialApp(
        theme: buildLightTheme(),
        builder: (context, child) => PageColumn(child: child!),
        home: MainShell(cameras: const [], onSignOut: onSignOut),
      ));
}

// Roboto from the SDK cache, when this machine has it (CI does not).
bool _realFont = false;

Future<void> _loadFont() async {
  final dir = Directory('${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts');
  if (!dir.existsSync()) return;
  final found = dir.listSync().whereType<File>().where(
      (f) => f.path.toLowerCase().endsWith('roboto-regular.ttf'));
  if (found.isEmpty) return;
  final data = ByteData.sublistView(found.first.readAsBytesSync());
  for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
    await (FontLoader(family)..addFont(Future.value(data))).load();
  }
  _realFont = true;
}

Future<void> _settle(WidgetTester tester, [Widget? app]) async {
  // The test font's letters are far wider than real ones, so without Roboto
  // an overflow says nothing about the layout.
  final report = FlutterError.onError;
  if (!_realFont) {
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) {
        report?.call(details);
      }
    };
  }
  try {
    if (app != null) await tester.pumpWidget(app);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  } finally {
    FlutterError.onError = report;
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await _loadFont();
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
  setUp(() => debugWebsite = true);
  tearDown(() {
    debugWebsite = null;
    heartRateOn.value = false;
  });

  for (final width in [390.0, 768.0, 1024.0]) {
    testWidgets('${width.toInt()} wide keeps the bottom menu', (tester) async {
      await _show(tester, width);
      expect(find.byType(MedsBottomBar), findsOneWidget);
      expect(find.byType(DesktopSidebar), findsNothing);
      expect(tester.getSize(find.byType(HomeScreen)).width,
          width < 480 ? width : 480);
    });
  }

  testWidgets('the app (not the website) stays a phone column', (tester) async {
    debugWebsite = false;
    await _show(tester, 1440);
    expect(find.byType(DesktopSidebar), findsNothing);
    expect(tester.getSize(find.byType(HomeScreen)).width, 480);
  });

  for (final width in [1025.0, 1440.0]) {
    for (final heart in [false, true]) {
      testWidgets('${width.toInt()} wide, heart rate $heart: sidebar and grid',
          (tester) async {
        heartRateOn.value = heart;
        await _show(tester, width);
        expect(tester.takeException(), isNull);
        expect(find.byType(DesktopSidebar), findsOneWidget);
        expect(find.byType(MedsBottomBar), findsNothing);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byTooltip('Menu'), findsNothing);
        for (final label in [
          'Home', 'History', 'Insights', 'Profile', 'Go Live', 'Sign out' //
        ]) {
          expect(
              find.descendant(
                  of: find.byType(DesktopSidebar), matching: find.text(label)),
              findsOneWidget);
        }
        Offset at(String text) => tester.getTopLeft(find.text(text));
        // Status | AI Insight, then the overview, then Trends | Recent.
        expect(at('AI Insight').dx, greaterThan(at('Current Status').dx));
        expect(at('AI Insight').dy, lessThan(at('Quick Overview').dy));
        expect(at('Weekly Trends').dy, greaterThan(at('Quick Overview').dy));
        expect(at('Recent Session').dy, at('Weekly Trends').dy);
        expect(at('Recent Session').dx, greaterThan(at('Weekly Trends').dx));
        expect(find.byType(OverviewCard), findsNWidgets(heart ? 4 : 3));
      });
    }
  }

  testWidgets('other tabs stay a phone column beside the sidebar',
      (tester) async {
    await _show(tester, 1440);
    await tester.tap(find.descendant(
        of: find.byType(DesktopSidebar), matching: find.text('Profile')));
    await _settle(tester);
    final context = tester.element(find.descendant(
        of: find.byType(ProfileScreen), matching: find.byType(Scaffold)));
    expect(MediaQuery.sizeOf(context).width, 480);
    expect(find.byType(DesktopSidebar), findsOneWidget);
  });

  testWidgets('Sign out asks first, and Cancel stays signed in', (tester) async {
    var signedOut = 0;
    await _show(tester, 1440, onSignOut: () async => signedOut++);
    final signOut = find.descendant(
        of: find.byType(DesktopSidebar), matching: find.text('Sign out'));
    await tester.tap(signOut);
    await _settle(tester);
    expect(find.text('Log out?'), findsOneWidget);
    expect(signedOut, 0);
    await tester.tap(find.text('Cancel'));
    await _settle(tester);
    expect(find.text('Log out?'), findsNothing);
    expect(signedOut, 0);

    await tester.tap(signOut);
    await _settle(tester);
    await tester.tap(find.text('Log Out'));
    await _settle(tester);
    expect(signedOut, 1);
  });

  testWidgets('a page opened from the shell is the phone column',
      (tester) async {
    await _show(tester, 1440);
    Navigator.of(tester.element(find.byType(MainShell))).push(MaterialPageRoute(
        builder: (_) => const Scaffold(key: Key('pushed'))));
    await _settle(tester);
    final page = tester.getRect(find.byKey(const Key('pushed')));
    expect(page.width, 480);
    expect(page.center.dx, 720);
  });
}
