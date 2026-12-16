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

## Agreed visual direction (with meds-design, branch design/ui-review 9348cc0)
Designer owns screens/tokens (`lib/theme`, Figma RO3FfIbZ1rD79TvoB15vEL); motion owns `media/`. Tokens are copied here, never edited.
- **Look:** calm clinical, flat (no gradient, no glow, no stock emoji), lots of white space, ONE purple accent.
- **Colour (light / dark):** bg #F5F7FA / #0F1220; surface #FFFFFF / #181B2E; ink #1B2333 / #F2F4FA; muted #5B6779 / #A5AFC4; accent #6A5AE0 / #A99FF7; accent tint #ECE9FC / #25244A. Status: good #0E7490, warn #92400E, risk #B42318 (always a word + shape).
- **Emotion colours** (only when labelled, never as text colour): happy #009E73, sad #0072B2, angry #D55E00, fear #CC79A7, surprise #56B4E9, disgust #E69F00, neutral #8A94A6.
- **Type:** IBM Plex Sans (OFL), sizes from designer scale; nothing under 12 px at app scale (scale up proportionally for 1080p video).
- **Logo / loader:** white pulse line in a rounded purple square (`design/mockups/icon_concept.svg`). Loader = the pulse line draws left to right, loop ~1.2 s, static fallback for reduced motion. Built as inline SVG, no raster.
- **Story:** the 6-step loop (Set up, Record, Analyse, Summarise, Trends, Next session) is the explainer backbone, shown as six segments filling in order.
- **Motion:** 200-300 ms ease-out for UI pieces, 600-1200 ms for video moments; one thing moves at a time; no bounce/overshoot (promo draft 1 uses back.out and must lose it).
- **Video palette:** explainers on light bg with #6A5AE0; promo/dark variant #0F1220 with #A99FF7.
- **Copy:** plain words, compare to the person's own usual, say how sure, "AI summary, not a diagnosis". Every sample number on screen is labelled "Example".

### Consequences for promo draft 1
Draft 1 is a placeholder look (green gradient, bounce, Inter, placeholder logo dot, unlabelled numbers). Restyle to the above = v2 (not yet done).

### Open decisions for the user
1. Brand colour: app today is green #00DC64 (lib/theme); designer proposes purple #6A5AE0. Videos follow whichever wins.
2. OK to fetch IBM Plex Sans (OFL, Google Fonts or npm @fontsource, ~few hundred KB) for rendering? Not downloaded yet.
3. Promo background: dark (default proposal) or light.
4. Figma Starter limit blocks new designer work; upgrade or wait for reset.

## Open items
- Real logo + font from designer (Inter assumed; falls back to Segoe UI).
- Palette in video is dark-mode only; app default is light.
- Voiceover/music: not generated (paid; needs approval). Draft is silent.
- Numbers on screen (71%, 64%, 72 bpm, "calm") are illustrative, not real model output.

## App-open animation + loader (spec from designer, 2.3 s)
Source: `app-open/build.mjs` (generator; `node media/app-open/build.mjs`), outputs next to it:
- `meds-app-open-{light,dark}.json` Lottie 5.7, 240x480, 60 fps, 138 frames, transparent bg. Shapes only (square, pulse trim-path, 6 segments). The "MEDS" wordmark and tagline are NOT in the Lottie: draw them as native Flutter Text fading in at 1.0 s / 1.3 s.
- `meds-loader-{light,dark}.json` 96x64, 1.2 s seamless loop (pulse draws in, then wipes out).
- `app-open/index.html` (light) and `dark.html`: HyperFrames previews with text; rendered to `meds-app-open-{light,dark}.mp4` (720x1440, 60 fps, local only).
Deviation from spec: pulse path shifted -10 px in x so it is centred in the 88 px square (spec x 96..164 is off-centre for a square at x 120).
Unverified: Lottie JSON not yet played in a real Lottie player (lottie_flutter / LottieFiles preview). Font: composition asks for IBM Plex Sans, falls back to Segoe UI if not installed.
Wrong-format risk: Flutter `lottie` package is a new dependency for app-dev to approve; alternative is a CustomPainter with the same path.
