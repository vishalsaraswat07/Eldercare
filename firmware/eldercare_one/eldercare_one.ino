#include <Wire.h>
#include <Preferences.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <ArduinoJson.h>
#include <math.h>

#include "MAX30105.h"
#include "heartRate.h"
#include "spo2_algorithm.h"

// ---------------------------------------------------------------------------
// Wiring (ESP32 DevKit v1)
//   I2C SDA  -> GPIO 21      I2C SCL -> GPIO 22
//   MAX30102 VIN 3V3         MPU6050 VCC 3V3
//   SOS button -> GPIO 18 to GND (INPUT_PULLUP, pressed = LOW)
//   Red LED    -> GPIO 19 (220 ohm to GND)
//   Green LED  -> GPIO 23 (220 ohm to GND)
//   Vibration motor -> GPIO 25 through a MOSFET driver + flyback diode
// Libraries: SparkFun MAX3010x Pulse and Proximity Sensor Library, ArduinoJson
// ---------------------------------------------------------------------------

static const char *DEVICE_NAME = "ELDERCARE_ONE";
static const char *FIRMWARE_VERSION = "1.0.0";
static const char *PROTOCOL_VERSION = "1.1";

static const char *SERVICE_UUID = "6e400001-b5a3-f393-e0a9-e50e24dcca9e";
static const char *RX_UUID = "6e400002-b5a3-f393-e0a9-e50e24dcca9e";
static const char *TX_UUID = "6e400003-b5a3-f393-e0a9-e50e24dcca9e";

static const uint8_t PIN_SDA = 21;
static const uint8_t PIN_SCL = 22;
static const uint8_t PIN_BUTTON = 18;
static const uint8_t PIN_LED_RED = 19;
static const uint8_t PIN_LED_GREEN = 23;
static const uint8_t PIN_MOTOR = 25;

static const uint8_t MPU_ADDR = 0x68;
static const float ACCEL_LSB_PER_G = 16384.0f;
static const float GYRO_LSB_PER_DPS = 65.5f;

static const size_t BLE_CHUNK = 20;
static const uint32_t SENSOR_INTERVAL_MS = 500;
static const uint32_t STATUS_INTERVAL_MS = 5000;
static const uint32_t MPU_INTERVAL_MS = 50;
static const uint32_t SOS_COOLDOWN_MS = 5000;
static const uint32_t FALL_COOLDOWN_MS = 15000;
static const uint32_t BUTTON_DEBOUNCE_MS = 40;

BLEServer *bleServer = nullptr;
BLECharacteristic *txCharacteristic = nullptr;
BLECharacteristic *rxCharacteristic = nullptr;

void handleCommand(const String &raw);
void notifyText(const String &text);

volatile bool bleConnected = false;

MAX30105 maxSensor;
Preferences preferences;

bool max30102Ok = false;
bool mpu6050Ok = false;

float fallThresholdG = 2.1f;
float fallJerkG = 2.0f;

float accelX = 0.0f;
float accelY = 0.0f;
float accelZ = 1.0f;
float gyroX = 0.0f;
float gyroY = 0.0f;
float gyroZ = 0.0f;
float accelMagnitude = 1.0f;
float previousMagnitude = 1.0f;
float jerk = 0.0f;
const char *motion = "UNKNOWN";

int heartRate = 0;
bool heartRateValid = false;
float spo2 = 0.0f;
bool spo2Valid = false;

long lastBeatMs = 0;
byte rateSpot = 0;
byte rates[8] = {0};
byte rateCount = 0;

uint32_t irBuffer[100];
uint32_t redBuffer[100];
uint8_t spo2Index = 0;

uint32_t alertCount = 0;
bool alertActive = false;
bool fallDetectedThisCycle = false;
uint32_t lastSosMs = 0;
uint32_t lastFallMs = 0;

uint32_t lastSensorMs = 0;
uint32_t lastStatusMs = 0;
uint32_t lastMpuMs = 0;

bool fallArmed = true;
uint32_t stableSinceMs = 0;

uint32_t testRedUntil = 0;
uint32_t testGreenUntil = 0;
uint32_t testMotorUntil = 0;

bool buttonState = false;
bool buttonReading = false;
uint32_t buttonChangedMs = 0;

class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *server) override {
    bleConnected = true;
    (void)server;
  }

  void onDisconnect(BLEServer *server) override {
    bleConnected = false;
    BLEDevice::startAdvertising();
    (void)server;
  }
};

class RxCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *characteristic) override {
    std::string value = characteristic->getValue();
    if (value.empty()) return;
    handleCommand(String(value.c_str()));
  }
};

void notifyText(const String &text) {
  if (!bleConnected || txCharacteristic == nullptr) return;
  String payload = text + "\n";
  for (size_t offset = 0; offset < payload.length(); offset += BLE_CHUNK) {
    const size_t remaining = payload.length() - offset;
    const size_t length = remaining < BLE_CHUNK ? remaining : BLE_CHUNK;
    txCharacteristic->setValue(
        reinterpret_cast<uint8_t *>(const_cast<char *>(payload.c_str() + offset)),
        length);
    txCharacteristic->notify();
    delay(4);
  }
}

void sendAck(const String &command, bool ok, const char *message = nullptr) {
  StaticJsonDocument<192> doc;
  doc["protocol_version"] = PROTOCOL_VERSION;
  doc["type"] = "ack";
  doc["device"] = DEVICE_NAME;
  doc["command"] = command;
  doc["ok"] = ok;
  if (message != nullptr) doc["message"] = message;
  String output;
  serializeJson(doc, output);
  notifyText(output);
}

void sendError(const String &command, const char *message) {
  StaticJsonDocument<192> doc;
  doc["protocol_version"] = PROTOCOL_VERSION;
  doc["type"] = "error";
  doc["device"] = DEVICE_NAME;
  doc["command"] = command;
  doc["message"] = message;
  String output;
  serializeJson(doc, output);
  notifyText(output);
}

void sendStatus() {
  StaticJsonDocument<384> doc;
  doc["protocol_version"] = PROTOCOL_VERSION;
  doc["type"] = "status";
  doc["device"] = DEVICE_NAME;
  doc["connection"] = bleConnected ? "connected" : "disconnected";
  doc["firmware_version"] = FIRMWARE_VERSION;
  doc["max30102"] = max30102Ok;
  doc["mpu6050"] = mpu6050Ok;
  doc["ble_connected"] = bleConnected;
  doc["uptime_ms"] = millis();
  doc["alert_active"] = alertActive;
  doc["alert_count"] = alertCount;
  doc["fall_threshold_g"] = fallThresholdG;
  doc["fall_jerk_g"] = fallJerkG;
  doc["button"] = !digitalRead(PIN_BUTTON);
  String output;
  serializeJson(doc, output);
  notifyText(output);
}

void sendSensor() {
  StaticJsonDocument<448> doc;
  doc["protocol_version"] = PROTOCOL_VERSION;
  doc["type"] = "sensor";
  doc["device"] = DEVICE_NAME;
  doc["timestamp"] = millis() / 1000;
  doc["heart_rate"] = heartRateValid ? heartRate : 0;
  doc["spo2"] = spo2Valid ? spo2 : 0.0f;
  doc["heart_rate_valid"] = heartRateValid;
  doc["spo2_valid"] = spo2Valid;
  doc["accel_x"] = accelX;
  doc["accel_y"] = accelY;
  doc["accel_z"] = accelZ;
  doc["gyro_x"] = gyroX;
  doc["gyro_y"] = gyroY;
  doc["gyro_z"] = gyroZ;
  doc["accel_magnitude"] = accelMagnitude;
  doc["motion"] = motion;
  doc["fall_detected"] = fallDetectedThisCycle;
  doc["max30102"] = max30102Ok;
  doc["mpu6050"] = mpu6050Ok;
  doc["valid"] = mpu6050Ok;
  String output;
  serializeJson(doc, output);
  notifyText(output);
  fallDetectedThisCycle = false;
}

void sendAlert(const char *event, const char *source, const char *message) {
  alertCount++;
  StaticJsonDocument<224> doc;
  doc["protocol_version"] = PROTOCOL_VERSION;
  doc["type"] = "alert";
  doc["device"] = DEVICE_NAME;
  doc["event"] = event;
  doc["source"] = source;
  doc["message"] = message;
  doc["timestamp"] = millis() / 1000;
  String output;
  serializeJson(doc, output);
  notifyText(output);
}

void clearAlert() {
  alertActive = false;
  digitalWrite(PIN_LED_RED, LOW);
  digitalWrite(PIN_MOTOR, LOW);
}

