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
import 'package:meds_flutter_no_python/services/emotion_fusion.dart';
import 'package:meds_flutter_no_python/viewmodels/history_view_model.dart';
import 'package:meds_flutter_no_python/viewmodels/live_session_controller.dart';
import 'package:meds_flutter_no_python/viewmodels/session_readiness_controller.dart';

import 'history_test.dart' show FakeRepo;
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

EmotionReading row(
        {String? emotion, double? confidence, int hr = 0, int second = 0}) =>
    EmotionReading.fromJson({
      'id': 1,
      'created_at':
          DateTime.utc(2026, 1, 1, 10, 0, second).toIso8601String(),
      'emotion': emotion,
      'confidence': confidence,
      'hr': hr,
      'sensor_quality': 'GOOD',
    });

EmotionResult heard(String label) =>
    EmotionResult(label: label, confidence: 80, probabilities: const [1.0]);

void ticks(LiveSessionController c, int seconds) {
  for (var i = 0; i < seconds; i++) {
    c.tick();
  }
}

DetectionSession session({int? baseline = 70}) => DetectionSession(
      sessionId: 's',
      userId: 'u',
      startTime: DateTime.utc(2026, 1, 1, 10),
      status: 'completed',
      baselineBpm: baseline,
    );

class _DeadStore extends FakeStore {
  @override
  Future<void> saveReading({
    required String sessionId,
    required String emotion,
    required double confidence,
    required int hr,
    required int spo2,
    required String sensorQuality,
  }) async =>
      throw Exception('offline');
}

