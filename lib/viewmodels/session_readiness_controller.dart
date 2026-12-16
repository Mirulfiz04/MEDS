import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/session_readiness.dart';
import '../services/baseline_emotion_probe.dart';
import '../services/baseline_history_service.dart';
import '../services/baseline_measurement_service.dart';
import '../services/ble_sensor_service.dart';
import '../services/device_check_service.dart';
import '../services/sensor_config.dart';
import 'live_session_controller.dart' show LiveSessionController;

/// Orchestrates the pre-flight checks + baseline measurement. A [ChangeNotifier]
/// like the app's other controllers; the screen reads [state] and the computed
/// [SessionReadiness.canStartSession]. Device + baseline logic is delegated to
/// the injected services (real or mock).
class SessionReadinessController extends ChangeNotifier {
  final DeviceCheckService deviceService;
  final BaselineMeasurementService baselineService;

  /// Optional camera probe used during the baseline to check the user looks
  /// calm. Null in tests / camera-less runs (calmness then stays unknown).
  final BaselineEmotionProbe? emotionProbe;

  /// Optional source of the user's past baselines, used to personalise the
  /// "elevated baseline" check. Null → the fixed ceiling is used.
  final BaselineHistoryService? historyService;

  final SessionReadiness state = SessionReadiness();

  /// Polls the sensor while the screen is open so finger placement is picked up
  /// live (no manual "Check Again" tap).
  static const Duration _pollInterval = Duration(milliseconds: 1500);
  Timer? _poll;
  bool _sensorBusy = false; // guards against overlapping sensor reads
  bool _disposed = false;
  Future<void>? _baselineRun; // the in-flight measurement, if any
  Future<void>? _faceLook; // the face check, while it is using the camera
  bool _released = false; // the camera now belongs to the live session

  SessionReadinessController({
    required this.deviceService,
    required this.baselineService,
    this.emotionProbe,
    this.historyService,
  });

  bool get canStart => state.canStartSession;

  /// Loads the user's personal resting baseline (median of recent sessions) so
  /// the "elevated baseline" check adapts to them. Best-effort and independent
  /// of the device checks — safe to call once when the screen opens.
  Future<void> loadPersonalBaseline() async {
    final svc = historyService;
    if (svc == null) return;
    try {
      final recent = await svc.recentBaselines();
      state
        ..personalRestingBpm = SessionReadiness.personalMedianFrom(recent)
        ..personalBaselineCount = recent.length;
      _notify();
    } catch (_) {
      // Leave personal data unset → fixed-ceiling fallback.
    }
  }

  /// Re-runs camera, sensor (when enabled) and system checks (not the baseline).
  Future<void> runChecks() async {
    await Future.wait([
      if (state.useCamera) _runCamera(),
      if (state.useSensor) _runSensor(),
      if (state.useVoice) _runVoice(),
      _runSystem(),
    ]);
  }

  /// Starts the live sensor poll: every [_pollInterval] we refresh the sensor
  /// status, and the moment a finger is detected we kick off the baseline
  /// automatically. Safe to call more than once.
  void startLiveSensorDetection() {
    _poll ??= Timer.periodic(_pollInterval, (_) => _pollSensor());
  }

  void stopLiveSensorDetection() {
    _poll?.cancel();
    _poll = null;
  }

  /// One live poll tick. Skips itself while a measurement or another read is in
  /// flight (those already drive the sensor), and updates the status quietly
  /// (without flashing every row back to "Checking…").
  Future<void> _pollSensor() async {
    if (!state.useSensor ||
        _sensorBusy ||
        state.baselineStatus == BaselineStatus.measuring) {
      return;
    }
    await _readSensor();
  }

  /// Turns face recognition on/off. Like the other two, the last chosen signal
  /// cannot be switched off.
  void setUseCamera(bool value) {
    if (!value && !state.useSensor && !state.useVoice) return;
    state.useCamera = value;
    _notify();
    if (value) {
      _runCamera();
    } else {
      emotionProbe?.stop();
    }
  }

  /// Toggles the heart-rate sensor on/off (camera-only mode). Re-checks the
  /// sensor when turning it back on.
  void setUseSensor(bool value) {
    if (!value && !state.useCamera && !state.useVoice) return;
    state.useSensor = value;
    _notify();
    if (value) _runSensor();
  }