void raiseAlert(bool sos) {
  const uint32_t now = millis();
  if (sos) {
    if (lastSosMs != 0 && now - lastSosMs < SOS_COOLDOWN_MS) return;
    lastSosMs = now;
  } else {
    if (lastFallMs != 0 && now - lastFallMs < FALL_COOLDOWN_MS) return;
    lastFallMs = now;
  }
  if (!alertActive) {
    alertActive = true;
    digitalWrite(PIN_MOTOR, HIGH);
  }
  sendAlert(sos ? "SOS" : "POSSIBLE_FALL", sos ? "button" : "mpu6050",
            sos ? "SOS button pressed" : "Impact detected by motion sensor");
  if (sos) fallDetectedThisCycle = false;
}

void loadMotionConfig() {
  preferences.begin("eldercare", true);
  fallThresholdG = preferences.getFloat("fall_g", fallThresholdG);
  fallJerkG = preferences.getFloat("jerk_g", fallJerkG);
  preferences.end();
}

void saveMotionConfig() {
  preferences.begin("eldercare", false);
  preferences.putFloat("fall_g", fallThresholdG);
  preferences.putFloat("jerk_g", fallJerkG);
  preferences.end();
}

void handleCommand(const String &raw) {
  String command = raw;
  command.trim();
  if (command.length() == 0) return;

  String name = command;
  const int space = command.indexOf(' ');
  if (space > 0) name = command.substring(0, space);
  name.toUpperCase();

  if (name == "GET_STATUS") {
    sendStatus();
    sendAck(name, true);
  } else if (name == "GET_SENSOR_DATA") {
    sendSensor();
    sendAck(name, true);
  } else if (name == "TEST_LED_RED") {
    testRedUntil = millis() + 1500;
    sendAck(name, true);
  } else if (name == "TEST_LED_GREEN") {
    testGreenUntil = millis() + 1500;
    sendAck(name, true);
  } else if (name == "TEST_VIBRATION") {
    testMotorUntil = millis() + 600;
    sendAck(name, true);
  } else if (name == "STOP_ALERT" || name == "ACK_ALERT") {
    clearAlert();
    sendAck(name, true);
  } else if (name == "SET_MOTION_CONFIG") {
    StaticJsonDocument<192> doc;
    DeserializationError error =
        deserializeJson(doc, command.substring(space > 0 ? space + 1 : 0));
    if (error) {
      sendAck(name, false, "Invalid motion configuration JSON");
      return;
    }
    if (doc.containsKey("fall_threshold_g")) {
      fallThresholdG = doc["fall_threshold_g"].as<float>();
    }
    if (doc.containsKey("fall_jerk_g")) {
      fallJerkG = doc["fall_jerk_g"].as<float>();
    }
    if (fallThresholdG < 1.5f) fallThresholdG = 1.5f;
    if (fallThresholdG > 4.0f) fallThresholdG = 4.0f;
    if (fallJerkG < 0.5f) fallJerkG = 0.5f;
    if (fallJerkG > 6.0f) fallJerkG = 6.0f;
    saveMotionConfig();
    sendAck(name, true);
  } else {
    sendError(name, "Unsupported command");
  }
}

void writeMpuRegister(uint8_t reg, uint8_t value) {
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(reg);
  Wire.write(value);
  Wire.endTransmission();
}

bool readMpuRegisters(uint8_t reg, uint8_t *buffer, uint8_t length) {
  Wire.beginTransmission(MPU_ADDR);
  Wire.write(reg);
  if (Wire.endTransmission(false) != 0) return false;
  if (Wire.requestFrom((int)MPU_ADDR, (int)length) != length) return false;
  for (uint8_t i = 0; i < length; i++) {
    buffer[i] = Wire.read();
  }
  return true;
}

void initMpu6050() {
  Wire.begin(PIN_SDA, PIN_SCL);
  writeMpuRegister(0x6B, 0x80);
  delay(100);
  writeMpuRegister(0x6B, 0x00);
  writeMpuRegister(0x1A, 0x03);
  writeMpuRegister(0x1B, 0x08);
  writeMpuRegister(0x1C, 0x00);

  uint8_t probe = 0;
  mpu6050Ok = readMpuRegisters(0x75, &probe, 1) && probe == 0x68;
}

void updateMotionClassification() {
  const float deviation = fabsf(accelMagnitude - 1.0f);
  const float gyroMagnitude =
      sqrtf(gyroX * gyroX + gyroY * gyroY + gyroZ * gyroZ);

  if (deviation < 0.05f && gyroMagnitude < 15.0f) {
    motion = "STILL";
  } else if (deviation < 0.35f && gyroMagnitude < 120.0f) {
    motion = "MOVING";
  } else {
    motion = "ACTIVE";
  }
}

