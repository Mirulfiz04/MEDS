/// Web stand-in for the bits of `package:tflite_flutter` that
/// `voice_classifier.dart` uses. tflite_flutter needs dart:ffi, which browsers
/// don't have; the voice check-in is only offered in the Android app.
class Interpreter {
  Interpreter._();

  static Future<Interpreter> fromAsset(String asset) async =>
      throw UnsupportedError('The voice check-in is available in the Android app.');

  int get address => 0;

  void close() {}
}

class IsolateInterpreter {
  IsolateInterpreter._();

  static Future<IsolateInterpreter> create({required int address}) async =>
      throw UnsupportedError('The voice check-in is available in the Android app.');

  Future<void> run(Object input, Object output) async {}

  Future<void> close() async {}
}
