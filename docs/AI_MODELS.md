# MEDS AI models

MEDS runs two small models **on the phone** and uses **Claude** (server-side)
for text features. This page describes what each one is, how it was trained,
how good it is, and where training and the app disagree.

| Model | File | Runs where | Size |
|---|---|---|---|
| Face emotion | `assets/model.tflite` + `assets/labels.txt` | Phone (TFLite, 4 threads, background isolate) | 2.5 MB |
| Voice emotion | `assets/voice_model.tflite` + `assets/voice_labels.txt` | Phone (TFLite) | 2.1 MB |
| Heart-rate fusion | `lib/services/emotion_fusion.dart` (hand-written rules, not trained) | Phone | — |
| Summaries / insights / admin reports | `supabase/functions/ai-proxy` → Claude (`claude-haiku-5-5`) | Supabase Edge Function | — |

Both models output 7 classes in this order:
`angry, disgust, fear, happy, neutral, sad, surprise`.

---

## 1. Face-emotion model

**Training script:** `training/train_meds.py` (with `build_clean_dataset.py`
and `add_my_face.py` preparing the data).

**Architecture:** MobileNetV2 (ImageNet weights), global average pool,
dropout 0.3, Dense(7, softmax). The script can also use MobileNetV3
Large/Small (`--base`).
- Phase 1: the backbone is frozen while the head trains (8 epochs, Adam 1e-3).
- Phase 2: the top 40 layers are unfrozen (12 epochs, Adam 1e-5).
- Also used: label smoothing 0.1, inverse-frequency class weights,
  early stopping and an LR-on-plateau schedule.
- Export: dynamic-range quantized TFLite (int8 weights, float32 in/out).

**Input/output:** `[1, 224, 224, 3]` float32 RGB, scaled with
`pixel / 127.5 - 1` to [-1, 1]. Output is `[1, 7]` softmax.

**Preprocessing in training:**
- `image_dataset_from_directory`, resized to 224 (`train_meds.py:59-71`).
- Train-only augmentation: horizontal flip, ±6% rotation, ±10% zoom, ±10% contrast.
- Your selfies are cropped with MediaPipe (eyes levelled, 1.4× margin box),
  falling back to Haar and then to a centre crop (`add_my_face.py:116-171`).
  Each training selfie also gets 5 augmented copies.

**Preprocessing in the app (`emotion_classifier.dart`):**
1. Decode the JPEG, apply EXIF orientation, and downscale to 320 px on the long side.
2. Find the largest face with ML Kit (fast mode, minimum face size 0.15).
3. Take a square crop at 1.4× margin and resize it to 224.
4. Scale to [-1, 1] and run the model. Flip TTA is **off**.
5. Frames with no face are skipped.

**Data:**

| Source | Images (train / test) | Licence |
|---|---|---|
| FER2013, deduplicated by `build_clean_dataset.py` (test faces removed from train) | ~66k / 7,052 | Released for the 2013 Kaggle/ICML challenge, research use. Images were scraped from the web, and there is no clear commercial licence. |
| Your own selfies (`myface_*`) | 977 originals plus augmented copies; the last 15% of each burst is held out for test | Yours. **Personal data:** never commit them (`training/.gitignore`). |
| ImageNet weights (Keras) | — | The weights are Apache-2.0. ImageNet itself is for non-commercial research. |

**Accuracy** (from `training/output/reports/` in the original project folder,
run on 2026-10-26; this is the model that is currently in `assets/`):

| | |
|---|---|
| Overall accuracy | **59.1%** (top-2: 79.0%) |
| Macro F1 / macro ROC-AUC | 0.503 / 0.883 |
| Compared with the model it replaced | −0.6% overall (angry −9.9, sad −7.8, happy +5.0, neutral +7.8) |

