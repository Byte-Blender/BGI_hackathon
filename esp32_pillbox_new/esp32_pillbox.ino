/*
  ============================================================
  ESP32 Smart Pillbox - MediAdhere (integrated firmware)
  ============================================================

  Hardware : MPU6050 (lid tilt), 6 compartment LEDs, 6 push buttons, buzzer
  Cloud    : Firestore REST API (medicines, status, history, heartbeat)

  Flow
  ----
  1. Medicines are synced from Firestore (merged, so running alerts survive).
  2. At a scheduled time the compartment LED blinks and the buzzer sounds.
  3. The dose is resolved by whichever happens first:
       - compartment button pressed          -> "taken"
       - lid tilted past +/-ANGLE_THRESHOLD  -> "taken" (only if exactly ONE
                                                alert is active, otherwise
                                                use the compartment buttons)
       - marked "taken" in the Flutter app   -> alert cleared
       - AUTO_NOT_TAKEN_MINUTES elapsed      -> "not taken"
  4. Status + a medicine_history entry are sent to Firestore. If WiFi is down
     the writes are queued and retried automatically.
  5. A heartbeat is written to users/{uid}/devices/{DEVICE_ID} every minute.
*/

#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <time.h>

#include <Wire.h>
#include <Adafruit_MPU6050.h>
#include <Adafruit_Sensor.h>
#include <math.h>

#include "config.h"
#include "firestore_client.h"

// ============================================================
// Constants and pin tables
// ============================================================

static const int NUM_COMPARTMENTS = 6;
static const int MAX_SLOTS_PER_MEDICINE = 8;
static const int HISTORY_QUEUE_SIZE = 16;
static const unsigned long BUTTON_DEBOUNCE_MS = 40;
static const unsigned long MPU_SAMPLE_INTERVAL_MS = 50;

static const uint8_t LED_PINS[NUM_COMPARTMENTS] = {
  COMPARTMENT_1_LED_PIN, COMPARTMENT_2_LED_PIN, COMPARTMENT_3_LED_PIN,
  COMPARTMENT_4_LED_PIN, COMPARTMENT_5_LED_PIN, COMPARTMENT_6_LED_PIN
};

static const uint8_t BUTTON_PINS[NUM_COMPARTMENTS] = {
  COMPARTMENT_1_BUTTON_PIN, COMPARTMENT_2_BUTTON_PIN, COMPARTMENT_3_BUTTON_PIN,
  COMPARTMENT_4_BUTTON_PIN, COMPARTMENT_5_BUTTON_PIN, COMPARTMENT_6_BUTTON_PIN
};

// ===== MPU6050 calibration offsets =====
float ax_offset = -0.30;
float ay_offset = -0.20;
float az_offset = -1.40;

// ============================================================
// Data structures
// ============================================================

struct MedicineSchedule {
  int id;
  char name[32];
  char dosage[24];
  int compartment;              // 1..6

  int slotCount;
  int slotMinutes[MAX_SLOTS_PER_MEDICINE];
  int firedDayKey[MAX_SLOTS_PER_MEDICINE];

  char takenStatus[16];
  bool seen;                    // used while merging a cloud sync

  // live alert state
  bool activeAlert;
  int activeSlotMinute;
  unsigned long alertStartMs;
  time_t scheduledEpoch;

  // queued status write
  bool pendingStatus;
  char pendingStatusValue[16];
};

struct HistoryEntry {
  bool used;
  int medicineId;
  char name[32];
  char dosage[24];
  char status[16];
  char source[12];
  time_t actionEpoch;
  time_t scheduledEpoch;
};

struct ButtonState {
  bool lastRead;
  bool stable;
  unsigned long changedMs;
};

// ============================================================
// Globals
// ============================================================

Adafruit_MPU6050 mpu;
bool mpuOk = false;

FirestoreClient firestoreClient(
  FIREBASE_API_KEY,
  FIREBASE_PROJECT_ID,
  USER_ID,
  DEVICE_ID
);

MedicineSchedule schedules[MAX_MEDICINES];
int medicineCount = 0;

HistoryEntry historyQueue[HISTORY_QUEUE_SIZE];
ButtonState buttons[NUM_COMPARTMENTS];

