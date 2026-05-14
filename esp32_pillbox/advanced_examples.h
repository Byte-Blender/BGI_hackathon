/*
  ========================================
  Advanced Examples
  ========================================
  
  Examples for more complex scenarios:
  - Scheduled medicine reminders
  - WiFi reconnection logic
  - Error recovery
  - Low power modes
*/

#ifndef ADVANCED_EXAMPLES_H
#define ADVANCED_EXAMPLES_H

// ========================================
// EXAMPLE 1: Medicine Reminder with NTP Time
// ========================================

/*
#include <time.h>

bool syncNTPTime() {
  Serial.println("📡 Syncing time with NTP...");
  configTime(0, 0, "pool.ntp.org", "time.nist.gov");
  
  time_t now = time(nullptr);
  int attempts = 0;
  
  while (now < 24 * 3600 && attempts < 20) {
    delay(500);
    now = time(nullptr);
    attempts++;
  }
  
  if (now > 24 * 3600) {
    Serial.print("✓ NTP Time synced: ");
    Serial.println(ctime(&now));
    return true;
  } else {
    Serial.println("✗ NTP sync failed");
    return false;
  }
}

void checkMedicationReminders(JsonDocument& medicinesData, int count) {
  time_t now = time(nullptr);
  struct tm* timeinfo = localtime(&now);
  char currentTime[6];
  sprintf(currentTime, "%02d:%02d", timeinfo->tm_hour, timeinfo->tm_min);
  
  for (int i = 0; i < count; i++) {
    String times = medicinesData[i]["times"].as<String>();
    
    if (times.indexOf(currentTime) != -1) {
      Serial.printf("🔔 MEDICATION REMINDER: %s at %s\n", 
                    medicinesData[i]["name"].c_str(), currentTime);
      // Trigger alert here
    }
  }
}
*/

// ========================================
// EXAMPLE 2: Advanced WiFi Reconnection
// ========================================

/*
const int MAX_RECONNECT_ATTEMPTS = 10;
const unsigned long RECONNECT_INTERVAL = 5000;  // 5 seconds

bool reconnectWiFi() {
  int attempts = 0;
  
  while (WiFi.status() != WL_CONNECTED && attempts < MAX_RECONNECT_ATTEMPTS) {
    Serial.printf("Reconnect attempt %d/%d...\n", attempts + 1, MAX_RECONNECT_ATTEMPTS);
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
    
    delay(RECONNECT_INTERVAL);
    attempts++;
  }
  
  return WiFi.status() == WL_CONNECTED;
}

void monitorWiFiConnection() {
  static unsigned long lastCheck = 0;
  
  if (millis() - lastCheck > 10000) {  // Check every 10 seconds
    lastCheck = millis();
    
    if (WiFi.status() != WL_CONNECTED) {
      Serial.println("⚠ WiFi lost! Attempting reconnection...");
      
      if (!reconnectWiFi()) {
        Serial.println("✗ WiFi reconnection failed. Will retry later.");
        // Optionally: go to sleep and retry later
        // esp_sleep_enable_timer_wakeup(30000000);  // 30 seconds
        // esp_light_sleep_start();
      } else {
        Serial.println("✓ WiFi reconnected");
      }
    }
  }
}
*/

// ========================================
// EXAMPLE 3: Retry Logic with Exponential Backoff
// ========================================

/*
bool syncMedicinesWithRetry(FirestoreClient& client, int maxRetries = 3) {
  int attempt = 0;
  int backoffMs = 1000;
  
  while (attempt < maxRetries) {
    String response = client.getMedicines();
    
    if (response.length() > 0) {
      Serial.println("✓ Medicines synced successfully");
      return true;
    }
    
    attempt++;
    Serial.printf("⚠ Sync failed, retry %d/%d after %dms\n", 
                  attempt, maxRetries, backoffMs);
    
    delay(backoffMs);
    backoffMs *= 2;  // Exponential backoff
  }
  
  Serial.println("✗ All retry attempts failed");
  return false;
}
*/

// ========================================
// EXAMPLE 4: EEPROM Configuration Storage
// ========================================

/*
#include <EEPROM.h>

#define EEPROM_SIZE 512

struct StoredConfig {
  char ssid[32];
  char password[32];
  char userId[64];
  char deviceId[32];
  char apiKey[128];
};

void saveConfigToEEPROM(StoredConfig config) {
  EEPROM.begin(EEPROM_SIZE);
  EEPROM.put(0, config);
  EEPROM.commit();
  EEPROM.end();
  Serial.println("✓ Configuration saved to EEPROM");
}

StoredConfig loadConfigFromEEPROM() {
  EEPROM.begin(EEPROM_SIZE);
  StoredConfig config;
  EEPROM.get(0, config);
  EEPROM.end();
  return config;
}
*/

// ========================================
// EXAMPLE 5: Low Power Sleep Mode
// ========================================