void readMpu6050() {
  if (!mpu6050Ok) return;

  uint8_t raw[14];
  if (!readMpuRegisters(0x3B, raw, 14)) {
    mpu6050Ok = false;
    motion = "UNAVAILABLE";
    return;
  }

  const int16_t ax = (int16_t)((raw[0] << 8) | raw[1]);
  const int16_t ay = (int16_t)((raw[2] << 8) | raw[3]);
  const int16_t az = (int16_t)((raw[4] << 8) | raw[5]);
  const int16_t gx = (int16_t)((raw[8] << 8) | raw[9]);
  const int16_t gy = (int16_t)((raw[10] << 8) | raw[11]);
  const int16_t gz = (int16_t)((raw[12] << 8) | raw[13]);

  accelX = ax / ACCEL_LSB_PER_G;
  accelY = ay / ACCEL_LSB_PER_G;
  accelZ = az / ACCEL_LSB_PER_G;
  gyroX = gx / GYRO_LSB_PER_DPS;
  gyroY = gy / GYRO_LSB_PER_DPS;
  gyroZ = gz / GYRO_LSB_PER_DPS;

  previousMagnitude = accelMagnitude;
  accelMagnitude = sqrtf(accelX * accelX + accelY * accelY + accelZ * accelZ);
  jerk = fabsf(accelMagnitude - previousMagnitude);

  updateMotionClassification();

  const uint32_t now = millis();
  if (alertActive) {
    fallArmed = false;
    return;
  }

  const bool impact = accelMagnitude > fallThresholdG && jerk > fallJerkG;
  if (impact && fallArmed) {
    fallArmed = false;
    fallDetectedThisCycle = true;
    raiseAlert(false);
  } else if (!fallArmed) {
    if (fabsf(accelMagnitude - 1.0f) < 0.2f) {
      if (stableSinceMs == 0) {
        stableSinceMs = now;
      } else if (now - stableSinceMs > 3000) {
        fallArmed = true;
        stableSinceMs = 0;
      }
    } else {
      stableSinceMs = 0;
    }
  }
}

void initMax30102() {
  if (!maxSensor.begin(Wire, I2C_SPEED_FAST)) {
    max30102Ok = false;
    return;
  }
  maxSensor.setup(60, 4, 2, 100, 411, 4096);
  maxSensor.setPulseAmplitudeRed(0x24);
  maxSensor.setPulseAmplitudeIR(0x24);
  max30102Ok = true;
}

void updateHeartRate(long irValue) {
  if (checkForBeat(irValue) == true) {
    const long now = millis();
    const long delta = now - lastBeatMs;
    lastBeatMs = now;
    if (delta > 250 && delta < 2500) {
      const float bpm = 60000.0f / (float)delta;
      if (bpm > 30.0f && bpm < 220.0f) {
        rates[rateSpot++] = (byte)(bpm + 0.5f);
        if (rateSpot >= 8) rateSpot = 0;
        if (rateCount < 8) rateCount++;

        uint16_t total = 0;
        for (byte i = 0; i < rateCount; i++) total += rates[i];
        heartRate = total / rateCount;
        heartRateValid = rateCount >= 4;
      }
    }
  }
  if (heartRateValid && millis() - lastBeatMs > 5000) {
    heartRateValid = false;
  }
}

void readMax30102() {
  if (!max30102Ok) return;

  uint8_t samples = 0;
  while (maxSensor.available() && samples < 24) {
    const long irValue = maxSensor.getFIFOIR();
    const long redValue = maxSensor.getFIFORed();
    maxSensor.nextSample();
    samples++;

    updateHeartRate(irValue);

    irBuffer[spo2Index] = (uint32_t)irValue;
    redBuffer[spo2Index] = (uint32_t)redValue;
    spo2Index++;

    if (spo2Index >= 100) {
      int32_t calculatedHeartRate = 0;
      int32_t calculatedSpo2 = 0;
      int8_t heartRateFlag = 0;
      int8_t spo2Flag = 0;
      maxim_heart_rate_and_oxygen_saturation(
          irBuffer, 100, redBuffer, &calculatedSpo2, &spo2Flag,
          &calculatedHeartRate, &heartRateFlag);

      if (spo2Flag && calculatedSpo2 >= 70 && calculatedSpo2 <= 100) {
        spo2 = (float)calculatedSpo2;
        spo2Valid = true;
      } else if (spo2Flag) {
        spo2Valid = false;
      }
      if (!heartRateValid && heartRateFlag && calculatedHeartRate > 30 &&
          calculatedHeartRate < 220) {
        heartRate = calculatedHeartRate;
        heartRateValid = true;
      }

      for (uint8_t i = 0; i < 50; i++) {
        irBuffer[i] = irBuffer[i + 50];
        redBuffer[i] = redBuffer[i + 50];
      }
      spo2Index = 50;
    }
  }
}

