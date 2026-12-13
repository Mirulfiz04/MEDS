import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

@JS('medsEmotion.loadVoice')
external JSPromise<JSAny?> _jsLoadVoice(JSString modelUrl);

@JS('medsEmotion.voice')
external JSArray<JSNumber> _jsVoice(JSFloat32Array clip);

/// Browser version of the bits of `package:tflite_flutter` that
/// `voice_classifier.dart` uses. tflite_flutter needs dart:ffi, which browsers
/// don't have, so `web/meds_emotion.js` runs the same voice model with the
/// TFLite WebAssembly runtime. The recording and preprocessing stay in Dart.
class Interpreter {
  Interpreter._();

  static Future<Interpreter> fromAsset(String asset) async {
    await _jsLoadVoice(ui_web.assetManager.getAssetUrl(asset).toJS).toDart;
    return Interpreter._();
  }

  int get address => 0;

  void close() {} // the JS model stays loaded for the next check-in
}

class IsolateInterpreter {
  IsolateInterpreter._();

  static Future<IsolateInterpreter> create({required int address}) async =>
      IsolateInterpreter._();

  /// Same shapes as voice_classifier.dart passes: `[clip]` in, `[[probs]]` out.
  /// shortcut: runs on the page's thread (about 0.2 s per 3 s answer); move it
  /// to a Web Worker if that ever stutters the camera preview.
  Future<void> run(Object input, Object output) async {
    final clip = (input as List).first as Float32List;
    final probs = _jsVoice(clip.toJS).toDart;
    final out = (output as List).first as List<double>;
    for (var i = 0; i < out.length && i < probs.length; i++) {
      out[i] = probs[i].toDartDouble;
    }
  }

  Future<void> close() async {}
}
