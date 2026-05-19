/*
  ========================================
  Firestore REST API Client
  ========================================

  Handles all Firestore REST communication:
  - GET   medicines list / single medicine
  - PATCH medicine takenStatus
  - POST  medicine_history entry
  - PATCH devices/{DEVICE_ID} heartbeat
*/

#ifndef FIRESTORE_CLIENT_H
#define FIRESTORE_CLIENT_H

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <time.h>
#include "config.h"

class FirestoreClient {
private:
  String apiKey;
  String projectId;
  String userId;
  String deviceId;
  WiFiClientSecure secureClient;
  HTTPClient http;

  String userDocsUrl() const {
    return String(FIRESTORE_REST_URL) + "/projects/" + projectId +
           "/databases/(default)/documents/users/" + userId;
  }

  // Returns the HTTP status code (negative = transport error).
  // For GET with a 200 reply the body is copied into *body.
  int request(const char* method, const String& url, const String& payload, String* body) {
    http.begin(secureClient, url);
    http.addHeader("Content-Type", "application/json");
    http.setTimeout(HTTP_TIMEOUT);

    int code;
    if (strcmp(method, "GET") == 0) {
      code = http.GET();
    } else {
      code = http.sendRequest(method, payload);
    }

    if (code == 200 || code == 201) {
      if (body) *body = http.getString();
    } else if (code < 0) {
      Serial.printf("✗ %s failed: %s\n", method, http.errorToString(code).c_str());
    } else {
      String resp = http.getString();
      if (resp.length() > 160) resp = resp.substring(0, 160);
      Serial.printf("✗ %s failed (HTTP %d) %s\n", method, code, resp.c_str());
      if (code == 403) Serial.println("  Hint: check Firestore security rules for this path");
    }

    http.end();
    return code;
  }

public:
  FirestoreClient(const String& key, const String& pid, const String& uid, const String& did)
    : apiKey(key), projectId(pid), userId(uid), deviceId(did) {}

  bool init() {
    if (apiKey.length() == 0 || projectId.length() == 0 ||
        userId.length() == 0 || deviceId.length() == 0) {
      Serial.println("✗ Missing configuration parameters");
      return false;
    }

    // Works on both ESP32 Arduino core 2.x and 3.x.
    // Traffic is encrypted but the server certificate is not verified.
    secureClient.setInsecure();

    Serial.println("✓ Firestore client configured");
    Serial.printf("  Project: %s\n", projectId.c_str());
    Serial.printf("  User ID: %s\n", userId.c_str());
    Serial.printf("  Device ID: %s\n", deviceId.c_str());
    return true;
  }

  // ---------- Time helpers ----------

  // ISO 8601 UTC, e.g. 2026-10-16T08:30:00Z
  static String isoFromEpoch(time_t t) {
    struct tm tmv;
    gmtime_r(&t, &tmv);
    char buf[24];
    strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", &tmv);
    return String(buf);
  }

  static String nowIso() {
    return isoFromEpoch(time(nullptr));
  }

  // ---------- GET ----------

  String getMedicines() {
    String url = userDocsUrl() + "/medicines?pageSize=" + String(MAX_MEDICINES) +
                 "&key=" + apiKey;
    String body = "";
    request("GET", url, "", &body);
    return body;
  }

  String getMedicine(int medicineId) {
    String url = userDocsUrl() + "/medicines/" + String(medicineId) + "?key=" + apiKey;
    String body = "";
    request("GET", url, "", &body);
    return body;
  }

  // ---------- PATCH: medicine status ----------

  bool updateMedicineStatus(int medicineId, const String& status) {
    String url = userDocsUrl() + "/medicines/" + String(medicineId) +
                 "?updateMask.fieldPaths=takenStatus";
#if UPDATE_LAST_SYNCED_AT
    url += "&updateMask.fieldPaths=lastSyncedAt";
#endif
    url += "&key=" + apiKey;

    StaticJsonDocument<384> payload;
    payload["fields"]["takenStatus"]["stringValue"] = status;
#if UPDATE_LAST_SYNCED_AT
    payload["fields"]["lastSyncedAt"]["timestampValue"] = nowIso();
#endif

    String jsonStr;
    serializeJson(payload, jsonStr);

    int code = request("PATCH", url, jsonStr, nullptr);
    if (code == 200) {
      Serial.printf("✓ Medicine %d status -> %s\n", medicineId, status.c_str());
      return true;
    }
    return false;
  }

  // ---------- POST: history entry ----------

  bool createHistoryEntry(int medicineId, const String& medicineName,
                          const String& dosage, const String& status,
                          const String& source,
                          const String& scheduledIso, const String& actionIso) {
    String url = userDocsUrl() + "/medicine_history?key=" + apiKey;

    DynamicJsonDocument payload(1024);
    payload["fields"]["medicineId"]["integerValue"] = medicineId;
    payload["fields"]["medicineName"]["stringValue"] = medicineName;
    payload["fields"]["status"]["stringValue"] = status;
    payload["fields"]["actionDateTime"]["stringValue"] = actionIso;
    payload["fields"]["scheduledDateTime"]["stringValue"] = scheduledIso;
    payload["fields"]["linkedDeviceId"]["stringValue"] = deviceId;
    payload["fields"]["dosage"]["stringValue"] = dosage.length() ? dosage : String("Unknown");
    payload["fields"]["snoozeCount"]["integerValue"] = 0;
    payload["fields"]["notes"]["stringValue"] =
      "Marked " + status + " by " + deviceId + " (" + source + ")";

    String jsonStr;
    serializeJson(payload, jsonStr);

    int code = request("POST", url, jsonStr, nullptr);
    if (code == 200 || code == 201) {
      Serial.printf("✓ History logged: %s -> %s\n", medicineName.c_str(), status.c_str());
      return true;
    }
    return false;
  }

  // ---------- PATCH: device heartbeat ----------

  bool sendHeartbeat(const String& ip, int rssi, int medicineCount,
                     bool mpuOk, int activeAlerts) {
    String url = userDocsUrl() + "/devices/" + deviceId +
                 "?updateMask.fieldPaths=lastSeen"
                 "&updateMask.fieldPaths=status"
                 "&updateMask.fieldPaths=ip"
                 "&updateMask.fieldPaths=wifiRssi"
                 "&updateMask.fieldPaths=medicineCount"
                 "&updateMask.fieldPaths=mpuOk"
                 "&updateMask.fieldPaths=activeAlerts"
                 "&key=" + apiKey;

    DynamicJsonDocument payload(768);
    payload["fields"]["lastSeen"]["timestampValue"] = nowIso();
    payload["fields"]["status"]["stringValue"] = "online";
    payload["fields"]["ip"]["stringValue"] = ip;
    payload["fields"]["wifiRssi"]["integerValue"] = rssi;
    payload["fields"]["medicineCount"]["integerValue"] = medicineCount;
    payload["fields"]["mpuOk"]["booleanValue"] = mpuOk;
    payload["fields"]["activeAlerts"]["integerValue"] = activeAlerts;

    String jsonStr;
    serializeJson(payload, jsonStr);

    return request("PATCH", url, jsonStr, nullptr) == 200;
  }
};

#endif // FIRESTORE_CLIENT_H
