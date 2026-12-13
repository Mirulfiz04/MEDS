import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/models/session_analytics.dart';
import 'package:meds_flutter_no_python/services/data_export_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // The export service holds a Supabase client; this one never connects.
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

  test('CSV cells are never read as formulas', () async {
    final readings = [
      for (final (i, emotion) in ['=1+1', '+1', '-1+1', '@x', '=a,b'].indexed)
        EmotionReading(
          id: i,
          createdAt: DateTime(2026, 6, 20, 10, i),
          emotion: emotion,
          confidence: 90,
          hr: 70,
          spo2: 98,
          sensorQuality: 'GOOD',
        ),
    ];
    final files = await DataExportService().buildSessionExport(
      session: DetectionSession(
        sessionId: 's',
        userId: 'u',
        startTime: DateTime(2026, 6, 20, 10),
        status: 'completed',
        aiSummaryStatus: 'none',
      ),
      readings: readings,
      analytics: SessionAnalytics.from(readings),
      includePdf: false,
    );
    final csv = utf8.decode(files.single.bytes);

    for (final cell in [",'=1+1,", ",'+1,", ",'-1+1,", ",'@x,", ',"\'=a,b",']) {
      expect(csv, contains(cell));
    }
    expect(csv, contains(',70,98,GOOD')); // numbers are left alone
  });
}
