# MEDS sensor hardware (ESP32 + MAX30102)

The optional finger sensor that gives MEDS heart rate and SpO2. The app works
without it (camera-only mode). Protocol between firmware and app:
[PROTOCOL.md](PROTOCOL.md). Device-agnostic docs:
[../SENSOR_CONTRACT.md](../SENSOR_CONTRACT.md), [../DEVICES.md](../DEVICES.md),
[../ROADMAP.md](../ROADMAP.md).

Two sketches, same sensor logic and JSON:

| Sketch | Transport | Use when |
|---|---|---|
| [emotion_detection_system_ble/](emotion_detection_system_ble/) | Bluetooth LE (NimBLE), name `MEDS_ESP32` | **Recommended.** Phone keeps its normal internet. |
| [emotion_detection_system/](emotion_detection_system/) | Wi-Fi hotspot `MEDS_ESP32` (WPA2), `http://192.168.4.1/data` | Phone without BLE, or debugging in a browser. |

## Parts (BOM)

| Qty | Part | Notes |
|---|---|---|
| 1 | ESP32 dev board (ESP32-WROOM-32 / DevKit V1) | Needs Bluetooth LE + Wi-Fi |
| 1 | MAX30102 (or MAX30105) pulse-oximeter module | 3.3 V version (most purple/black breakout boards) |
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
| INT | not connected (unused by the sketches) |

Pins come from `Wire.begin(21, 22)` in the sketches. Do not power the MAX30102
from 5 V unless your module has its own regulator.

## Flashing (Arduino IDE)

1. Install the Arduino IDE 2.x.
2. **File → Preferences → Additional boards manager URLs:**
   `https://espressif.github.io/arduino-esp32/package_esp32_index.json`, then
   **Boards Manager → esp32 by Espressif** → Install.
3. **Library Manager:** install
   - *SparkFun MAX3010x Pulse and Proximity Sensor Library* (`MAX30105.h`,
     `heartRate.h`, `spo2_algorithm.h`)
   - *NimBLE-Arduino* **2.x** by h2zero (BLE sketch only; 1.x has a different
     callback API and won't compile)
4. Open the sketch folder, choose **Tools → Board → ESP32 Dev Module** and the
   right **Port**, then **Upload**. If it hangs at "Connecting…", hold the
   board's **BOOT** button until uploading starts.
5. Open **Serial Monitor** (115200 baud): it prints `BLE advertising as
   MEDS_ESP32` (or the hotspot IP) and each status change.

**Wi-Fi sketch only:** before uploading, copy
`emotion_detection_system/secrets.example.h` to `secrets.h` in the same folder
and set `AP_PASS` (8 or more characters). `secrets.h` is gitignored — never
commit it. The BLE sketch needs no password.

## Connecting the app

- **Bluetooth (recommended):** app **Settings → Sensor → Bluetooth → Scan &
  connect**. Physical phone only (no emulator). The phone keeps its internet.
- **Wi-Fi hotspot:** keep mobile data on, join the `MEDS_ESP32` Wi-Fi with your
  password, address `192.168.4.1` (tap "Stay connected" if the phone warns of no
  internet).
- Router (station) mode is not supported by the current sketches.

## Troubleshooting

| Symptom | Fix |
|---|---|
| App shows **NO FINGER** or **BAD SIGNAL** | Cover the sensor fully with the fingertip pad; don't press hard. (With no finger the app often shows BAD SIGNAL instead of NO FINGER — known app issue, PROTOCOL.md §5.) |
| HR/SpO2 stuck at **0** | Hold still ~5–10 s: the finger must be steady for 25 samples, calibration fills 100 samples (~4 s), and HR needs 3 good beats. |
| Serial shows `saturated` | Pressing too hard; lighten the pressure. |
| Serial shows `sensor_error` | MAX3010x not found on I²C: check SDA/SCL on GPIO 21/22 and 3V3/GND; try another jumper. BLE/Wi-Fi keeps running. |
| Readings jump around | Hand movement or room light. Rest the hand, use a strap, shade the sensor. |
| **SpO2 never shows** | Valid range is 85–100 %; poor contact produces invalid values that are hidden. |
| App can't find `MEDS_ESP32` | Turn on phone Bluetooth and allow Nearby devices; power-cycle the ESP32; close other apps connected to it. |
| BLE connects but no data | Open the BLE debug panel in Settings. Cut-off JSON = MTU problem (PROTOCOL.md §5). |
| "Incorrect password" with the right password | Often a brownout during the Wi-Fi handshake: use a shorter data cable or a powered USB port. |
| Wi-Fi mode times out | Phone must be joined to the `MEDS_ESP32` hotspot; address `192.168.4.1` in Settings. |
| Upload: compile errors in BLE callbacks | Install NimBLE-Arduino 2.x, not 1.x. |
