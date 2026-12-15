# MEDS case study

MEDS (Multimodal Emotion Detection System) is a final-year Software
Engineering project at UTeM. It is for emotional awareness and research. It is
not a medical device and does not diagnose anything.

## The problem

Stress and low mood are easy to miss in the moment. A student rarely has a
simple record of how they felt during a study session or a hard day. MEDS
tries to make that visible: it reads signals during a short session and shows
them back as history, charts and a plain-language summary.

## What it does

During a session MEDS can combine three signals, in any combination:

- **Face:** the phone camera finds your face and a small model classifies the
  expression. This runs on the phone. Camera frames are not uploaded.
- **Voice:** an optional "Are you OK?" prompt records 3 seconds of audio in
  memory, classifies its tone on the phone and discards it.
- **Heart rate:** from an ESP32 sensor over Wi-Fi or Bluetooth. A standard
  Bluetooth heart-rate watch is being explored; it is not finished.

Each session saves a reading every 5 seconds. The app then shows history,
weekly trends, emotion distribution and an AI-written summary. An admin panel
shows all sessions and users. The same app also runs in a browser.

## Stack

| Part | Choice |
|---|---|
| App | Flutter, one codebase for Android and the website |
| On-device ML | TensorFlow Lite models, ML Kit face detection |
| Sensor | ESP32 with a heart-rate and SpO2 sensor |
| Backend | Supabase: Auth, Postgres with row-level security, Storage |
| Server code | Edge Functions for AI summaries (Claude) and email export |
| Website | GitHub Pages |
| CI/CD | GitHub Actions |

## Architecture

The phone does the sensing and the machine learning. It sends only the
resulting readings to Supabase, every 5 seconds. Row-level security rules in
the database decide who can read what. The app holds no AI key: summaries are
requested through an Edge Function that calls the AI service. In the browser,
phone-only parts (camera ML, Bluetooth, notifications) are swapped for web
versions or stubs, so one codebase serves both.

## How it was built and checked

- Every pull request runs the app's analysis and tests, the training scripts'
  self-checks, a type check of the Edge Functions, and an iOS compile check.
  These are required before merging.
- Supabase security tests run on pull requests and before deploys.
- Maestro device flows run the app on an Android emulator in CI. The Go Live
  device test is switched off for now.
- Releases are built by CI. The website and Edge Functions redeploy on every
  push to `main`.

## Working in sprints

Work is planned in two-week sprints on GitHub milestones. Sprint 1 closed
with 14 issues done. Sprint 2 started on 2026-12-15 with 21 carried-over
issues, mostly heart-rate accuracy, AI summaries and website polish. Risky
changes wait: a heart-rate filter change is held as a draft until it has been
checked on a real sensor, because a unit test cannot prove it is right.

## The team of agents

The work was split between Claude Code sessions, each with one job: release,
web, docs, QA, design, hardware, research, backend, app development and a Rust
feasibility study. Each worked on its own branch and reported back; the owner
decided what merged. The Rust study ended with "do not move anything to
Rust", which was a useful result.

## What went well

- One codebase for phone and browser saved a lot of duplicate work.
- On-device ML kept camera and voice data off the server.
- Required checks caught problems before they reached `main`.
- Writing down known gaps honestly made the docs easier to trust.

## Lessons learned

- A sensor reading is not a fact. Stale values, overlapping polls and a
  "no finger" state all caused wrong numbers until each was handled.
- A model is only as good as its input. Face crops needed levelling and a
  colour/greyscale mismatch had to be fixed before accuracy figures meant
  anything.
- Error messages are part of the product. Showing raw exceptions confused
  people; plain messages did not.
- Test on real phones. A Xiaomi phone with large text exposed layout bugs an
  emulator did not.
- Pushing straight to live is risky. Required checks help, but a staging step
  is still a better idea.

## Limits

- Not a medical device; results are for awareness, not diagnosis.
- Android and the website only; there is no iPhone app.
- Smartwatch support has not been tested on a real watch.
- On wide screens the website shows the phone layout in a centred column, not a full desktop design.
- Emotion detection is imperfect, especially for rarer emotions.
