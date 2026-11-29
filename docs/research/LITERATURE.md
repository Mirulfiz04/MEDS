# Emotion detection: what the literature says

**Summary**
1. MEDS's face model (59.1% on cleaned FER2013) is below the best published FER2013 results (~73% for one network, ~76–77% for ensembles). But human annotators agree with FER2013's labels only about 65 ± 5% of the time (the label noise reported by Barsoum et al.), so the labels are noisy and scores much above ~70% are partly fitting that noise.
2. Relabelled datasets (FER+, RAF-DB) give much higher numbers: about 92% on RAF-DB and FER+ for large transformers, and 82–88% for phone-sized models. AffectNet tops out at about 67% (7 classes), even for the best models.
3. Accuracy measured on the same dataset as training falls sharply on new data (different cameras, lighting, ethnicity). Expect lower accuracy on real MEDS users than on the test set.
4. Speech emotion results (~80–93%) come from acted datasets such as RAVDESS and CREMA-D, which MEDS also uses. They are known to overstate real-life accuracy.
5. The science does not support "facial expression = felt emotion" as a reliable rule (Barrett et al. 2019). Microsoft withdrew emotion inference from Azure Face for this reason.

**What this means for MEDS**
- Report results as "expression detected" / "signals suggest", not "you are sad". Change the app wording and the AI summary prompts (`meds-app-dev`, `meds-ai`).
- To compare fairly, report the face model on FER+ or RAF-DB, not only FER2013. Moving from 59% to ~65% on FER2013 is realistic. Claims above ~73% on FER2013 should be treated with suspicion.
- The real-user test set (`EVALUATION_PLAN.md`) matters more than any benchmark number.

---

## 1. Face: benchmark numbers in context

