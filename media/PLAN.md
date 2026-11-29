# MEDS media plan

Source of truth for tokens: `lib/theme/app_theme.dart` (green #00DC64, blue #2E9BF0, purple #8B5CF6, coral #FF6B6B, bg #0A0A19, surface #15162A).

## Copy rules (from the research notes)
- Say "signals suggest", "expression detected". Never "reads your feelings", never diagnose or treat.
- Privacy line must be exactly true: "Face and voice analysis runs on your device." Do NOT say "nothing leaves your phone": readings are saved to the user's account (Supabase) and AI summaries use a cloud model.
- Do not show or imply someone monitoring another person. Do not target the EU for now.
- Heart rate: "ESP32 sensor today, smartwatch next" (smartwatch is not shipped).

## Deliverables
| # | Item | Length / size | Status |
|---|------|---------------|--------|
| a | Promo | 25 s, 1920x1080 | **Draft 1 rendered** (`promo/`, `meds-promo-draft1.mp4`, silent) |
| b | Explainer: camera + voice + HR -> combined signal, on-device | 60-90 s | Planned. Reuse promo scenes as sub-compositions; needs VO (ElevenLabs, ask first) |
| c | Animated logo / loader | 2-3 s loop, Lottie-style SVG/HTML + MP4 | Planned. Needs real logo from designer (promo uses a placeholder green circle) |
| d | Social + Play Store graphics | 1024x500 feature graphic, 1080x1080, 1080x1920, store screenshots | Planned. Screenshots must come from real app, not mock-ups |
| e | Tester how-to-install clip | 30-45 s | Planned. Needs final APK/web link from release session; screen recording on a device |

## Promo storyboard (25 s)
1. 0-4 s: "Your face, your voice, your heartbeat." Logo dot.
2. 4-9 s: Camera: expression chip (Neutral -> Happy), "runs on your phone".
3. 9-14 s: Voice waveform, analysed on-device.
4. 13.5-18 s: Heart-rate trace, 72 bpm (illustrative), sensor today / smartwatch next.
5. 17.5-22 s: Three dots merge into "Signals suggest calm" summary card + "not a diagnosis".
6. 21.5-25 s: MEDS logo, privacy line, CTA, footer disclaimer.

## Build / re-render
```
cd media/promo
npx hyperframes@0.8.162 render      # or: npm run render
```
Needs Node, FFmpeg, headless Chrome. The composition loads GSAP 3.14.2 from jsDelivr at render time (scaffold default) -> internet needed, or vendor it into `promo/` first.

## Git policy
Source (`promo/`, this file) is committed. Rendered MP4/WebM/PNG sequences are **local only** (gitignored); share via Releases/Drive or Git LFS if the team wants them in the repo.

## Open items
- Real logo + font from designer (Inter assumed; falls back to Segoe UI).
- Palette in video is dark-mode only; app default is light.
- Voiceover/music: not generated (paid; needs approval). Draft is silent.
- Numbers on screen (71%, 64%, 72 bpm, "calm") are illustrative, not real model output.