  /// Turns voice recognition on/off for the session. Checks the microphone
  /// and the voice model when turning it on.
  void setUseVoice(bool value) {
    if (!value && !state.useCamera && !state.useSensor) return;
    state.useVoice = value;
    _notify();
    if (value) _runVoice();
  }

  Future<void> retryVoice() => _runVoice();

  Future<void> _runVoice() async {
    state
      ..micPermission = MicPermission.checking
      ..voiceModel = VoiceModelStatus.checking;
    _notify();
    final v = await deviceService.checkVoice();
    state
      ..micPermission = v.mic
      ..voiceModel = v.model;
    _notify();
  }

  /// Optional microphone test: listens for a few seconds and reports whether
  /// the user was heard. Never blocks starting.
  Future<void> testVoice() async {
    if (state.voiceTest == VoiceTest.listening) return;
    state.voiceTest = VoiceTest.listening;
    _notify();
    var heard = false;
    try {
      heard = await deviceService.testVoice(onLevel: (level) {
        state.voiceLevel = level;
        _notify();
      });
    } catch (_) {/* recorder failed: treated as not heard */}
    state
      ..voiceLevel = 0
      ..voiceTest = heard ? VoiceTest.heard : VoiceTest.tooQuiet;
    _notify();
  }

  Future<void> retryCamera() => _runCamera();
  Future<void> retrySensor() => _runSensor();
  Future<void> retrySystem() => _runSystem();

  Future<void> _runCamera() async {
    _released = false; // before any await: a Start tapped meanwhile must win
    state
      ..cameraPermission = CameraPermission.checking
      ..cameraConnection = CameraConnection.checking
      ..faceVisibility = FaceVisibility.checking;
    _notify();
    final c = await deviceService.checkCamera();
    state
      ..cameraPermission = c.permission
      ..cameraConnection = c.connection;
    final canLook = emotionProbe != null &&
        state.cameraPermissionReady &&
        state.cameraConnected;
    if (!canLook) state.faceVisibility = c.face;
    _notify();
    if (canLook) await _checkFace();
  }

  /// Looks through the camera for a face. The baseline uses the same probe, so
  /// the two take turns.
  Future<void> _checkFace() async {
    while (_baselineRun != null) {
      await _baselineRun;
    }
    if (_released || _disposed || !state.useCamera) return;
    await (_faceLook ??= _lookForFace().whenComplete(() => _faceLook = null));
  }

  Future<void> _lookForFace() async {
    final probe = emotionProbe!;
    var seen = false;
    try {
      await probe.start();
      // A few tries: the first frames are often dark while exposure settles.
      for (var i = 0; i < 3 && !seen && !_released && !_disposed; i++) {
        final face = await probe.sample();
        // Same floor as the live screen's "face visible".
        seen = face != null &&
            face.confidence >= LiveSessionController.faceConfidenceThreshold;
      }
    } finally {
      await probe.stop();
    }
    if (_released) return;
    state.faceVisibility =
        seen ? FaceVisibility.detected : FaceVisibility.notVisible;
    _notify();
  }

  /// Explicit sensor check (manual "Check Again" / sensor toggle): shows the
  /// "Checking…" state first, then reads.
  Future<void> _runSensor() async {
    state
      ..sensorConnection = SensorConnection.checking
      ..fingerDetection = FingerDetection.checking
      ..signalQuality = SignalQuality.checking;
    _notify();
    // Website: connecting opens the browser's device picker, which only a tap
    // may do. This runs from the sensor switch, Retry and Check Again.
    if (kIsWeb) {
      try {
        await BleSensorService.instance.connect();
      } catch (_) {/* picker closed / not found: shown as disconnected */}
    }
    await _readSensor();
  }

