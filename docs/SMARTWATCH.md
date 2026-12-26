# Smartwatch heart rate

MEDS can read live heart rate from a smartwatch or chest strap instead of the
ESP32. It uses the standard Bluetooth **Heart Rate Service (0x180D)**, so it
works with any device that "broadcasts" heart rate. Code:
`lib/services/watch_hr_service.dart`.

## What you get

| | ESP32 | Smartwatch |
|---|---|---|
| Heart rate | ✅ | ✅ (about 1 update per second) |
| SpO2 | ✅ | ❌ not sent over standard Bluetooth |
| Skin contact | finger detection | only if the watch reports it |

## Supported devices

Works with devices that can broadcast heart rate over Bluetooth:

- **Amazfit / Zepp OS** (e.g. Active 2): turn on *heart rate broadcast*
- **Garmin**: *Broadcast Heart Rate*
- **Polar**, **Coros**, **Wahoo**, most chest straps (always broadcast)

Doesn't work: **Apple Watch**, most **Samsung Galaxy Watch** models, **Fitbit**
and most cheap watches. They don't broadcast heart rate.

## Turning on broadcast (Amazfit)

Menu names differ between firmware versions:

- On the watch: **Settings → Heart rate (or Workout) → Heart rate broadcast**, or
- In the Zepp app: **Profile → your watch → Workout heart rate broadcast**.

Many Amazfit models only broadcast **during a workout**. If MEDS can't find the
watch, start a workout (e.g. Indoor walk) and try again.

## Quick check without MEDS

1. **Phone:** install **nRF Connect** → Scan. The watch should show a
   **Heart Rate** service (`0x180D`). Open it and turn on notifications on
   *Heart Rate Measurement* (`0x2A37`) to see live values.
2. **Browser:** in Chrome (Android/Windows/Mac), open
   `https://webbluetoothcg.github.io/demos/heart-rate-sensor/` → Connect.

## Tips and limits

- Close the Zepp app or pause its sync while testing. Some watches allow only
  one Bluetooth connection.
- Broadcasting uses more battery.
- Wrist heart rate is less accurate while moving. The app's `SensorFilter`
  still smooths spikes.
- If the connection drops, the service reconnects on the next reading.
- Physical phone only: Bluetooth doesn't work on the Android emulator.
