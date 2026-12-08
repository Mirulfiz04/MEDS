/*
  MEDS ESP32 WiFi Sensor Server
  --------------------------------
  ESP32 + MAX30102/MAX30105 sends JSON directly to Flutter.
  No Python, no COM13 needed at runtime.

  Phone connection (Access-Point mode — the ESP32 is its own hotspot):
  1. Copy secrets.example.h to secrets.h, set a password, upload to ESP32.
  2. On the PHONE: keep MOBILE DATA ON (for the cloud), then connect Wi-Fi to:
       MEDS_ESP32   (with the password from secrets.h)
     Android/iOS keeps using mobile data for the internet because this hotspot
     has none — so the sensor (Wi-Fi) and Supabase (mobile data) both work at
     once. Tap "Stay connected" / "Keep" if the phone warns of no internet.
  3. In the MEDS app: Settings > Sensor device must be  192.168.4.1  (default).

  Why AP mode: putting the ESP32 on a home router can fail if the router has
  "client/AP isolation" (it blocks device-to-device traffic). The ESP32's own
  hotspot avoids that entirely.

  Libraries:
  - SparkFun MAX3010x Pulse and Proximity Sensor Library
  - ESP32 board package
*/

#include <WiFi.h>
#include <WebServer.h>
#include <Wire.h>
#include "MAX30105.h"
#include "heartRate.h"
#include "spo2_algorithm.h"
#include "secrets.h"  // defines AP_PASS; see secrets.example.h

const char* AP_SSID = "MEDS_ESP32";
static_assert(sizeof(AP_PASS) >= 9, "Set AP_PASS in secrets.h (8 or more characters)");

WebServer server(80);
MAX30105 particleSensor;

#define FINGER_THRESHOLD 20000
#define SATURATED_VALUE 240000
#define BUFFER_SIZE 100

uint32_t irBuffer[BUFFER_SIZE];
uint32_t redBuffer[BUFFER_SIZE];
int32_t bufferLength = BUFFER_SIZE;

int32_t spo2 = 0;
int8_t validSPO2 = 0;
int32_t algorithmHeartRate = 0;
int8_t validAlgorithmHeartRate = 0;

#define RATE_SIZE 8
#define HR_MIN 45
#define HR_INITIAL_MAX 110
#define HR_MAX 150
#define HR_JUMP_LIMIT 22
#define HR_TIMEOUT_MS 6000

byte rates[RATE_SIZE];
byte rateSpot = 0;
byte rateCount = 0;
long lastBeat = 0;
unsigned long lastGoodBeatTime = 0;
int beatAvg = 0;
int instantBPM = 0;

String currentStatus = "booting";
unsigned long lastMeasureMs = 0;

int currentHr = 0;
int currentHrValid = 0;
int currentSpo2 = 0;
int currentSpo2Valid = 0;
uint32_t currentIr = 0;
uint32_t currentRed = 0;
int currentAlgoHr = 0;
int currentInstantHr = 0;
int currentRateCount = 0;

void setStatus(const char* status) {
  currentStatus = String(status);
  Serial.print("{\"status\":\"");
  Serial.print(status);
  Serial.println("\"}");
}

void handleRoot() {
  server.send(200, "text/plain", "MEDS ESP32 sensor server. Use /data");
}

void handleData() {
  String json = "{";
  json += "\"status\":\"" + currentStatus + "\"";
  json += ",\"hr\":" + String(currentHrValid ? currentHr : 0);
  json += ",\"hr_valid\":" + String(currentHrValid ? 1 : 0);
  json += ",\"spo2\":" + String(currentSpo2Valid ? currentSpo2 : 0);
  json += ",\"spo2_valid\":" + String(currentSpo2Valid ? 1 : 0);
  json += ",\"ir\":" + String(currentIr);
  json += ",\"red\":" + String(currentRed);
  json += ",\"algo_hr\":" + String(currentAlgoHr);
  json += ",\"instant_hr\":" + String(currentInstantHr);
  json += ",\"rate_count\":" + String(currentRateCount);
  json += ",\"millis\":" + String(millis());
  json += "}";
  server.send(200, "application/json", json);
}

int calculateAverageHR() {
  if (rateCount == 0) return 0;
  int total = 0;
  for (byte i = 0; i < rateCount; i++) total += rates[i];
  return total / rateCount;
}

