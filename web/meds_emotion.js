// Face- and voice-emotion models for the MEDS website, run in the browser.
// Face: the web twin of lib/services/emotion_classifier_mobile.dart, the same
// assets/model.tflite on the same kind of face crop, called from
// lib/services/emotion_classifier_web.dart. Voice: assets/voice_model.tflite
// for the "Are you OK?" check-in, called from lib/services/tflite_web.dart.
// Frames and audio never leave the browser; the CDN only serves the libraries,
// which are downloaded the first time a session starts, not when the site opens.
(function () {
  const CDN = 'https://cdn.jsdelivr.net/npm/';
  // tfjs-tflite 0.0.1-alpha.10 is built against tfjs-core 4.9.0: keep the pins together.
  const TF_CORE = CDN + '@tensorflow/tfjs-core@4.9.0/dist/tf-core.min.js';
  const TF_CPU = CDN + '@tensorflow/tfjs-backend-cpu@4.9.0/dist/tf-backend-cpu.min.js';
  const TFLITE = CDN + '@tensorflow/tfjs-tflite@0.0.1-alpha.10/';
  const MEDIAPIPE = CDN + '@mediapipe/tasks-vision@1.3.0';
  const FACE_MODEL = 'https://storage.googleapis.com/mediapipe-models/' +
    'face_detector/blaze_face_short_range/float16/1/blaze_face_short_range.tflite';

  const SIZE = 224; // model input, like EmotionClassifier.inputSize
  const MARGIN = 1.4; // face box padding, like _faceMargin
  const MIN_ROLL = 3; // degrees; smaller tilts are not levelled (face_crop.dart)

  let model = null;
  let detector = null;
  let loading = null;
  let tfLoading = null;
  let voiceModel = null;
  let voiceLoading = null;

  function addScript(src) {
    return new Promise((resolve, reject) => {
      const s = document.createElement('script');
      s.src = src;
      s.crossOrigin = 'anonymous';
      s.onload = resolve;
      s.onerror = () => reject(new Error('Could not load ' + src));
      document.head.appendChild(s);
    });
  }

  /** tfjs + the TFLite WebAssembly runtime, shared by both models. */
  function loadTf() {
    if (!tfLoading) {
      tfLoading = (async () => {
        await addScript(TF_CORE);
        await addScript(TF_CPU);
        await addScript(TFLITE + 'dist/tf-tflite.min.js');
        window.tflite.setWasmPath(TFLITE + 'wasm/'); // alpha.10 moved the runtime out of dist/
      })();
      tfLoading.catch(() => { tfLoading = null; });
    }
    return tfLoading;
  }

  /** Rejects if [promise] takes over 30 s: a stalled CDN must fail, not hang. */
  function withTimeout(promise, what) {
    return Promise.race([
      promise,
      new Promise((_, reject) => setTimeout(
        () => reject(new Error(what + ' took too long to load')), 30000)),
    ]);
  }

  async function loadAll(modelUrl) {
    await loadTf();
    // Before MediaPipe: both are Emscripten builds, and tfjs-tflite fails
    // (`_malloc` of undefined) if MediaPipe's WASM module set up first.
    // One thread: GitHub Pages can't send the cross-origin-isolation headers
    // that WASM threads need, and the default thread count froze the page.
    model = await window.tflite.loadTFLiteModel(modelUrl, { numThreads: 1 });
    const vision = await import(MEDIAPIPE + '/vision_bundle.mjs');
    const files = await vision.FilesetResolver.forVisionTasks(MEDIAPIPE + '/wasm');
    detector = await vision.FaceDetector.createFromOptions(files, {
      baseOptions: { modelAssetPath: FACE_MODEL },
      runningMode: 'IMAGE',
      minDetectionConfidence: 0.5,
    });
  }

  /** Loads both models once; a failed load can be retried. */
  async function load(modelUrl) {
    // A blocked or stalled CDN must fail (and show the camera alert), not hang.
    if (!loading) loading = withTimeout(loadAll(modelUrl), 'Face model');
    try {
      await loading;
    } catch (e) {
      loading = null;
      throw e;
    }
  }

  function loadImage(url) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => resolve(img);
      img.onerror = () => reject(new Error('Could not read the camera frame'));
      img.src = url;
    });
  }

  /**
   * Square crop around the largest face, padded and clamped to the frame like
   * cropFace() in face_crop.dart, with the eyes levelled, stretched to SIZE.
   * Returns { canvas, roll } or null when no face is found.
   */
  function cropFace(img) {
    const faces = detector.detect(img).detections;
    if (!faces.length) return null;
    const area = (d) => d.boundingBox.width * d.boundingBox.height;
    const face = faces.reduce((a, b) => (area(b) > area(a) ? b : a));
    const box = face.boundingBox;
    const W = img.naturalWidth;
    const H = img.naturalHeight;

    const cx = box.originX + box.width / 2;
    const cy = box.originY + box.height / 2;
    const side = Math.max(box.width, box.height) * MARGIN;
    const clamp = (v, lo, hi) => Math.min(Math.max(v, lo), hi);
    const x0 = clamp(Math.round(cx - side / 2), 0, W - 1);
    const y0 = clamp(Math.round(cy - side / 2), 0, H - 1);
    const x1 = clamp(Math.round(cx + side / 2), x0 + 1, W);
    const y1 = clamp(Math.round(cy + side / 2), y0 + 1, H);
    const w = x1 - x0;
    const h = y1 - y0;
    if (w < 8 || h < 8) return null;

    // Eye line angle in screen terms (clockwise positive). Keypoints 0 and 1
    // are the eyes, normalised to the frame.
    let tilt = 0;
    const k = face.keypoints || [];
    if (k.length >= 2) {
      tilt = Math.atan2((k[1].y - k[0].y) * H, (k[1].x - k[0].x) * W) * 180 / Math.PI;
      if (Math.abs(tilt) > 90) tilt -= Math.sign(tilt) * 180; // eyes listed right-to-left
    }

    const canvas = document.createElement('canvas');
    canvas.width = SIZE;
    canvas.height = SIZE;
    const ctx = canvas.getContext('2d', { willReadFrequently: true });
    ctx.imageSmoothingQuality = 'medium'; // bilinear-ish, like the training resize
    if (Math.abs(tilt) < MIN_ROLL) {
      ctx.drawImage(img, x0, y0, w, h, 0, 0, SIZE, SIZE);
    } else {
      // Turn the frame about the crop centre so the eyes are level.
      ctx.translate(SIZE / 2, SIZE / 2);
      ctx.scale(SIZE / w, SIZE / h);
      ctx.rotate(-tilt * Math.PI / 180);
      ctx.drawImage(img, -(x0 + w / 2), -(y0 + h / 2));
    }
    // ML Kit's headEulerAngleZ is counter-clockwise positive.
    return { canvas, roll: -tilt };
  }

  /** RGB scaled to [-1, 1], the Teachable Machine input (see _infer in Dart). */
  function predict(canvas) {
    const rgba = canvas.getContext('2d').getImageData(0, 0, SIZE, SIZE).data;
    const input = new Float32Array(SIZE * SIZE * 3);
    for (let i = 0, j = 0; i < rgba.length; i += 4) {
      input[j++] = rgba[i] / 127.5 - 1;
      input[j++] = rgba[i + 1] / 127.5 - 1;
      input[j++] = rgba[i + 2] / 127.5 - 1;
    }
    const x = window.tf.tensor(input, [1, SIZE, SIZE, 3], 'float32');
    try {
      const y = model.predict(x);
      const out = Array.from(y.dataSync());
      y.dispose();
      return out;
    } finally {
      x.dispose();
    }
  }

  /**
   * Classifies one camera frame (a URL, usually the blob: URL the camera plugin
   * returns). Revokes blob URLs once read: each frame would otherwise stay in
   * memory for the whole session. Resolves to { probs, roll } or null (no face).
   */
  async function classify(url) {
    if (!model || !detector) throw new Error('Call medsEmotion.load first');
    let img;
    try {
      img = await loadImage(url);
    } finally {
      if (url.startsWith('blob:')) URL.revokeObjectURL(url);
    }
    const crop = cropFace(img);
    if (!crop) return null;
    return { probs: predict(crop.canvas), roll: crop.roll };
  }

  async function loadVoiceModel(modelUrl) {
    await loadTf();
    const m = await window.tflite.loadTFLiteModel(modelUrl, { numThreads: 1 });
    // The runtime returns all zeros for this model's first run after loading
    // (later runs are right), so spend that run here, not on the user's answer.
    const x = window.tf.zeros(m.inputs[0].shape.map((d) => Math.max(d, 1)));
    try {
      m.predict(x).dispose();
    } finally {
      x.dispose();
    }
    voiceModel = m;
  }

  /** Loads the voice model once; a failed load can be retried. */
  async function loadVoice(modelUrl) {
    if (!voiceLoading) voiceLoading = withTimeout(loadVoiceModel(modelUrl), 'Voice model');
    try {
      await voiceLoading;
    } catch (e) {
      voiceLoading = null;
      throw e;
    }
  }

  /** One prepared 3 s clip (Float32Array, 16 kHz) -> the 7 probabilities. */
  function voice(clip) {
    if (!voiceModel) throw new Error('Call medsEmotion.loadVoice first');
    const x = window.tf.tensor(clip, [1, clip.length], 'float32');
    try {
      const y = voiceModel.predict(x);
      const out = Array.from(y.dataSync());
      y.dispose();
      return out;
    } finally {
      x.dispose();
    }
  }

  window.medsEmotion = { load, classify, loadVoice, voice };
})();
