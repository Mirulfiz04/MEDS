/*
  MEDS ESP32 Bluetooth-LE Sensor (NimBLE)
  ---------------------------------------
  Same MAX30102/MAX30105 heart-rate logic as the Wi-Fi sketch
  (emotion_detection_system.ino), but it streams readings over Bluetooth LE
  instead of a Wi-Fi hotspot + HTTP.

  Why BLE: with the Wi-Fi SoftAP the phone has to JOIN the ESP32 hotspot, which
  drops its internet (hence the "mobile data on" workaround). BLE coexists with
  normal Wi-Fi, so the phone keeps Supabase + Gemini AND reads the sensor at the
  same time. Trade-off: BLE does NOT work on the Android emulator — run the app
  on a physical phone over USB.

  GATT contract (must match BleSensorService in the Flutter app):
    service     fff0
    data char   fff1   NOTIFY + READ, value = JSON, identical keys to /data:
                       {"status","hr","hr_valid","spo2","spo2_valid","ir","red",
                        "algo_hr","instant_hr","rate_count","millis"}
    service     180D   standard Heart Rate (for watch/strap-compatible apps)
    HR char     2A37   NOTIFY, 1 Hz, [flags, bpm] (HR only, no SpO2)

  Libraries:
  - NimBLE-Arduino  (v2.x)  by h2zero        -> Library Manager: "NimBLE-Arduino"
  - SparkFun MAX3010x Pulse and Proximity Sensor Library
  - ESP32 board package

  Pairing/usage:
  1. Upload this sketch to the ESP32.
  2. In the MEDS app: Settings > Sensor device > Bluetooth > "Scan & connect".
     The app finds "MEDS_ESP32", connects, and remembers it.
*/

#include <NimBLEDevice.h>
#include <Wire.h>
#include "MAX30105.h"
#include "heartRate.h"
#include "spo2_algorithm.h"

#define DEVICE_NAME   "MEDS_ESP32"
#define SERVICE_UUID  "0000fff0-0000-1000-8000-00805f9b34fb"
#define DATA_UUID     "0000fff1-0000-1000-8000-00805f9b34fb"

// Standard Bluetooth Heart Rate service, so watch/strap apps and the MEDS app's
// standard-HR code path can read this board too. HR only: SpO2 and raw values
// stay on fff1. Payload = [flags, bpm]; flags 0x06 = contact detected,
// 0x04 = contact supported but not detected (bpm 0). 8-bit bpm, no RR.
#define HR_SERVICE_UUID "180D"
#define HR_MEAS_UUID    "2A37"
#define HR_NOTIFY_INTERVAL_MS 1000

NimBLECharacteristic* pDataChar = nullptr;
NimBLECharacteristic* pHrChar = nullptr;
unsigned long lastHrNotifyMs = 0;
bool deviceConnected = false;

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

int currentHr = 0;
int currentHrValid = 0;
int currentSpo2 = 0;
int currentSpo2Valid = 0;
uint32_t currentIr = 0;
uint32_t currentRed = 0;
int currentAlgoHr = 0;
int currentInstantHr = 0;
int currentRateCount = 0;

unsigned long lastNotifyMs = 0;
#define NOTIFY_INTERVAL_MS 250

// ---- BLE connection callbacks: keep advertising after a disconnect ----------
class ServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer* pServer, NimBLEConnInfo& connInfo) override {
    deviceConnected = true;
  }
  void onDisconnect(NimBLEServer* pServer, NimBLEConnInfo& connInfo,
                    int reason) override {
    deviceConnected = false;
    NimBLEDevice::startAdvertising();  // become discoverable again
  }
};

String buildJson() {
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
  return json;
}

