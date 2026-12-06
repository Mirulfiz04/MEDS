# MEDS sensor protocol (ESP32 ⇄ app)

The contract between the ESP32 + MAX30102 firmware and the Flutter app.
If you change the firmware, keep it matching this file. If you change the app's
parsing, update this file.

Device-agnostic contract: [../SENSOR_CONTRACT.md](../SENSOR_CONTRACT.md). Other devices: [../DEVICES.md](../DEVICES.md).

Firmware: [emotion_detection_system_ble/](emotion_detection_system_ble/) (BLE)
and [emotion_detection_system/](emotion_detection_system/) (Wi-Fi hotspot). Both
build the JSON with the same keys (`buildJson()` / `handleData()`).

Source of truth in the app:
`lib/models/sensor_reading.dart` (parsing), `lib/services/sensor_filter.dart`
(how values are used), `lib/services/esp32_sensor_service.dart` (Wi-Fi),
`lib/services/ble_sensor_service.dart` (BLE), `lib/services/sensor_config.dart`
(transport choice + address).

## 1. The reading (JSON)

Both transports carry the **same JSON object**, one reading per frame. Keep it
compact (no spaces) — it must fit in one BLE notification.

```json
{"status":"measuring","hr":72,"hr_valid":1,"spo2":98,"spo2_valid":1,"ir":112345,"red":98765,"algo_hr":71,"instant_hr":73,"rate_count":8,"millis":123456}
```

| Field | Type | Meaning (firmware) | How the app uses it |
|---|---|---|---|
| `hr` | int, bpm | Average of the last ≤ 8 accepted beats (`checkForBeat` → `beatAvg`). Sent as `0` when not valid. | Used first when `hr_valid == 1` and 45–120. |
| `hr_valid` | int `0`/`1` | `1` when ≥ 3 beats, 45–150 bpm, last beat < 6 s ago | Must stay a number, not `true`/`false` (see §5). |
| `spo2` | int, % | Maxim `maxim_heart_rate_and_oxygen_saturation` SpO2. `0` when not valid. | Accepted when `spo2_valid == 1` and 85–100; smoothed over 8 readings. |
| `spo2_valid` | int `0`/`1` | Maxim valid flag and 85–100 % | As above. |
| `ir` | int, raw counts | Latest MAX30102 IR sample | `0` = no signal. A jump > 15 % from the recent median marks the signal unstable and the HR is rejected. |
| `red` | int, raw counts | Latest red sample | Same as `ir`. |
| `algo_hr` | int, bpm | Maxim algorithm HR (sent even when invalid) | Backup when `hr` is invalid, range 45–160. |
| `instant_hr` | int, bpm | Last accepted single beat | Last backup, only when `rate_count > 0`, range 45–160. |
| `rate_count` | int 0–8 | Beats in the `hr` average | `0` = beat average not ready. |
| `status` | string | Firmware state, see below | App only checks `"no_finger"` (see §5). |
| `millis` | int, ms | ESP32 uptime | Ignored by the app. |

`status` values sent by the firmware: `booting`, `ready`, `waiting_finger`,
`finger_detected`, `calibrating`, `finger_lost_calibration`, `saturated`,
`measuring`, `no_finger`, `sensor_error` (MAX3010x not found; BLE/Wi-Fi stays up).

Parsing rules (app side): every number may arrive as int, float (rounded) or
numeric string. A **missing or unparseable field becomes `0`**, so a typo in a
key name silently reads as "no data". Missing `status` → `"measuring"`.

App-side filtering, for reference: HR values ≥ 120 may be treated as a
double-count and halved; HR is smoothed over the last 10 accepted values and
jumps over 15 bpm (18 bpm for the first 4 readings) are rejected.

## 2. Update rate

- Firmware: MAX3010x at 100 Hz with 4× averaging (25 samples/s). HR/SpO2 are
  recomputed after every 25 new samples (~1 s). BLE notifies at most every
  250 ms, and immediately on a status change.
- The app polls about **every 1 s** during a live session and saves a reading to
  Supabase every 5 s.
- Wi-Fi: each poll times out after 2 s (4 s for the device check).
- BLE: a cached reading older than **5 s** counts as "no data".

## 3. Wi-Fi transport

