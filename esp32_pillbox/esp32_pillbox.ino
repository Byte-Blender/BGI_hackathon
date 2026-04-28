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