// MPU tilt state
bool lidOpen = false;
int tiltCount = 0;
float lastPitch = 0, lastRoll = 0;

// timers
unsigned long lastSyncMs = 0;
unsigned long lastScheduleMs = 0;
unsigned long lastMpuMs = 0;
unsigned long lastHeartbeatMs = 0;
unsigned long lastFlushMs = 0;
unsigned long flushBackoffMs = 250;
unsigned long lastWifiAttemptMs = 0;
unsigned long lastAngleLogMs = 0;
bool wifiWasDown = false;

// ============================================================
// Forward declarations
// ============================================================

void connectToWiFi();
void ensureWiFi(unsigned long now);
void syncClockWithNtp();
void initHardware();
void selfTest();

bool syncMedicinesFromCloud();
bool parseTimeTokenToMinute(const String& token, int* minuteOfDay);
void parseTimesIntoSchedule(const char* times, MedicineSchedule& target);
void printScheduleSummary();

void applySchedule();
void triggerAlert(MedicineSchedule& item, int slotMinute, int nowMinute, int nowSecond);
void resolveDose(MedicineSchedule& item, const char* status, const char* source);
void applyAlertTimeouts();
int  activeAlertCount();

void readButtons(unsigned long now);
void onButtonPressed(int compartment);
void checkMpuAngle(unsigned long now);
void onLidOpened();

void updateIndicators(unsigned long now);
void beepBlocking(int count, int onMs, int offMs);

void queueHistory(const MedicineSchedule& item, const char* status, const char* source);
void flushPendingWrites(unsigned long now);
void sendHeartbeatIfDue(unsigned long now);

// ============================================================
// Small helpers
// ============================================================

static void copyStr(char* dst, size_t n, const char* src) {
  if (!src) src = "";
  strncpy(dst, src, n - 1);
  dst[n - 1] = '\0';
}

static void setLed(int index, bool on) {
  digitalWrite(LED_PINS[index], (LED_ACTIVE_HIGH ? on : !on) ? HIGH : LOW);
}

static void setBuzzer(bool on) {
  digitalWrite(BUZZER_PIN, (BUZZER_ACTIVE_HIGH ? on : !on) ? HIGH : LOW);
}

static bool buttonIsPressed(int index) {
  int level = digitalRead(BUTTON_PINS[index]);
  return BUTTON_ACTIVE_LOW ? (level == LOW) : (level == HIGH);
}

static bool timeIsValid(const struct tm& t) {
  return t.tm_year >= 124;  // 2024 or later = NTP has synced
}

// ============================================================
// SETUP
// ============================================================

void setup() {
  Serial.begin(115200);
  delay(1000);

  Serial.println();
  Serial.println("====================================");
  Serial.println(" MediAdhere Smart Pillbox (MPU+LED+BTN)");
  Serial.println("====================================");

  initHardware();
  selfTest();

  connectToWiFi();
  syncClockWithNtp();

  // ----- MPU6050 -----
  Wire.begin(MPU_SDA_PIN, MPU_SCL_PIN);
  if (mpu.begin()) {
    mpu.setAccelerometerRange(MPU6050_RANGE_8_G);
    mpu.setFilterBandwidth(MPU6050_BAND_21_HZ);
    mpuOk = true;
    Serial.println("MPU6050 ready");
  } else {
    mpuOk = false;
    Serial.println("MPU6050 NOT found - lid detection disabled, buttons still work");
  }

  // ----- Firestore -----
  if (firestoreClient.init()) {
    Serial.println("Firestore client ready");
  } else {
    Serial.println("Failed to initialize Firestore client");
  }

  syncMedicinesFromCloud();
  printScheduleSummary();

  lastSyncMs = millis();
  lastHeartbeatMs = millis() - HEARTBEAT_INTERVAL_MS;  // send one soon
}

// ============================================================
// LOOP
// ============================================================

