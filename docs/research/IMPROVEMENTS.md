# How to improve MEDS detection: ranked options

Written after ISIRA 2026. This builds on `LITERATURE.md` and `PHYSIOLOGY.md` and turns them into a to-do list.

**Summary**
1. **Measure first.** Without a real-user test set (`EVALUATION_PLAN.md` part A) none of the changes below can be shown to help. It's about 2 days of work with 10–20 people.
2. **Cheapest big wins need no retraining:** average over several frames, refuse to answer on low confidence or bad frames, and compare against each user's own neutral face. These fix the "jumpy, wrong label" experience.
3. **Biggest model win:** try a ready-made AffectNet-trained phone model (EmotiEffLib/HSEmotion) against MEDS's current model before training a new one, then retrain with FER+ labels plus Asian-face data.
4. **Voice:** Malay emotion data is scarce. A Southeast-Asian model (MERaLiON-SER) exists but is too big for the phone. Keep voice as a weak signal for now.
5. **New signal:** camera-based heart rate (rPPG) could give heart rate without any sensor, including on the web. Promising but less accurate in real conditions; treat it as an experiment.

**What this means for MEDS:** do items 0–4 next (one sprint, mostly `meds-app-dev`), and run 5–6 in parallel (`meds-ai`). Leave the rest until pilot data exists.

---

## Ranked list

Gain = expected effect on real-world reliability (my estimate from the sources, not measured). Effort: S = days, M = 1–2 weeks, L = more.

