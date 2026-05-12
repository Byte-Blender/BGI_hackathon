/*
  ESP32 Smart Pillbox with MPU6050
  --------------------------------
  Features:
  - Fetch medicines from Firestore
  - Trigger medicine alert at scheduled time
  - Detect pillbox opening using MPU6050 angle
  - Mark medicine as "taken" automatically
    if pitch OR roll exceeds ±30°

  LED + Push buttons removed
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

#define ANGLE_THRESHOLD 30

// ===== MPU6050 =====
Adafruit_MPU6050 mpu;

// ===== Calibration Offsets =====
float ax_offset = -0.30;
float ay_offset = -0.20;
float az_offset = -1.40;

float gx_offset = -0.03;
float gy_offset = 0.02;
float gz_offset = 0.03;

static const int MAX_MEDICINES = 20;
static const int MAX_SLOTS_PER_MEDICINE = 8;

struct MedicineSchedule {
  int id;
  char name[32];
  int compartment;

  int slotCount;
  int slotMinutes[MAX_SLOTS_PER_MEDICINE];

  char takenStatus[16];
  char lastSyncedAt[40];

  int firedDayKey[MAX_SLOTS_PER_MEDICINE];

  bool activeAlert;
  int activeSlot;

  unsigned long activeAlertStartMs;

  char alertStartLastSyncedAt[40];
};

FirestoreClient firestoreClient(
  FIREBASE_API_KEY,
  FIREBASE_PROJECT_ID,
  USER_ID,
  DEVICE_ID
);

MedicineSchedule schedules[MAX_MEDICINES];
int medicineCount = 0;

unsigned long lastSyncTimeMs = 0;
unsigned long lastScheduleCheckMs = 0;
int lastPrintedMinute = -1;

// ===== Function Declarations =====

void connectToWiFi();
void syncClockWithNtp();

void syncMedicinesFromCloud();

bool parseTimeTokenToMinute(const String& token, int* minuteOfDay);

void parseTimesIntoSchedule(
  const String& times,
  MedicineSchedule& target
);

void applySchedule();

void printScheduleSummary();

void triggerAlert(MedicineSchedule& item, int slotIndex);

void deactivateAlert(MedicineSchedule& item);

void applyAppDrivenState();

void applyAlertTimeouts();

void checkMpuAngle();


// =======================================================
// SETUP
// =======================================================

void setup() {

  Serial.begin(115200);

  delay(1000);

  Serial.println();
  Serial.println("====================================");
  Serial.println("Smart Pillbox MPU6050 System");
  Serial.println("====================================");

  connectToWiFi();

  syncClockWithNtp();

  // ===== MPU6050 INIT =====

  Wire.begin(21, 22);

  if (!mpu.begin()) {
    Serial.println("MPU6050 not found!");
    while (1);
  }

  Serial.println("MPU6050 Ready");

  // ===== FIRESTORE =====

  if (firestoreClient.init()) {
    Serial.println("Firestore client ready");
  } else {
    Serial.println("Failed to initialize Firestore client");
  }

  syncMedicinesFromCloud();

  printScheduleSummary();
}


// =======================================================
// LOOP
// =======================================================

void loop() {

  if (WiFi.status() != WL_CONNECTED) {

    Serial.println("WiFi disconnected");

    connectToWiFi();

    syncClockWithNtp();
  }

  unsigned long nowMs = millis();

  // ===== CLOUD SYNC =====

  if (nowMs - lastSyncTimeMs >= CLOUD_SYNC_INTERVAL_MS) {

    syncMedicinesFromCloud();

    printScheduleSummary();

    lastSyncTimeMs = nowMs;
  }

  // ===== SCHEDULE CHECK =====

  if (nowMs - lastScheduleCheckMs >= 1000) {

    applySchedule();

    checkMpuAngle();

    lastScheduleCheckMs = nowMs;
  }
}


// =======================================================
// WIFI
// =======================================================

void connectToWiFi() {

  Serial.print("Connecting WiFi: ");

  Serial.println(WIFI_SSID);

  WiFi.mode(WIFI_STA);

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

    return;
  }

  Serial.println("WiFi connection failed");
}


// =======================================================
// NTP
// =======================================================

void syncClockWithNtp() {

  configTime(
    GMT_OFFSET_SECONDS,
    DAYLIGHT_OFFSET_SECONDS,
    NTP_SERVER_1,
    NTP_SERVER_2
  );

  struct tm timeInfo;

  if (getLocalTime(&timeInfo, 10000)) {

    Serial.printf(
      "Time synced: %02d:%02d:%02d\n",
      timeInfo.tm_hour,
      timeInfo.tm_min,
      timeInfo.tm_sec
    );

    return;
  }

  Serial.println("NTP sync failed");
}


// =======================================================
// MPU6050 ANGLE CHECK
// =======================================================

void checkMpuAngle() {

  sensors_event_t a, g, temp;

  mpu.getEvent(&a, &g, &temp);

  // ===== Apply Calibration =====

  float Ax = a.acceleration.x - ax_offset;
  float Ay = a.acceleration.y - ay_offset;
  float Az = a.acceleration.z - az_offset;

  // ===== Calculate Angles =====

  float pitch =
    atan(Ay / sqrt(Ax * Ax + Az * Az)) * 180 / PI;

  float roll =
    atan(-Ax / sqrt(Ay * Ay + Az * Az)) * 180 / PI;

  Serial.print("Pitch: ");
  Serial.print(pitch);

  Serial.print("  Roll: ");
  Serial.println(roll);

  // ===== Check Threshold =====

  bool medicineTaken =
    (pitch > ANGLE_THRESHOLD) ||
    (pitch < -ANGLE_THRESHOLD) ||
    (roll > ANGLE_THRESHOLD) ||
    (roll < -ANGLE_THRESHOLD);

  if (!medicineTaken) {
    return;
  }

  // ===== Mark Active Medicine Taken =====

  for (int i = 0; i < medicineCount; i++) {

    MedicineSchedule& item = schedules[i];

    if (!item.activeAlert) {
      continue;
    }

    Serial.printf(
      "Medicine movement detected -> %d (%s)\n",
      item.id,
      item.name
    );

    if (firestoreClient.updateMedicineStatus(
          item.id,
          "taken"
        )) {

      Serial.printf(
        "Medicine %d marked taken\n",
        item.id
      );

    } else {

      Serial.printf(
        "Failed to mark medicine %d\n",
        item.id
      );
    }

    deactivateAlert(item);
  }
}


// =======================================================
// FIRESTORE SYNC
// =======================================================

void syncMedicinesFromCloud() {

  Serial.println("Fetching medicines...");

  String response = firestoreClient.getMedicines();

  if (response.length() == 0) {

    Serial.println("No response");

    return;
  }

  DynamicJsonDocument doc(12288);

  DeserializationError error =
    deserializeJson(doc, response);

  if (error) {

    Serial.print("JSON error: ");

    Serial.println(error.c_str());

    return;
  }

  medicineCount = 0;

  if (!doc.containsKey("documents")) {

    Serial.println("No documents");

    return;
  }

  JsonArray documents =
    doc["documents"].as<JsonArray>();

  for (JsonObject docItem : documents) {

    if (medicineCount >= MAX_MEDICINES) {
      break;
    }

    JsonObject fields =
      docItem["fields"].as<JsonObject>();

    MedicineSchedule& item =
      schedules[medicineCount];

    item.id =
      fields["id"]["integerValue"].as<int>();

    String name =
      fields["name"]["stringValue"].as<String>();

    name.toCharArray(item.name, sizeof(item.name));

    item.compartment =
      fields["compartmentNumber"]["integerValue"].as<int>();

    item.slotCount = 0;

    item.activeAlert = false;

    item.activeSlot = -1;

    item.activeAlertStartMs = 0;

    String status =
      fields["takenStatus"]["stringValue"].as<String>();

    status.toCharArray(
      item.takenStatus,
      sizeof(item.takenStatus)
    );

    String lastSynced =
      fields["lastSyncedAt"]["timestampValue"].as<String>();

    lastSynced.toCharArray(
      item.lastSyncedAt,
      sizeof(item.lastSyncedAt)
    );

    for (int k = 0; k < MAX_SLOTS_PER_MEDICINE; k++) {
      item.firedDayKey[k] = -1;
    }

    String times =
      fields["times"]["stringValue"].as<String>();

    parseTimesIntoSchedule(times, item);

    medicineCount++;
  }

  Serial.printf(
    "Medicines loaded: %d\n",
    medicineCount
  );
}


// =======================================================
// TIME PARSER
// =======================================================

bool parseTimeTokenToMinute(
  const String& rawToken,
  int* minuteOfDay
) {

  String token = rawToken;

  token.trim();

  token.toUpperCase();

  int colon = token.indexOf(':');

  if (colon <= 0) {
    return false;
  }

  String hourPart =
    token.substring(0, colon);

  String minuteTail =
    token.substring(colon + 1);

  bool hasAm = minuteTail.endsWith("AM");

  bool hasPm = minuteTail.endsWith("PM");

  int hour = hourPart.toInt();

  int minute = 0;

  if (hasAm || hasPm) {

    String minutePart =
      minuteTail.substring(
        0,
        minuteTail.length() - 2
      );

    minute = minutePart.toInt();

    if (hasAm && hour == 12) {
      hour = 0;
    }

    if (hasPm && hour != 12) {
      hour += 12;
    }

  } else {

    minute = minuteTail.toInt();
  }

  *minuteOfDay = hour * 60 + minute;

  return true;
}


// =======================================================
// PARSE TIMES
// =======================================================

void parseTimesIntoSchedule(
  const String& times,
  MedicineSchedule& target
) {

  String pending = times;

  target.slotCount = 0;

  while (
    pending.length() > 0 &&
    target.slotCount < MAX_SLOTS_PER_MEDICINE
  ) {

    int commaIndex = pending.indexOf(',');

    String token;

    if (commaIndex == -1) {

      token = pending;

      pending = "";

    } else {

      token = pending.substring(0, commaIndex);

      pending =
        pending.substring(commaIndex + 1);
    }

    int minuteOfDay = -1;

    if (
      parseTimeTokenToMinute(
        token,
        &minuteOfDay
      )
    ) {

      target.slotMinutes[target.slotCount] =
        minuteOfDay;

      target.slotCount++;
    }
  }
}


// =======================================================
// APPLY SCHEDULE
// =======================================================

void applySchedule() {

  struct tm timeInfo;

  if (!getLocalTime(&timeInfo, 100)) {
    return;
  }

  int nowMinute =
    (timeInfo.tm_hour * 60) +
    timeInfo.tm_min;

  int dayKey =
    (timeInfo.tm_year * 1000) +
    timeInfo.tm_yday;

  applyAppDrivenState();

  for (int i = 0; i < medicineCount; i++) {

    MedicineSchedule& item =
      schedules[i];

    for (int s = 0; s < item.slotCount; s++) {

      int delta =
        nowMinute -
        item.slotMinutes[s];

      if (
        delta >= 0 &&
        delta <= 1 &&
        item.firedDayKey[s] != dayKey
      ) {

        triggerAlert(item, s);

        item.firedDayKey[s] = dayKey;
      }
    }
  }

  applyAlertTimeouts();
}


// =======================================================
// ALERT ON
// =======================================================

void triggerAlert(
  MedicineSchedule& item,
  int slotIndex
) {

  item.activeAlert = true;

  item.activeSlot = slotIndex;

  item.activeAlertStartMs = millis();

  Serial.printf(
    "ALERT -> Medicine %d (%s)\n",
    item.id,
    item.name
  );
}


// =======================================================
// ALERT OFF
// =======================================================

void deactivateAlert(MedicineSchedule& item) {

  item.activeAlert = false;

  item.activeSlot = -1;

  item.activeAlertStartMs = 0;
}


// =======================================================
// APP STATE
// =======================================================

void applyAppDrivenState() {

  for (int i = 0; i < medicineCount; i++) {

    MedicineSchedule& item =
      schedules[i];

    if (!item.activeAlert) {
      continue;
    }

    bool appMarkedTaken =
      strcmp(item.takenStatus, "taken") == 0;

    if (appMarkedTaken) {

      Serial.printf(
        "Medicine already taken -> %d\n",
        item.id
      );

      deactivateAlert(item);
    }
  }
}


// =======================================================
// TIMEOUT
// =======================================================

void applyAlertTimeouts() {

  unsigned long timeoutMs =
    (unsigned long)
    AUTO_NOT_TAKEN_MINUTES *
    60UL *
    1000UL;

  for (int i = 0; i < medicineCount; i++) {

    MedicineSchedule& item =
      schedules[i];

    if (!item.activeAlert) {
      continue;
    }

    if (
      millis() -
      item.activeAlertStartMs >= timeoutMs
    ) {

      Serial.printf(
        "Timeout -> Medicine %d\n",
        item.id
      );

      firestoreClient.updateMedicineStatus(
        item.id,
        "not taken"
      );

      deactivateAlert(item);
    }
  }
}


// =======================================================
// PRINT
// =======================================================

void printScheduleSummary() {

  Serial.println("---- Schedule ----");

  for (int i = 0; i < medicineCount; i++) {

    MedicineSchedule& item =
      schedules[i];

    Serial.printf(
      "Medicine %d | %s\n",
      item.id,
      item.name
    );
  }

  Serial.println("------------------");
}