/*
  ========================================
  Firestore REST API Client
  ========================================
  
  This class handles all Firestore REST API communication
  for reading and writing medicine data
*/

#ifndef FIRESTORE_CLIENT_H
#define FIRESTORE_CLIENT_H

#include <WiFi.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>

class FirestoreClient {
private:
  String apiKey;
  String projectId;
  String userId;
  String deviceId;
  HTTPClient http;

public:
  // Constructor
  FirestoreClient(const String& key, const String& pid, const String& uid, const String& did) 
    : apiKey(key), projectId(pid), userId(uid), deviceId(did) {}

  // Initialize client
  bool init() {
    // Verify required parameters
    if (apiKey.length() == 0 || projectId.length() == 0 || 
        userId.length() == 0 || deviceId.length() == 0) {
      Serial.println("✗ Missing configuration parameters");
      return false;
    }
    
    Serial.println("✓ Firestore client configured");
    Serial.printf("  Project: %s\n", projectId.c_str());
    Serial.printf("  User ID: %s\n", userId.c_str());
    Serial.printf("  Device ID: %s\n", deviceId.c_str());
    
    return true;
  }

  /*
    ========================================
    GET: Fetch all medicines for user
    ========================================
    Returns JSON response from Firestore
  */
  String getMedicines() {
    String url = "https://firestore.googleapis.com/v1/projects/" + projectId + 
                 "/databases/(default)/documents/users/" + userId + "/medicines?key=" + apiKey;
    
    return makeGetRequest(url);
  }

  /*
    ========================================
    GET: Fetch specific medicine
    ========================================
  */
  String getMedicine(int medicineId) {
    String url = "https://firestore.googleapis.com/v1/projects/" + projectId + 
                 "/databases/(default)/documents/users/" + userId + "/medicines/" + 
                 String(medicineId) + "?key=" + apiKey;
    
    return makeGetRequest(url);
  }

  /*
    ========================================
    PATCH: Update medicine status
    ========================================
    Updates the takenStatus field for a medicine
  */
  bool updateMedicineStatus(int medicineId, const String& status) {
    String url = "https://firestore.googleapis.com/v1/projects/" + projectId + 
                 "/databases/(default)/documents/users/" + userId + "/medicines/" + 
                 String(medicineId) + "?updateMask.fieldPaths=takenStatus&key=" + apiKey;
    
    // Create JSON payload
    StaticJsonDocument<256> payload;
    payload["fields"]["takenStatus"]["stringValue"] = status;
    
    String jsonStr;
    serializeJson(payload, jsonStr);
    
    return makePatchRequest(url, jsonStr);
  }

  /*
    ========================================
    POST: Create medicine history entry
    ========================================
    Log when a medicine is taken/missed
  */
  bool createHistoryEntry(int medicineId, const String& medicineName, 
                          const String& status, const String& timestamp) {
    String url = "https://firestore.googleapis.com/v1/projects/" + projectId + 
                 "/databases/(default)/documents/users/" + userId + "/medicine_history?key=" + apiKey;
    
    // Create JSON payload
    DynamicJsonDocument payload(512);
    payload["fields"]["medicineId"]["integerValue"] = medicineId;
    payload["fields"]["medicineName"]["stringValue"] = medicineName;
    payload["fields"]["status"]["stringValue"] = status;
    payload["fields"]["actionDateTime"]["stringValue"] = getTimestamp();
    payload["fields"]["scheduledDateTime"]["stringValue"] = getTimestamp();
    payload["fields"]["linkedDeviceId"]["stringValue"] = deviceId;
    payload["fields"]["dosage"]["stringValue"] = "Unknown";
    payload["fields"]["snoozeCount"]["integerValue"] = 0;
    payload["fields"]["notes"]["stringValue"] = "Dispensed by " + deviceId;
    
    String jsonStr;
    serializeJson(payload, jsonStr);
    
    return makePostRequest(url, jsonStr);
  }

private:
  /*
    ========================================
    HTTP Helpers
    ========================================
  */

  String makeGetRequest(const String& url) {
    http.begin(url);
    http.addHeader("Content-Type", "application/json");
    http.setTimeout(5000);
    
    int httpCode = http.GET();
    String response = "";
    
    if (httpCode == HTTP_CODE_OK) {
      response = http.getString();
      Serial.printf("✓ GET request successful (Code: %d)\n", httpCode);
    } else {
      Serial.printf("✗ GET request failed (Code: %d)\n", httpCode);
      Serial.println("  Response: " + http.getString());
    }
    
    http.end();
    return response;
  }

  bool makePatchRequest(const String& url, const String& payload) {
    http.begin(url);
    http.addHeader("Content-Type", "application/json");
    http.setTimeout(5000);
    
    int httpCode = http.PATCH(payload);
    
    if (httpCode == HTTP_CODE_OK || httpCode == 200) {
      Serial.printf("✓ PATCH request successful (Code: %d)\n", httpCode);
      http.end();
      return true;
    } else {
      Serial.printf("✗ PATCH request failed (Code: %d)\n", httpCode);
      Serial.println("  Response: " + http.getString());
      http.end();
      return false;
    }
  }

  bool makePostRequest(const String& url, const String& payload) {
    http.begin(url);
    http.addHeader("Content-Type", "application/json");
    http.setTimeout(5000);
    
    int httpCode = http.POST(payload);
    
    if (httpCode == HTTP_CODE_OK || httpCode == 201) {
      Serial.printf("✓ POST request successful (Code: %d)\n", httpCode);
      http.end();
      return true;
    } else {
      Serial.printf("✗ POST request failed (Code: %d)\n", httpCode);
      Serial.println("  Response: " + http.getString());
      http.end();
      return false;
    }
  }

  /*
    ========================================
    Get ISO 8601 Timestamp
    ========================================
  */
  String getTimestamp() {
    // For ESP32 without RTC, use millis() converted to timestamp
    // In production, use NTP time
    time_t now = time(nullptr);
    struct tm* timeinfo = localtime(&now);
    char buffer[21];
    strftime(buffer, sizeof(buffer), "%Y-%m-%dT%H:%M:%SZ", timeinfo);
    return String(buffer);
  }
};

#endif // FIRESTORE_CLIENT_H
