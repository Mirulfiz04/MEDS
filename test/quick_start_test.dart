import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/session_readiness.dart';
import 'package:meds_flutter_no_python/screens/session_readiness_screen.dart';
import 'package:meds_flutter_no_python/services/baseline_measurement_service.dart';
import 'package:meds_flutter_no_python/services/device_check_service.dart';
import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/viewmodels/session_readiness_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Go Live works like face unlock: quick checks, then straight in (#136, #137).
class _Device extends MockDeviceCheckService {
  _Device({super.camera, super.sensor, super.delay});
  int cameraChecks = 0;
  bool plugged = false; // the sensor appears after the first checks

  @override
  Future<SensorSnapshot> checkSensor() async => plugged
      ? const (
          connection: SensorConnection.connected,
          finger: FingerDetection.detected,
          signal: SignalQuality.good,
          bpm: 72,
        )
      : await super.checkSensor();

  @override
  Future<CameraSnapshot> checkCamera() {
    cameraChecks++;
    return super.checkCamera();
  }
}

const _noFace = (
  permission: CameraPermission.granted,
  connection: CameraConnection.connected,
  face: FaceVisibility.notVisible,
);
const _noSensor = (
  connection: SensorConnection.disconnected,
  finger: FingerDetection.notDetected,
  signal: SignalQuality.poor,
  bpm: null,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    heartRateOn.value = true; // these are about a session with the sensor
  });
  tearDown(() => heartRateOn.value = false);

  var starts = 0;
  Future<SessionReadinessController> open(WidgetTester tester,
      [_Device? device]) async {
    starts = 0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 3000);
    addTearDown(tester.view.reset);
    final c = SessionReadinessController(
      deviceService: device ?? _Device(),
      baselineService: const MockBaselineMeasurementService(),
    );
    await tester.pumpWidget(MaterialApp(
      home: SessionReadinessScreen(
        cameras: const [],
        onOpenTab: (_) {},
        controller: c,
        onStart: () async => starts++,
      ),
    ));
    await tester.pump();
    await tester.pump();
    // Disposing the screen stops the sensor poll.
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    return c;
  }

  final liveButton = find.byType(FloatingActionButton);

  testWidgets('everything fine: starts by itself, once', (tester) async {
    await open(tester);
    expect(starts, 0);
    expect(find.textContaining('Starting'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(starts, 1);
    await tester.pump(const Duration(seconds: 6));
    expect(starts, 1);
  });

  testWidgets('there is no checklist to tick', (tester) async {
    await open(tester);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.text('Preparation Checklist'), findsNothing);
    expect(find.textContaining('not a medical diagnosis'), findsOneWidget);
  });

  testWidgets('something to note: asks once, by itself', (tester) async {
    await open(tester, _Device(camera: _noFace));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Start with warnings?'), findsOneWidget);
    expect(find.textContaining('emulator'), findsNothing); // #159
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Start with warnings?'), findsNothing);
    expect(starts, 0);
  });

  testWidgets('something missing: waits and does not ask', (tester) async {
    await open(tester, _Device(sensor: _noSensor));
    await tester.pump(const Duration(seconds: 10));
    expect(find.byType(AlertDialog), findsNothing);
    expect(starts, 0);
  });

  testWidgets('touching the screen keeps you here', (tester) async {
    await open(tester);
    await tester.tap(find.text('Session options'));
    await tester.pump(const Duration(seconds: 10));
    expect(starts, 0);
    await tester.tap(find.text('Start Session'));
    await tester.pump();
    expect(starts, 1);
  });

  testWidgets('the Live button starts and never re-runs the checks',
      (tester) async {
    final device = _Device();
    await open(tester, device);
    await tester.tap(liveButton);
    await tester.pump();
    expect(starts, 1);
    expect(device.cameraChecks, 1);
  });

  testWidgets('the Live button says why it cannot start', (tester) async {
    final device = _Device(sensor: _noSensor);
    await open(tester, device);
    await tester.tap(liveButton);
    await tester.tap(liveButton);
    await tester.pump(const Duration(milliseconds: 500));
    expect(starts, 0);
    expect(device.cameraChecks, 1);
    expect(find.text('Fix the items marked in red to start.'), findsOneWidget);
  });

  testWidgets('tapping Live again during the checks changes nothing',
      (tester) async {
    await open(tester, _Device(delay: const Duration(seconds: 4)));
    await tester.tap(liveButton);
    await tester.tap(liveButton);
    await tester.pump();
    expect(starts, 0);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 3));
    expect(starts, 1); // still starts by itself
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a finger placed after a Live tap still starts by itself',
      (tester) async {
    final device = _Device(sensor: _noSensor);
    await open(tester, device);
    await tester.tap(liveButton);
    device.plugged = true;
    await tester.pump(const Duration(seconds: 2)); // the sensor poll
    await tester.pump(const Duration(seconds: 3));
    expect(starts, 1);
  });

  testWidgets('the last choice of signals is remembered', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'session_use_sensor': false, 'session_use_voice': true});
    final c = await open(tester, _Device(sensor: _noSensor));
    expect(c.state.useCamera, isTrue);
    expect(c.state.useSensor, isFalse);
    expect(c.state.useVoice, isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(starts, 1); // the unused sensor does not hold it up
  });

  test('starting saves the choice for next time', () async {
    final c = SessionReadinessController(
      deviceService: MockDeviceCheckService(),
      baselineService: const MockBaselineMeasurementService(),
    );
    c.setUseSensor(false);
    await c.saveChoice();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('session_use_sensor'), isFalse);
    expect(prefs.getBool('session_use_camera'), isTrue);
  });
}
