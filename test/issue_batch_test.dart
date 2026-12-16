import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meds_flutter_no_python/services/sensor_config.dart';
import 'package:meds_flutter_no_python/screens/connected_devices_screen.dart';
import 'package:meds_flutter_no_python/screens/home_screen.dart';
import 'package:meds_flutter_no_python/services/supabase_service.dart';
import 'package:meds_flutter_no_python/viewmodels/history_view_model.dart';
import 'package:meds_flutter_no_python/viewmodels/live_session_controller.dart';
import 'package:meds_flutter_no_python/widgets/history_summary_card.dart';
import 'package:meds_flutter_no_python/widgets/profile_menu_item.dart';

import 'live_session_test.dart' show FakeStore, er, make;

class _FailingStore extends FakeStore {
  bool failing = true;

  @override
  Future<void> saveReading({
    required String sessionId,
    required String emotion,
    required double confidence,
    required int hr,
    required int spo2,
    required String sensorQuality,
  }) async {
    if (failing) throw Exception('offline');
    readings.add(emotion);
  }
}

void main() {
  // These are about the screens with a heart-rate device chosen.
  setUp(() => heartRateOn.value = true);
  tearDown(() => heartRateOn.value = false);

  test('#35 a camera frame is deleted, also when reading it fails', () async {
    final dir = await Directory.systemTemp.createTemp('meds');
    addTearDown(() => dir.delete(recursive: true));
    final ok = await File('${dir.path}/a.jpg').writeAsBytes([1]);
    final bad = await File('${dir.path}/b.jpg').writeAsBytes([1]);

    expect(await useThenDelete(ok.path, () async => 7), 7);
    await expectLater(
        useThenDelete<int>(bad.path, () async => throw StateError('x')),
        throwsStateError);

    expect(ok.existsSync(), isFalse);
    expect(bad.existsSync(), isFalse);
  });

  test('#38 readings that fail to save are counted', () async {
    final store = _FailingStore();
    final c = make(store: store)..beginForTest();
    c.onEmotion(er('Happy', 0.9), faceVisible: true);
    await c.saveReadingForTest();
    await c.saveReadingForTest();
    store.failing = false;
    await c.saveReadingForTest();

    expect(c.unsavedCount, 2);
    expect(c.savedCount, 1);
  });

  test('#44 only a missing column drops the summary', () {
    PostgrestException e(String code) =>
        PostgrestException(message: 'm', code: code);
    expect(isMissingColumn(e('42703')), isTrue);
    expect(isMissingColumn(e('PGRST204')), isTrue);
    expect(isMissingColumn(e('23514')), isFalse);
    expect(isMissingColumn(Exception('offline')), isFalse);
  });

  test('#100 the greeting follows the time of day', () {
    expect(greetingFor(8), 'Good morning');
    expect(greetingFor(12), 'Good afternoon');
    expect(greetingFor(18), 'Good evening');
    expect(greetingFor(23), 'Good evening');
    expect(greetingFor(2), 'Good evening');
  });

  testWidgets('#98 History says the share is of sessions', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: HistorySummaryCard(
                summary: HistorySummary(
                    totalSessions: 1,
                    averageBpm: 70,
                    topEmotion: 'Neutral',
                    topEmotionPercent: 100)))));
    expect(find.text('100% of sessions'), findsOneWidget);
  });

  testWidgets('#99 a profile card is read out once', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ProfileMenuItem(
                icon: Icons.info, title: 'About App', onTap: () {}))));
    expect(tester.getSemantics(find.text('About App')).label, 'About App');
    handle.dispose();
  });

  testWidgets('#54 Connected Devices leads to the other sensor types',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
        const MaterialApp(home: ConnectedDevicesScreen()));
    await tester.pump();
    await tester.scrollUntilVisible(
        find.text('Bluetooth or simulated sensor'), 200,
        scrollable: find.byType(Scrollable).first); // the TextField has one too
    expect(find.text('Bluetooth or simulated sensor'), findsOneWidget);
  });
}
