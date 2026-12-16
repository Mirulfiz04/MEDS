# Face, heart rate and voice: alone and combined

Written 2026-12-08 against `origin/main` at `23ad605`. Web pages were read by a fetch agent; each source says how much was read. **[E]** = established by a source or the code. **[J]** = my judgement, not tested. Build task: [issue 90](https://github.com/Mirulfiz04/MEDS/issues/90).

**Short answers**
1. Heart rate alone: no named emotion. Show **Alert / Calm / Relaxed** relative to the user's own baseline. This confirms the proposal, with one condition: without a baseline, show BPM only.
2. Voice alone: can name emotions, but weakly. Our 58.8% is on acted English; expect worse on real or Malay speech (unmeasured).
3. Combine on **two axes**: average the emotion probabilities of face and voice; handle heart rate separately as arousal.
4. When there is no emotion label, store **no label** (null), never "Neutral".

## 1. What each signal can say alone

### Face
- **[E]** 7 classes, about 59% test accuracy on FER2013. Expressions are not a reliable readout of felt emotion (`LITERATURE.md` §4).
- **[E]** Not available in the web build: `emotion_classifier_web.dart` always returns an empty result.

### Heart rate
- **[E]** A meta-analysis of 202 lab studies found that autonomic measures change during emotion, but their **pattern did not clearly distinguish one emotion category from another** ([Siegel et al. 2018](https://pmc.ncbi.nlm.nih.gov/articles/PMC5876074), abstract via Europe PMC). Those studies used many measures; BPM alone carries less.
- **[E]** Heart rate also changes with movement, posture, breathing, talking and caffeine (`PHYSIOLOGY.md` §1). So even "Alert" may only mean the user stood up.
- **[E]** HRV needs beat-to-beat (RR) intervals. In the Bluetooth Heart Rate Service they are **optional**, flagged by bit 4 of the flags byte ([HRS 1.0 spec](https://www.bluetooth.com/specifications/specs/heart-rate-service-1-0/), full text). Not confirmed for any MEDS hardware, so plan with BPM only.
- **[J]** Words: **Alert** (clearly above resting), **Calm** (near resting), **Relaxed** (below resting). The code already uses these when valence is zero (`_wellbeing()`). Never "Stressed", "Excited", "Angry" or "Happy" from pulse alone.
- **[J]** The current thresholds (+5, +12, −4 BPM) are hand-picked. Describe them that way.
- **[E]** `_arousal()` returns `normal` when there is no baseline, no heart rate or a bad signal, and `_wellbeing()` turns that into "Calm". Heart-rate-only would show "Calm" with the finger off. **[J]** Change `_arousal()` to give **no value** in those cases and show no word.
- **[E]** The session baseline only moves down, towards the 20th percentile of the last ~60 readings. **[J]** That should make "Alert" too frequent and "Relaxed" rare. For heart-rate-only, keep the rest-period baseline fixed (or drop "Relaxed"), and count how often each word appears in the pilot.

### Voice
- **[E]** MEDS's model: 58.8% on 7 classes, 1,300 clips from speakers not used in training (`docs/AI_MODELS.md` on branch `ai/model-review`; the speaker split is in `training/train_voice.py`). Fear recall is 0.40. All training data is **acted English**.
- **[E]** It is hard for people too: raters identified the intended emotion from CREMA-D audio alone only **40.9%** of the time ([Cao et al. 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC4313618/), abstract). Not a direct comparison with 58.8%.
- **[E]** Across languages performance drops a lot. For only positive vs negative (chance 50%), within-language scores of 65–83% UAR (average per-class recall) fell to 40–65% on another language ([Latif et al.](https://arxiv.org/html/1907.06083v4), full text; older features, not a network like ours; no Malay).
- **[E]** A large Southeast-Asian model reaches 53.9% UAR (7 classes) on 2 s clips and 60.2% on merged 2–15 s segments ([MERaLiON-SER](https://arxiv.org/html/2511.04914v2); no Malay number obtained).
- **[E]** From audio, arousal is easier than pleasant/unpleasant: agreement (CCC) .745 vs .635 on natural podcast speech with a large model trained for those scales ([Wagner et al.](https://arxiv.org/html/2203.07378v4), partly read).
- **[J]** Realistic expectation on real users: **well below 58.8%, perhaps 30–40% on 7 classes** for Malay or casual speech. This is a guess that only a real-user test can replace.
- **[E]** Voice is **Android only** (the web stub throws), and the model takes exactly 3 s.

**How often to ask [J, no source found]**
- Every **60 s** in voice-only mode, with "Skip" and "Check now" buttons. No recording between prompts.
- Show the result as "at your last check-in", with its time. Do not present it as the current state.
- Silence or Skip is "no reading", not Neutral.
- Try 30 / 60 / 120 s in the pilot and record how often people skip.

## 2. Combining any subset

**Axis A: emotion category (face, voice).** A weighted average of the probabilities of whatever is present.

```
p = (wF * pFace + wV * pVoice) / (wF + wV)     # a missing signal has weight 0
if max(p) < 0.45: "Unclear"
```

- **[E]** This is the **sum rule**. In Kittler et al.'s experiments it beat the other combination rules, and their analysis puts that down to its resilience to estimation errors ([Kittler et al. 1998](https://doi.org/10.1109/34.667881), abstract via OpenAlex). Their task was not emotion.
- **[J]** `wF = 0.6`, `wV = 0.4`, matching today's maximum voice weight; voice still fades over 20 s when a face is present. 0.45 is today's commit threshold. All are hand-set; tune them on pilot data.
- With one signal, the formula returns that signal unchanged, and the same "Unclear" cut applies.
- Keep today's 4-frame smoothing and hysteresis on the face.

**Axis B: arousal (heart rate).** High / normal / low against the resting baseline. It gives the body-state word and is **not** averaged into the 7 classes, because it has no 7-class output.

- **[J]** This differs from today: `_applyHrWeights` and the body cues nudge the face probabilities using heart rate. Dropping the nudge is easier to defend. If it stays, call it a heuristic and report face accuracy with and without it.

**Show both side by side**, e.g. "Looks happy · body: Alert". The combined words (Excited, Content, Stressed, Down) need **both** axes.

**Examiner version:** "Each sensor votes only on what it can measure. Face and voice vote on the emotion and are averaged; a missing one is left out. Heart rate only says how activated the body is. If nothing is confident enough, the app says so."

**Code points [E]**
- Results are computed only inside `_classifyFrame` (camera). Heart-rate-only and voice-only need their own update path.
- `canStartSession` and the "My face is clearly visible" checklist item require the camera.
- The voice mismatch message needs a current face result ([issue 91](https://github.com/Mirulfiz04/MEDS/issues/91)).
- **[J]** Voice + heart rate: speaking can raise heart rate, so ignore it for arousal from the prompt until about 30 s after the answer.

## 3. What to store and show without a label

**Today [E]:** a reading holds `emotion`, `confidence`, `hr`, `spo2`, `sensor_quality`, and `_saveReading` returns early while the label is "Detecting...". A session without a face would **save no readings at all**, heart rate included.

**[J] Proposed**

| Field | Value |
|---|---|
| `emotion`, `confidence` | null when no signal can name one; "Unclear" when one tried and was not confident |
| `arousal` (new) | high / normal / low, or null without a baseline |
| `hr`, baseline | as now; null (not 0) when there is no reading |
| `signals` (new) | which signals contributed, e.g. `face,hr` |

- **[E]** `EmotionReading.fromJson` casts `emotion` and `confidence` as non-null, so a stored null would throw wherever readings are loaded. Make those fields nullable first, and check the database columns accept null (not checked).
- `dominant_emotion` and `avg_confidence` must ignore null and "Unclear". History, session details, analytics, trends, export and admin screens read them and all need an empty state.
- Tell the AI summary which signals existed, so it does not invent an emotion.
- Heart-rate-only summary: time Alert / Calm / Relaxed, average and range of BPM. No emotion chart.
- Do not compare "dominant emotion" across sessions with different `signals`.

## 4. Summary table

| Mode | Outputs | Recommended wording | Limits |
|---|---|---|---|
| Face | 7 expressions + confidence, or Unclear | "Your face looks happy" | ~59% test; expression is not feeling; Android only |
| Heart rate | BPM + arousal (needs baseline) | "Body: Alert / Calm / Relaxed", else "72 BPM, measuring your resting rate" | No emotion names; no word without a baseline and a good signal; movement and talking confuse it |
| Voice | 7 classes at check-ins, or Unclear | "At 2:00 your voice sounded sad (experimental)" | Acted English training; Malay unmeasured; not continuous; Android only |
| Face + HR | Expression + arousal | "Looks neutral · body: Alert" | Two separate claims |
| Face + voice | Averaged expression | "Face and voice suggest happy" | Voice counts only just after a check-in |
| HR + voice | Arousal; emotion only at check-ins | "Body: Calm · at 2:00 your voice sounded neutral" | Pause HR arousal around speaking |
| All three | Averaged expression + arousal | "Looks sad · body: Calm" | All of the above |

None of this is a medical or mental-health assessment.

## Not verified
Nothing was run. No study was found for the check-in interval or for Malay speech accuracy, and a one-page database search found no BPM-only emotion accuracy figure. Siegel and Kittler were read as abstracts only. Weights and thresholds are untested.
