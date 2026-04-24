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
// Hardware Pin Configuration (Optional)
// ========================================
// Default LED pins for 6 pillbox compartments
#define COMPARTMENT_1_LED_PIN 18
#define COMPARTMENT_2_LED_PIN 19
#define COMPARTMENT_3_LED_PIN 13
#define COMPARTMENT_4_LED_PIN 12
#define COMPARTMENT_5_LED_PIN 14
#define COMPARTMENT_6_LED_PIN 27

// 1 = LED turns on with HIGH, 0 = LED turns on with LOW
#define LED_ACTIVE_HIGH 1

// Shared push button pin (active LOW with INPUT_PULLUP)
#define CONFIRM_BUTTON_PIN 12

// Push button used to acknowledge medicine intake
// If BUTTON_ACTIVE_LOW = 1, wire button to GND and use INPUT_PULLUP.
#define PUSH_BUTTON_PIN 12
#define BUTTON_ACTIVE_LOW 1

// Per-compartment confirmation buttons (one button per compartment)
// Map compartments 1..6 to these GPIO pins (user-requested mapping)
#define COMPARTMENT_1_BUTTON_PIN 25
#define COMPARTMENT_2_BUTTON_PIN 26
#define COMPARTMENT_3_BUTTON_PIN 33
#define COMPARTMENT_4_BUTTON_PIN 32
#define COMPARTMENT_5_BUTTON_PIN 35
#define COMPARTMENT_6_BUTTON_PIN 34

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

// How often to refresh medicines from Firestore (1 second)
#define CLOUD_SYNC_INTERVAL_MS 1000

// Poll interval for app-driven status changes (taken/not taken)
#define STATUS_POLL_INTERVAL_MS 10000

#endif // CONFIG_H
