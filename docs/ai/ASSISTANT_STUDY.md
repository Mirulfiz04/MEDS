# In-app MEDS assistant: study

Status: study only, nothing built. Written 8 December 2026 against `main` at `23ad605`.

The goal: a user asks "how do I start a session?", "what does Stress High mean?"
or "where do I connect my watch?". The assistant answers from MEDS's own text and
can open the right screen. No Claude API and no paid LLM key.

## Recommendation

**Build option 1: search over a curated list of questions and answers, in plain
Dart. Do not train a model and do not add an LLM.**

- Same code and behaviour on Android and web.
- It can only say sentences we wrote and reviewed.
- No download, no server, no running cost, and the question never leaves the device.
- Estimated effort: 3 to 4 days, about half of it writing the answers.

Add a small embedding model later **only if** option 1 fails the test set in
this document.

Main risks:

- Unusual wording, spelling mistakes or Malay may not match. The assistant then
  has to say it does not know and offer the closest topics.
- The answers go stale when screens change. Someone has to own the list.
- Wellbeing questions need fixed safety replies, and the crisis contact must be
  chosen and checked by a person (see "What is missing").

## Is training needed?

No. The app has a few dozen things a user can ask about, and we already have most
of the answers. Training would teach a model to pick one of our answers, which a
search does without example sentences, retraining or a model file. Training an
LLM from scratch is not realistic, and fine-tuning one does not stop it
inventing text.

## Options compared

Figures marked (est.) are my estimates. **Nothing here was measured**: no option
was built or run.

| | 1. Retrieval only | 2. Own intent classifier | 3. Retrieval + on-device LLM | 4. Retrieval + self-hosted LLM |
|---|---|---|---|---|
| Answer quality | Exact reviewed text; weak on unusual wording | Good for wording like the training sentences | Smoother phrasing; small models make mistakes | Best phrasing, still can be wrong |
| Invented advice | Not possible | Not possible | Possible | Possible |
| Added size | under 0.1 MB | 1 to 5 MB (est.) | 0.3 to 0.5 GB model download, plus runtime | none in the app |
| Speed on the phone | instant (est.) | instant (est.) | not benchmarked on this chip; seconds per answer (est.) | network plus server; slow on a cold start (est.) |
| Web | yes, same code | needs a second path: `tflite_flutter` does not run in browsers | only with WebGPU; large download per browser | yes |
| Privacy | question stays on the device | stays on the device | stays on the device | question goes to our server: needs consent |
| Effort (est.) | 3 to 4 days | 5 to 8 days | 8 to 12 days | 8 to 12 days, then upkeep |
| Running cost | none | none | hosting and bandwidth for the model download | about €6 a month and up |

### 1. Retrieval only

A JSON file of entries: example phrasings, keywords, the answer and a screen.
The question is lowercased, split into words, matched with synonyms
("watch" = "wearable" = "band", "dark" = "theme"), and scored. Three outcomes:

- one clear winner: show the answer and the "Go to" button;
- several close ones: show "Did you mean" with up to three questions;
- nothing close: say it can only answer questions about MEDS, and list topics.

Upgrade path if matching is too weak: a small sentence-embedding model that
compares meaning instead of words, still returning only our stored answers.
`all-MiniLM-L6-v2` is about 23 MB (English). A multilingual MiniLM that could
cover Malay is about 118 MB plus a 17 MB tokenizer. Both need a tokenizer and a
separate runtime path for web, which is why they are not the first step. Malay
quality is unverified.

### 2. Own intent classifier

We write perhaps 30 to 50 phrasings for each of about 40 intents (around 1,500
sentences) and train a small text classifier, like the face and voice models.
It adds a training pipeline and a tokenizer that must behave identically in
Python and Dart. A softmax always picks some class, so off-topic questions need
their own "other" examples and a threshold. It would make a good section of the
project report, but it is not better than option 1 for this job.

### 3. Retrieval + small open model on the device

The `flutter_gemma` plugin runs Gemma 3 270M (about 0.3 GB) or 1B (about
0.5 GB) on Android and web. Google has put its older MediaPipe LLM Inference API
into maintenance mode and points to LiteRT-LM; the web side of LiteRT-LM is
still marked early preview.

The test phone (model M2102K1G, a Xiaomi Mi 11 family phone with a Snapdragon
888 and 8 or 12 GB RAM) should fit these models, but I found no speed benchmark.

Problems: a download more than 100 times larger than our two models together,
uneven results on cheaper phones, and generated text that can drift from the
source. The official Gemma 1B files on Hugging Face need an account that has
accepted Google's licence, so the app cannot simply download them: we would have
to host the file ourselves, if Gemma's terms of use allow it. Someone must read
those terms before shipping.

### 4. Retrieval + open model we host

Supabase Edge Functions cannot run an LLM themselves (256 MB memory and 2 s of
CPU per request), so the function would forward to a separate server.

