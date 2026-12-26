# Ethics, privacy and law

> Not legal advice. This summarizes public sources for the team; a lawyer or the UTeM ethics/legal office should confirm anything before public launch.

**Summary**
1. **Malaysia PDPA (amended 2024):** since 1 April 2025, **biometric data is sensitive personal data**. Since 1 June 2025, controllers must **appoint a DPO**, **notify the Commissioner of data breaches**, and support **data portability**.
2. **EU AI Act:** emotion recognition from biometric data is **banned in workplaces and education** (Art. 5(1)(f), in force since Feb 2025), with medical/safety exceptions. Elsewhere it is high-risk. This matters only if MEDS is offered in the EU, but note that "education" covers a university pilot in the EU.
3. **GDPR:** whether facial-expression analysis is "special category" data is disputed. Physiological signals (HR/HRV) are more clearly health data. Explicit consent is the safe basis either way.
4. **Google Play:** every app must complete the **Health apps declaration**. Mental-health/stress apps are in scope and need a public privacy policy, a "not medical advice" disclaimer and no misleading health claims. Health Connect data counts as sensitive user data.
5. Consumer emotion AI faces validity concerns as well as legal ones (`LITERATURE.md`). Honest wording is an ethical requirement, not just marketing.

**What this means for MEDS (actions)**
- `meds-docs` privacy policy: add PDPA sensitive-data wording (explicit consent for biometric/health data), a named DPO/contact, breach-notification and portability statements, and remove any "full deletion" claim until QA F-06 (auth login not deleted) is fixed.
- `meds-app-dev`: separate, explicit, opt-in consent screens for camera, microphone, physiology and research use; make "Store session data" actually work (docs finding #2); delete camera frames (F-01); real account deletion (F-06).
- Don't market MEDS to employers or schools for monitoring people. Tester pilots: run them through the UTeM research ethics process (see `EVALUATION_PLAN.md`).

---

## 1. Malaysia: PDPA 2010 as amended in 2024
- The Personal Data Protection (Amendment) Act 2024 came into force in stages: **1 April 2025** (biometric data added to sensitive personal data, breach definition, direct security duties for processors) and **1 June 2025** (DPO appointment, mandatory breach notification, data portability) ([Baker McKenzie](https://insightplus.bakermckenzie.com/bm/data-technology/malaysia-personal-data-protection-amendment-act-2024-to-come-into-force); [Deloitte](https://www.deloitte.com/southeast-asia/en/services/consulting-risk/perspectives/my-pdpa-amendments.html); [IAPP](https://www.iapp.org/news/a/malaysia-s-pdpa-amendments-delivering-enhanced-data-governance-and-transparency)).
- The PDPA already treated **physical or mental health** data as sensitive. Processing sensitive data generally needs **explicit consent** ([DLA Piper overview](https://www.dlapiperdataprotection.com/?c=MY&t=law)).
- Whether MEDS's data is "biometric" under the PDPA (it doesn't identify people, it infers expressions) isn't settled in these sources. **Treat it as sensitive**, since HR and emotion data are arguably mental and physical health data anyway.
- Penalty figures I saw (e.g. RM250,000 for breach-notification failures) come from a [PwC summary of the bill](https://www.pwc.com/my/en/assets/publications/2024/pwc-my-pdpa-bills-key-consideration.pdf). Check the enacted Act.
- Malaysia also has national AI governance guidelines (voluntary) ([FPF guide](https://fpf.org/blog/malaysia-charts-its-digital-course-a-guide-to-the-new-frameworks-for-data-protection-and-ai-ethics/)).

**PDPA checklist for MEDS**
| Item | Status in the app (from docs/QA notes) |
|---|---|
| Explicit consent for sensitive data | Sign-up has privacy consent and research acknowledgement. Make it **specific** (camera, mic, physiology, AI processing by a third party) |
| Notice in English **and Malay** (PDPA notice and choice principle) | English only. Add Bahasa Melayu |
| Data subject access/correction/portability | Email export exists. Check it covers everything |
| Deletion / retention | Account deletion leaves the auth login (F-06). There's no retention period |
| Security, breach notification, DPO | Supabase RLS exists. Name a responsible person and write a breach procedure |
| Cross-border transfer | Supabase region and Anthropic (Claude) process data abroad. Disclose this |

## 2. EU (only if EU users)
- **AI Act Art. 5(1)(f):** prohibits AI that infers emotions from biometric data in workplaces and education institutions, except for medical or safety reasons. In force since 2 February 2025. Text-only inference isn't covered. Outside those settings, emotion recognition is **high-risk** ([AI Act Service Desk, Art. 5](https://ai-act-service-desk.ec.europa.eu/en/ai-act/article-5); [FPF analysis](https://fpf.org/blog/red-lines-under-eu-ai-act-unpacking-the-prohibition-of-emotion-recognition-in-the-workplace-and-education-institutions/); [Freshfields on Commission guidelines](https://www.freshfields.com/en/our-thinking/blogs/technology-quotient/eu-ai-act-unpacked-25-european-commission-releases-critical-ai-act-implementati-102kfql)). AI Act Art. 50 also requires telling people when an emotion recognition system is used on them.
- **GDPR Art. 9:** academic analysis argues physiological emotion signals fall under special-category data, while expression-only analysis may not ([arXiv 2309.10776](https://arxiv.org/pdf/2309.10776)). No EDPB statement found specifically on emotion recognition. **Use explicit consent.**
- **Simplest path:** don't target the EU for now (geo-restrict in Play Console). If EU users matter later, get legal review.

## 3. Google Play
- **Health apps declaration** is required for all apps on any track, including closed testing ([Play Help](https://support.google.com/googleplay/android-developer/answer/14738291)). Stress management and mental health support are listed health categories ([Health apps policy](https://support.google.com/googleplay/android-developer/answer/13996823)).
- Requirements: no misleading health claims; a disclaimer telling users to consult a healthcare professional; collect only the health data the core features need; a public privacy policy link in the app and the listing ([same](https://support.google.com/googleplay/android-developer/answer/13996823)).
- If MEDS later uses **Health Connect**, data read through it is personal and sensitive user data, and each permission needs a justification in Play Console ([Health Connect policy FAQ](https://support.google.com/googleplay/android-developer/answer/12991134); [publish guide](https://developer.android.com/health-and-fitness/health-connect/publish)). Apps targeting Android 16+ move from `BODY_SENSORS` to granular health permissions ([March 2025 announcement](https://support.google.com/googleplay/android-developer/answer/15931464)).
- **Data Safety form:** declare health and fitness data (HR, SpO2), photos/video (processed on device, not collected; true only once F-01 is fixed), audio (processed, not stored), and sharing with service providers (Supabase, Anthropic).

## 4. Ethical design rules (proposed)
1. **Honest framing:** "expression/signal patterns", never "your true emotion" or a diagnosis (`LITERATURE.md` §4).
2. **User in control:** sessions are user-started only. There's no background camera or mic. Visible indicators while recording.
3. **No third-party monitoring:** no feature lets an employer, teacher or parent monitor someone else's emotions. **The admin dashboard needs care:** it should show aggregated, de-identified data unless the user opts in.
4. **Safety:** if the AI summary or results suggest distress, show support resources (Malaysia: e.g. Befrienders KL, MIASA, Talian Kasih 15999; **verify the numbers before shipping**) instead of advice.
5. **Fairness:** training data is mostly Western faces; physiology sensors are less accurate on darker skin. Test across the testers' demographics and disclose the limits.
6. **Third-party AI:** session summaries go to Claude via `ai-proxy`. Send aggregates only, no names, and disclose it.
