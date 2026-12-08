import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:meds_flutter_no_python/models/emotion_result.dart';
import 'package:meds_flutter_no_python/models/sensor_reading.dart';
import 'package:meds_flutter_no_python/services/emotion_fusion.dart';
import 'package:meds_flutter_no_python/services/voice_classifier.dart';

const _labels = [
  'Angry',
  'Disgust',
  'Fear',
  'Happy',
  'Neutral',
  'Sad',
  'Surprise',
];

// An unsure face (Neutral 40%) with no heart rate, so only voice can move it.
const _face = EmotionResult(
  label: 'Neutral',
  confidence: 40,
  probabilities: [0.10, 0.05, 0.10, 0.15, 0.40, 0.15, 0.05],
);
const _sadVoice = [0.0, 0.0, 0.0, 0.0, 0.1, 0.9, 0.0];

void main() {
  group('voice pre-processing (must match train_voice.py)', () {
    test('trimSilence cuts the same samples as trim() in Python', () {
      // Same signal as the Python reference: a tone between samples 5000 and
      // 21000, very quiet hum elsewhere. Python gives x[4640:21472].
      final x = Float32List(32000);
      for (var i = 0; i < x.length; i++) {
        x[i] = (i >= 5000 && i < 21000)
            ? 0.5 * math.sin(2 * math.pi * 220 * i / 16000)
            : 0.0005 * math.sin(2 * math.pi * 50 * i / 16000);
      }
      final speech = VoiceClassifier.trimSilence(x);
      expect(speech.offsetInBytes ~/ 4, 4640);
      expect(speech.length, 21472 - 4640);
    });

    test('nothing said -> empty', () {
      final hum = Float32List(16000)..fillRange(0, 16000, 0.001);
      expect(
          VoiceClassifier.trimSilence(hum,
              minRms: VoiceClassifier.minSpeechRms),
          isEmpty);
    });

    test('fitToClip repeats the speech to exactly 3 s', () {
      final out = VoiceClassifier.fitToClip(Float32List.fromList([1, 2, 3]));
      expect(out.length, VoiceClassifier.clipSamples);
      expect(out.sublist(0, 6), [1, 2, 3, 1, 2, 3]);
    });

    test('pcm16ToFloat decodes little-endian 16-bit samples', () {
      final bytes = Uint8List(6);
      ByteData.sublistView(bytes)
        ..setInt16(0, 32767, Endian.little)
        ..setInt16(2, -32767, Endian.little)
        ..setInt16(4, 0, Endian.little);
      expect(VoiceClassifier.pcm16ToFloat(bytes), [1.0, -1.0, 0.0]);
    });

    test('levelOf: silence is 0, louder audio fills more of the bar', () {
      Uint8List tone(int amp) {
        final b = Uint8List(200);
        final d = ByteData.sublistView(b);
        for (var i = 0; i < 100; i++) {
          d.setInt16(i * 2, i.isEven ? amp : -amp, Endian.little);
        }
        return b;
      }

      expect(VoiceClassifier.levelOf(Uint8List(200)), 0);
      expect(VoiceClassifier.levelOf(Uint8List(0)), 0);
      final quiet = VoiceClassifier.levelOf(tone(300));
      final loud = VoiceClassifier.levelOf(tone(6000));
      expect(quiet, greaterThan(0));
      expect(loud, greaterThan(quiet));
      expect(VoiceClassifier.levelOf(tone(32767)), 1.0);
    });
  });

  group('soundsLikeSpeech', () {
    Float32List clip(double Function(double t) f) => Float32List.fromList(
        List.generate(VoiceClassifier.clipSamples, (i) => f(i / 16000)));
    double tone(double hz, double t) => math.sin(2 * math.pi * hz * t);
    bool syllable(double t) => (t * 3) % 1 < 0.6;

    test('pitched bursts with pauses pass', () {
      final x = clip(
          (t) => syllable(t) ? 0.2 * tone(150 + 40 * tone(2, t), t) : 0.0);
      expect(VoiceClassifier.soundsLikeSpeech(x), isTrue);
    });

    test('noise, a steady tone, hum and silence do not', () {
      final rng = math.Random(1);
      double noise() => 0.2 * (rng.nextDouble() * 2 - 1);
      final sounds = {
        'noise': clip((_) => noise()),
        'noise bursts': clip((t) => syllable(t) ? noise() : 0.0),
        'tone': clip((t) => 0.3 * tone(440, t)),
        'hum': clip((t) => 0.1 * (tone(100, t) + tone(200, t) / 2)),
        'silence': clip((_) => 0.0),
        'too short': Float32List(100),
      };
      sounds.forEach((name, x) {
        expect(VoiceClassifier.soundsLikeSpeech(x), isFalse, reason: name);
      });
    });
  });

  test('classify() only gives the model sounds that are speech', () async {
    var runs = 0;
    final voice = VoiceClassifier.withModel(_labels, (clip, output) async {
      runs++;
      output.first[5] = 0.9; // Sad
    });
    Float32List clip(double Function(double t) f) => Float32List.fromList(
        List.generate(VoiceClassifier.clipSamples, (i) => f(i / 16000)));

    final tone = await voice
        .classify(clip((t) => 0.3 * math.sin(2 * math.pi * 440 * t)));
    expect(tone.probabilities, isEmpty);
    expect(runs, 0);

    final talk = await voice.classify(clip((t) =>
        (t * 3) % 1 < 0.6 ? 0.2 * math.sin(2 * math.pi * 150 * t) : 0.0));
    expect(talk.label, 'Sad');
    expect(runs, 1);
    voice.close();
  });

  test('an unloaded classifier answers empty and closes cleanly', () async {
    final voice = VoiceClassifier();
    final result =
        await voice.classify(Float32List(VoiceClassifier.clipSamples));
    expect(result.probabilities, isEmpty);
    voice.close();
  });

  group('voice fusion', () {
    final t0 = DateTime(2026, 1, 1, 12);

    test('a fresh check-in pulls the face toward the voice', () {
      final f = EmotionFusion()..addVoice(_sadVoice, _labels, _labels, at: t0);
      final r = f.process(_face, _labels, ProcessedSensorReading.empty, now: t0);
      // 60% face + 40% voice: Sad = 0.6 * 0.15 + 0.4 * 0.9
      expect(r.emotion.probabilities[5], closeTo(0.45, 1e-9));
    });

    test('the voice fades out after 20 s', () {
      final f = EmotionFusion()..addVoice(_sadVoice, _labels, _labels, at: t0);
      final r = f.process(_face, _labels, ProcessedSensorReading.empty,
          now: t0.add(const Duration(seconds: 30)));
      expect(r.emotion.probabilities[5], closeTo(0.15, 1e-9));
    });

    test('voice labels in another order are matched by name', () {
      final reversed = _labels.reversed.toList();
      final f = EmotionFusion()
        ..addVoice(_sadVoice.reversed.toList(), reversed, _labels, at: t0);
      final r = f.process(_face, _labels, ProcessedSensorReading.empty, now: t0);
      expect(r.emotion.probabilities[5], closeTo(0.45, 1e-9));
    });

    test('mismatch: face looks fine but the voice clearly sounds negative', () {
      const sad = EmotionResult(label: 'Sad', confidence: 70, probabilities: []);
      const unsure =
          EmotionResult(label: 'Sad', confidence: 30, probabilities: []);
      expect(EmotionFusion.voiceMismatch('Happy', sad), 'Sad');
      expect(EmotionFusion.voiceMismatch('Neutral', sad), 'Sad');
      expect(EmotionFusion.voiceMismatch('Sad', sad), isNull); // they agree
      expect(EmotionFusion.voiceMismatch('Happy', unsure), isNull);
    });
  });
}
