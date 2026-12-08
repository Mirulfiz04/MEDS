import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:record/record.dart';
import 'package:tflite_flutter/tflite_flutter.dart'
    if (dart.library.js_interop) 'tflite_web_stub.dart';

import '../models/emotion_result.dart';

/// Voice-emotion model for the "Are you OK?" check-in.
///
/// The model (training/train_voice.py) takes exactly 3 s of 16 kHz mono audio
/// and does its own log-mel maths, so the app only has to record, cut the
/// silence ([trimSilence]) and repeat the speech up to 3 s ([fitToClip]).
/// Those two mirror trim() / prepare() in train_voice.py — keep them identical,
/// or the model sees different input than it was trained on.
class VoiceClassifier {
  static const int sampleRate = 16000;
  static const int clipSamples = 3 * sampleRate;
  static const int _frame = 512; // N_FFT in train_voice.py
  static const int _hop = 160; // HOP
  static const double _topDb = 30; // TOP_DB

  /// Quieter than this (RMS, full scale = 1.0) is treated as "nothing said".
  /// App-only: training clips always contain speech.
  static const double minSpeechRms = 0.01;

  /// How long the user gets to answer.
  static const Duration answerTime = Duration(seconds: 3);

  VoiceClassifier();

  /// For tests: stands in for the native model, which cannot load there.
  @visibleForTesting
  VoiceClassifier.withModel(this._labels, this._run);

  Interpreter? _interpreter;
  IsolateInterpreter? _isolate; // runs inference off the UI thread
  /// Runs the model on one clip, filling the output. Null until loaded.
  Future<void> Function(Float32List clip, List<List<double>> output)? _run;
  Future<void>? _running;
  List<String> _labels = const [];
  AudioRecorder? _recorder; // created on first use: unit tests have no microphone

  bool get isLoaded => _interpreter != null;

  /// Class labels in model-output order, capitalised like the face labels.
  List<String> get labels => _labels;

  Future<void> load() async {
    _interpreter = await Interpreter.fromAsset('assets/voice_model.tflite');
    final isolate = _isolate =
        await IsolateInterpreter.create(address: _interpreter!.address);
    _run = (clip, output) => isolate.run([clip], output);
    final raw = await rootBundle.loadString('assets/voice_labels.txt');
    _labels = raw
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((e) => e[0].toUpperCase() + e.substring(1).toLowerCase())
        .toList();
  }