| # | Change | Gain | Effort | Owner | Evidence |
|---|---|---|---|---|---|
| 0 | **Real-user test set + "Was this right?" button** | Enables everything else | S | app-dev, ai | [EVALUATION_PLAN.md](EVALUATION_PLAN.md); field studies rely on self-report ([Schmidt 2018](https://www.eti.uni-siegen.de/ubicomp/papers/ubi_ubi2018ws.pdf)) |
| 1 | **Temporal smoothing:** average class probabilities over the last ~3–5 s of frames (the app samples a frame every few seconds; use a rolling window) instead of showing each frame's label | High (less flicker, fewer one-off errors) | S | app-dev | Video/clip-level recognition beats single images ([MSSTNet](https://arxiv.org/html/2404.08433v1)); inference-time temporal smoothing improved accuracy and consistency on ABAW ([arXiv 2603.12221](https://arxiv.org/html/2603.12221)) |
| 2 | **"Unclear" result (abstain):** if the top probability < ~0.5 or the top-1 minus top-2 margin is small, show "unclear" and don't save a label | High for trust | S | app-dev | Max-probability is a competitive reject signal for FER ([arXiv 2606.22725](https://arxiv.org/pdf/2606.22725)); a reject option improved SER reliability with little loss of coverage ([Sridhar 2019](https://msp.utdallas.edu/publications/Sridhar_2019-poster.pdf)). Tune the thresholds on the item-0 test set |
| 3 | **Frame-quality gate:** skip frames that are blurry, too dark or bright, too small a face, or with the head turned. ML Kit already returns head angles (`headEulerAngleY/Z`) | Medium–high | S | app-dev | Microsoft replaced emotion attributes with a quality API that flags lighting, blur, occlusion and head angle ([Microsoft](https://azure.microsoft.com/en-us/blog/responsible-ai-investments-and-safeguards-for-facial-recognition/)); cross-condition drops ([Chen et al.](https://arxiv.org/pdf/2008.00923)) |
| 4 | **Per-user neutral baseline:** at session start (MEDS has `baseline_emotion_probe.dart`), record the user's neutral face probabilities and report change from that, e.g. a user whose resting face reads "sad" isn't sad | Medium | S | app-dev | Neutral-face calibration is a common personalization baseline ([arXiv 2508.09202](https://arxiv.org/html/2508.09202v1) adapts using only neutral data); general models vary a lot across people (see [patent framing](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/11089985)) |
| 5 | **Benchmark a ready-made model: EmotiEffLib (HSEmotion)**, which has AffectNet-trained EfficientNet/MobileNet/MobileViT models with 8 expressions and some valence/arousal, ~16 ms and 14 MB for the MobileNet variant on a Snapdragon 888 | Possibly high (AffectNet is larger and more varied than FER2013) | S–M | ai | [PyPI emotiefflib](https://pypi.org/project/emotiefflib); [Savchenko, MT-EmotiEffNet](https://arxiv.org/pdf/2207.09508); [ABAW use](https://arxiv.org/pdf/2503.10399). **Check its licence and the AffectNet terms before shipping.** Needs TFLite/ONNX conversion |
| 6 | **Retrain with better labels and local-looking faces:** FER+ vote distributions as soft labels, plus RAF-DB and **AFE** (~55k Asian faces from movies). Optionally distil from a big teacher into MobileNet | High for the disgust/fear and cross-race gaps | M | ai | FER+ soft labels beat majority vote ([Barsoum 2016](https://www.arxiv.org/pdf/1608.01041)); training on AFE improved accuracy on Asian test faces vs Western-sourced data ([Chen et al.](https://arxiv.org/pdf/2008.00923); [EAFE paper](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9658752/)); distillation costs only ~1.5 points ([Applied Sci 2023](https://mdpi.com/2076-3417/13/11/6409)). Licences: all research-only, so check before any commercial use |
| 7 | **Report valence/arousal + stress as the main result,** with the 7 labels as detail | Medium (more stable, and matches what users can self-report) | M | ai, app-dev, design | [LITERATURE.md §4](LITERATURE.md); MT-EmotiEffNet already outputs valence/arousal |
| 8 | **HRV (RMSSD) vs resting baseline,** when RR intervals are available | Medium for stress | M | app-dev, hardware | [PHYSIOLOGY.md](PHYSIOLOGY.md) |
| 9 | **Camera heart rate (rPPG):** estimate pulse from tiny skin-colour changes in face video, giving HR in camera-only mode and on the web | Unknown in real use; experiment | L | ai | FacePhys: 3.6 MB, ~9.5 ms/frame, on-device (authors' claims; [arXiv 2512.06275](https://arxiv.org/abs/2512.06275)). Independent tests show larger errors on hard data: ~9–13.5 bpm mean error on MMPD ([arXiv 2507.07795](https://arxiv.org/pdf/2507.07795)). Needs continuous video (≥ ~10 s at steady fps), not MEDS's current still frames. Lighting, motion and skin tone all matter |
| 10 | **Personal fine-tuning:** adapt the model to each user from a few labelled or neutral frames | Medium–high per user, but complex and privacy-heavy | L | ai | [Personalized feature translation](https://arxiv.org/html/2508.09202v1); [few-shot AU meta-learning](https://arxiv.org/pdf/1909.12158v2.pdf); [multi-source DA for personalized FER](https://arxiv.org/pdf/2504.04252). MEDS's `add_my_face.py` already does this offline, for one person |
| 11 | **Voice model upgrade** | Low–medium | M–L | ai | Malay emotion speech data is scarce ([Malaya-Speech](https://malaya-speech.readthedocs.io/en/latest/_sources/Dataset.rst.txt); [MICE](https://arxiv.org/pdf/2106.04831)). **MERaLiON-SER** covers English, Malay, Chinese and Tamil, but is ~0.3–0.8B params (Whisper-Medium encoder), so it would run **server-side**, sending audio off the phone (privacy trade-off; licence unclear: MIT vs "MERaLiON Public License") ([paper](https://arxiv.org/html/2511.04914v2); [model](https://huggingface-proxy.pages.dev/MERaLiON/MERaLiON-SER-v1)). **emotion2vec** features plus a tiny classifier is another route ([ACL Findings 2024](https://aclanthology.org/2024.findings-acl.931.pdf)) |
| 12 | **Learned fusion** of face + voice + physiology (replacing the hand-written rules in `emotion_fusion.dart`) | High in the long run | L | ai | Needs pilot data first. Use leave-one-person-out ([WESAD protocol gap](https://arxiv.org/pdf/2502.18733)) |
| — | **Alternative features: MediaPipe blendshapes** (52 face-muscle-like scores) plus a tiny classifier | Low–medium; interpretable | M | ai | Blendshapes are expression coefficients, not emotions ([Google docs](https://developers.google.com/edge/mediapipe/solutions/vision/face_landmarker)); few FER results use them ([arXiv 2501.13432](https://arxiv.org/html/2501.13432v3)). Worth it mainly for explainability ("brow lowered, lips pressed") |

## Suggested order
- **Sprint 1 (no new models):** items 0, 1, 2, 3, 4, plus the wording changes from `LITERATURE.md`. Then re-measure on the test set.
- **Sprint 2 (models):** item 5 (an afternoon's benchmark), then item 6 if EmotiEffLib doesn't win; item 7.
- **Sprint 3 (signals):** item 8 once the Amazfit RR test is done; item 9 as a research spike.
- **After the pilot:** items 10 and 12.

## What I didn't verify
Licences for EmotiEffLib, AFE, RAF-DB and MERaLiON; exact accuracy numbers inside the full papers (most figures are from abstracts and summaries); whether ML Kit's fast mode returns head angles reliably on low-end phones.
