/// Web stand-in for the bits of `package:tflite_flutter` that
/// `voice_classifier.dart` uses. tflite_flutter needs dart:ffi, which browsers
/// don't have; the voice check-in is only offered in the Android app.
class Interpreter {
  Interpreter._();

  static Future<Interpreter> fromAsset(String asset) async =>
      throw UnsupportedError('The voice check-in is available in the Android app.');

  void run(Object input, Object output) {}

  void close() {}
}