  /// Reads the sensor once and applies the result. Shared by the explicit check
  /// and the live poll. The moment a finger lands on a connected sensor we kick
  /// off the baseline automatically — no manual "Measure Baseline" tap.
  Future<void> _readSensor() async {
    if (_sensorBusy) return;
    _sensorBusy = true;
    final wasFingerDetected = state.fingerDetected;
    try {
      final s = await deviceService.checkSensor();
      state
        ..sensorConnection = s.connection
        ..fingerDetection = s.finger
        ..signalQuality = s.signal;
      if (s.bpm != null) state.currentBpm = s.bpm;
      _notify();
    } finally {
      _sensorBusy = false;
    }

    // Auto-start the baseline when a finger is on a connected sensor and we
    // haven't already got one (or are measuring). It fires either on the first
    // detection (`notStarted`) or whenever the finger is freshly *re-placed*
    // (a notDetected→detected edge) — so lifting and replacing your finger
    // retries a failed baseline, while a finger left resting after a failure
    // doesn't loop.
    final fingerJustPlaced = !wasFingerDetected && state.fingerDetected;
    final canMeasure = state.baselineStatus != BaselineStatus.measuring &&
        state.baselineStatus != BaselineStatus.completed;
    if (state.useSensor &&
        state.sensorConnected &&
        state.fingerDetected &&
        canMeasure &&
        (state.baselineStatus == BaselineStatus.notStarted ||
            fingerJustPlaced)) {
      measureBaseline();
    }
  }

  Future<void> _runSystem() async {
    state.storage = StorageStatus.checking;
    _notify();
    final sys = await deviceService.checkSystem();
    state
      ..storage = sys.storage
      ..internet = sys.internet
      ..aiService = sys.ai;
    _notify();
  }

  /// Collects a stable baseline heart rate (and, via the camera probe, whether
  /// the user looked calm while doing it). Idempotent: if a measurement is
  /// already running, returns that same in-flight future instead of starting a
  /// second one — so auto-start and a manual tap can't overlap.
  Future<void> measureBaseline() => _baselineRun ??= _runBaseline();

  Future<void> _runBaseline() async {
    state
      ..baselineStatus = BaselineStatus.measuring
      ..baselineProgress = 0
      ..baselineCalmness = BaselineCalmness.unknown;
    _notify();
    try {
      await _faceLook;
      final result = await baselineService.measure(
        // The probe opens the front camera: never with Face off.
        emotionProbe: state.useCamera ? emotionProbe : null,
        onTick: (bpm, progress) {
          state
            ..currentBpm = bpm
            ..baselineProgress = progress;
          _notify();
        },
      );

      if (result.ok) {
        state
          ..baselineStatus = BaselineStatus.completed
          ..baselineBpm = result.bpm
          ..baselineCalmness = result.calmness
          ..baselineProgress = 1;
      } else {
        state.baselineStatus = BaselineStatus.failed;
      }
      _notify();
    } finally {
      _baselineRun = null;
    }
  }

  static const _cameraKey = 'session_use_camera';
  static const _sensorKey = 'session_use_sensor';
  static const _voiceKey = 'session_use_voice';

  /// The signals used for the last session, so Live does not ask again. Call
  /// before the first checks.
  Future<void> loadChoice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final camera = prefs.getBool(_cameraKey) ?? state.useCamera;
      final sensor = prefs.getBool(_sensorKey) ?? state.useSensor;
      final voice = prefs.getBool(_voiceKey) ?? state.useVoice;
      if (camera || sensor || voice) {
        state
          ..useCamera = camera
          ..useSensor = sensor
          ..useVoice = voice;
      }
    } catch (_) {/* no storage: keep the defaults */}
    if (!heartRateOn.value) {
      state.useSensor = false;
      // A choice saved as sensor-only must not leave nothing to record with.
      if (!state.useVoice) state.useCamera = true;
    }
    _notify();
  }

  Future<void> saveChoice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_cameraKey, state.useCamera);
      // Under None the sensor is forced off; keep the choice made with ESP32.
      if (heartRateOn.value) await prefs.setBool(_sensorKey, state.useSensor);
      await prefs.setBool(_voiceKey, state.useVoice);
    } catch (_) {/* not remembered; the session still starts */}
  }

  /// Releases the baseline camera probe's camera and awaits it, so the next
  /// screen (the live session) can open the front camera without racing this
  /// screen's still-closing one — the overlap otherwise fails with a "Broken
  /// pipe" on the emulator's single camera. Call before navigating away. The
  /// model stays loaded and is freed in [dispose]; safe to call more than once.
  Future<void> releaseCamera() async {
    _released = true;
    await _faceLook;
    await emotionProbe?.stop();
  }

  /// notifyListeners that's safe to call from async callbacks that may finish
  /// after the screen (and this controller) is gone.
  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopLiveSensorDetection();
    // Not while the face check is mid-frame: it would close the model under it.
    final look = _faceLook;
    if (look == null) {
      emotionProbe?.dispose();
    } else {
      look.whenComplete(() => emotionProbe?.dispose());
    }
    super.dispose();
  }
}
