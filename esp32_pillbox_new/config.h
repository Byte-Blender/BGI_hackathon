/*
  ========================================
  Configuration File
  ========================================
  
  Update these values with your Firebase and WiFi credentials
*/

#ifndef CONFIG_H
#define CONFIG_H

// ========================================
// WiFi Configuration
// ========================================
#define WIFI_SSID "YOUR_WIFI_NAME"
#define WIFI_PASSWORD "YOUR_WIFI_PASSWORD"

// ========================================
// Firebase Configuration
// ========================================
// Get these from Firebase Console
#define FIREBASE_API_KEY "AIzaSyBgpB8SaLrCnlOAT8a5V1NQbpCgveHrqhA"
#define FIREBASE_PROJECT_ID "bgi--login"  // Your Firebase project ID

// ========================================
// Firestore User Configuration
// ========================================
// The UID of the user who owns the medicines
// You can hardcode this or read from EEPROM
#define USER_ID "X8dWtmTc4YWtoQurfBGZf7nEeaz2"

// ========================================
// Device Configuration
// ========================================
// Unique identifier for this ESP32/pillbox device
// This must match the linkedDeviceId in your medicines
#define DEVICE_ID "pillbox_001"

// ========================================
// Hardware Pin Configuration
// ========================================
// I2C bus for the MPU6050 (lid tilt sensor)
#define MPU_SDA_PIN 21
#define MPU_SCL_PIN 22

// Compartment LEDs (each through a 220 ohm resistor to GND)
#define COMPARTMENT_1_LED_PIN 18
#define COMPARTMENT_2_LED_PIN 19
#define COMPARTMENT_3_LED_PIN 13
#define COMPARTMENT_4_LED_PIN 4     // was 12 (boot-strapping pin, clashed with a button)
#define COMPARTMENT_5_LED_PIN 14
#define COMPARTMENT_6_LED_PIN 27

// 1 = LED turns on with HIGH, 0 = LED turns on with LOW
#define LED_ACTIVE_HIGH 1

// Active buzzer
#define BUZZER_PIN 23
#define BUZZER_ACTIVE_HIGH 1
#define BUZZER_MAX_SECONDS 60       // buzzer stops this long after an alert starts (LED keeps going)

// Per-compartment confirmation buttons (other side of each button to GND)
// 1 = pressed reads LOW (INPUT_PULLUP), 0 = pressed reads HIGH (INPUT_PULLDOWN)
#define BUTTON_ACTIVE_LOW 1
#define COMPARTMENT_1_BUTTON_PIN 25
#define COMPARTMENT_2_BUTTON_PIN 26
#define COMPARTMENT_3_BUTTON_PIN 33
#define COMPARTMENT_4_BUTTON_PIN 32
#define COMPARTMENT_5_BUTTON_PIN 16 // was 35 (input-only, no internal pull-up)
#define COMPARTMENT_6_BUTTON_PIN 17 // was 34 (input-only, no internal pull-up)

// ========================================
// MPU6050 Lid Detection
// ========================================
#define ANGLE_THRESHOLD 30          // pitch or roll beyond this = lid opened
#define ANGLE_RELEASE 20            // must return inside this before the next detection
#define TILT_CONFIRM_SAMPLES 5      // consecutive 50ms samples needed (debounce)
#define DEBUG_ANGLES 0              // 1 = print pitch/roll once per second

// ========================================
// Limits
// ========================================
#define MAX_MEDICINES 30

// ========================================
// API Configuration
// ========================================
#define FIRESTORE_REST_URL "https://firestore.googleapis.com/v1"
#define HTTP_TIMEOUT 5000  // milliseconds

// ========================================
// Time and Scheduler Configuration
// ========================================
// NTP servers for current time sync
#define NTP_SERVER_1 "pool.ntp.org"
#define NTP_SERVER_2 "time.nist.gov"

// Time zone offset in seconds (example: IST = 19800)
#define GMT_OFFSET_SECONDS 19800
#define DAYLIGHT_OFFSET_SECONDS 0

// How long compartment LED should stay on after scheduled time
#define ALERT_WINDOW_MINUTES 10

// If not acknowledged in this window, mark medicine as "not taken"
#define AUTO_NOT_TAKEN_MINUTES 15

// If LED remains on this long without acknowledgement, mark medicine as not taken
#define MISSED_TIMEOUT_MINUTES 15

// How often to refresh medicines from Firestore when idle
#define CLOUD_SYNC_INTERVAL_MS 30000

// Faster poll while an alert is active (detects "taken" marked in the app)
#define STATUS_POLL_INTERVAL_MS 10000

// ========================================
// Cloud Signals
// ========================================
// Device heartbeat written to users/{USER_ID}/devices/{DEVICE_ID}
#define ENABLE_HEARTBEAT 1
#define HEARTBEAT_INTERVAL_MS 60000

// Also write lastSyncedAt on the medicine doc when status changes.
// Leave 0 unless your Firestore rules allow that field to be written.
#define UPDATE_LAST_SYNCED_AT 0

#endif // CONFIG_H
