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