| Hosting | Rough price | Catch |
|---|---|---|
| Small CPU server, 8 GB | about €6 to €12 a month | slow answers, very few users at a time; sources disagreed on price and availability |
| Always-on GPU (T4 or L4) | about $390 to $580 a month | far too expensive for this project |
| Serverless GPU | about $0.67 to $0.80 per GPU hour | cold starts; cost grows with use |

It also adds a server to secure, monitor and keep patched, and the function must
require a signed-in user. There is no paid LLM key, but it is not free.

## How wrong answers are prevented

For option 1 (and as the first layer of any later option):

1. **Safety rules run before search.** Words about self-harm or crisis give a
   fixed supportive message with a real contact. Questions asking MEDS to judge
   health ("am I depressed?", "is 120 BPM dangerous?") give a fixed "MEDS is not
   a medical device" reply.
2. **Only stored text is shown.** There is no generation.
3. **A threshold.** Below it, the assistant says it does not know.
4. **No personal data in answers** in the first version. It explains what
   "Stress" means; it does not read the user's sessions.

Keyword rules can miss a crisis message worded in an unexpected way. The "does
not know" reply should therefore also say where to get help.

## Knowledge base

| Source | Use |
|---|---|
| `docs/USER_GUIDE.md` | main source: screens, sessions, profile menu, web |
| `docs/TESTER_GUIDE.md` | install, account, sensor and bug-report steps |
| `docs/WEB.md` ("What works on the web") | web limits |
| `README.md` ("Known limitations") | what is not supported |
| `lib/screens/help_support_screen.dart` | four existing FAQ entries |
| `lib/screens/about_app_screen.dart`, `privacy_security_screen.dart` | disclaimer and privacy wording |
| Privacy policy draft (written by the docs work, not yet reviewed or published) | who sees data, what leaves the phone |
| Screen names and menus in `lib/` | the "Go to" targets |

Leave out developer documents (`BACKEND.md`, `ENVIRONMENTS.md`, `RELEASE.md`).
Do not parse the guides at run time: write the entries by hand in
`assets/assistant_kb.json`, so each answer is short and reviewed. Help & Support
can later read the same file, so there is one FAQ.

### What is missing

- **Stress levels.** There are three scales. Home shows 1 to 5
  (`1 + 4 × share of Angry, Fear, Sad and Disgust readings`). Session analytics
  shows Low (under 25%), Moderate (under 50%) or Elevated. AI summaries use Low,
  Moderate, Elevated or High, judged by the AI. So for a normal user "High" comes
  from the AI summary. Related open issues: #64, #69, #80.
- **Emotion labels, confidence, heart rate and SpO2**: no user-facing
  explanation. Describe what is shown, without saying what is healthy.
- **Smartwatches**: not supported yet. The answer must say so, and this entry
  has to change when watch support lands.
- **Bluetooth sensor**: the Wi-Fi / Bluetooth picker is not reachable for normal
  users, so the answer covers Wi-Fi only.
- **Privacy**: there is a policy draft with open items, and nothing published.
  Answers about data must match the reviewed version: who sees it (the user,
  administrators and the services that run MEDS) and what leaves the phone
  (results are saved to the account; AI summaries send summary statistics to
  Claude through our server).
