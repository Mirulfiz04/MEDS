# MEDS sensor protocol (ESP32 ⇄ app)

The contract between the ESP32 + MAX30102 firmware and the Flutter app.
If you change the firmware, keep it matching this file. If you change the app's
parsing, update this file.

Device-agnostic contract: [../SENSOR_CONTRACT.md](../SENSOR_CONTRACT.md). Other devices: [../DEVICES.md](../DEVICES.md).

Source of truth in the app:
`lib/models/sensor_reading.dart` (parsing), `lib/services/sensor_filter.dart`
(how values are used), `lib/services/esp32_sensor_service.dart` (Wi-Fi),
`lib/services/ble_sensor_service.dart` (BLE), `lib/services/sensor_config.dart`
(transport choice + address).

## 1. The reading (JSON)

Both transports carry the **same JSON object**, one reading per frame. Keep it
compact (no spaces, no extra fields) — it must fit in one BLE notification.

```json
{"hr":72,"hr_valid":1,"spo2":98,"spo2_valid":1,"ir":112345,"red":98765,"algo_hr":71,"instant_hr":73,"rate_count":4,"status":"measuring"}
```

| Field | Type | Meaning | Valid values / how the app uses it |
|---|---|---|---|
| `hr` | int, bpm | Main heart rate (Maxim `maxim_heart_rate_and_oxygen_saturation` output) | Used first when `hr_valid == 1` and 45–120. `0` = none. |
| `hr_valid` | int `0`/`1` | Validity flag for `hr` | **Must be a number, not `true`/`false`** (see §5). |
| `spo2` | int, % | Blood oxygen | Accepted when `spo2_valid == 1` and 85–100; smoothed over 8 readings. |
| `spo2_valid` | int `0`/`1` | Validity flag for `spo2` | Number, not boolean. |
| `ir` | int, raw counts | MAX30102 IR LED reading | `0` = no signal. A jump of more than 15 % from the recent median marks the signal unstable and the HR is rejected. |
| `red` | int, raw counts | MAX30102 red LED reading | Same as `ir`. |
| `algo_hr` | int, bpm | Backup HR from a second algorithm | Used when `hr` is invalid, range 45–160. |
| `instant_hr` | int, bpm | Beat-to-beat HR (e.g. SparkFun `checkForBeat`) | Used last, only when `rate_count > 0`, range 45–160. |
| `rate_count` | int | Number of beats in the `instant_hr` average | `0` = `instant_hr` not ready. |
| `status` | string | Sensor state | The app only reacts to **`"no_finger"`** (shows "NO FINGER"). Anything else (e.g. `"measuring"`) means measuring. Missing → `"measuring"`. |

Parsing rules (app side): every number may arrive as int, float (rounded) or
numeric string. A **missing or unparseable field becomes `0`**, so a typo in a
key name silently reads as "no data".

App-side filtering, for reference: HR values ≥ 120 may be treated as a
double-count and halved; HR is smoothed over the last 10 accepted values and
jumps over 15 bpm (18 bpm for the first 4 readings) are rejected.

## 2. Update rate

- The app polls about **every 1 s** during a live session and saves a reading to
  Supabase every 5 s.
- Firmware should produce a fresh reading **at least once per second**.
- Wi-Fi: each poll times out after 2 s (4 s for the device check).
- BLE: a cached reading older than **5 s** counts as "no data".

## 3. Wi-Fi transport

- `GET http://<esp32>/data` → `200` with the JSON body above (`Content-Type: application/json`). Any other status is an error.
- Plain HTTP (the app allows cleartext for this).
- Two network modes are referenced by the app:
  - **SoftAP:** the ESP32 makes its own hotspot, address `192.168.4.1` (app default). The phone loses internet while joined. On Android the app pins the request to Wi-Fi so mobile data can stay on for Supabase.
  - **Station mode:** the ESP32 joins your router; the user types the IP shown on the Serial Monitor (example in the app: `192.168.1.50`) in Settings.

## 4. BLE transport (recommended)

| Item | Value |
|---|---|
| Advertised name | `MEDS_ESP32` (the app also matches the service UUID or the last-paired device id) |
| Service | `0000fff0-0000-1000-8000-00805f9b34fb` |
| Data characteristic | `0000fff1-0000-1000-8000-00805f9b34fb` — **NOTIFY + READ** |
| Payload | UTF-8 JSON from §1, one complete object per notification |
| MTU | The app requests 247 on Android. Frames are ~160 bytes. |

The app subscribes to notifications, reads the characteristic once to fill its
cache, and then uses the newest notification.

## 5. Known risks / mismatches

1. **Booleans for the valid flags.** If the firmware sends `"hr_valid":true`,
   the app reads it as `0` (invalid) and falls back to the backup HR values.
   Send `1`/`0`.
2. **Small MTU.** If the MTU stays at the BLE default (23 → 20-byte payload),
   the JSON is cut off and every frame fails to parse. The Settings BLE debug
   panel shows the raw frames when this happens. Keep the JSON compact.
   On iPhone the app does not request an MTU (iOS negotiates it itself).
3. **Only `"no_finger"` is a recognised status.** Other states (e.g.
   "initialising") look like "measuring" to the app.
4. Not verified yet: the firmware source is not in the repo, so this file is
   written from the app's side only. Check it against the `.ino` once it is
   added under `hardware/esp32/`.

## 6. Proposed (not implemented): standard BLE Heart Rate service

Also advertise the standard Heart Rate service `0x180D` with the Heart Rate
Measurement characteristic `0x2A37` (notify, flags byte + uint8 bpm). Smartwatches
and chest straps use the same standard, so the app could read the ESP32 and a
watch with one code path, while SpO2 and the raw values stay on `fff1`. Needs the
user's OK and a matching app change.
