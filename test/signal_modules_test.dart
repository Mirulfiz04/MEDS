import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/body_state.dart';
import 'package:meds_flutter_no_python/models/detection_session.dart';
import 'package:meds_flutter_no_python/models/emotion_reading.dart';
import 'package:meds_flutter_no_python/models/emotion_result.dart';
import 'package:meds_flutter_no_python/models/session_analytics.dart';
import 'package:meds_flutter_no_python/models/session_readiness.dart';
import 'package:meds_flutter_no_python/models/session_summary.dart';
import 'package:meds_flutter_no_python/services/baseline_emotion_probe.dart';
import 'package:meds_flutter_no_python/services/baseline_measurement_service.dart';
import 'package:meds_flutter_no_python/services/device_check_service.dart';
import 'package:meds_flutter_no_python/viewmodels/live_session_controller.dart';
import 'package:meds_flutter_no_python/viewmodels/session_readiness_controller.dart';

import 'live_session_test.dart' show FakeStore, sr;

/// A session where only the chosen devices pass their checks.
SessionReadiness ready({bool face = false, bool hr = false, bool voice = false}) {
  final s = SessionReadiness(
    useCamera: face,
    useSensor: hr,
    useVoice: voice,
    storage: StorageStatus.ready,
  );
  if (face) {
    s
      ..cameraPermission = CameraPermission.granted
      ..cameraConnection = CameraConnection.connected
      ..faceVisibility = FaceVisibility.detected;
  }
  if (hr) {
    s
      ..sensorConnection = SensorConnection.connected
      ..fingerDetection = FingerDetection.detected
      ..signalQuality = SignalQuality.good;
  }
  if (voice) {
    s
      ..micPermission = MicPermission.granted
      ..voiceModel = VoiceModelStatus.ready;
  }
  s.prepConfirmed.addAll(s.requiredPrepItems.map((i) => i.key));
  return s;
}

LiveSessionController live(FakeStore store,
        {bool face = false, bool hr = false, bool voice = false}) =>
    LiveSessionController(
      cameras: const [],
      sessionId: 's',
      baselineBpm: 70,
      useCamera: face,
      useSensor: hr,
      useVoice: voice,
      store: store,
    )..beginForTest();

EmotionReading row({String? emotion, double? confidence, int hr = 0}) =>
    EmotionReading.fromJson({
      'id': 1,
      'created_at': '2026-01-01T10:00:00Z',
      'emotion': emotion,
      'confidence': confidence,
      'hr': hr,
      'sensor_quality': 'GOOD',
    });

