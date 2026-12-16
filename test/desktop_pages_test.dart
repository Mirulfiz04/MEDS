import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/main.dart';
import 'package:meds_flutter_no_python/models/session_summary.dart';
import 'package:meds_flutter_no_python/screens/history_screen.dart';
import 'package:meds_flutter_no_python/screens/insights_screen.dart';
import 'package:meds_flutter_no_python/screens/profile_screen.dart';
import 'package:meds_flutter_no_python/screens/settings_screen.dart';
import 'package:meds_flutter_no_python/services/session_repository.dart';
import 'package:meds_flutter_no_python/theme/app_theme.dart';
import 'package:meds_flutter_no_python/widgets/desktop_sidebar.dart';
import 'package:meds_flutter_no_python/widgets/emotion_distribution_chart.dart';
import 'package:meds_flutter_no_python/widgets/page_column.dart';
import 'package:meds_flutter_no_python/widgets/session_history_card.dart';
import 'package:meds_flutter_no_python/widgets/weekly_trend_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'insights_test.dart' show FakeSource, session, validReadings;

// History, Insights, Profile and Settings on the website above 1024 px.

class _Sessions implements SessionRepository {
  @override
  Future<List<SessionSummary>> loadSessions() async {
    final now = DateTime.now();
    return [
      for (var i = 0; i < 6; i++)
        SessionSummary(
          sessionId: '$i',
          userId: 'u',
          startTime: now,
          endTime: now,
          duration: const Duration(minutes: 5),
          dominantEmotion: 'Happy',
          emotionConfidence: 88,
          averageBpm: 78,
          minimumBpm: 68,
          maximumBpm: 88,
          finalState: 'Calm',
          aiSummaryStatus: AiSummaryStatus.completed,
          aiSummary: null,
          status: 'completed',
          createdAt: now,
        ),
    ];
  }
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
  // Without Roboto the test font is far too wide for overflows to mean much.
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
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  } finally {
    FlutterError.onError = report;
  }
}

Future<void> _show(WidgetTester tester, double width, Widget home) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await _settle(
      tester,
      MaterialApp(
        theme: buildLightTheme(),
        builder: (context, child) => PageColumn(child: child!),
        home: home,
      ));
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
  tearDown(() => debugWebsite = null);

  // What MainShell provides above 1024 px.
  Widget desktopShell(Widget child) {
    desktopShells.value++;
    addTearDown(() => desktopShells.value--);
    return DesktopShell(child: child);
  }

  Widget history() => HistoryScreen(
      cameras: const [], onOpenTab: (_) {}, repository: _Sessions());

  for (final (width, perRow) in [(1440.0, 3), (1025.0, 2)]) {
    testWidgets('History at ${width.toInt()}: $perRow sessions per row',
        (tester) async {
      await _show(tester, width, desktopShell(history()));
      final tops = tester
          .widgetList(find.byType(SessionHistoryCard))
          .map((w) => tester.getTopLeft(find.byWidget(w)).dy)
          .toList();
      expect(tops.where((y) => y == tops.first), hasLength(perRow));
      expect(find.byTooltip('Menu'), findsNothing);
    });
  }

  testWidgets('History on a phone: one session per row', (tester) async {
    await _show(tester, 390, history());
    final cards = find.byType(SessionHistoryCard);
    expect(tester.getTopLeft(cards.at(1)).dy,
        greaterThan(tester.getTopLeft(cards.at(0)).dy));
    expect(find.byTooltip('Menu'), findsOneWidget);
  });

  for (final desktop in [true, false]) {
    testWidgets('Insights charts are ${desktop ? 'side by side' : 'stacked'}',
        (tester) async {
      Widget screen = InsightsScreen(
        cameras: const [],
        onOpenTab: (_) {},
        source: FakeSource(
            [session('a', DateTime.now())], validReadings('a', 'Happy', 70)),
      );
      if (desktop) screen = desktopShell(screen);
      await _show(tester, desktop ? 1440 : 460, screen);
      final trend = tester.getTopLeft(find.byType(WeeklyTrendChart));
      final pie = tester.getTopLeft(find.byType(EmotionDistributionChart));
      if (desktop) {
        expect(pie.dy, trend.dy);
        expect(pie.dx, greaterThan(trend.dx));
      } else {
        expect(pie.dy, greaterThan(trend.dy));
      }
    });
  }

  testWidgets('Profile is a 720 column beside the sidebar', (tester) async {
    await _show(tester, 1440, const MainShell(cameras: []));
    await tester.tap(find.descendant(
        of: find.byType(DesktopSidebar), matching: find.text('Profile')));
    await _settle(tester);
    final page = find.descendant(
        of: find.byType(ProfileScreen), matching: find.byType(Scaffold));
    expect(tester.getSize(page).width, 720);
    expect(find.byTooltip('Menu'), findsNothing);
  });

  testWidgets('Settings opens as a 720 column', (tester) async {
    await _show(tester, 1440, const MainShell(cameras: []));
    Navigator.of(tester.element(find.byType(MainShell))).push(MaterialPageRoute(
        settings: const RouteSettings(name: kSettingsRoute),
        builder: (_) => const SettingsScreen(sensorOnly: true)));
    await _settle(tester);
    final page = tester.getRect(find.byType(SettingsScreen));
    expect(page.width, 720);
    expect(page.center.dx, 720);
  });
}