void serviceButton() {
  const bool reading = digitalRead(PIN_BUTTON) == LOW;
  const uint32_t now = millis();
  if (reading != buttonReading) {
    buttonReading = reading;
    buttonChangedMs = now;
  }
  if (now - buttonChangedMs >= BUTTON_DEBOUNCE_MS && reading != buttonState) {
    buttonState = reading;
    if (buttonState) {
      raiseAlert(true);
    }
  }
}

void serviceIndicators() {
  const uint32_t now = millis();
  const bool greenOverride = (int32_t)(testGreenUntil - now) > 0;
  const bool redOverride = (int32_t)(testRedUntil - now) > 0;
  const bool motorOverride = (int32_t)(testMotorUntil - now) > 0;

  digitalWrite(PIN_LED_GREEN, (bleConnected || greenOverride) ? HIGH : LOW);

  if (alertActive) {
    digitalWrite(PIN_LED_RED, ((now / 250) % 2 == 0) ? HIGH : LOW);
    digitalWrite(PIN_MOTOR, HIGH);
  } else {
    digitalWrite(PIN_LED_RED, redOverride ? HIGH : LOW);
    digitalWrite(PIN_MOTOR, motorOverride ? HIGH : LOW);
  }
}

void setupBle() {
  BLEDevice::init(DEVICE_NAME);
  bleServer = BLEDevice::createServer();
  bleServer->setCallbacks(new ServerCallbacks());

  BLEService *service = bleServer->createService(SERVICE_UUID);
  txCharacteristic = service->createCharacteristic(
      TX_UUID, BLECharacteristic::PROPERTY_NOTIFY);
  txCharacteristic->addDescriptor(new BLE2902());

  rxCharacteristic = service->createCharacteristic(
      RX_UUID, BLECharacteristic::PROPERTY_WRITE |
                   BLECharacteristic::PROPERTY_WRITE_NR);
  rxCharacteristic->setCallbacks(new RxCallbacks());

  service->start();

  BLEAdvertising *advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(SERVICE_UUID);
  advertising->setScanResponse(true);
  advertising->setMinPreferred(0x06);
  BLEDevice::startAdvertising();
}

void setup() {
  Serial.begin(115200);
  delay(200);
  Serial.println();
  Serial.println("ElderCare One starting");

  pinMode(PIN_LED_RED, OUTPUT);
  pinMode(PIN_LED_GREEN, OUTPUT);
  pinMode(PIN_MOTOR, OUTPUT);
  pinMode(PIN_BUTTON, INPUT_PULLUP);
  digitalWrite(PIN_LED_RED, LOW);
  digitalWrite(PIN_LED_GREEN, LOW);
  digitalWrite(PIN_MOTOR, LOW);

  loadMotionConfig();

  Wire.begin(PIN_SDA, PIN_SCL);
  initMax30102();
  initMpu6050();

  setupBle();
  lastBeatMs = millis();
  lastSensorMs = millis();
  lastStatusMs = millis();
  lastMpuMs = millis();

  Serial.printf("MAX30102: %s\n", max30102Ok ? "ready" : "NOT FOUND");
  Serial.printf("MPU6050: %s\n", mpu6050Ok ? "ready" : "NOT FOUND");
  Serial.println("BLE advertising as ELDERCARE_ONE");
}

void loop() {
  const uint32_t now = millis();

  serviceButton();

  if (now - lastMpuMs >= MPU_INTERVAL_MS) {
    lastMpuMs = now;
    readMpu6050();
  }

  readMax30102();

  if (now - lastSensorMs >= SENSOR_INTERVAL_MS) {
    lastSensorMs = now;
    sendSensor();
  }

  if (now - lastStatusMs >= STATUS_INTERVAL_MS) {
    lastStatusMs = now;
    sendStatus();
  }

  serviceIndicators();
  delay(2);
}