- `GET http://192.168.4.1/data` → `200`, `Content-Type: application/json`,
  `Access-Control-Allow-Origin: *`. Any other status is an error. `GET /` is a
  plain status page.
- Plain HTTP (the app allows cleartext for this).
- **SoftAP only:** the ESP32 makes an **open** hotspot `MEDS_ESP32` (no
  password, channel 1, max 4 clients), always `192.168.4.1`. The phone keeps
  mobile data on for Supabase; on Android the app pins the request to Wi-Fi.
- The app's Settings also mention a router IP (`192.168.1.50`, station mode).
  The current sketch does not support station mode; that hint is from an older
  sketch.

## 4. BLE transport (recommended)

| Item | Value |
|---|---|
| Advertised name | `MEDS_ESP32` (the app also matches the service UUID or the last-paired device id) |
| Service | `0000fff0-0000-1000-8000-00805f9b34fb` |
| Data characteristic | `0000fff1-0000-1000-8000-00805f9b34fb` — **NOTIFY + READ** |
| Payload | UTF-8 JSON from §1, one complete object per notification |
| MTU | Firmware `setMTU(247)`; the app requests 247 on Android. Frames are ~170–190 bytes. |
| Advertising | Service UUID in the advert, name in the scan response; restarts after every disconnect. Library: NimBLE-Arduino 2.x. |

The app subscribes to notifications, reads the characteristic once to fill its
cache, and then uses the newest notification.

## 5. Known risks / mismatches

1. **MISMATCH — "no finger" mostly not shown in the app.** The firmware sends
   `no_finger` for one frame only, then goes straight to `waiting_finger`
   (`finger_lost_calibration`, `saturated` and `sensor_error` also mean "no
   usable reading"). The app only checks `== "no_finger"`, so with the finger
   off it usually shows **BAD SIGNAL**, and the device check reports the finger
   as detected. Fix on the app side (owner `meds-app-dev`): treat
   `waiting_finger`, `finger_lost_calibration` and `no_finger` as no finger, and
   `saturated` / `sensor_error` as poor signal. No firmware change needed.
2. **Valid flags must stay numbers.** The firmware sends `1`/`0` correctly. If a
   future sketch sends `true`, the app reads it as `0` (invalid).
3. **Small MTU.** If the MTU stays at the BLE default (23 → 20-byte payload),
   the JSON is cut off and every frame fails to parse. The Settings BLE debug
   panel shows the raw frames when this happens. On iPhone the app does not
   request an MTU (iOS negotiates it itself).
4. **HR range differs.** Firmware accepts `hr` up to 150 bpm; the app accepts
   the main `hr` only up to 120 (higher values may be halved as a double count).
   Fine for resting users; exercise-level HR is filtered out.
5. **Open hotspot.** The Wi-Fi sketch's hotspot has no password, so anyone
   nearby can join and read the live HR/SpO2. Prefer BLE, or enable the
   commented-out `WiFi.softAP(AP_SSID, AP_PASS, ...)` line with a real password.

Checked against the sketches in this folder (copied from the user's local MEDS
project, file dates 23 Jun). Not yet checked on a real board this round.

## 6. Standard BLE Heart Rate service (BLE sketch only)

The BLE sketch also exposes the standard Heart Rate service, so the ESP32 and
smartwatches/chest straps can share one app code path. SpO2 and the raw values
stay on `fff1`.

| Item | Value |
|---|---|
| Service | `0x180D` (also in the advertisement) |
| Characteristic | `0x2A37` Heart Rate Measurement — **NOTIFY** |
| Rate | 1 Hz |
| Payload | 2 bytes: `[flags, bpm]` |
| `flags` | `0x06` = 8-bit bpm, sensor contact supported **and detected**; `0x04` = contact supported, **not detected** (bpm `0`) |
| `bpm` | `hr` from §1 when `hr_valid == 1`, else `0` |

Not included: RR intervals (flags bit 4), energy expended, Body Sensor Location
(`0x2A38`). The app must not rely on them from the ESP32.

Status: **not compiled or tested on a board.** To check: nRF Connect → connect
`MEDS_ESP32` → Heart Rate → enable notifications → bpm updates about once a
second while a finger is on the sensor, and contact flips to "not detected"
(`0x04 0x00`) when it is removed. The app does not use this path yet; it still
reads `fff1`.