class _HrStore extends FakeStore {
  final List<int> hrs = [];
  @override
  Future<void> saveReading({
    required String sessionId,
    required String emotion,
    required double confidence,
    required int hr,
    required int spo2,
    required String sensorQuality,
  }) {
    hrs.add(hr);
    return super.saveReading(
        sessionId: sessionId,
        emotion: emotion,
        confidence: confidence,
        hr: hr,
        spo2: spo2,
        sensorQuality: sensorQuality);
  }
}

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
      await c.saveReadingForTest();
      expect(store.readings, [EmotionReading.noEmotion]);

      final a = c.buildAggregates();
      expect(a.dominantEmotion, EmotionReading.noEmotion);
      expect(a.finalState, 'Alert'); // body state, not an emotion
      expect(a.cameraQuality, '—');
    });

    test('with the camera on, heart rate is still saved while there is no face',
        () async {
      final store = FakeStore();
      final c = live(store, face: true, hr: true);
      await c.saveReadingForTest(); // no face, no heart rate: nothing to keep
      expect(store.readings, isEmpty);

      c.onSensor(sr(78, 'GOOD'));
      await c.saveReadingForTest();
      expect(store.readings, [EmotionReading.noEmotion]);
    });

    test('closing a session that never loaded a model does not throw', () {
      expect(() => live(FakeStore(), hr: true).dispose(), returnsNormally);
    });

    test('nothing measured saves nothing and claims nothing', () async {
      final store = FakeStore();
      final c = live(store, voice: true);
      await c.saveReadingForTest();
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

  test('body state uses the arousal thresholds, and needs a baseline', () {
    expect(bodyState(75, 70), 'Alert');
    expect(bodyState(74, 70), 'Calm');
    expect(bodyState(67, 70), 'Calm');
    expect(bodyState(66, 70), 'Relaxed');
    expect(bodyState(60, null), '—');
    expect(bodyState(95, 0), '—');
    expect(bodyState(0, 70), '—');
  });

  test('a held heart rate stops giving a body word', () {
    final c = live(FakeStore(), hr: true)..onSensor(sr(78, 'GOOD'));
    ticks(c, 5);
    c.onSensor(sr(78, 'HOLDING HR'));
    expect(c.currentState, 'Alert');
    ticks(c, 6);
    c.onSensor(sr(78, 'HOLDING HR'));
    expect(c.currentState, '—');
  });

  group('voice check-in without a face', () {
    test('prompts every 60 s and Skip records nothing', () {
      final store = FakeStore();
      final c = live(store, voice: true);
      ticks(c, 59);
      expect(c.voicePrompt, isFalse);
      c.tick();
      expect(c.voicePrompt, isTrue);
      c.skipVoicePrompt();
      expect(c.voicePrompt, isFalse);
      expect(store.readings, isEmpty);
      ticks(c, 60);
      expect(c.voicePrompt, isTrue);
    });

    test('an ignored prompt goes away', () {
      final c = live(FakeStore(), voice: true);
      ticks(c, 75);
      expect(c.voicePrompt, isFalse);
    });

    test('there is no prompt with the camera or without voice', () {
      final face = live(FakeStore(), face: true, voice: true);
      final heart = live(FakeStore(), hr: true);
      ticks(face, 60);
      ticks(heart, 60);
      expect(face.voicePrompt, isFalse);
      expect(heart.voicePrompt, isFalse);
    });

    test('one answer is saved once, with its emotion', () async {
      final store = FakeStore();
      final c = live(store, voice: true)..onVoice(heard('Sad'));
      await c.saveReadingForTest(); // the 5 s timer must not repeat it
      expect(store.readings, ['Sad']);

      final a = c.buildAggregates();
      expect(a.dominantEmotion, 'Sad');
      expect(a.averageConfidence, 80);
      expect(a.finalState, 'Low Mood');
      expect(a.readingsSaved, 1);
    });

    test('with the camera, the answer is only blended into the face', () {
      final store = FakeStore();
      live(store, face: true, voice: true).onVoice(heard('Sad'));
      expect(store.readings, isEmpty);
    });

    test('heart rate is ignored from the prompt until 30 s after', () {
      final c = live(FakeStore(), hr: true, voice: true);
      c.onSensor(sr(70, 'GOOD'));
      ticks(c, 60);
      c.onSensor(sr(100, 'GOOD'));
      expect(c.currentState, '—');
      c.onVoice(heard('Neutral'));
      ticks(c, 29);
      c.onSensor(sr(100, 'GOOD'));
      expect(c.currentState, '—');
      c.tick();
      c.onSensor(sr(70, 'GOOD'));
      expect(c.currentState, 'Calm');
      expect(c.buildAggregates().finalState, 'Calm'); // talking HR left out
      expect(c.buildAggregates().maximumBpm, 100); // but still recorded
    });

    test('Skip does not pause the heart rate', () {
      final c = live(FakeStore(), hr: true, voice: true);
      ticks(c, 60);
      c.skipVoicePrompt();
      c.onSensor(sr(70, 'GOOD'));
      expect(c.currentState, 'Calm');
    });

    test('history keeps the body state apart from the voice emotion', () {
      final rows = [
        row(hr: 70, second: 0),
        row(emotion: 'Sad', confidence: 80, hr: 100, second: 40),
        row(hr: 100, second: 45), // still talking
      ];
      final s = SessionSummary.fromSession(session(), rows);
      expect(s.dominantEmotion, 'Sad');
      expect(s.finalState, 'Calm');
      expect(s.stateLabel, 'Body: Calm');

      final noBaseline =
          SessionSummary.fromSession(session(baseline: null), rows);
      expect(noBaseline.stateLabel, 'Low Mood');
    });
  });

  test('no face is not a calm face: no mismatch message (#91)', () {
    final c = live(FakeStore(), face: true, voice: true)
      ..onVoice(heard('Sad'));
    expect(c.voiceMismatch, isNull);
  });

  test('a lost face takes its state with it', () {
    const labels = ['Happy', 'Sad'];
    const happy = EmotionResult(
        label: 'Happy', confidence: 90, probabilities: [0.9, 0.1]);
    final c = live(FakeStore(), face: true);
    final fused = EmotionFusion().process(happy, labels, sr(0, 'WAITING'));
    c.onEmotion(fused.emotion, faceVisible: true, fused: fused);
    expect(c.currentState, 'Content');
    c.onEmotion(EmotionResult.empty, faceVisible: false);
    expect(c.currentState, '—');
  });

  test('one failed capture keeps the face, a dead camera does not', () {
    final c = live(FakeStore(), face: true)
      ..onEmotion(heard('Happy'), faceVisible: true);
    ticks(c, 3);
    c.onCaptureFailed();
    expect(c.emotion.label, 'Happy');
    ticks(c, 3);
    c.onCaptureFailed();
    expect(c.emotion.label, 'Detecting...');
  });

  test('#94 a failed capture is neither counted nor saved again', () async {
    final store = FakeStore();
    final c = live(store, face: true)
      ..onEmotion(heard('Happy'), faceVisible: true);
    for (var i = 0; i < 5; i++) {
      c.onCaptureFailed();
    }
    await c.saveReadingForTest();
    expect(store.readings, isEmpty);

    c.onEmotion(heard('Sad'), faceVisible: true);
    c.onEmotion(heard('Sad'), faceVisible: true);
    await c.saveReadingForTest();
    expect(store.readings, ['Sad']);
    await c.stop();
    expect(store.saved!.dominantEmotion, 'Sad');
  });

  test('a voice answer that fails to save is counted', () async {
    final c = live(_DeadStore(), voice: true)..onVoice(heard('Sad'));
    await pumpEventQueue();
    expect(c.unsavedCount, 1);
  });

  test('History filters a body Calm apart from an emotion Calm', () async {
    final body = SessionSummary.fromSession(session(), [row(hr: 70)]);
    final face = SessionSummary.fromSession(
        session(), [row(emotion: 'Neutral', confidence: 90, hr: 70)]);
    final vm = HistoryViewModel(
        repository: FakeRepo([body, face]),
        clock: () => DateTime.utc(2026, 1, 1, 12));
    await vm.load();
    vm.setFilters(const HistoryFilters(state: 'Calm'));
    expect(vm.visible, [face]);
    vm.setFilters(const HistoryFilters(state: 'Body: Calm'));
    expect(vm.visible, [body]);
  });

  test('history leaves out the pulse from the whole prompt', () {
    final s = SessionSummary.fromSession(session(), [
      row(hr: 70, second: 0),
      row(hr: 100, second: 22), // prompt on screen
      row(emotion: 'Sad', confidence: 80, hr: 100, second: 40),
    ]);
    expect(s.finalState, 'Calm');
  });

  test('old face frames are not averaged into a new one', () {
    const labels = ['Happy', 'Sad'];
    final f = EmotionFusion();
    final t = DateTime(2026);
    for (var i = 0; i < 4; i++) {
      f.process(
          const EmotionResult(
              label: 'Happy', confidence: 90, probabilities: [0.9, 0.1]),
          labels,
          sr(0, 'WAITING'),
          now: t);
    }
    final r = f.process(
        const EmotionResult(
            label: 'Sad', confidence: 80, probabilities: [0.2, 0.8]),
        labels,
        sr(0, 'WAITING'),
        now: t.add(const Duration(seconds: 10)));
    expect(r.emotion.label, 'Sad');
  });

  test('all 7 combinations record only what they measured', () async {
    for (var mask = 1; mask < 8; mask++) {
      final face = mask & 1 != 0, hr = mask & 2 != 0, voice = mask & 4 != 0;
      final why = 'face $face, heart $hr, voice $voice';
      final store = _HrStore();
      final c = live(store, face: face, hr: hr, voice: voice);
      if (hr) c.onSensor(sr(78, 'GOOD'));
      if (face) {
        c.onEmotion(heard('Happy'), faceVisible: true);
      }
      if (voice) c.onVoice(heard('Sad'));
      await c.saveReadingForTest();
      final a = c.buildAggregates();

      expect(store.readings.any((e) => e != EmotionReading.noEmotion),
          face || voice,
          reason: why);
      expect(store.hrs.any((v) => v > 0), hr, reason: why);
      expect(
          a.dominantEmotion,
          face
              ? 'Happy'
              : voice
                  ? 'Sad'
                  : EmotionReading.noEmotion,
          reason: why);
      expect(a.cameraQuality == '—', !face, reason: why);
      expect(a.sensorQuality == '—', !hr, reason: why);
      expect(a.finalState, isNot(anyOf('Neutral', '')), reason: why);
      if (!face && !voice) expect(a.finalState, 'Alert', reason: why);
      expect(await c.stop(), isTrue, reason: why);
    }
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
