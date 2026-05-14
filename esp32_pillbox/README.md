# ESP32 MediAdhere Pillbox Controller

Firestore REST API Integration for medication management

---

## 📋 Overview

This ESP32 code enables a smart pillbox to:
- ✓ Connect to WiFi
- ✓ Fetch medicine schedules from Firestore
- ✓ Update medicine status when dispensed
- ✓ Log medicine history entries
- ✓ Sync periodically with cloud

---

## 🔧 Hardware Requirements

- **ESP32 Development Board** (ESP32-WROOM, ESP32-S3, etc.)
- **Micro USB Cable** (for programming)
- **WiFi Network** (for internet connectivity)
- **Optional Hardware:**
  - 6x Proximity/Pressure sensors (1 per compartment)
  - 1x Button (confirm medicine taken)
  - 1x Buzzer (alert sound)
  - 1x LED (status indicator)

---

## 📦 Software Setup

### 1. **Install Arduino IDE**
   - Download from: https://www.arduino.cc/en/software
   - Install version 1.8.x or newer

### 2. **Add ESP32 Board Support**
   - Open Arduino IDE → Preferences
   - Add this to "Additional Boards Manager URLs":
     ```
     https://raw.githubusercontent.com/espressif/arduino-esp32/gh-pages/package_esp32_index.json
     ```
   - Go to Tools → Board Manager
   - Search for "ESP32" and install `esp32` by Espressif Systems

### 3. **Install Required Libraries**
   - Sketch → Include Library → Manage Libraries
   - Search and install:
     - `ArduinoJson` by Benoit Blanchon (v6.x or v7.x)
     - `HTTPClient` (usually pre-installed)

### 4. **Select ESP32 Board**
   - Tools → Board → ESP32 Arduino → Choose your variant:
     - ESP32-WROOM (most common)
     - ESP32-S3
     - ESP32-C3

### 5. **Configure Upload Settings**
   - Tools → Upload Speed: 921600
   - Tools → CPU Frequency: 240 MHz
   - Tools → Flash Size: 4MB (or your board's size)

---

## 🔐 Configuration

### Step 1: Get Your Firebase API Key
1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project: `bgi--login`
3. Settings → Project Settings → Service Accounts
4. Click "Generate New Private Key"
5. Copy the `apiKey` value from your web config

### Step 2: Get Your User UID
1. Firebase Console → Authentication
2. Find your user in the list
3. Copy their **UID** (long string like `abc123def456...`)