void resetHeartRate() {
  rateSpot = 0;
  rateCount = 0;
  lastBeat = 0;
  lastGoodBeatTime = 0;
  beatAvg = 0;
  instantBPM = 0;
  for (byte i = 0; i < RATE_SIZE; i++) rates[i] = 0;
}

bool isFingerDetected(uint32_t irValue) {
  return irValue >= FINGER_THRESHOLD && irValue < SATURATED_VALUE;
}

bool isSaturated(uint32_t irValue) {
  return irValue >= SATURATED_VALUE;
}

bool isHeartRateReady() {
  if (rateCount < 3) return false;
  if (beatAvg < HR_MIN || beatAvg > HR_MAX) return false;
  if (millis() - lastGoodBeatTime > HR_TIMEOUT_MS) return false;
  return true;
}

void addHeartRate(int bpm) {
  rates[rateSpot++] = bpm;
  rateSpot %= RATE_SIZE;
  if (rateCount < RATE_SIZE) rateCount++;
  beatAvg = calculateAverageHR();
  instantBPM = bpm;
  lastGoodBeatTime = millis();
}

void processHeartRate(uint32_t irValue) {
  if (!isFingerDetected(irValue)) return;

  // No accepted beat for a while: the pulse has moved, so start a new average.
  if (rateCount >= 3 && millis() - lastGoodBeatTime > HR_TIMEOUT_MS) {
    resetHeartRate();
  }

  if (checkForBeat(irValue)) {
    long now = millis();
    if (lastBeat > 0) {
      long delta = now - lastBeat;
      if (delta > 0) {
        int bpm = (int)((60.0 / (delta / 1000.0)) + 0.5);
        bool accept = false;

        if (rateCount < 3) {
          if (bpm >= HR_MIN && bpm <= HR_INITIAL_MAX) accept = true;
        } else {
          int recent = calculateAverageHR();
          int diff = abs(bpm - recent);
          if (bpm >= HR_MIN && bpm <= HR_MAX && diff <= HR_JUMP_LIMIT) accept = true;
          if (bpm > recent + HR_JUMP_LIMIT) accept = false;
        }

        if (accept) {
          addHeartRate(bpm);
        }
      }
    }
    // Move on even when the beat is rejected, or every later interval is stretched.
    // Not for one too soon to be real (a double detection): keep the last beat then.
    if (lastBeat == 0 || now - lastBeat >= 60000 / HR_MAX) lastBeat = now;
  }
}

void updateCurrentJsonValues() {
  currentHr = beatAvg;
  currentHrValid = isHeartRateReady() ? 1 : 0;
  currentSpo2 = spo2;
  currentSpo2Valid = (validSPO2 && spo2 >= 85 && spo2 <= 100) ? 1 : 0;
  currentIr = irBuffer[BUFFER_SIZE - 1];
  currentRed = redBuffer[BUFFER_SIZE - 1];
  currentAlgoHr = algorithmHeartRate;
  currentInstantHr = instantBPM;
  currentRateCount = rateCount;
}

bool waitForFinger() {
  setStatus("waiting_finger");
  resetHeartRate();
  int stableCount = 0;

  while (true) {
    server.handleClient();
    while (!particleSensor.available()) {
      particleSensor.check();
      server.handleClient();
    }

    uint32_t irValue = particleSensor.getIR();
    particleSensor.nextSample();

    currentIr = irValue;
    currentRed = particleSensor.getRed();

    if (isSaturated(irValue)) {
      setStatus("saturated");
      stableCount = 0;
      delay(500);
      continue;
    }

    if (isFingerDetected(irValue)) {
      stableCount++;
      if (stableCount >= 25) {
        setStatus("finger_detected");
        return true;
      }
    } else {
      stableCount = 0;
      resetHeartRate();
    }

    delay(40);
  }
}

bool fillInitialBuffer() {
  setStatus("calibrating");
  for (byte i = 0; i < BUFFER_SIZE; i++) {
    server.handleClient();
    while (!particleSensor.available()) {
      particleSensor.check();
      server.handleClient();
    }

    redBuffer[i] = particleSensor.getRed();
    irBuffer[i] = particleSensor.getIR();
    particleSensor.nextSample();
    processHeartRate(irBuffer[i]);

    currentIr = irBuffer[i];
    currentRed = redBuffer[i];

    if (!isFingerDetected(irBuffer[i])) {
      setStatus("finger_lost_calibration");
      delay(500);
      return false;
    }

    if (isSaturated(irBuffer[i])) {
      setStatus("saturated");
      delay(500);
      return false;
    }
  }

  maxim_heart_rate_and_oxygen_saturation(
    irBuffer, bufferLength, redBuffer,
    &spo2, &validSPO2,
    &algorithmHeartRate, &validAlgorithmHeartRate
  );

  updateCurrentJsonValues();
  setStatus("measuring");
  return true;
}

