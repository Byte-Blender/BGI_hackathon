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

/*
void enterLowPowerMode(unsigned long sleepDurationMs) {
  Serial.printf("💤 Entering sleep mode for %lu ms\n", sleepDurationMs);
  
  // Disable WiFi
  WiFi.disconnect(true);  // true = turn off radio
  
  // Configure sleep
  esp_sleep_enable_timer_wakeup(sleepDurationMs * 1000);
  
  // Go to sleep
  esp_light_sleep_start();
  
  Serial.println("⏰ Woke up from sleep");
  
  // Reconnect WiFi
  connectToWiFi();
}

// Use in loop:
// After sync, if battery is low:
// enterLowPowerMode(60000);  // Sleep for 60 seconds
*/

// ========================================
// EXAMPLE 6: Data Logging to SD Card
// ========================================

/*
#include <SD.h>

const int SD_CS_PIN = 5;
File dataLog;

void initSDCard() {
  if (!SD.begin(SD_CS_PIN)) {
    Serial.println("✗ SD Card initialization failed");
    return;
  }
  Serial.println("✓ SD Card ready");
}

void logToSDCard(const String& message) {
  dataLog = SD.open("/mediadhere.log", FILE_APPEND);
  
  if (dataLog) {
    time_t now = time(nullptr);
    dataLog.printf("[%s] %s\n", ctime(&now), message.c_str());
    dataLog.close();
  } else {
    Serial.println("✗ Failed to open log file");
  }
}

// Use:
// logToSDCard("Medicine dispensed: Aspirin at 08:00 AM");
*/

// ========================================
// EXAMPLE 7: OTA (Over-The-Air) Updates
// ========================================

/*
#include <ArduinoOTA.h>

void setupOTA() {
  ArduinoOTA.setHostname("mediadhere-pillbox");
  
  ArduinoOTA.onStart([]() {
    String type = (ArduinoOTA.getCommand() == U_FLASH) ? "FLASH" : "SPIFFS";
    Serial.println("OTA Update Starting: " + type);
  });
  
  ArduinoOTA.onEnd([]() {
    Serial.println("\nOTA Update Complete!");
  });
  
  ArduinoOTA.onError([](ota_error_t error) {
    Serial.printf("OTA Error[%u]: ", error);
    if (error == OTA_AUTH_ERROR) Serial.println("Auth Failed");
    else if (error == OTA_BEGIN_ERROR) Serial.println("Begin Failed");
    else if (error == OTA_CONNECT_ERROR) Serial.println("Connect Failed");
    else if (error == OTA_RECEIVE_ERROR) Serial.println("Receive Failed");
    else if (error == OTA_END_ERROR) Serial.println("End Failed");
  });
  
  ArduinoOTA.begin();
}

// In loop:
// ArduinoOTA.handle();
*/

// ========================================
// EXAMPLE 8: Memory Management
// ========================================

/*
void printMemoryUsage() {
  Serial.printf("📊 Memory Stats:\n");
  Serial.printf("  Free Heap: %d bytes\n", ESP.getFreeHeap());
  Serial.printf("  Total Heap: %d bytes\n", ESP.getHeapSize());
  Serial.printf("  Heap Fragmentation: %d%%\n", 100 - (ESP.getFreeHeap() * 100) / ESP.getHeapSize());
}

// Call periodically:
// if (millis() % 60000 == 0) printMemoryUsage();

// Use StaticJsonDocument for predictable memory usage
// StaticJsonDocument<2048> doc;  // Fixed size at compile time
*/

// ========================================
// EXAMPLE 9: HTTPS Certificate Validation
// ========================================

/*
#include <WiFiClientSecure.h>

// Firebase's SSL certificate fingerprint
const char* SSL_FINGERPRINT = "77 00 54 2D DA E7 D8 03 27 31 23 99 EB 6D E7 CE";

bool verifyCertificate() {
  WiFiClientSecure client;
  client.setInsecure();  // For testing only!
  
  if (!client.connect("firestore.googleapis.com", 443)) {
    Serial.println("✗ Certificate verification failed");
    return false;
  }
  
  Serial.println("✓ Secure connection established");
  return true;
}

// Better: Use fingerprint verification
// client.setFingerprint(SSL_FINGERPRINT);
*/

// ========================================
// EXAMPLE 10: Graceful Degradation
// ========================================

/*
struct MedicineCache {
  JsonDocument doc;
  unsigned long timestamp;
  bool isValid();
};

bool MedicineCache::isValid() {
  // Cache valid for 30 minutes
  return (millis() - timestamp) < 1800000;
}

MedicineCache cache;

String getMedicinesWithFallback(FirestoreClient& client) {
  String response = client.getMedicines();
  
  if (response.length() > 0) {
    // Update cache
    deserializeJson(cache.doc, response);
    cache.timestamp = millis();
    return response;
  }
  
  // Fallback to cached data if fresh fetch fails
  if (cache.isValid()) {
    Serial.println("⚠ Using cached medicine data");
    String cached;
    serializeJson(cache.doc, cached);
    return cached;
  }
  
  Serial.println("✗ No fresh data and cache expired");
  return "";
}
*/

#endif // ADVANCED_EXAMPLES_H
