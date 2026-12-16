import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/screens/home_screen.dart';
import 'package:meds_flutter_no_python/screens/session_readiness_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:meds_flutter_no_python/services/baseline_measurement_service.dart';
import 'package:meds_flutter_no_python/services/device_check_service.dart';
import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/viewmodels/session_readiness_controller.dart';
import 'package:meds_flutter_no_python/widgets/connection_status_cards.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _liveStatus() {
  const s = ConnStatus(
      label: 'Camera', status: 'Connected', color: Colors.green, icon: Icons.abc);
  ConnStatus named(String label) =>
      ConnStatus(label: label, status: 'Off', color: s.color, icon: s.icon);
  return MaterialApp(
    home: Scaffold(
      body: ConnectionStatusCards(
          camera: s, sensor: named('Sensor'), signal: named('Signal Quality')),
    ),
  );
}

void main() {
  tearDown(() => heartRateOn.value = false);

  // Screen readers and the device flows read the card as one label. A lone
  // progress bar merged its percentage in front of it: "62%, Current Status".
  for (final esp32 in [false, true]) {
    testWidgets('Home status card label has no percentage (esp32: $esp32)',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        try {
          await Supabase.initialize(
              url: 'http://localhost',
              publishableKey: 'test',
              authOptions: const FlutterAuthClientOptions(
                  localStorage: EmptyLocalStorage(),
                  detectSessionInUri: false,
                  autoRefreshToken: false));
        } on AssertionError {/* the other run did it */}
      });
      heartRateOn.value = esp32;
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(
          home: HomeScreen(
              cameras: const [], onOpenTab: (_) {}, onSessionEnded: () {})));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final data =
          tester.getSemantics(find.text('Current Status')).getSemanticsData();
      expect(data.label, startsWith('Current Status'));
      expect(data.value, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
      semantics.dispose();
    });
  }

  testWidgets('Go Live under None has no sensor; under ESP32 it is as before',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 3000);
    addTearDown(tester.view.reset);
    // Saved by an older version: sensor only.
    SharedPreferences.setMockInitialValues({
      'session_use_camera': false,
      'session_use_sensor': true,
      'session_use_voice': false,
    });
    final prefs = await SharedPreferences.getInstance();

    Future<SessionReadinessController> open() async {
      final c = SessionReadinessController(
        deviceService: MockDeviceCheckService(),
        baselineService: const MockBaselineMeasurementService(),
      );
      await tester.pumpWidget(MaterialApp(
        home: SessionReadinessScreen(
          key: UniqueKey(),
          cameras: const [],
          onOpenTab: (_) {},
          controller: c,
          onStart: () async {},
        ),
      ));
      await tester.pump();
      await tester.pump();
      return c;
    }

    // Nothing stored means None, also on an existing install.
    await sensorConfig.load();
    expect(heartRateOn.value, isFalse);
    var c = await open();
    expect(c.state.useSensor, isFalse);
    expect(c.state.useCamera, isTrue, reason: 'never left with no input');
    expect(find.text('Heart-rate sensor'), findsNothing);
    expect(find.text('2. Heart-Rate Sensor'), findsNothing);
    expect(find.text('2. System'), findsOneWidget);
    await tester.tap(find.byTooltip('Help'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('We check your camera'), findsOneWidget);
    for (final word in ['sensor', 'heart', 'baseline', 'finger']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
    await tester.tap(find.text('Got it'));
    await tester.pump(const Duration(seconds: 1));
    await c.saveChoice();
    expect(prefs.getBool('session_use_sensor'), isTrue,
        reason: 'kept for when ESP32 is chosen again');
    await tester.pumpWidget(_liveStatus());
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Sensor'), findsNothing);
    expect(find.text('Signal Quality'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await prefs.setBool('session_use_camera', true);
    await sensorConfig.setHeartRate(true);
    heartRateOn.value = false;
    await sensorConfig.load();
    expect(heartRateOn.value, isTrue, reason: 'the choice is stored');
    c = await open();
    expect(c.state.useSensor, isTrue);
    expect(find.text('Heart-rate sensor'), findsOneWidget);
    expect(find.text('2. Heart-Rate Sensor'), findsOneWidget);
    expect(find.text('4. System'), findsOneWidget);
    await tester.pumpWidget(_liveStatus());
    expect(find.text('Sensor'), findsOneWidget);
    expect(find.text('Signal Quality'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
