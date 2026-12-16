# Real-world evaluation plan (tester pilot)

**Summary**
1. Benchmark accuracy (59.1% face, 58.8% voice) doesn't tell us how MEDS performs on real users. A small, consented pilot does.
2. Emotion has **no objective ground truth** in the field. Use **self-report** (SAM valence/arousal and a basic-emotion pick) and, for stress, a **standard stressor task** with a rest baseline.
3. Two parts: **(A) posed-expression check** (does the face model see the expression the user makes, ~20 people, about 15 min each) and **(B) induced-state sessions** (rest vs stress task vs pleasant video, physiology plus self-report).
4. Always evaluate **leave-one-person-out**. Per-person splits inflate results massively (WESAD: 55–83% vs >99%).
5. Needs **UTeM research ethics approval**, an informed-consent form, and PDPA-compliant data handling.

**What this means for MEDS**
- `meds-ai` gets a real-user test set (part A) to check model changes. Never train on it.
- `meds-app-dev` needs a small "study mode": session start/end self-report, task markers, consent flag, export.
- `meds-qa` can reuse the protocol for release testing on real devices.

---

## 1. Ground truth
- Field affective computing has no objective ground truth, so self-reports (EMA/ESM) are used instead ([Schmidt et al., UbiComp 2018 workshop](https://www.eti.uni-siegen.de/ubicomp/papers/ubi_ubi2018ws.pdf)).
- **Self-Assessment Manikin (SAM):** pictorial 9-point valence and arousal scales, quick on a phone. **PANAS-10** is a 10-item positive/negative affect questionnaire for before and after sessions ([smartwatch PPG feasibility study, PMC10238385](https://pmc.ncbi.nlm.nih.gov/articles/PMC10238385)). The [DAPPER dataset](https://link.springer.com/10.1038/s41597-021-00945-4) paired phone ESM (PANAS + valence/arousal) with wrist physiology. It's a good template.
- For posed expressions (part A), ground truth is simply the instructed expression. That measures whether the model reads faces, not whether it reads feelings.

## 2. Protocol

### Part A: posed-expression check (face model)
- ~20 participants, mixed gender and ethnicity; record skin tone (Monk scale) for fairness checks.
- In the app, in study mode: for each of 7 expressions, 3 × 5-second holds, front camera, normal indoor light, plus one round in dim light.
- Store only the model's per-frame outputs and the instructed label, plus face crops **only if** the participant opts in separately (useful for training, but sensitive).
- Metrics: accuracy, macro-F1, confusion matrix per class, and the gap between dim and normal light and across skin tones.

### Part B: induced states (physiology + fusion)
Sequence per participant, ~25 min, seated, sensor on:
1. 5 min **rest baseline** (calm video or eyes open).
2. 5 min **stress task:** mental arithmetic under time pressure (serial subtraction, e.g. 1022 − 13 repeatedly, restart on error), as in the arithmetic part of the [Trier Social Stress Test](https://en.wikipedia.org/wiki/Trier_social_stress_test). Math tasks produce stronger cardiovascular responses than Stroop or speech tasks ([HRV & acute lab stressors](https://aisberg.unibg.it/retrieve/e40f7b87-b8fc-afca-e053-6605fe0aeaf2/HRV_%26_Stress_2018_revised.pdf)). The full TSST (audience, interview) is stronger but harder to run ethically.
3. 5 min recovery.
4. 5 min **pleasant/amusing video** (like WESAD's amusement condition).
5. SAM after each block, PANAS-10 before and after.
- Devices: ESP32 (finger), Amazfit Active 2 (wrist), and if possible a chest strap as reference (e.g. Polar H10) to measure the sensors' HR/HRV error.
- Metrics: stress vs rest classification (leave-one-person-out), HR/RMSSD error vs chest strap, correlation of MEDS output with SAM arousal/valence.

## 3. Sample size
- This is a pilot, not a definitive study. **20–30 participants** is a reasonable target for a student project, enough for confusion matrices and rough confidence intervals. Compute accuracy per person, then average: frames from one person aren't independent, so the person is the unit. Assuming per-person accuracies spread with SD ≈ 0.2, n = 20 gives a 95% CI of about ±9 points (1.96 × 0.2 / √20). If the spread is wider, so is the CI. Treat results as estimates.
- Smaller studies vary more ([TSST meta-analysis note, PMC9216334](https://pmc.ncbi.nlm.nih.gov/articles/PMC9216334)). Report confidence intervals, not single numbers.

## 4. Ethics and consent (with `ETHICS_PRIVACY.md`)
- Apply to the **UTeM research ethics committee** before recruiting (process and forms are the team's to confirm with the supervisor).
- The consent form covers: purpose; what's recorded (camera outputs, optional face crops, audio outputs, HR/HRV/SpO2, self-reports); that stress is mildly induced and they can stop any time; storage location (Supabase region) and retention; who sees the data; withdrawal and deletion; no diagnosis; a contact person.
- Pseudonymize participant IDs; keep the ID ↔ name key offline and separate.
- Exclude people who report heart conditions or anxiety disorders from the stress task (or skip that block for them).
- Debrief after the stress task.

## 5. What to build (handover)
| Who | What |
|---|---|
| `meds-app-dev` | Study mode: consent flag, participant ID, block markers (rest/stress/recovery/video), SAM and PANAS screens, export of per-frame outputs |
| `meds-ai` | Evaluation script: leave-one-person-out metrics, confusion matrices, CIs; keep part-A data as a frozen test set |
| `meds-hardware` | Chest-strap reference setup; time-sync between devices |
| `meds-docs` | Consent form and participant information sheet, in English and Malay |
| `meds-qa` | Dry run with 2–3 team members before recruiting |
