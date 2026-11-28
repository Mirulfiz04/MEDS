# MEDS sensor hardware (ESP32 + MAX30102)

The optional finger sensor that gives MEDS heart rate and SpO2. The app works
without it (camera-only mode). Protocol between firmware and app:
[PROTOCOL.md](PROTOCOL.md).

> **Status:** the firmware source (`emotion_detection_system_ble.ino`, NimBLE)
> is not in the repo yet. Parts, wiring and libraries below are the standard
> setup for this sensor and match the field names the app expects; confirm them
> against the real sketch once it is added under `hardware/esp32/`.

## Parts (BOM)

| Qty | Part | Notes |
|---|---|---|
| 1 | ESP32 dev board (ESP32-WROOM-32 / DevKit V1) | Needs Bluetooth LE + Wi-Fi |
| 1 | MAX30102 pulse-oximeter module | 3.3 V version (most purple/black breakout boards) |
| 4 | Female-female jumper wires | |
| 1 | Micro-USB / USB-C cable (data, not charge-only) | For power + flashing |
| opt. | Velcro finger strap or 3D-printed clip | Steady pressure = steadier readings |

## Wiring

| MAX30102 | ESP32 |
|---|---|
| VIN | 3V3 |
| GND | GND |
| SDA | GPIO 21 |
| SCL | GPIO 22 |
| INT | not connected (optional) |

Do not power the MAX30102 from 5 V unless your module has its own regulator.

## Flashing (Arduino IDE)

1. Install the Arduino IDE 2.x.
2. **File → Preferences → Additional boards manager URLs:**
   `https://espressif.github.io/arduino-esp32/package_esp32_index.json`, then
   **Boards Manager → esp32 by Espressif** → Install.
3. **Library Manager:** install
   - *SparkFun MAX3010x Pulse and Proximity Sensor Library* (gives `spo2_algorithm.h`
     → `hr`/`spo2` and `heartRate.h` → beat-to-beat `instant_hr`)
   - *NimBLE-Arduino* (BLE)
4. Copy `hardware/esp32/secrets.example.h` to `secrets.h` next to the sketch and
   fill in Wi-Fi details if you use station mode. `secrets.h` is gitignored —
   never commit it.
5. Open the sketch, choose **Tools → Board → ESP32 Dev Module** and the right
   **Port**, then **Upload**. If it hangs at "Connecting…", hold the board's
   **BOOT** button until uploading starts.
6. Open **Serial Monitor** (115200 baud) to see readings and, in station mode,
   the IP address to type into the app.

## Connecting the app

- **Bluetooth (recommended):** app **Settings → Sensor → Bluetooth**. The board
  advertises as `MEDS_ESP32`. Physical phone only (no emulator). The phone keeps
  its internet.
- **Wi-Fi hotspot:** join the ESP32's Wi-Fi, keep mobile data on, address
  `192.168.4.1`.
- **Wi-Fi router:** enter the IP from the Serial Monitor in Settings.

## Troubleshooting

| Symptom | Fix |
|---|---|
| App shows **NO FINGER** | Cover the sensor fully with the fingertip pad; don't press hard. |
| HR/SpO2 stuck at **0** | Wait 5–10 s: the algorithm needs a full buffer (~100 samples) before its first value. Keep still. |
| Readings jump around / **BAD SIGNAL** | Hand movement or room light. Rest the hand, use a strap, shade the sensor. |
| **SpO2 never shows** | Valid range in the app is 85–100 %; poor contact produces invalid values that are hidden. |
| Serial says sensor not found | Check SDA/SCL on GPIO 21/22 and 3V3/GND; try another jumper. |
| App can't find `MEDS_ESP32` | Turn on phone Bluetooth and allow the Nearby devices permission; power-cycle the ESP32; close other apps connected to it. |
| BLE connects but no data | Open the BLE debug panel in Settings. Cut-off JSON = MTU problem (see PROTOCOL.md §5). |
| Wi-Fi mode times out | Phone must be on the ESP32 hotspot (or the same router); check the IP in Settings. |