// Pushes the latest JSON to the subscribed phone, throttled. Replaces the Wi-Fi
// sketch's server.handleClient() pumping so status updates still flow during the
// finger-wait / calibration loops.
void maybeNotify(bool force = false) {
  if (!deviceConnected || pDataChar == nullptr) return;
  unsigned long now = millis();
  if (!force && now - lastNotifyMs < NOTIFY_INTERVAL_MS) return;
  lastNotifyMs = now;
  String json = buildJson();
  pDataChar->setValue((uint8_t*)json.c_str(), json.length());
  pDataChar->notify();

  // Standard HR, 1 Hz. Only a valid HR (45-150) is reported as contact
  // detected; otherwise report "no contact" with bpm 0.
  if (pHrChar != nullptr && now - lastHrNotifyMs >= HR_NOTIFY_INTERVAL_MS) {
    lastHrNotifyMs = now;
    bool ok = currentHrValid && currentHr > 0 && currentHr < 256;
    uint8_t hrPacket[2] = { (uint8_t)(ok ? 0x06 : 0x04), (uint8_t)(ok ? currentHr : 0) };
    pHrChar->setValue(hrPacket, sizeof(hrPacket));
    pHrChar->notify();
  }
}

void setStatus(const char* status) {
  currentStatus = String(status);
  Serial.print("{\"status\":\"");
  Serial.print(status);
  Serial.println("\"}");
  maybeNotify(true);  // status changes are pushed immediately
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
  maybeNotify(true);
}

bool waitForFinger() {
  setStatus("waiting_finger");
  resetHeartRate();
  int stableCount = 0;

  while (true) {
    while (!particleSensor.available()) {
      particleSensor.check();
    }

    uint32_t irValue = particleSensor.getIR();
    particleSensor.nextSample();

    currentIr = irValue;
    currentRed = particleSensor.getRed();
    maybeNotify();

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
    while (!particleSensor.available()) {
      particleSensor.check();
    }

    redBuffer[i] = particleSensor.getRed();
    irBuffer[i] = particleSensor.getIR();
    particleSensor.nextSample();
    processHeartRate(irBuffer[i]);

    currentIr = irBuffer[i];
    currentRed = redBuffer[i];
    maybeNotify();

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
    while (!particleSensor.available()) {
      particleSensor.check();
    }

    redBuffer[i] = particleSensor.getRed();
    irBuffer[i] = particleSensor.getIR();
    particleSensor.nextSample();
    processHeartRate(irBuffer[i]);
    maybeNotify();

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

  // ---- Start BLE FIRST so MEDS_ESP32 is always discoverable even if the
  //      heart-rate sensor is unplugged or faulty. ----
  NimBLEDevice::init(DEVICE_NAME);
  NimBLEDevice::setMTU(247);  // fit the ~160-byte JSON in one notification

  NimBLEServer* pServer = NimBLEDevice::createServer();
  pServer->setCallbacks(new ServerCallbacks());

  NimBLEService* pService = pServer->createService(SERVICE_UUID);
  pDataChar = pService->createCharacteristic(
      DATA_UUID,
      NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  pDataChar->setValue(buildJson().c_str());
  pService->start();

  NimBLEService* pHrService = pServer->createService(HR_SERVICE_UUID);
  pHrChar = pHrService->createCharacteristic(HR_MEAS_UUID, NIMBLE_PROPERTY::NOTIFY);
  pHrService->start();

  NimBLEAdvertising* pAdv = NimBLEDevice::getAdvertising();
  pAdv->addServiceUUID(SERVICE_UUID);
  pAdv->addServiceUUID(HR_SERVICE_UUID);
  pAdv->setName(DEVICE_NAME);
  pAdv->enableScanResponse(true);
  NimBLEDevice::startAdvertising();

  Serial.println("BLE advertising as " DEVICE_NAME);

  // ---- Bring up the MAX30102/MAX30105 (non-fatal if missing) ----
  Wire.begin(21, 22);
  if (!particleSensor.begin(Wire, I2C_SPEED_FAST)) {
    Serial.println("{\"error\":\"MAX30105_or_MAX30102_not_found\"}");
    setStatus("sensor_error");  // BLE stays up; app just shows no HR
    return;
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
  // Keep BLE alive (and keep pushing status) even when the sensor is missing.
  if (!sensorOk) {
    maybeNotify();
    delay(50);
    return;
  }

  if (currentStatus != "measuring") {
    if (!waitForFinger()) return;
    if (!fillInitialBuffer()) return;
  }

  measureOnce();
}