void loop() {
  unsigned long now = millis();

  ensureWiFi(now);
  readButtons(now);

  if (now - lastMpuMs >= MPU_SAMPLE_INTERVAL_MS) {
    lastMpuMs = now;
    checkMpuAngle(now);
  }

  if (now - lastScheduleMs >= 1000) {
    lastScheduleMs = now;
    applySchedule();
    applyAlertTimeouts();
  }

  updateIndicators(now);

  // Cloud -> device sync (faster while an alert is waiting for the app)
  unsigned long syncInterval =
    (activeAlertCount() > 0) ? STATUS_POLL_INTERVAL_MS : CLOUD_SYNC_INTERVAL_MS;

  if (WiFi.status() == WL_CONNECTED && now - lastSyncMs >= syncInterval) {
    lastSyncMs = now;
    syncMedicinesFromCloud();
  }

  // Device -> cloud
  flushPendingWrites(now);
  sendHeartbeatIfDue(now);

  delay(2);
}

// ============================================================
// HARDWARE INIT
// ============================================================

void initHardware() {
  for (int i = 0; i < NUM_COMPARTMENTS; i++) {
    pinMode(LED_PINS[i], OUTPUT);
    setLed(i, false);

    pinMode(BUTTON_PINS[i], BUTTON_ACTIVE_LOW ? INPUT_PULLUP : INPUT_PULLDOWN);
    bool p = buttonIsPressed(i);
    buttons[i].lastRead = p;
    buttons[i].stable = p;
    buttons[i].changedMs = 0;
  }

  pinMode(BUZZER_PIN, OUTPUT);
  setBuzzer(false);
}

// Quick power-on check: each LED lights in turn, then one beep.
void selfTest() {
  for (int i = 0; i < NUM_COMPARTMENTS; i++) {
    setLed(i, true);
    delay(120);
    setLed(i, false);
  }
  beepBlocking(1, 100, 0);
}

// ============================================================
// WIFI / NTP
// ============================================================

