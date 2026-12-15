import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/sensor_reading.dart';
import 'sensor_service.dart';

/// Test-only input injection (#10, #11, #12): scripted heart rate, saved face
/// images and a saved voice clip instead of the real sensor, camera and microphone.
///
/// Off unless the build is given `--dart-define=MEDS_TEST_INPUTS=true`, and
/// [kReleaseMode] is a compile-time constant, so in a release build
/// [testInputsOn] is the constant false: every branch behind it is removed and
/// no define can switch it on. Images and clips stay out of the repository;
/// the defines only name files already on the device.
const bool testInputsOn =
    bool.fromEnvironment('MEDS_TEST_INPUTS') && !kReleaseMode && !kIsWeb;

/// Heart rate script: comma-separated bpm, e.g. `72,75,110`. A word such as
/// `no_finger` or `saturated` sends a frame with that status. The last step repeats.
const String _hrScript = String.fromEnvironment('MEDS_TEST_HR');

/// Face images: comma-separated file paths on the device. Cycled, never deleted.
const String _faceFiles = String.fromEnvironment('MEDS_TEST_FACE');

/// Voice clip: path of a 16 kHz mono 16-bit PCM file (raw, or WAV with a 44-byte header).
const String _voiceFile = String.fromEnvironment('MEDS_TEST_VOICE');

List<String> _list(String s) =>
    s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

/// Scripted readings in place of the sensor.
class ScriptedSensorService implements SensorService {
  ScriptedSensorService(String script) : _steps = _list(script);
  final List<String> _steps;
  int _i = 0;

  /// Null unless test inputs are on and a script was given.
  static final ScriptedSensorService? fromDefine =
      testInputsOn && _hrScript.isNotEmpty ? ScriptedSensorService(_hrScript) : null;

  @override
  Future<RawSensorReading> fetchReading() async {
    final step = _steps.isEmpty ? '72' : _steps[_i < _steps.length ? _i++ : _steps.length - 1];
    final hr = int.tryParse(step);
    final ok = hr != null;
    final bpm = hr ?? 0;
    return RawSensorReading(
      hr: bpm,
      hrValid: ok ? 1 : 0,
      spo2: ok ? 98 : 0,
      spo2Valid: ok ? 1 : 0,
      // Constant light values keep the filter's signal check steady.
      ir: ok ? 100000 : 0,
      red: ok ? 95000 : 0,
      algoHr: bpm,
      instantHr: bpm,
      rateCount: ok ? 8 : 0,
      status: ok ? 'measuring' : step,
    );
  }
}

int _faceNext = 0;

/// The next injected face image path, or null when none are configured.
String? nextTestFace() {
  if (!testInputsOn) return null;
  final files = _list(_faceFiles);
  return files.isEmpty ? null : files[_faceNext++ % files.length];
}

/// The injected voice clip as samples, or null when none is configured.
Future<Float32List?> testVoiceClip(Float32List Function(Uint8List) pcm16ToFloat) async {
  if (!testInputsOn || _voiceFile.isEmpty) return null;
  var bytes = await File(_voiceFile).readAsBytes();
  // A WAV file starts with "RIFF": skip its 44-byte header.
  if (bytes.length > 44 && bytes[0] == 0x52 && bytes[1] == 0x49) {
    bytes = Uint8List.sublistView(bytes, 44);
  }
  return pcm16ToFloat(bytes);
}
