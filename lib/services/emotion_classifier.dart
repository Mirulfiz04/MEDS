// The face-emotion model runs on tflite_flutter + ML Kit, which need native
// code (dart:ffi) and can't compile for the browser. Mobile gets the real
// classifier; web gets a stub with the same API (live detection is app-only).
export 'emotion_classifier_web.dart'
    if (dart.library.io) 'emotion_classifier_mobile.dart';
