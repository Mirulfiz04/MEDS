# Competitors and similar products

**Summary**
1. Consumer mood apps (Daylio, Bearable, How We Feel) use **self-report**, not sensing. Users tap a mood, and the app finds patterns with activities, sleep and health data.
2. Stress apps (Welltory, the built-in Garmin/Amazfit/Samsung stress scores) use **HRV from wearables** and show a stress or energy score compared with the user's baseline.
3. Camera/voice emotion AI is sold **B2B** (Affectiva/iMotions for market research, Hume AI for voice APIs). Microsoft withdrew its consumer-facing emotion API in 2022.
4. No mainstream consumer app does live face + voice + physiology emotion sensing. That's MEDS's niche, and also its risk (validity, privacy, regulation).
5. Source quality is mostly app stores and vendor pages, so the feature claims are self-reported.

**What this means for MEDS**
- **Combine sensing with self-report.** Add a one-tap "How do you feel?" (valence/arousal or a mood scale) at session start and end. That's what users already know from Daylio/How We Feel, and it gives MEDS labelled data to measure accuracy (`EVALUATION_PLAN.md`).
- **Present results like stress apps do:** compared with your own baseline, trends over time, not one-off labels.
- **Make privacy the differentiator:** "camera frames never leave your phone" (true for detection; fix the frame-cache issue F-01 first).

---

| Product | What it measures | How | How it shows results | Privacy notes | Source |
|---|---|---|---|---|---|
| **Daylio** | Mood 1–5 plus activities | Self-report | Mood/activity correlations, streaks | Not checked | [Bearable vs Daylio](https://bearable.app/?p=3082) (vendor comparison) |
| **Bearable** | Mood 1–10, symptoms, sleep, meds | Self-report plus Apple Health | Correlations, exportable report for clinicians; ~$35/yr premium | Says encrypted storage (aggregator claim, unverified) | [ChoosingTherapy review](https://www.choosingtherapy.com/bearable-app-review/) |
| **How We Feel** | Emotions on a pleasantness/energy grid | Self-report plus HealthKit patterns | Mood meter, share with friends; free; built with Yale Center for Emotional Intelligence | Not checked | [NeuroLaunch overview](https://neurolaunch.com/mood-tracking-apps/) |
| **Welltory** | Stress/energy from HRV | Wearables / phone | Daily scores vs baseline; freemium | Cloud storage stated by the developer | [App Store](https://apps.apple.com/in/app/id1074367771) |
| **Wearable stress scores** (Garmin, Amazfit, Samsung) | Stress from HRV | Wrist PPG | 0–100 stress score, all-day graph | Vendor clouds | [Amazfit FAQ](https://us.amazfit.com/pages/frequently-asked-questions) |
| **Affectiva / iMotions** | Facial coding, biosensors, eye tracking | Camera, lab sensors | B2B dashboards for ad and UX research; quote-based licences | Research consent model | [iMotions Affectiva SDK](https://imotions.com/products/affectiva-facial-coding-sdk/); ownership history is inconsistent across sources ([CB Insights](https://www.cbinsights.com/compare/affectiva-vs-hume-ai)) |
| **Hume AI** | Vocal and facial expression | Voice/video APIs, speech-to-speech EVI | B2B developer platform | — | [Contrary Research](https://research.contrary.com/company/hume-ai) |
| **Microsoft Azure Face** (former) | Emotion attributes | Camera API | Retired from June 2022 (existing customers until June 2023) | Withdrawn over validity and privacy | [Microsoft blog](https://azure.microsoft.com/en-us/blog/responsible-ai-investments-and-safeguards-for-facial-recognition/) |

## Where MEDS can be different
1. **On-device sensing plus self-report check-ins.** Few consumer apps combine both.
2. **Session-based** (a focused 1–10 minute check) rather than all-day tracking, so the camera and mic are used for short, deliberate periods.
3. **Any device:** camera only, ESP32, or a smartwatch broadcasting standard BLE HR (`hardware/DEVICES.md`).
4. **Explainable AI summary** (Claude) that cites which signals drove the result, with careful wording (`LITERATURE.md` §4).
5. **Not trying to be:** an all-day tracker (wearable vendors win), a clinical tool (needs regulatory approval), or a B2B analytics platform.

Gap in this research: I did not read each competitor's privacy policy. Do that before claiming MEDS is "more private than X" in public.
