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

