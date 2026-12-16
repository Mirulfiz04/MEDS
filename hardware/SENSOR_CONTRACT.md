# MEDS sensor contract (any device)

What MEDS needs from a body sensor, independent of the device. Every device —
ESP32 board, smartwatch, chest strap, ring, a future board — is mapped onto this
one shape by an adapter in the app. Device-specific wire formats live next to
the device (e.g. [esp32/PROTOCOL.md](esp32/PROTOCOL.md)).

Related: [DEVICES.md](DEVICES.md) (which devices work), [ROADMAP.md](ROADMAP.md)
(future sensors).

## 1. One sample

| Field | Type | Required | Meaning |
|---|---|---|---|
| `at` | timestamp (UTC, ms) | yes | When the value was measured. Use receive time when the device sends none. |
| `source.kind` | `esp32` \| `ble_hr` \| `health_store` \| `simulated` | yes | Which adapter produced it. |
| `source.name` | string | yes | Device name as shown to the user, e.g. `MEDS_ESP32`, `Amazfit Active 2`. |
| `source.id` | string | no | Stable device id (BLE remote id) for reconnecting. |
| `live` | bool | yes | `true` = streamed in real time (≤ 5 s old). `false` = synced later (Health Connect / Apple Health); never used for the live session. |
| `hr_bpm` | int or null | yes | Heart rate. `null` = no value right now (not `0`). |
| `hr_valid` | bool | yes | Device or adapter thinks `hr_bpm` is trustworthy. |
| `spo2_pct` | int or null | no | Blood oxygen. `null` when the device can't measure it (all watches over BLE). |
| `spo2_valid` | bool | no | As `hr_valid`. |
| `rr_ms` | list of int | no | Beat-to-beat intervals in ms since the last sample. Enables HRV (stress) later. Empty when not provided. |
| `contact` | `yes` \| `no` \| `unknown` | yes | Finger / skin contact. ESP32 `status:"no_finger"` → `no`. BLE HR flags bits 1–2 → `yes`/`no`/`unknown`. |
| `quality` | `good` \| `fair` \| `poor` \| `unknown` | yes | Signal quality from the device or the adapter's own check. |
| `raw` | map | no | Device-specific extras for debugging and filters (ESP32: `ir`, `red`, `algo_hr`, `instant_hr`, `rate_count`). Never required by the rest of the app. |

Rules:
- Missing means `null`, not `0`. (The current ESP32 path uses `0` for "none";
  the adapter converts.)
- Adapters only translate. Smoothing, spike rejection and "HOLDING HR" stay in
  one shared place (today `SensorFilter`) so every device behaves the same.
- Live rate: at least one sample per second; older than 5 s counts as no data.

## 2. Mapping from today's devices

| Contract | ESP32 (`fff1` JSON / `GET /data`) | Standard BLE HR (`0x180D` / `0x2A37`) | Health Connect / Apple Health |
|---|---|---|---|
| `hr_bpm` | `hr` if `hr_valid==1`, else `algo_hr`, else `instant_hr` (current `SensorFilter` order) | flags bit 0 = 0 → uint8 at byte 1; = 1 → uint16 LE at bytes 1–2 | HR record value |
| `hr_valid` | the chosen source's validity | `true` when bpm > 0 and contact ≠ `no` | `true` |
| `spo2_pct` | `spo2` if `spo2_valid==1` | — (null) | OxygenSaturation record, if the watch wrote one |
| `rr_ms` | — (could be added in firmware) | flags bit 4 = 1 → uint16 LE values after HR (and after the 2-byte energy field if bit 3), each in 1/1024 s → `× 1000 / 1024` | HRV record (RMSSD), not raw RR |
| `contact` | `status=="no_finger"` → `no`, else `yes` | bits 1–2: `11` → yes, `10` → no, `0x` → unknown | `unknown` |
| `quality` | from `ir`/`red` stability | `unknown` (adapter may judge from RR consistency) | `unknown` |
| `live` | `true` | `true` | `false` |

## 3. Recommendation for the app (owner: `meds-app-dev`)

- One small Dart value class for the sample above (e.g. `BodySample`) plus one
  adapter per transport: the existing ESP32 Wi-Fi/BLE services, the new
  `watch_hr_service.dart`, and later a Health Connect reader.
- Feed `BodySample` into the existing filter so the live session, the device
  check and the dashboard don't need to know which device is connected.
- Keep `RawSensorReading` as the ESP32 adapter's input only.
- The `0x2A37` parser is the risky bit: unit-test 8-bit, 16-bit, energy-present
  and RR-present frames.

Not decided here: database columns. Today readings save HR/SpO2 only; storing
`source` and `rr_ms` would need a Supabase migration (separate change).
