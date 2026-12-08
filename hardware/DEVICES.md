# MEDS supported devices

Which body sensors work with MEDS and how. Contract every device maps onto:
[SENSOR_CONTRACT.md](SENSOR_CONTRACT.md).

Two ways a device can feed MEDS:
- **Live BLE** — the device broadcasts the standard Bluetooth Heart Rate service
  (`0x180D`, characteristic `0x2A37`). Real-time, works in the app and in
  Chrome (Web Bluetooth) on Android/Windows/macOS. Not Safari/iPhone browsers.
- **Health store** — the watch's own app syncs to Health Connect (Android) or
  Apple Health (iPhone). Works with almost any watch but is delayed (minutes or
  more), so only for history/trends, not the live session. App only, no browser.

SpO2 is never available over standard live BLE. Only the MEDS ESP32 gives live
SpO2.

## Device table

Status: ✅ tested with MEDS · 🟡 expected from vendor docs / general knowledge, not tested · ❌ not supported for live.

| Device | Live BLE HR (`0x180D`) | RR intervals (HRV) | SpO2 live | Health store | How to turn on | Status |
|---|---|---|---|---|---|---|
| **MEDS ESP32 + MAX30102** | via `fff0/fff1` (own protocol) and standard `0x180D` (BLE sketch, untested) | no | **yes** | — | Power on, pair `MEDS_ESP32` | 🟡 firmware in `esp32/`, not re-tested on a board this round |
| **Amazfit Active 2** (user's watch) | expected | likely no | no | Zepp → Health Connect / Apple Health | Zepp app or watch: "Heart rate broadcast" / workout HR broadcast; may need a workout running | 🟡 **to test first** |
| Other Amazfit / Zepp OS (Balance, GTR/GTS 4+, Cheetah, T-Rex) | expected | likely no | no | yes | Same as above | 🟡 |
| Garmin (Forerunner, Venu, vívoactive, Fenix, Instinct) | yes | usually no over broadcast | no | Garmin Connect → Health Connect (limited) | Watch: "Broadcast Heart Rate" | 🟡 |
| Polar watches (Pacer, Vantage, Grit X, Ignite) | yes | depends on model | no | Polar Flow → Apple Health / Health Connect | "HR visible to other devices" | 🟡 |
| **Polar H10 / H9 chest strap** | yes | **yes** (most accurate) | no | — | Wear it (wet electrodes) | 🟡 best reference device |
| Polar Verity Sense (arm band) | yes | limited | no | — | Power on | 🟡 |
| Wahoo TICKR / Garmin HRM chest straps | yes | yes | no | — | Wear it | 🟡 |
| Coros (Pace, Apex, Vertix) | yes | no | no | Apple Health | "HR broadcast" | 🟡 |
| Whoop 4.0 | yes | unclear | no | Apple Health / Health Connect | "Broadcast heart rate" in Whoop app | 🟡 |
| Huawei Watch GT / Fit, Honor | some models | no | no | Huawei Health (limited export) | "HR data broadcasts" | 🟡 model-dependent |
| Xiaomi Smart Band 7+ / Redmi Watch | some models | no | no | Mi Fitness → Health Connect | "Heart rate broadcast" | 🟡 model-dependent |
| Apple Watch | ❌ (only via third-party broadcaster apps) | — | — | **Apple Health** (HR, SpO2, HRV) | — | ❌ live / 🟡 health store |
| Samsung Galaxy Watch | ❌ native | — | — | Samsung Health → Health Connect | — | ❌ live / 🟡 health store |
| Google Pixel Watch / Fitbit | ❌ | — | — | Fitbit → Health Connect | — | ❌ live / 🟡 health store |
| Oura ring | ❌ | — | — | Apple Health / Health Connect; Oura API | — | ❌ live / 🟡 health store |

Notes:
- Many watches keep one BLE connection: close or pause the vendor app (Zepp,
  Garmin Connect…) if MEDS can't find the device.
- Broadcasting drains the watch battery faster.
- Wrist optical HR lags and drops during hand movement; chest straps are the
  reference for accuracy.

## Test procedure (any new device)

1. Turn on HR broadcast on the device.
2. Phone: **nRF Connect** → Scan → device shows a **Heart Rate** service
   (`0x180D`) → open Heart Rate Measurement (`0x2A37`) → enable notifications →
   values update about once a second.
3. Browser: Chrome → Web Bluetooth heart-rate demo
   (`https://webbluetoothcg.github.io/demos/heart-rate-sensor/`) → Connect.
4. Note: shows up while idle or only in a workout? RR present (nRF Connect
   decodes "RR-Interval")? Contact bit supported?
5. Compare 60 s of readings against a reference (chest strap or ESP32).
6. Add a row below.

## Test log

| Date | Device / firmware | Tester | Phone app (nRF Connect) | Chrome demo | Idle or workout only | RR | Notes |
|---|---|---|---|---|---|---|---|
| — | Amazfit Active 2 | user | pending | pending | pending | pending | First device to test (shared result with `meds-app-dev`) |
