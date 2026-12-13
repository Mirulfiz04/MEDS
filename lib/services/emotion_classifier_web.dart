import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/services.dart';

import '../models/emotion_result.dart';
import 'body_cues.dart';
import 'emotion_labels.dart';

@JS('medsEmotion.load')
external JSPromise<JSAny?> _jsLoad(JSString modelUrl);

@JS('medsEmotion.classify')
external JSPromise<_JsResult?> _jsClassify(JSString imageUrl);

extension type _JsResult._(JSObject _) implements JSObject {
  external JSArray<JSNumber> get probs;
  external double get roll;
}

/// Web version of the mobile [EmotionClassifier]
/// (`emotion_classifier_mobile.dart`), same API. The browser can't run
/// tflite_flutter or ML Kit, so `web/meds_emotion.js` runs the same
/// `assets/model.tflite` (TFLite WebAssembly) on a MediaPipe face crop.
class EmotionClassifier {
  List<String> _labels = const [];
  FaceFrame? _lastFace;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  /// Only the roll is known on web: MediaPipe's face detector gives eye
  /// positions, not head pitch/yaw or eye-open/smile probabilities.
  FaceFrame? get lastFace => _lastFace;
  List<String> get labels => _loaded ? _labels : const <String>[];

  Future<void> load() async {
    if (_loaded) return;
    final url = ui_web.assetManager.getAssetUrl('assets/model.tflite');
    await _jsLoad(url.toJS).toDart;
    _labels =
        parseEmotionLabels(await rootBundle.loadString('assets/labels.txt'));
    _loaded = true;
  }

  /// [imagePath] is what `CameraController.takePicture()` returns on web: a
  /// `blob:` URL. The JS side frees it once read, so callers' file cleanup has
  /// nothing left to do.
  Future<EmotionResult> classifyImageFile(String imagePath) async {
    _lastFace = null;
    if (!_loaded) return EmotionResult.empty;
    final r = await _jsClassify(imagePath.toJS).toDart;
    if (r == null) return EmotionResult.empty; // no face: skip, like mobile
    final probs = normaliseProbabilities(
        r.probs.toDart.map((n) => n.toDartDouble).toList());
    if (probs.isEmpty) return EmotionResult.empty;
    var best = 0;
    for (var i = 1; i < probs.length; i++) {
      if (probs[i] > probs[best]) best = i;
    }
    _lastFace = FaceFrame(roll: r.roll);
    return EmotionResult(
      label: best < _labels.length ? _labels[best] : 'Unknown',
      confidence: probs[best] * 100,
      probabilities: probs,
    );
  }

  void close() {} // the JS models stay loaded for the next session
}
