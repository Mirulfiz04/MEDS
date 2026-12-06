# MEDS hardware roadmap

Candidate devices and sensors for later. Each must map onto
[SENSOR_CONTRACT.md](SENSOR_CONTRACT.md) (new readings = new optional fields).
Costs are rough street prices (USD) for one unit; effort is for this team.

## Now

| Item | Why | Cost | Effort |
|---|---|---|---|
| Smartwatch live HR over standard BLE (`0x180D`) | Users with a watch need no extra hardware; also works in Chrome on the web version | $0 (user's own watch) | Small — app adapter + parser test (`meds-app-dev`) |
| ESP32 also advertises standard `0x180D` — **done in the BLE sketch, untested on a board** | ESP32 and watches share one app code path; SpO2 stays on `fff1` | $0 | App side only: read `0x180D` for the ESP32 too |

## Next: signals that add most to emotion detection

| Sensor / device | Adds to emotion detection | Cost | Effort | Notes |
|---|---|---|---|---|
| **RR intervals → HRV** (from Polar H10 or ESP32 firmware) | Stress / arousal from heart-rate variability (RMSSD), much stronger than plain HR | $0–90 (H10) | Medium — contract already has `rr_ms`; need analysis + DB column | Chest strap is the accurate reference |
| **GSR / EDA** (Grove GSR, 2 finger electrodes, on ESP32 ADC) | Skin conductance is the classic arousal/stress signal; complements facial emotion | ~$10 | Medium — firmware, new field, calibration per user | Very sensitive to movement and dry skin |
| **Skin temperature** (MAX30205 or MLX90614) | Slow stress/relaxation trend | $5–15 | Small | Same I²C bus as MAX30102 |
| **Accelerometer** (MPU-6050 / on-board IMU) | Detects movement so noisy HR/SpO2/GSR can be marked `poor` | ~$3 | Small | Improves quality of everything else |
| **ECG front end** (AD8232) | Exact beat timing → best HRV from a DIY board | ~$15 | Medium–large | Needs electrodes; more setup for users |

## Later: other devices and form factors

| Device | Adds | Cost | Effort | Notes |
|---|---|---|---|---|
| Smaller boards (Seeed XIAO ESP32-S3 / nRF52840) | Wearable size, battery-friendly BLE | $8–15 | Medium — port firmware, design a case | nRF52840 has better BLE power use |
| Health Connect / Apple Health reader | History from any watch (Apple, Samsung, Fitbit, Oura): resting HR, HRV, SpO2, sleep | $0 | Medium — app permissions, privacy text, iOS build | Delayed data; trends only |
| Oura ring / Whoop | Sleep, HRV, readiness | $300+ plus subscription | Medium — vendor APIs (OAuth) | Not live; vendor account needed |
| Empatica EmbracePlus (research) | Clinical-grade EDA + HR + temp | research licence | Large | Only if a study needs it |
| EEG headband (Muse) | Brain activity / relaxation | ~$250 | Large | SDK licence; research-level |

## Rules for adding a device

1. Check it maps onto the contract (or propose a new optional field there).
2. Test it with the procedure in [DEVICES.md](DEVICES.md) and add a test-log row.
3. Privacy: any new body signal must be listed in the privacy policy and the
   app's Privacy & Security screen before it ships.