| class | precision | recall | f1 | test images |
|---|---|---|---|---|
| angry | 0.50 | 0.49 | 0.49 | 929 |
| disgust | 0.83 | **0.08** | 0.15 | 120 |
| fear | 0.45 | 0.31 | 0.37 | 977 |
| happy | 0.75 | 0.89 | 0.82 | 1,792 |
| neutral | 0.49 | 0.66 | 0.56 | 1,225 |
| sad | 0.50 | 0.43 | 0.46 | 1,237 |
| surprise | 0.75 | 0.60 | 0.67 | 772 |

Main confusions: disgust → angry (59 of 120), fear → sad/neutral/angry, and
sad → neutral. For reference, published FER2013 results are around 65–73%,
and about 65% is the estimated human level, so 59% is reasonable but has room
to improve.

**Speed on a phone:** not measured yet. MobileNetV2 at 224 px is about 0.3
GFLOPs, which usually takes roughly 20–60 ms on a mid-range Android phone with
4 CPU threads (an estimate, not a measurement). Face detection and JPEG
decoding per frame probably cost as much as the model. Measuring this with
`debugPrint` timings in a profile build is a to-do.

---

## 2. Voice-emotion model

**Training script:** `training/train_voice.py`.

**Architecture:**
- A log-mel front-end built into the model, using only conv1d DFT and matmul,
  so there are no custom ops:
  - 512-sample window, 160 hop and 64 mel bands, giving 298 frames for 3 s.
  - Peak-normalised, then the mean is subtracted.
- SpecAugment (during training only).
- BatchNorm, then 4 × [Conv2D 32/64/128/128 → BN → ReLU → MaxPool].
- Global average pool, dropout 0.3, Dense(7, softmax).
- Trained for 60 epochs with a cosine LR schedule.
- Exported as **plain float32**: quantizing destroyed quiet speech (54% → 15%).

**Input/output:** `[1, 48000]` float32, which is 3 s of 16 kHz mono in [-1, 1].
Output is `[1, 7]` softmax.

**Preprocessing:** silence trimmed at 30 dB below the loudest frame, then the
speech is repeated to exactly 3 s. `trimSilence`/`fitToClip` in
`voice_classifier.dart` mirror `trim`/`prepare` in `train_voice.py`, and
`test/voice_check_in_test.dart` checks they stay identical.

**Data** (split by **speaker**, so voices in the test set are never heard in
training):

| Dataset | Clips | Licence |
|---|---|---|
| RAVDESS speech | 1,440 (24 actors) | CC BY-NC-SA 4.0 |
| CREMA-D | 7,442 (91 actors, no "surprise") | ODbL / DbCL |
| TESS | 2,800 (2 speakers, train only) | CC BY-NC-ND 4.0 |

All three are **non-commercial**. That's fine for a free research or FYP app,
but it needs re-checking before any paid or commercial release.

**Accuracy** (`training/output_voice/reports/`, 1,300 test clips; this is the
model that is currently in `assets/`):

| | |
|---|---|
| Overall accuracy | **58.8%** (top-2: 79.4%) |
| TFLite accuracy | 58.8% |
| Macro F1 / macro ROC-AUC | 0.606 / 0.899 |

| class | recall | note |
|---|---|---|
| angry | 0.72 | |
| disgust | 0.66 | |
| fear | **0.40** | confused with sad/happy |
| happy | 0.54 | |
| neutral | 0.60 | |
| sad | 0.56 | |
| surprise | 0.84 | only 32 test clips (RAVDESS only), so a weak estimate |

All the voice data is **acted English**. The app claims it judges tone in
Malay or English too, but that has not been measured.

---

## 3. Heart-rate fusion (rule-based)

`lib/services/emotion_fusion.dart` is hand-written logic, not a trained model:
- It averages the last 4 face predictions.
- It builds a heart-rate baseline from 8 valid samples, which adapts towards
  the 20th percentile of the last ~60 s.
- Rising heart rate (arousal) nudges the face probabilities: high arousal
  favours angry/fear/surprise, and low arousal favours calm, disgust and sad.
