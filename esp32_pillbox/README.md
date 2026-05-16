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

### Step 3: Update `config.h`

Replace the placeholder values:

```cpp
// WiFi Configuration
#define WIFI_SSID "your_wifi_name"
#define WIFI_PASSWORD "your_wifi_password"

// Firebase Configuration
#define FIREBASE_API_KEY "AIzaSy..."  // Your API key
#define FIREBASE_PROJECT_ID "bgi--login"  // Keep as is

// Firestore User Configuration
#define USER_ID "abc123def456..."  // User's Firebase UID

// Device Configuration
#define DEVICE_ID "pillbox_001"  // Must match linkedDeviceId in medicines
```

**Important:** Store sensitive credentials securely. Never commit API keys to public repositories.

---

## 💊 Linking Medicines to Device

Before running the ESP32, update your medicines in the Flutter app to link them to this device.

### Option 1: Update via Flutter App
Add a device linking feature in the medicines screen to set `linkedDeviceId`.

### Option 2: Update via Firebase Console
1. Firebase Console → Firestore Database
2. Navigate to: `users/{userId}/medicines/{medicineId}`
3. Add field: `linkedDeviceId` = `"pillbox_001"` (matches your DEVICE_ID)

---

## 🚀 Upload to ESP32

### Step 1: Connect ESP32
- Plug in ESP32 via Micro USB cable
- Wait for driver installation

### Step 2: Select Port
- Tools → Port → Select your ESP32's COM port
- (Windows: COM3, COM4, etc. | Mac/Linux: /dev/ttyUSB0, etc.)

### Step 3: Upload Code
- Sketch → Upload (or Ctrl+U)
- Wait for compilation and upload to complete
- You should see: `Hash of data verified.` message

### Step 4: Monitor Serial Output
- Tools → Serial Monitor
- Set Baud Rate: **115200**
- Watch the startup messages

---

## 📡 What the Code Does

### Startup Sequence
```
1. Initialize Serial communication
2. Connect to WiFi
3. Initialize Firestore client
4. Fetch medicines from cloud
5. Display medicine list
6. Start periodic sync (every 60 seconds)
```

### Periodic Sync
- Every 60 seconds, fetch latest medicines from Firestore
- Update display with current status
- Check for any changes from the Flutter app

### Medicine Dispensed (Example)
- Sensor detects compartment opening
- Call: `handleMedicineDispensed(medicineId, compartmentNumber)`
- Updates medicine status in Firestore
- Creates history entry

---

## 💻 Serial Monitor Output Example

```
╔════════════════════════════════════════════╗
║   MediAdhere ESP32 Pillbox Controller      ║
║         Firestore REST API v1.0            ║
╚════════════════════════════════════════════╝

📡 Connecting to WiFi: MyWiFi
.................................
✓ Connected to WiFi
  IP Address: 192.168.1.100

✓ Firestore client initialized
  Project: bgi--login
  User ID: abc123def456
  Device ID: pillbox_001

🔄 Fetching medicines from Firestore...
  ✓ Loaded: Aspirin (500mg) - Status: not taken - Compartment: 1
  ✓ Loaded: Vitamin D (1000 IU) - Status: taken - Compartment: 2

✓ Synced 2 medicines successfully

╔══════════════════════════════════════════════════╗
║           CURRENT MEDICINE STATUS                ║
╠══════════════════════════════════════════════════╣
║ [1] Aspirin - 500mg (not taken)             ⏳        ║
║ [2] Vitamin D - 1000 IU (taken)              ✓        ║
╚══════════════════════════════════════════════════╝

✓ Setup complete. Device ready.
═════════════════════════════════════════════
```

---

## 🔌 Hardware Integration Examples

### Detect Compartment Opening
```cpp
void setup() {
  pinMode(COMPARTMENT_1_PIN, INPUT);
}

void loop() {
  if (digitalRead(COMPARTMENT_1_PIN) == HIGH) {
    handleMedicineDispensed(1, 1);  // Medicine ID 1, Compartment 1
  }
}
```

### Button to Mark Medicine Taken
```cpp
void setup() {
  pinMode(CONFIRM_BUTTON_PIN, INPUT_PULLUP);
}

void loop() {
  if (digitalRead(CONFIRM_BUTTON_PIN) == LOW) {
    handleMedicineDispensed(currentMedicineId, currentCompartment);
    delay(500);  // Debounce
  }
}
```

### Buzzer Alert for Medication Time
```cpp
void setup() {
  pinMode(BUZZER_PIN, OUTPUT);
}

void alert() {
  digitalWrite(BUZZER_PIN, HIGH);
  delay(500);
  digitalWrite(BUZZER_PIN, LOW);
}
```

---

## 🐛 Troubleshooting

| Issue | Solution |
|-------|----------|
| **WiFi won't connect** | Check SSID/password in config.h |
| **Firestore requests fail** | Verify API key and project ID |
| **"Missing config params"** | Ensure all required fields in config.h are filled |
| **JSON parse error** | Check Firestore response format |
| **Device appears offline** | Check WiFi connection in Serial Monitor |
| **Can't upload to ESP32** | Install CH340 drivers (for some boards) |

---

## 📊 REST API Endpoints Used

| Method | Endpoint | Purpose |
|--------|----------|---------|
| **GET** | `/v1/projects/{id}/databases/(default)/documents/users/{userId}/medicines` | Fetch all medicines |
| **GET** | `/v1/projects/{id}/databases/(default)/documents/users/{userId}/medicines/{medicineId}` | Fetch single medicine |
| **PATCH** | `/v1/projects/{id}/databases/(default)/documents/users/{userId}/medicines/{medicineId}` | Update medicine status |
| **POST** | `/v1/projects/{id}/databases/(default)/documents/users/{userId}/medicine_history` | Create history entry |

---

## 🔒 Security Notes

1. **API Key Exposure**: This code uses an API key. In production, consider:
   - Using a backend server instead
   - Implementing IP whitelist in Firebase
   - Rotating API keys regularly

2. **linkedDeviceId Validation**: Firestore rules verify the device ID to prevent unauthorized access

3. **WiFi Credentials**: Store in config.h (not ideal for production):
   - Use EEPROM to store credentials
   - Implement WiFi provisioning mode
   - Or use a configuration server

---

## 🆘 Getting Help

If you encounter issues:
1. Check Serial Monitor output (115200 baud)
2. Verify all config.h values
3. Ensure medicines have `linkedDeviceId` matching DEVICE_ID
4. Check Firebase Console for permission errors

---

## 📝 Next Steps

1. ✓ Upload code to ESP32
2. ✓ Verify medicines are linked to device
3. ✓ Test WiFi connectivity
4. ✓ Sync medicines from cloud
5. ✓ Test medicine status update
6. ✓ Add hardware sensors (compartments, buttons)
7. ✓ Implement alarm/alert logic

---

## 📚 Resources

- [ESP32 Documentation](https://docs.espressif.com/projects/esp-idf/en/latest/)
- [Arduino JSON Library](https://arduinojson.org/)
- [Firebase REST API](https://firebase.google.com/docs/firestore/use-rest-api)
- [Firestore Security Rules](https://firebase.google.com/docs/firestore/security/get-started)

---

**Version**: 1.0  
**Last Updated**: May 2026  
**Author**: MediAdhere Development Team
