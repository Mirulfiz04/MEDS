import '../models/emotion_result.dart';
import 'body_cues.dart';

/// Web stand-in for the mobile [EmotionClassifier] (see
/// `emotion_classifier_mobile.dart`). Live detection is only offered in the
/// Android app, so this never loads a model and returns empty results.
class EmotionClassifier {
  bool get isLoaded => false;
  FaceFrame? get lastFace => null;
  List<String> get labels => const <String>[];

  Future<void> load() async =>
      throw UnsupportedError('Emotion detection is available in the Android app.');

  Future<EmotionResult> classifyImageFile(String imagePath) async =>
      EmotionResult.empty;

  void close() {}
}