- The voice result is blended in for 20 s, with weight up to 0.4.
- Body cues from ML Kit (eyes and smile) are blended in with weight up to 0.1.
- The final "wellbeing" label comes from valence (face) × arousal (heart rate).

The weights were chosen by hand and have never been checked against labelled
data.

---

## 4. Mismatches between training and the app

| # | Mismatch | Where | Effect | Suggested fix |
|---|---|---|---|---|
| 1 | **Colour vs greyscale.** FER2013 is greyscale; training loads it as RGB with 3 identical channels, but your selfies and the app's camera frames are in **colour**. | `train_meds.py:64`, `add_my_face.py:283-295`, `emotion_classifier.dart:257-271` | Probably the biggest one. Colour is a shortcut for "this is the user's face", and other people's colour faces look unfamiliar to the model. | Train and run on greyscale (convert in `train_meds.py`, and replicate the grey value ×3 in `_infer`), or at least add random-greyscale augmentation. Needs a retrain and a Dart change. |
| 2 | **Reported accuracy uses flip TTA; the app doesn't.** The training docs say it matches the app, but the app has TTA off. | `train_meds.py:222-236, 753`, `README_TRAINING.md`, `emotion_classifier.dart:32` | The reported 59.1% is slightly higher than what the app gets (typically 0.5–1%). | Change the `--no-tta` default to on (no TTA) so reports match the app, and fix the README sentence. Training-only change. |
| 3 | **Eye alignment.** Training selfies are rotated so the eyes are level; app crops aren't. | `add_my_face.py:116-140` vs `emotion_classifier.dart:306-327` | Tilted heads in the app look different from training. | Rotate the app crop by `face.headEulerAngleZ` (roll), which ML Kit already provides. Small Dart change. |
| 4 | **Crop resolution.** The app crops the face from a 320 px frame (the face ends up ~100–150 px), then upscales it to 224. Selfies are cropped from full resolution. | `emotion_classifier.dart:46, 326-327` | Small. FER2013 itself is 48 px upscaled, so the model is used to blurry faces. | Leave it, or crop from the full-resolution frame. |
| 5 | **Output folder.** The scripts write to `../meds_app/assets`, the old folder layout. In this repo the assets are at `../assets`, so a run from the repo would write into a new `meds_app/` folder. | `train_meds.py:53`, `train_voice.py:60` | Confusing, but nothing breaks. | Pass `--out ../assets` when running inside the repo, or change the default. |
| 6 | Stale comment: it says "Teachable Machine model". | `emotion_classifier.dart:122, 250` | Cosmetic. | Update the comment. |

The voice preprocessing matches, and a test checks it.

Also not a mismatch, but worth knowing: `voice_classifier.dart:82` runs the
voice model on the UI thread. That's about 3 s of audio once per check-in, so
the UI may briefly freeze on slow phones.

---

## 5. Retraining on this PC

What I found on 2026-11-29:
- **GPU:** NVIDIA RTX 3060 with 12 GB. RAM: 16 GB.
- **Python:** 3.11.9 and 3.13 are installed. **TensorFlow is not installed.**
- **Old venv:** `training/.venv` in the old project folder points to a Python
  under a different Windows user, so it no longer runs and needs recreating.
- **TF 2.15 and the GPU:** on native Windows, TensorFlow 2.15 runs on the CPU
  only (native GPU support stopped after 2.10). To use the RTX 3060 you need
  WSL2 (not installed) or Google Colab.
- **Datasets** are already on disk in
  `E:\Multimodal Emotional Detection System (MEDS)\`: `fer2013`,
  `fer2013_clean`, `voice_data`, and `training\my_face`.

Running from the repo:
```powershell
cd E:\MEDS\training
py -3.11 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python train_meds.py --data "E:\Multimodal Emotional Detection System (MEDS)\fer2013_clean" --out ..\assets
```
