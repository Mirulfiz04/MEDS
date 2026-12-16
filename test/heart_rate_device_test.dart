import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/screens/session_readiness_screen.dart';
import 'package:meds_flutter_no_python/services/baseline_measurement_service.dart';
import 'package:meds_flutter_no_python/services/device_check_service.dart';
import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/viewmodels/session_readiness_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => heartRateOn.value = false);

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
    await c.saveChoice();
    expect(prefs.getBool('session_use_sensor'), isTrue,
        reason: 'kept for when ESP32 is chosen again');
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
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