void measureOnce() {
  for (byte i = 25; i < BUFFER_SIZE; i++) {
    redBuffer[i - 25] = redBuffer[i];
    irBuffer[i - 25] = irBuffer[i];
  }

  int noFingerCount = 0;
  for (byte i = 75; i < BUFFER_SIZE; i++) {
    server.handleClient();
    while (!particleSensor.available()) {
      particleSensor.check();
      server.handleClient();
    }

    redBuffer[i] = particleSensor.getRed();
    irBuffer[i] = particleSensor.getIR();
    particleSensor.nextSample();
    processHeartRate(irBuffer[i]);

    if (irBuffer[i] < FINGER_THRESHOLD) {
      noFingerCount++;
    } else {
      noFingerCount = 0;
    }

    if (noFingerCount >= 8) {
      setStatus("no_finger");
      currentHrValid = 0;
      currentHr = 0;
      return;
    }

    if (isSaturated(irBuffer[i])) {
      setStatus("saturated");
      return;
    }
  }

  maxim_heart_rate_and_oxygen_saturation(
    irBuffer, bufferLength, redBuffer,
    &spo2, &validSPO2,
    &algorithmHeartRate, &validAlgorithmHeartRate
  );

  updateCurrentJsonValues();
  setStatus("measuring");
}

bool sensorOk = false;

void setup() {
  Serial.begin(115200);
  delay(1000);

  // ---- Start the Wi-Fi hotspot FIRST, so MEDS_ESP32 ALWAYS appears even if
  //      the heart-rate sensor is unplugged or faulty. ----
  WiFi.mode(WIFI_AP);

  // WPA2 hotspot. Args: ssid, password, channel 1, hidden=0, max 4 clients.
  // If phones report "incorrect password" with the right one, it is usually the
  // WPA2 handshake failing on a brownout: see the two settings below and try a
  // better USB cable or port.
  WiFi.softAP(AP_SSID, AP_PASS, 1, 0, 4);

  // Keep the Wi-Fi radio awake. Modem sleep is a common cause of dropped
  // connections and failed/`incorrect password` handshakes on ESP32 SoftAPs.
  WiFi.setSleep(false);

  // Lower TX power to shrink the current spike that can brown out the board on
  // a weak USB cable/port. The phone is right next to the ESP32, so full range
  // isn't needed. If you STILL get brownout resets, the real fix is a better/
  // shorter USB data cable or a powered USB port.
  WiFi.setTxPower(WIFI_POWER_8_5dBm);

  server.on("/", handleRoot);
  server.on("/data", handleData);
  server.begin();

  Serial.print("ESP32 AP IP: ");
  Serial.println(WiFi.softAPIP());   // always 192.168.4.1

  // ---- Bring up the MAX30102/MAX30105 (non-fatal if missing) ----
  Wire.begin(21, 22);
  if (!particleSensor.begin(Wire, I2C_SPEED_FAST)) {
    Serial.println("{\"error\":\"MAX30105_or_MAX30102_not_found\"}");
    setStatus("sensor_error");   // hotspot stays up; app just shows no HR
    return;                      // do NOT hang — keep serving HTTP
  }

  byte ledBrightness = 45;
  byte sampleAverage = 4;
  byte ledMode = 2;
  byte sampleRate = 100;
  int pulseWidth = 411;
  int adcRange = 16384;

  particleSensor.setup(ledBrightness, sampleAverage, ledMode, sampleRate, pulseWidth, adcRange);
  particleSensor.setPulseAmplitudeRed(0x6F);
  particleSensor.setPulseAmplitudeIR(0x5F);
  particleSensor.setPulseAmplitudeGreen(0);

  sensorOk = true;
  setStatus("ready");
}

void loop() {
  server.handleClient();

  // Keep the hotspot + HTTP alive even when the sensor is missing.
  if (!sensorOk) {
    delay(10);
    return;
  }

  if (currentStatus != "measuring") {
    if (!waitForFinger()) return;
    if (!fillInitialBuffer()) return;
  }

  measureOnce();
  server.handleClient();
}