  /// Records [answerTime] of microphone audio as 16 kHz mono. Returns null if
  /// the microphone permission is denied.
  /// [onLevel] gets the loudness (0..1) of each chunk, for a level meter.
  Future<Float32List?> record({void Function(double level)? onLevel}) async {
    // QA TEMP, never merge: CI has no microphone, so answer with a generated tone.
    if (answerTime > Duration.zero) {
      await Future<void>.delayed(answerTime);
      return Float32List.fromList([
        for (var i = 0; i < sampleRate * 3; i++)
          (i % 80 < 40 ? 1 : -1) * (i % 8000 < 4000 ? 0.3 : 0.02)
      ]);
    }
    final recorder = _recorder ??= AudioRecorder();
    if (!await recorder.hasPermission()) return null;
    final bytes = BytesBuilder(copy: false);
    final stream = await recorder.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: sampleRate,
      numChannels: 1,
    ));
    final sub = stream.listen((chunk) {
      bytes.add(chunk);
      onLevel?.call(levelOf(chunk));
    });
    await Future<void>.delayed(answerTime);
    await recorder.stop();
    await sub.cancel();
    return pcm16ToFloat(bytes.takeBytes());
  }

  /// Classifies a recorded answer. Returns [EmotionResult.empty] when nothing
  /// loud enough to be speech was recorded, or it does not sound like speech.
  Future<EmotionResult> classify(Float32List samples) async {
    final run = _run;
    if (run == null || _labels.isEmpty) return EmotionResult.empty;
    final speech = trimSilence(samples, minRms: minSpeechRms);
    if (speech.isEmpty || !soundsLikeSpeech(samples)) return EmotionResult.empty;

    final output = [List<double>.filled(_labels.length, 0.0)];
    // IsolateInterpreter silently skips a run while busy; callers must not
    // overlap (the live session's `listening` flag does that).
    await (_running = run(fitToClip(speech), output));
    final probs = output.first;
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }
    return EmotionResult(
      label: _labels[best],
      confidence: probs[best] * 100.0,
      probabilities: probs,
    );
  }

  void close() {
    final isolate = _isolate;
    final interpreter = _interpreter;
    _run = null;
    _isolate = null;
    _interpreter = null;
    // Free the native model only after a run still in flight has read it.
    // A failed run was already reported by classify(); don't rethrow it here.
    (_running ?? Future<void>.value()).catchError((_) {}).whenComplete(() async {
      await isolate?.close();
      interpreter?.close();
    });
    _recorder?.dispose();
    _recorder = null;
  }

  // ---- Pre-processing (pure, unit-tested against train_voice.py) ------------

  /// Little-endian 16-bit PCM bytes -> samples in [-1, 1].
  static Float32List pcm16ToFloat(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    final out = Float32List(bytes.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = data.getInt16(i * 2, Endian.little) / 32767.0;
    }
    return out;
  }

  /// Loudness of one PCM chunk as 0..1 for a level meter. Square-root scaled
  /// so normal speech fills about half the bar instead of a sliver.
  static double levelOf(Uint8List chunk) {
    final x = pcm16ToFloat(chunk);
    if (x.isEmpty) return 0;
    var sum = 0.0;
    for (final v in x) {
      sum += v * v;
    }
    return math.min(1.0, 2 * math.sqrt(math.sqrt(sum / x.length)));
  }

  /// Cuts leading/trailing silence: keeps from the first to the last frame
  /// whose RMS is within [_topDb] of the loudest frame. Returns an empty list
  /// if even the loudest frame is below [minRms].
  static Float32List trimSilence(Float32List x, {double minRms = 0}) {
    if (x.length < _frame) return x;
    final n = 1 + (x.length - _frame) ~/ _hop;
    final rms = Float64List(n);
    var loudest = 0.0;
    for (var f = 0; f < n; f++) {
      var sum = 0.0;
      final start = f * _hop;
      for (var i = start; i < start + _frame; i++) {
        sum += x[i] * x[i];
      }
      rms[f] = math.sqrt(sum / _frame);
      if (rms[f] > loudest) loudest = rms[f];
    }
    if (loudest < minRms) return Float32List(0);
    final threshold = loudest * math.pow(10, -_topDb / 20);
    var first = 0;
    while (rms[first] < threshold) {
      first++;
    }
    var last = n - 1;
    while (rms[last] < threshold) {
      last--;
    }
    return Float32List.sublistView(x, first * _hop, last * _hop + _frame);
  }

  /// True when the recording has some pitched frames and its loudness rises and
  /// falls, as talking does. The model has no "not speech" answer, so noise,
  /// hum or a steady tone must not reach it. Takes the untrimmed recording.
  /// shortcut: music, TV and beeps still pass; use a trained voice activity
  /// detector if that matters.
  static bool soundsLikeSpeech(Float32List x) {
    // 8 kHz is enough to find pitch and is a quarter of the work.
    final y = Float64List(x.length ~/ 2);
    for (var i = 0; i < y.length; i++) {
      y[i] = (x[2 * i] + x[2 * i + 1]) / 2;
    }
    const size = 256, step = 160; // 32 ms frames every 20 ms
    if (y.length < size) return false;
    final rms = Float64List(1 + (y.length - size) ~/ step);
    for (var f = 0; f < rms.length; f++) {
      var sum = 0.0;
      for (var i = f * step; i < f * step + size; i++) {
        sum += y[i] * y[i];
      }
      rms[f] = math.sqrt(sum / size);
    }
    final sorted = Float64List.fromList(rms)..sort();
    double db(double q) =>
        20 * math.log(sorted[((rms.length - 1) * q).round()] + 1e-6) / math.ln10;
    if (db(0.9) - db(0.1) < 8) return false; // steady sound

    final floor = math.max(0.005, sorted.last * 0.0316); // within 30 dB
    final frame = Float64List(size);
    var pitched = 0;
    for (var f = 0; f < rms.length; f++) {
      if (rms[f] < floor) continue;
      var mean = 0.0;
      for (var i = 0; i < size; i++) {
        mean += y[f * step + i] / size;
      }
      for (var i = 0; i < size; i++) {
        frame[i] = y[f * step + i] - mean;
      }
      // A repeat every 20..133 samples = a pitch of 60..400 Hz.
      for (var lag = 20; lag < 134; lag++) {
        var ab = 0.0, aa = 0.0, bb = 0.0;
        for (var i = 0; i < size - lag; i++) {
          ab += frame[i] * frame[i + lag];
          aa += frame[i] * frame[i];
          bb += frame[i + lag] * frame[i + lag];
        }
        if (ab >= 0.5 * math.sqrt(aa * bb) && ab > 0) {
          pitched++;
          break;
        }
      }
      if (pitched >= 8) return true;
    }
    return false;
  }

  /// Repeats the trimmed speech until it is exactly [clipSamples] long (no
  /// silent padding — same as prepare(offset=0) in train_voice.py).
  static Float32List fitToClip(Float32List speech) {
    final out = Float32List(clipSamples);
    if (speech.isEmpty) return out;
    for (var i = 0; i < clipSamples; i++) {
      out[i] = speech[i % speech.length];
    }
    return out;
  }
}
