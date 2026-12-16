# Physiology: heart rate, HRV and SpO2 as emotion/stress signals

**Summary**
1. HRV (heart rate variability) is the physiological signal best supported by evidence for stress: lower parasympathetic activity under stress ([Kim et al. 2018](https://pmc.ncbi.nlm.nih.gov/articles/PMC5900369)). Heart rate alone is a weak, non-specific arousal signal.
2. **SpO2 has no established link to emotion or stress** in healthy people. It is a health metric, not an emotion signal, and cheap sensors are inaccurate, especially on darker skin.
3. Wrist PPG gives usable RMSSD (an HRV measure) **at rest**. It degrades with movement and in some patient groups. Chest-strap ECG is the gold standard among consumer devices.
4. Amazfit watches on Zepp OS can broadcast live HR over standard BLE (often only during a workout). **Whether the Active 2 includes RR intervals** (needed for HRV) is **unconfirmed** and must be tested.
5. Lab stress studies show subject-independent accuracy well below subject-dependent accuracy, so per-user baselines matter.

**What this means for MEDS**
- Use **HRV (RMSSD), measured while the user sits still, relative to that user's own baseline**, as the main physiological stress/arousal signal. Use HR only as a supporting signal.
- Stop using SpO2 as an emotion input (if `emotion_fusion.dart` does). Keep it, if at all, as a "signal quality / wellbeing" display with a "not medical" label.
- `meds-hardware` / `meds-app-dev`: the Amazfit test must check the RR-interval flag in `0x2A37`. Without RR intervals, a watch gives only HR, so no HRV.

---

## 1. HR and HRV as stress/arousal markers
- **Kim et al. 2018**, [*Stress and Heart Rate Variability: A Meta-Analysis and Review*](https://pmc.ncbi.nlm.nih.gov/articles/PMC5900369), Psychiatry Investigation 15(3), 37 studies. Stress is most often associated with lower high-frequency HRV (parasympathetic) and higher low-frequency power. They note there is no accepted standard for measuring stress. The title says meta-analysis, but the abstract reads like a narrative review, so treat it as moderate evidence.
- **WESAD** ([Schmidt et al. 2018](https://www.eti.uni-siegen.de/ubicomp/papers/ubi_icmi2018.pdf); [UCI data](https://archive.ics.uci.edu/dataset/465/wesad+wearable+stress+and+affect+detection)): 15 participants, chest (RespiBAN) and wrist (Empatica E4) sensors, baseline/amusement/stress. Up to 93% for stress vs no-stress and 80% for 3 classes with classic ML.
- **The protocol trap:** on WESAD, leave-one-subject-out accuracy was 55–83%, while subject-dependent splits gave >99% ([cross-modality study, arXiv 2502.18733](https://arxiv.org/pdf/2502.18733)). Papers claiming ~99.9% ([medRxiv 2024](https://medrxiv.org/content/10.1101/2024.07.19.24310732.full.pdf)) probably used subject-dependent splits. **For MEDS: always test on people the model hasn't seen.**
- **Confounds:** HR and HRV change with posture, movement, breathing, caffeine, talking and time of day. Excitement and fear both raise HR. So HR shows arousal, not whether an emotion is positive or negative.

## 2. Sensor accuracy

| Sensor | HR | HRV (RMSSD) | SpO2 |
|---|---|---|---|
| Chest strap ECG (Polar H10 etc.) | Reference-grade | Reference-grade among consumer devices | — |
| Wrist PPG (smartwatch) | Good at rest, moderate during activity ([JMIR Cardio 2025](https://pubmed.ncbi.nlm.nih.gov/40116771/)) | Acceptable at rest and during sleep ([WHOOP validation](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC8160717/); [7-device comparison](https://pmc.ncbi.nlm.nih.gov/articles/PMC7956986)); worse with movement ([PMC5994914](https://pmc.ncbi.nlm.nih.gov/articles/PMC5994914)); underestimates HRV in chronic-disease patients ([Frontiers 2025](https://www.frontiersin.org/articles/10.3389/fphys.2025.1630032/full)) | Within ~6% of a medical oximeter at 90–100%, worse below 90% ([PMC9554125](https://pmc.ncbi.nlm.nih.gov/articles/PMC9554125)) |
| Finger PPG, MAX30102 (MEDS ESP32) | OK when the finger is still | Possible in principle (raw IR at a high sample rate); not validated | ~2.1 ± 2.3% error vs a CMS50D oximeter in one **unverified** comparison ([Scribd copy](https://www.scribd.com/document/614694258/max30102-X-max30101)); no peer-reviewed validation found |

**Skin tone:** pulse oximeters miss low oxygen more often in Black and Hispanic patients ([Parr et al. 2024 meta-analysis, via PMC12363702](https://pmc.ncbi.nlm.nih.gov/articles/PMC12363702)). The FDA's January 2025 **draft** guidance proposes testing 150 participants across skin tones ([FDA announcement](https://www.fda.gov/news-events/press-announcements/fda-proposes-updated-recommendations-help-improve-performance-pulse-oximeters-across-skin-tones)). A hobby MAX30102 build with no calibration should **not** show SpO2 as a health number without a clear "not medical" label.

## 3. Smartwatch: Amazfit Active 2 over BLE
- Zepp OS watches support **"Heart Rate Push"**, live HR over the standard BLE Heart Rate profile. A third-party guide reports Zepp OS 3.0+ is required and some models only broadcast during a workout ([HypeRate blog](https://blog.hyperate.io/post/amazfit-heart-rate-push-live-bluetooth-heart-rate-streaming-with-zepp-os-hyperate-compatible/)). **Not confirmed by Amazfit docs.**
- RR intervals: the BLE `0x2A37` format has an optional RR-interval field. I found **no source confirming Amazfit includes it**. The test should log the flags byte: bit 4 set means RR intervals are present.
- Even with RR intervals, a PPG watch's RR values are pulse-to-pulse intervals, which are smoother than ECG beat-to-beat intervals ([Frontiers 2025](https://www.frontiersin.org/journals/physiology/articles/10.3389/fphys.2025.1630032/epub)). Fine for resting RMSSD trends, not for clinical HRV.
- Alternative: Amazfit's own nightly HRV (based on ~7 days of sleep, [Amazfit FAQ](https://us.amazfit.com/pages/frequently-asked-questions)) is available through Health Connect / Zepp, not live. That's useful as a daily baseline.

## 4. Recommendation for the MEDS signal design
1. Per session: record 1–2 minutes of rest at the start (MEDS already has a baseline probe), compute baseline HR and RMSSD, and report the change from baseline during the session.
2. Use RMSSD only when RR intervals are available (chest strap, or a watch that sends them) and movement is low. Otherwise show HR only.
3. Present the physiological result as "arousal / stress level: low / medium / high, compared with your baseline", not as an emotion category.
4. Gate on signal quality: no finger, motion or implausible values mean "no reading", not a wrong reading. This matches the QA findings on `SensorFilter` and stale HR (`docs/qa/FINDINGS.md` F-05, F-07).