class _Probe implements BaselineEmotionProbe {
  @override
  Future<void> start() async {}
  @override
  Future<EmotionResult?> sample() async => null;
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _Baseline implements BaselineMeasurementService {
  BaselineEmotionProbe? got;
  @override
  Future<BaselineResult> measure({
    void Function(int currentBpm, double progress)? onTick,
    BaselineEmotionProbe? emotionProbe,
  }) async {
    got = emotionProbe;
    return (ok: false, bpm: null, calmness: BaselineCalmness.unknown);
  }
}

void main() {
  group('readiness', () {
    test('each of the 7 combinations can start with only its own checks', () {
      for (var mask = 1; mask < 8; mask++) {
        final s = ready(
            face: mask & 1 != 0, hr: mask & 2 != 0, voice: mask & 4 != 0);
        expect(s.canStartSession, isTrue, reason: 'mask $mask');
        expect(s.overall, OverallStatus.ready, reason: 'mask $mask');
      }
    });

    test('nothing chosen cannot start', () {
      expect(ready().canStartSession, isFalse);
    });

    test('the face checklist item only applies with the camera', () {
      expect(ready(hr: true).requiredPrepItems.map((i) => i.key),
          isNot(contains('face')));
      expect(ready(face: true).requiredPrepItems.map((i) => i.key),
          contains('face'));
    });

    test('the last chosen signal cannot be switched off', () {
      final c = SessionReadinessController(
          deviceService: MockDeviceCheckService(), baselineService: _Baseline());
      c.setUseSensor(false);
      c.setUseCamera(false); // camera was the only one left
      expect(c.state.useCamera, isTrue);
    });

    test('the baseline never opens the camera when Face is off', () async {
      final baseline = _Baseline();
      final c = SessionReadinessController(
        deviceService: MockDeviceCheckService(),
        baselineService: baseline,
        emotionProbe: _Probe(),
      );
      c.setUseCamera(false);
      await c.measureBaseline();
      expect(baseline.got, isNull);
    });
  });

  group('live session without a camera', () {
    test('heart rate alone saves readings with no emotion', () async {
      final store = FakeStore();
      final c = live(store, hr: true);
      c.onSensor(sr(78, 'GOOD'));
      await c.saveForTest();
      expect(store.readings, [EmotionReading.noEmotion]);

      final a = c.buildAggregates();
      expect(a.dominantEmotion, EmotionReading.noEmotion);
      expect(a.finalState, 'Calm'); // body state, not an emotion
      expect(a.cameraQuality, '—');
    });

    test('with the camera on, nothing is saved before the first face', () async {
      // Admin, insights and export don't skip empty-emotion rows yet.
      final store = FakeStore();
      final c = live(store, face: true, hr: true);
      c.onSensor(sr(78, 'GOOD'));
      await c.saveForTest();
      expect(store.readings, isEmpty);
    });

    test('closing a session that never loaded a model does not throw', () {
      expect(() => live(FakeStore(), hr: true).dispose(), returnsNormally);
    });

    test('nothing measured saves nothing and claims nothing', () async {
      final store = FakeStore();
      final c = live(store, voice: true);
      await c.saveForTest();
      expect(store.readings, isEmpty);

      final a = c.buildAggregates();
      expect(a.finalState, '—');
      expect(a.cameraQuality, '—');
      expect(a.sensorQuality, '—');
    });

    test('the live state and insight do not talk about a face', () {
      final c = live(FakeStore(), hr: true);
      c.onSensor(sr(95, 'GOOD'));
      expect(c.currentState, 'Alert');
      expect(c.liveInsight, isNot(contains('Face')));
      expect(c.liveInsight, isNot(contains('Emotion')));
    });
  });

  test('body state compares heart rate with the baseline', () {
    expect(bodyState(68, 70), 'Relaxed');
    expect(bodyState(78, 70), 'Calm');
    expect(bodyState(85, 70), 'Alert');
    expect(bodyState(60, null), 'Relaxed');
    expect(bodyState(95, null), 'Alert');
    expect(bodyState(0, 70), '—');
  });

  group('results without an emotion', () {
    test('a null emotion from the database reads as none', () {
      final r = row(hr: 70);
      expect(r.emotion, EmotionReading.noEmotion);
      expect(r.confidence, 0);
      expect(r.hasEmotion, isFalse);
    });

    test('details show no emotion and no stress level, but keep heart rate', () {
      final a = SessionAnalytics.from([row(hr: 70), row(hr: 74)]);
      expect(a.dominantEmotion, EmotionReading.noEmotion);
      expect(a.stressIndicator, '—');
      expect(a.distribution, isEmpty);
      expect(a.avgBpm, 72);
    });

    test('emotion shares ignore rows that have none', () {
      final a = SessionAnalytics.from(
          [row(emotion: 'Angry', confidence: 90), row(hr: 70), row(hr: 70)]);
      expect(a.dominantPercent, 100);
      expect(a.avgConfidence, 90);
      expect(a.stressIndicator, 'Elevated');
    });

    test('history shows the body state for a heart-rate session', () {
      final s = SessionSummary.fromSession(
        DetectionSession(
          sessionId: 's',
          userId: 'u',
          startTime: DateTime(2026, 1, 1, 10),
          status: 'completed',
          baselineBpm: 70,
        ),
        [row(hr: 90), row(hr: 90)],
      );
      expect(s.dominantEmotion, EmotionReading.noEmotion);
      expect(s.finalState, 'Alert');
    });
  });
}