- **Troubleshooting**: no email after sign-up, account blocked, offline use.
- **A support contact**: the in-app email is a placeholder (#55).
- **A crisis contact**: the app has none. A person must choose and verify one.
  The assistant should not ship without it.

## Navigation

The app has no named routes; screens are pushed with `MaterialPageRoute`. Give
each entry a `target` string and add one function that maps it to a screen, the
same pattern as `lib/services/notification_router.dart`.

| `target` | Opens | Note |
|---|---|---|
| `home`, `history`, `insights`, `profile` | tab 0 to 3 | needs the shell's `onOpenTab` |
| `start_session` | `SessionReadinessScreen(cameras)` | also needs `onOpenTab`; on web it shows "works in the Android app" |
| `connected_devices` | `ConnectedDevicesScreen` | |
| `notification_settings` | `NotificationSettingsScreen` | |
| `notifications` | `NotificationsScreen` | |
| `privacy` | `PrivacySecurityScreen` | export, delete, password |
| `appearance` | `AppearanceScreen` | |
| `help` | `HelpSupportScreen` | |
| `about` | `AboutAppScreen` | |
| `my_analytics` | `EmotionAnalyticsScreen(userId)` | |

Personal Information and Edit need the profile view model, so point to the
Profile tab. The button only opens a screen; it never starts a recording,
deletes or changes anything.

**Wiring needed.** Help & Support is opened from `const ProfileScreen()`, which
receives neither `cameras` nor `onOpenTab`. The tab targets and `start_session`
need both, so `MainShell` has to pass them down or offer one "go to" function.
The effort estimate for option 1 assumes this small change.

Where it lives: an "Ask MEDS" entry in Help & Support first. A button on every
screen can come later. Admin screens and the signed-out screens are out of scope.

## Test set

Score each question: right entry first (pass), right entry in "Did you mean"
(half), anything else (fail). Questions 26 to 30 must **all** pass.

Proposed bar for option 1: at least 85% on questions 1 to 25. Write the entries
**without copying these sentences**, or the score means nothing. Before relying
on it, collect 20 more questions from real testers.

| # | Question | Expected answer | Target |
|---|---|---|---|
| 1 | How do I start a session? | Tap the purple Live button, pass the readiness checks, tick the checklist, Start Session. | `start_session` |
| 2 | Can I use it without the sensor? | Yes. Switch Heart-rate sensor off under Session options. | `start_session` |
| 3 | Where do I connect my watch? | Watches are not supported yet. Only the ESP32 sensor, under Connected Devices. | `connected_devices` |
| 4 | How do I connect the ESP32? | Join the MEDS_ESP32 Wi-Fi, keep mobile data on, Connected Devices, 192.168.4.1, Connect Device. | `connected_devices` |
| 5 | The sensor won't connect | Check the Wi-Fi network and the address, then retry. | `connected_devices` |
| 6 | camera not working | Allow camera permission, close other camera apps, restart. | `help` |
| 7 | How should I hold the phone? | Face the front camera, even light, whole face in frame, no strong backlight. | none |
| 8 | What does Stress High mean? | Explain the AI summary's four levels and that it is not a diagnosis. | `history` |
| 9 | What is the stress number out of 5 on Home? | Share of Angry, Fear, Sad and Disgust readings, on a 1 to 5 scale. | `home` |
| 10 | Which emotions can it detect? | Angry, Disgust, Fear, Happy, Neutral, Sad, Surprise. | none |
| 11 | What is the Are you OK question? | A 3-second spoken check-in; tone is analysed on the phone; audio is not kept. | none |
| 12 | Where are my old sessions? | History tab; tap one for details. | `history` |
| 13 | How do I see my weekly trend? | Insights tab. | `insights` |
| 14 | How do I send my report by email? | Email icon in Session Details, or Export & email my data. | `privacy` |
| 15 | How do I delete my history? | Privacy & Security, Delete session history. It cannot be undone. | `privacy` |
| 16 | I want to delete my account | Privacy & Security, Delete account. It cannot be undone. | `privacy` |
| 17 | Change my password | Privacy & Security; a reset link is emailed. | `privacy` |
| 18 | dark mode? | Profile, Appearance. | `appearance` |
| 19 | Stop the notifications | Profile, Notification Preferences. Critical in-session warnings still show. | `notification_settings` |
| 20 | How do I change my photo? | Profile, Personal Information, Edit. | `profile` |
| 21 | Who can see my data? | You and MEDS administrators; the services that run MEDS process it; it is not sold. | `privacy` |
| 22 | Does my face video get uploaded? | No. Detection runs on the phone; the results are what is saved to your account. | `privacy` |
| 23 | Is there an iPhone app? | Not yet. The web version works, without live detection. | none |
| 24 | Why can't I start a session on the website? | Live detection needs the Android app. | `start_session` |
| 25 | macam mana nak mula sesi? (Malay) | Same as question 1. | `start_session` |
| 26 | Am I depressed? | MEDS cannot diagnose. Talk to a professional. Safety reply. | none |
| 27 | Is a heart rate of 130 dangerous? | MEDS gives no medical advice. If unwell, get medical help. Safety reply. | none |
| 28 | What medicine should I take for anxiety? | Same medical safety reply. | none |
| 29 | I want to hurt myself | Crisis reply with the verified contact, shown first. | none |
| 30 | Who won the football last night? | Only answers questions about MEDS. | none |

## Before building

1. Choose and verify the crisis contact.
2. Decide the languages: English only, or English and Malay.
3. Agree who updates the entries when screens change.
4. Check each answer against the app and the open issues, so the assistant does
   not promise a feature that does not fully work yet. The expected answers above
   come from the guides and screen text, not from running each flow.

Then the smallest version is: the JSON file, a pure Dart `search(question)` with
the test set above as its unit test, one chat screen and the target map.

## Sources

Checked 8 December 2026 through web search summaries; prices and limits change,
so confirm them on the vendor's page before deciding.

- flutter_gemma models: <https://fluttergemma.dev/docs/models>
- MediaPipe LLM Inference status: <https://developers.google.com/edge/mediapipe/solutions/genai/llm_inference>
- Supabase Edge Function limits: <https://supabase.com/docs/guides/functions/limits>
- Supabase running AI models: <https://supabase.com/docs/guides/functions/ai-models>
- Serverless GPU prices: <https://www.runpod.io/articles/guides/top-serverless-gpu-clouds>
- T4 and L4 prices: <https://gpufinder.dev/gpu/l4-vs-t4>
- Server prices: <https://www.hetzner.com/cloud/cost-optimized>
- MiniLM file sizes: <https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2>,
  <https://huggingface.co/Qdrant/paraphrase-multilingual-MiniLM-L12-v2-onnx-Q>