void connectToWiFi() {
  Serial.print("Connecting WiFi: ");
  Serial.println(WIFI_SSID);

  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  int attempts = 0;
  while (WiFi.status() != WL_CONNECTED && attempts < 40) {
    delay(500);
    Serial.print(".");
    attempts++;
  }
  Serial.println();

  if (WiFi.status() == WL_CONNECTED) {
    Serial.print("Connected. IP: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("WiFi connection failed - running offline, will retry");
  }
}

// Non-blocking reconnect so buttons/LEDs/alerts keep working offline.
void ensureWiFi(unsigned long now) {
  if (WiFi.status() == WL_CONNECTED) {
    if (wifiWasDown) {
      Serial.println("WiFi reconnected");
      wifiWasDown = false;
    }
    return;
  }

  if (!wifiWasDown) {
    Serial.println("WiFi lost - running from cached schedule");
    wifiWasDown = true;
  }

  if (now - lastWifiAttemptMs >= 10000) {
    lastWifiAttemptMs = now;
    WiFi.disconnect();
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  }
}

void syncClockWithNtp() {
  configTime(GMT_OFFSET_SECONDS, DAYLIGHT_OFFSET_SECONDS, NTP_SERVER_1, NTP_SERVER_2);

  struct tm timeInfo;
  if (getLocalTime(&timeInfo, 10000)) {
    Serial.printf("Time synced: %02d:%02d:%02d\n",
                  timeInfo.tm_hour, timeInfo.tm_min, timeInfo.tm_sec);
  } else {
    Serial.println("NTP sync failed - alerts are paused until time is available");
  }
}

// ============================================================
// BUTTONS
// ============================================================

void readButtons(unsigned long now) {
  for (int i = 0; i < NUM_COMPARTMENTS; i++) {
    bool pressed = buttonIsPressed(i);

    if (pressed != buttons[i].lastRead) {
      buttons[i].lastRead = pressed;
      buttons[i].changedMs = now;
    }

    if ((now - buttons[i].changedMs) >= BUTTON_DEBOUNCE_MS &&
        pressed != buttons[i].stable) {
      buttons[i].stable = pressed;
      if (pressed) {
        onButtonPressed(i + 1);
      }
    }
  }
}

void onButtonPressed(int compartment) {
  int resolved = 0;

  for (int i = 0; i < medicineCount; i++) {
    MedicineSchedule& item = schedules[i];
    if (item.activeAlert && item.compartment == compartment) {
      Serial.printf("Button %d -> medicine %d (%s)\n", compartment, item.id, item.name);
      resolveDose(item, "taken", "button");
      resolved++;
    }
  }

  if (resolved == 0) {
    Serial.printf("Button %d pressed (no active alert in this compartment)\n", compartment);
  }
}

// ============================================================
// MPU6050 LID DETECTION
// ============================================================

void checkMpuAngle(unsigned long now) {
  if (!mpuOk) return;

  sensors_event_t a, g, temp;
  mpu.getEvent(&a, &g, &temp);

  float Ax = a.acceleration.x - ax_offset;
  float Ay = a.acceleration.y - ay_offset;
  float Az = a.acceleration.z - az_offset;

  float pitch = atan(Ay / sqrt(Ax * Ax + Az * Az)) * 180 / PI;
  float roll  = atan(-Ax / sqrt(Ay * Ay + Az * Az)) * 180 / PI;
  lastPitch = pitch;
  lastRoll = roll;

#if DEBUG_ANGLES
  if (now - lastAngleLogMs >= 1000) {
    lastAngleLogMs = now;
    Serial.printf("Pitch: %.1f  Roll: %.1f\n", pitch, roll);
  }
#endif

  bool over  = fabs(pitch) > ANGLE_THRESHOLD || fabs(roll) > ANGLE_THRESHOLD;
  bool inside = fabs(pitch) < ANGLE_RELEASE  && fabs(roll) < ANGLE_RELEASE;

  if (!lidOpen) {
    if (over) {
      tiltCount++;
      if (tiltCount >= TILT_CONFIRM_SAMPLES) {
        lidOpen = true;
        onLidOpened();
      }
    } else {
      tiltCount = 0;
    }
  } else if (inside) {
    lidOpen = false;
    tiltCount = 0;
    Serial.println("Lid closed / level again");
  }
}

void onLidOpened() {
  int active = activeAlertCount();
  Serial.printf("Lid opened (pitch %.1f, roll %.1f), active alerts: %d\n",
                lastPitch, lastRoll, active);

  if (active == 1) {
    for (int i = 0; i < medicineCount; i++) {
      if (schedules[i].activeAlert) {
        resolveDose(schedules[i], "taken", "lid");
        break;
      }
    }
  } else if (active > 1) {
    Serial.println("Several medicines due - press each compartment button to confirm");
    beepBlocking(2, 80, 80);
  }
}

// ============================================================
// FIRESTORE SYNC (merge, never wipes running alerts)
// ============================================================

bool syncMedicinesFromCloud() {
  Serial.println("Fetching medicines...");

  String response = firestoreClient.getMedicines();
  if (response.length() == 0) {
    Serial.println("Sync failed - keeping cached schedule");
    return false;
  }

  // Keep only the fields we use to save RAM
  StaticJsonDocument<512> filter;
  filter["documents"][0]["fields"]["id"] = true;
  filter["documents"][0]["fields"]["name"] = true;
  filter["documents"][0]["fields"]["dosage"] = true;
  filter["documents"][0]["fields"]["compartmentNumber"] = true;
  filter["documents"][0]["fields"]["times"] = true;
  filter["documents"][0]["fields"]["takenStatus"] = true;
  filter["documents"][0]["fields"]["linkedDeviceId"] = true;

  DynamicJsonDocument doc(24576);
  DeserializationError error =
    deserializeJson(doc, response, DeserializationOption::Filter(filter));

  if (error) {
    Serial.print("JSON error: ");
    Serial.println(error.c_str());
    return false;
  }

  for (int i = 0; i < medicineCount; i++) {
    schedules[i].seen = false;
  }

  JsonArray documents = doc["documents"].as<JsonArray>();

  for (JsonObject docItem : documents) {
    JsonObject fields = docItem["fields"].as<JsonObject>();
    if (fields.isNull()) continue;

    // Only take medicines linked to this device (or with no link set)
    const char* linked = fields["linkedDeviceId"]["stringValue"].as<const char*>();
    if (linked && linked[0] && strcmp(linked, DEVICE_ID) != 0) continue;

    int id = fields["id"]["integerValue"].as<int>();

    int idx = -1;
    for (int j = 0; j < medicineCount; j++) {
      if (schedules[j].id == id) { idx = j; break; }
    }

    if (idx < 0) {
      if (medicineCount >= MAX_MEDICINES) continue;
      idx = medicineCount++;
      MedicineSchedule& fresh = schedules[idx];
      memset(&fresh, 0, sizeof(fresh));
      fresh.id = id;
      fresh.activeSlotMinute = -1;
      for (int k = 0; k < MAX_SLOTS_PER_MEDICINE; k++) fresh.firedDayKey[k] = -1;
    }

    MedicineSchedule& item = schedules[idx];
    item.seen = true;

    copyStr(item.name, sizeof(item.name), fields["name"]["stringValue"].as<const char*>());
    copyStr(item.dosage, sizeof(item.dosage), fields["dosage"]["stringValue"].as<const char*>());
    item.compartment = fields["compartmentNumber"]["integerValue"].as<int>();

    // Don't let an old cloud value overwrite a status we haven't uploaded yet
    if (!item.pendingStatus) {
      copyStr(item.takenStatus, sizeof(item.takenStatus),
              fields["takenStatus"]["stringValue"].as<const char*>());
    }

    // Marked "taken" from the app while our alert was running
    if (item.activeAlert && strcmp(item.takenStatus, "taken") == 0) {
      Serial.printf("Taken in app -> %d (%s)\n", item.id, item.name);
      item.activeAlert = false;
      item.activeSlotMinute = -1;
    }

    // Re-parse times but remember which slots already fired today
    int oldMinutes[MAX_SLOTS_PER_MEDICINE];
    int oldFired[MAX_SLOTS_PER_MEDICINE];
    int oldCount = item.slotCount;
    memcpy(oldMinutes, item.slotMinutes, sizeof(oldMinutes));
    memcpy(oldFired, item.firedDayKey, sizeof(oldFired));

    parseTimesIntoSchedule(fields["times"]["stringValue"].as<const char*>(), item);

    for (int s = 0; s < item.slotCount; s++) {
      for (int o = 0; o < oldCount; o++) {
        if (oldMinutes[o] == item.slotMinutes[s]) {
          item.firedDayKey[s] = oldFired[o];
        }
      }
    }
  }

  // Drop medicines deleted in the app
  int w = 0;
  for (int r = 0; r < medicineCount; r++) {
    if (schedules[r].seen) {
      if (w != r) schedules[w] = schedules[r];
      w++;
    } else {
      Serial.printf("Removed medicine %d (deleted or unlinked)\n", schedules[r].id);
    }
  }
  medicineCount = w;

  Serial.printf("Medicines loaded: %d\n", medicineCount);
  return true;
}

// ============================================================
// TIME PARSING ("8:00 AM, 2:30 PM, 21:00")
// ============================================================

bool parseTimeTokenToMinute(const String& rawToken, int* minuteOfDay) {
  String token = rawToken;
  token.trim();
  token.toUpperCase();

  int colon = token.indexOf(':');
  if (colon <= 0) return false;

  String hourPart = token.substring(0, colon);
  String minuteTail = token.substring(colon + 1);

  bool hasAm = minuteTail.endsWith("AM");
  bool hasPm = minuteTail.endsWith("PM");

  int hour = hourPart.toInt();
  int minute = 0;

  if (hasAm || hasPm) {
    minute = minuteTail.substring(0, minuteTail.length() - 2).toInt();
    if (hasAm && hour == 12) hour = 0;
    if (hasPm && hour != 12) hour += 12;
  } else {
    minute = minuteTail.toInt();
  }

  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return false;

  *minuteOfDay = hour * 60 + minute;
  return true;
}

void parseTimesIntoSchedule(const char* times, MedicineSchedule& target) {
  String pending = times ? String(times) : String("");

  target.slotCount = 0;
  for (int k = 0; k < MAX_SLOTS_PER_MEDICINE; k++) target.firedDayKey[k] = -1;

  while (pending.length() > 0 && target.slotCount < MAX_SLOTS_PER_MEDICINE) {
    int commaIndex = pending.indexOf(',');
    String token;

    if (commaIndex == -1) {
      token = pending;
      pending = "";
    } else {
      token = pending.substring(0, commaIndex);
      pending = pending.substring(commaIndex + 1);
    }

    int minuteOfDay = -1;
    if (parseTimeTokenToMinute(token, &minuteOfDay)) {
      target.slotMinutes[target.slotCount++] = minuteOfDay;
    }
  }
}

// ============================================================
// SCHEDULER / ALERT STATE
// ============================================================

void applySchedule() {
  struct tm timeInfo;
  if (!getLocalTime(&timeInfo, 50)) return;
  if (!timeIsValid(timeInfo)) return;

  int nowMinute = timeInfo.tm_hour * 60 + timeInfo.tm_min;
  int dayKey = timeInfo.tm_year * 1000 + timeInfo.tm_yday;

  for (int i = 0; i < medicineCount; i++) {
    MedicineSchedule& item = schedules[i];

    for (int s = 0; s < item.slotCount; s++) {
      int delta = nowMinute - item.slotMinutes[s];

      if (delta >= 0 && delta <= 1 && item.firedDayKey[s] != dayKey) {
        item.firedDayKey[s] = dayKey;
        triggerAlert(item, item.slotMinutes[s], nowMinute, timeInfo.tm_sec);
      }
    }
  }
}

void triggerAlert(MedicineSchedule& item, int slotMinute, int nowMinute, int nowSecond) {
  item.activeAlert = true;
  item.activeSlotMinute = slotMinute;
  item.alertStartMs = millis();
  item.scheduledEpoch = time(nullptr) - (time_t)(nowMinute - slotMinute) * 60 - nowSecond;

  Serial.printf("ALERT -> Medicine %d (%s) compartment %d\n",
                item.id, item.name, item.compartment);

  // A leftover "taken" from the previous dose would cancel this alert,
  // so reset it to "not taken" locally and in the cloud.
  if (strcmp(item.takenStatus, "taken") == 0) {
    copyStr(item.takenStatus, sizeof(item.takenStatus), "not taken");
    copyStr(item.pendingStatusValue, sizeof(item.pendingStatusValue), "not taken");
    item.pendingStatus = true;
  }
}

// Ends an alert, records the outcome locally, queues cloud writes.
void resolveDose(MedicineSchedule& item, const char* status, const char* source) {
  copyStr(item.takenStatus, sizeof(item.takenStatus), status);
  copyStr(item.pendingStatusValue, sizeof(item.pendingStatusValue), status);
  item.pendingStatus = true;

  queueHistory(item, status, source);

  item.activeAlert = false;
  item.activeSlotMinute = -1;

  Serial.printf("Medicine %d (%s) -> %s [%s]\n", item.id, item.name, status, source);

  if (strcmp(status, "taken") == 0) {
    beepBlocking(2, 80, 80);   // confirmation
  }
}

void applyAlertTimeouts() {
  unsigned long timeoutMs = (unsigned long)AUTO_NOT_TAKEN_MINUTES * 60UL * 1000UL;
  unsigned long now = millis();

  for (int i = 0; i < medicineCount; i++) {
    MedicineSchedule& item = schedules[i];
    if (!item.activeAlert) continue;

    if (now - item.alertStartMs >= timeoutMs) {
      Serial.printf("Timeout -> Medicine %d\n", item.id);
      resolveDose(item, "not taken", "timeout");
    }
  }
}

int activeAlertCount() {
  int n = 0;
  for (int i = 0; i < medicineCount; i++) {
    if (schedules[i].activeAlert) n++;
  }
  return n;
}

// ============================================================
// LED + BUZZER OUTPUT (derived from alert state every loop)
// ============================================================

void updateIndicators(unsigned long now) {
  bool ledOn[NUM_COMPARTMENTS] = { false };
  bool buzz = false;

  bool blinkPhase = ((now / 500) % 2) == 0;
  unsigned long ledWindowMs = (unsigned long)ALERT_WINDOW_MINUTES * 60UL * 1000UL;
  unsigned long buzzWindowMs = (unsigned long)BUZZER_MAX_SECONDS * 1000UL;

  for (int i = 0; i < medicineCount; i++) {
    MedicineSchedule& item = schedules[i];
    if (!item.activeAlert) continue;

    unsigned long elapsed = now - item.alertStartMs;

    if (item.compartment >= 1 && item.compartment <= NUM_COMPARTMENTS &&
        elapsed < ledWindowMs && blinkPhase) {
      ledOn[item.compartment - 1] = true;
    }

    if (elapsed < buzzWindowMs) buzz = true;
  }

  for (int c = 0; c < NUM_COMPARTMENTS; c++) {
    setLed(c, ledOn[c]);
  }

  // 200 ms beep every 2 s
  setBuzzer(buzz && (now % 2000) < 200);
}

void beepBlocking(int count, int onMs, int offMs) {
  for (int i = 0; i < count; i++) {
    setBuzzer(true);
    delay(onMs);
    setBuzzer(false);
    if (offMs > 0) delay(offMs);
  }
}

// ============================================================
// CLOUD WRITES (queued, retried when WiFi returns)
// ============================================================

void queueHistory(const MedicineSchedule& item, const char* status, const char* source) {
  int slot = -1;
  for (int i = 0; i < HISTORY_QUEUE_SIZE; i++) {
    if (!historyQueue[i].used) { slot = i; break; }
  }
  if (slot < 0) {
    Serial.println("History queue full - dropping oldest entry");
    slot = 0;
  }

  HistoryEntry& h = historyQueue[slot];
  h.used = true;
  h.medicineId = item.id;
  copyStr(h.name, sizeof(h.name), item.name);
  copyStr(h.dosage, sizeof(h.dosage), item.dosage);
  copyStr(h.status, sizeof(h.status), status);
  copyStr(h.source, sizeof(h.source), source);
  h.actionEpoch = time(nullptr);
  h.scheduledEpoch = item.scheduledEpoch ? item.scheduledEpoch : h.actionEpoch;
}

// Sends at most ONE request per call so the loop stays responsive.
void flushPendingWrites(unsigned long now) {
  if (WiFi.status() != WL_CONNECTED) return;
  if (now - lastFlushMs < flushBackoffMs) return;

  // 1) medicine status first, so the app updates quickly
  for (int i = 0; i < medicineCount; i++) {
    MedicineSchedule& item = schedules[i];
    if (!item.pendingStatus) continue;

    lastFlushMs = now;
    if (firestoreClient.updateMedicineStatus(item.id, item.pendingStatusValue)) {
      item.pendingStatus = false;
      flushBackoffMs = 250;
    } else {
      flushBackoffMs = 10000;
    }
    return;
  }

  // 2) history entries
  for (int i = 0; i < HISTORY_QUEUE_SIZE; i++) {
    HistoryEntry& h = historyQueue[i];
    if (!h.used) continue;

    lastFlushMs = now;
    bool ok = firestoreClient.createHistoryEntry(
      h.medicineId, h.name, h.dosage, h.status, h.source,
      FirestoreClient::isoFromEpoch(h.scheduledEpoch),
      FirestoreClient::isoFromEpoch(h.actionEpoch));

    if (ok) {
      h.used = false;
      flushBackoffMs = 250;
    } else {
      flushBackoffMs = 10000;
    }
    return;
  }
}

void sendHeartbeatIfDue(unsigned long now) {
#if ENABLE_HEARTBEAT
  if (WiFi.status() != WL_CONNECTED) return;
  if (now - lastHeartbeatMs < HEARTBEAT_INTERVAL_MS) return;
  lastHeartbeatMs = now;

  firestoreClient.sendHeartbeat(
    WiFi.localIP().toString(),
    WiFi.RSSI(),
    medicineCount,
    mpuOk,
    activeAlertCount());
#endif
}

// ============================================================
// SERIAL SUMMARY
// ============================================================

void printScheduleSummary() {
  Serial.println("---- Schedule ----");

  for (int i = 0; i < medicineCount; i++) {
    MedicineSchedule& item = schedules[i];

    Serial.printf("[%d] %s %s | compartment %d | %s | ",
                  item.id, item.name, item.dosage, item.compartment, item.takenStatus);

    for (int s = 0; s < item.slotCount; s++) {
      Serial.printf("%02d:%02d ", item.slotMinutes[s] / 60, item.slotMinutes[s] % 60);
    }
    Serial.println();
  }

  Serial.println("------------------");
}