| Dataset | What it is | Best reported | Phone-sized models | Notes |
|---|---|---|---|---|
| FER2013 | 35k 48×48 greyscale web images, 7 classes | 73.28% single network ([Khaireddin & Chen 2021](https://arxiv.org/abs/2105.03588v1)); 77.35% ensemble ([survey listing, PMC11620061](https://pmc.ncbi.nlm.nih.gov/articles/PMC11620061)); 76.4% AutoML ([Springer 2025](https://link.springer.com/doi/10.1007/s42452-025-07728-1)) | — | Human agreement with the original labels ~65 ± 5%, i.e. noisy labels ([Barsoum et al. 2016](https://www.arxiv.org/pdf/1608.01041)) |
| FER+ | FER2013 relabelled by 10 annotators each | 91.62% ([POSTER](https://www.arxiv.org/pdf/2204.04083)) | — | Data: [microsoft/FERPlus](https://github.com/Microsoft/FERPlus) (archived; labels only, images from Kaggle FER2013) |
| RAF-DB | ~30k real-world images, 7 basic classes | 92.2% [POSTER++](https://arxiv.org/pdf/2301.12149); 92.57% S2D (via [2026 review](https://arxiv.org/pdf/2606.08612), not checked in the original) | 88.36% EfficientFace (ShuffleNetV2); 82.4% Dense-MobileNet ([lightweight FER refs](https://mdpi.com/2076-3417/13/11/6409)) | Research-only licence, request access |
| AffectNet | ~450k web images, manually labelled | 67.5–67.6% (7 classes), ~63–64% (8 classes) ([POSTER++](https://arxiv.org/pdf/2301.12149)) | 63.7% EfficientFace | Results are on the validation set; 7 vs 8 classes are different protocols |

**How to read 59.1%:** MEDS uses MobileNetV2 at 224 px on deduplicated FER2013 plus the user's selfies (`docs/AI_MODELS.md` on `ai/model-review`). A phone-sized model landing in the low-to-mid 60s is normal. The large gap is in **disgust (8% recall)** and **fear (31%)**, which is a known FER2013 problem: disgust has very few images. Weak evidence: none of the numbers above were reproduced by us, and protocols differ between papers.

### Mobile techniques that work
- **Knowledge distillation:** a large teacher (e.g. a POSTER-style or EmoNet model) trains a MobileNet student. Reported accuracy loss is only ~1.4–1.6 points versus the teacher ([Applied Sciences 2023](https://mdpi.com/2076-3417/13/11/6409)).
- **Lightweight attention backbones:** PAtt-Lite (MobileNetV1 plus attention) ([arXiv 2306.09626](https://arxiv.org/html/2306.09626v2)), MobileViT variants ([LiteFer](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11435806/)).
- **Training on the label distribution** (FER+ style: train on the annotators' vote percentages instead of one label) beat majority-vote labels in the FER+ paper ([Barsoum 2016](https://www.arxiv.org/pdf/1608.01041)). This is cheap to adopt.

### Generalization: the number that matters
Models score well on the test set of the dataset they were trained on but drop sharply on other datasets, because of different cameras, settings and demographics ([Chen et al., cross-domain FER benchmark](https://arxiv.org/pdf/2008.00923); [Kong/Suresh round-robin study](https://arxiv.org/abs/2106.15453v2); [Liu et al. IJCAI 2023](https://ijcai.org/proceedings/2023/135.md)). Chen et al. specifically show cross-race drops using an Asian-face dataset. That's relevant because MEDS users will mostly be Malaysian, while FER2013 is mostly Western web photos. The exact size of the drop varies by paper; check the full tables before quoting a number.

## 2. Voice (speech emotion recognition)
- MEDS trains on **RAVDESS, CREMA-D and TESS** (`training/train_voice.py`), all **acted** speech.
- Published results: wav2vec2/HuBERT models reach ~81–93% on RAVDESS and ~80% on IEMOCAP ([Gavali & Verma](https://www.ecs.csun.edu/~av884538/publication/2024IJDMMM.pdf); [Pepino et al. wav2vec2 embeddings](https://arxiv.org/pdf/2104.03502)). These are large models, not phone-sized, and splits differ, so they aren't directly comparable.
- Recent work argues single-label SER evaluation ignores annotator disagreement and emotion ambiguity ([arXiv 2510.05934](https://arxiv.org/pdf/2510.05934)).
- **For MEDS:** a 3-second clip of acted-trained audio is a weak signal. Use it as a low-weight input, or for an arousal/"distress" check, not 7-class labels. Moving to a phone-sized pretrained speech model is possible but is a `meds-ai` decision (size and latency).

## 3. Multimodal fusion
- Combining signals helps when each one is noisy. The [WESAD](https://www.eti.uni-siegen.de/ubicomp/papers/ubi_icmi2018.pdf) wearable dataset got ~93% for stress vs no-stress and ~80% for 3 classes using chest and wrist physiology (see `PHYSIOLOGY.md`).
- Even Barrett et al.'s critics (Cowen et al., same journal issue) say face plus voice plus body plus **context** reveals more than face alone ([APS summary](https://www.psychologicalscience.org/publications/emotional-expressions-reconsidered-challenges-to-inferring-emotion-from-human-facial-movements.html)).
- **For MEDS:** `emotion_fusion.dart` is hand-written rules today. A learned fusion needs labelled real-user sessions first (`EVALUATION_PLAN.md`), so collect data before building fusion.

## 4. Validity critique and how MEDS should word things
- **Barrett, Adolphs, Marsella, Martinez & Pollak (2019)**, [*Emotional Expressions Reconsidered*](https://pmc.ncbi.nlm.nih.gov/articles/PMC6640856), Psychological Science in the Public Interest 20(1). The review finds that facial configurations don't map reliably and specifically onto emotions across people, cultures and situations. The authors suggest saying "facial configuration" rather than "emotional expression".
- **Industry response:** in June 2022 Microsoft retired emotion inference from Azure Face, citing the lack of scientific consensus on defining emotions and on linking expressions to emotional states ([Microsoft blog](https://azure.microsoft.com/en-us/blog/responsible-ai-investments-and-safeguards-for-facial-recognition/)).
- **Wording rules proposed for MEDS (UI, AI prompts, docs):**
  - "MEDS detected mostly *happy-looking expressions*" ✅ instead of "You were happy" ❌
  - Show confidence and an "unclear" state (also recommended by `meds-ai`).
  - Never present results as a diagnosis or mental-health assessment (also required by Google Play, see `ETHICS_PRIVACY.md`).
  - Let users correct the result ("Was this right?"). That builds trust and gives labelled data, with consent.
- **Consider dimensional output.** Valence (pleasant ↔ unpleasant) and arousal (calm ↔ activated) match self-report tools (SAM) and physiology better than 7 categories (see `meds-ai` recommendation 3 and `EVALUATION_PLAN.md`).
