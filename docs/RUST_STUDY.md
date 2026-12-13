# Where could Rust help MEDS? (study, branch rust/study)

Method: rust-anything's written method (pick one small piece, keep the original as the oracle, compare outputs before trusting a port). The rust-anything CLI was **not** built or run.

## Summary

| Candidate | Would improve | Measured evidence | Cost | Verdict |
|---|---|---|---|---|
| Heart-rate filter `lib/services/sensor_filter.dart` | speed / safety | Dart: ~3.0 µs per reading (200k synthetic readings, 0.6 s). Real rate is ~1 reading/s, windows are 8-10 values. | Rust in the app needs flutter_rust_bridge plus NDK, iOS and web wasm toolchains | **Not worth it** |
| Insights math `lib/services/insights_calculator.dart` | speed | Dart: 71 ms cold, 13-14 ms warm for 20k readings / 400 sessions. | Same as above | **Not worth it** |
| `training/build_clean_dataset.py` dedupe | speed | Not measured (no numpy, no fer2013 here). Hot loop is `X @ X.T` in numpy/BLAS, already native; run once per dataset. | New crate + build step for a one-off script | **Not worth it** |
| Other `training/*.py` | speed | Time is in TensorFlow/Keras training, already native. Not measured. | | **Not worth it** |
| Emotion models, frame prep | speed | Already native TFLite; frame prep already in an isolate (lead's facts, not re-measured). | | **Not worth it** |
| CI time | CI minutes | ~549 s iOS check + 436 s Android build are `flutter build`; Rust cannot shorten them and would add a Rust toolchain to them. | | **Not worth it** |
| ESP32 firmware (`hardware/esp32/*.ino`, branch hardware/esp32-firmware) | safety | Arduino C++ sketch; Rust on ESP32 means a separate esp-rs toolchain and rewrite. Not measured. | High; team skills | **Not worth it** |
| Supabase Edge Functions (`ai-proxy`, `send-data-email`, ~14 KB TS) | - | Deno/TS, network-bound. Not measured. | | **Not worth it** |
| Watch HR parsing (`watch_hr_service.dart`, PR #27 branch) | - | Parses small JSON messages; only read, not measured. | | **Not worth it** |

**Result: nothing in MEDS is worth moving to Rust today.** No Rust code was added to the app and no builds depend on Rust. Step 2 (building a Rust piece) was therefore not done.

## Evidence

- `sensor_filter.dart`: per reading it does constant work over queues capped at 10 entries (`hrHistorySize`, `signalHistorySize`) and 8 (`spo2HistorySize`). Dart cost measured at 2.97-3.28 µs/reading over 3 runs (`dart run`, JIT, desktop CPU). A phone is maybe 3-5x slower, still under 20 µs once per second. A call across a Rust bridge would not remove that cost in any visible way.
- `insights_calculator.dart`: one pass to group readings by session, then filters and averages. 20,000 readings take 13-14 ms warm (71 ms on the first, cold run). That is below one frame budget once warm and runs only when the insights screen loads.
- Scratch benchmark: `scratch/bench/bin/bench.dart` runs the real `lib/` classes on synthetic data from a fixed seed and writes the inputs and outputs (`sensor_in.csv`, `sensor_dart_out.csv`, `insights_in.csv`, `insights_dart_out.txt`) as the oracle for any future Rust port. Run it with `dart pub get --offline; dart run bin/bench.dart .` from `scratch/bench`.
- `scratch/rs/src/main.rs`: a complete std-only Rust port of both pieces that reads those inputs and writes outputs to diff. It was written but **never compiled or run** (see below), so it is untested and should not be trusted.

## What I did not check

- **No Rust timing and no oracle diff.** `cargo build` fails on this PC: `link.exe` is missing (no Visual Studio Build Tools / Windows SDK, no gcc or clang). With the user's agreement, the Rust half was skipped rather than installing multi-GB tools. The "not worth it" verdicts rest on the Dart numbers and on reading the code, not on a Rust comparison. Building Rust here would first need the C++ build tools, which is itself a cost for any teammate.
- Dart numbers come from the JIT on a desktop CPU, not an AOT release build on a phone.
- `build_clean_dataset.py` and the other training scripts were not run (numpy and the dataset are absent).
- ESP32 firmware, the smartwatch service and the Edge Functions were only looked at by size and language, not profiled.
- No APK size, iOS or web build impact was measured; those are estimates from how flutter_rust_bridge works, not tests.
- CI timings are the lead's figures, not re-measured.
- Nothing was run against live Supabase. No GitHub issues were filed; no real bugs were found.
