# 🚀 Quick Start Guide

Get your ESP32 pillbox up and running in 5 minutes!

---

## ⚡ 5-Minute Setup

### 1️⃣ Get Credentials (2 min)
- **Firebase API Key**: Go to Firebase Console → Settings → Project Settings → Get your Web API Key
- **User UID**: Firebase Console → Authentication → Copy your user's UID
- **WiFi**: Have your WiFi name & password ready

### 2️⃣ Update config.h (1 min)
```cpp
#define WIFI_SSID "your_wifi"
#define WIFI_PASSWORD "your_password"
#define FIREBASE_API_KEY "AIzaSy..."
#define USER_ID "abc123def..."
#define DEVICE_ID "pillbox_001"
```

### 3️⃣ Link Medicines to Device (1 min)
- Go to Firebase Console → Firestore
- Open each medicine document under `users/{userId}/medicines/{id}`
- Add field: `linkedDeviceId` = `"pillbox_001"`

### 4️⃣ Upload to ESP32 (1 min)
- Install [Arduino IDE](https://www.arduino.cc/en/software)
- Install [ESP32 Board Support](https://docs.espressif.com/projects/arduino-esp32/en/latest/installing.html)
- Install [ArduinoJson Library](https://arduinojson.org/)
- Select ESP32 board & port
- Click Upload ▶️

---

## 🔍 Verify It Works

Open Serial Monitor (Tools → Serial Monitor, Baud: 115200) and look for:

```
✓ Connected to WiFi
✓ Firestore client initialized
✓ Synced X medicines successfully
╔══════════════════════════════════════════════════╗
║           CURRENT MEDICINE STATUS                ║
╠══════════════════════════════════════════════════╣
║ [1] Medicine Name - Dosage (status)          ✓   ║
...
```

✅ **If you see this, it's working!**

---

## 🐛 Common Issues

| Problem | Fix |
|---------|-----|
| WiFi fails | Check SSID/password in config.h |
| "Missing config" | Fill all fields in config.h |
| Firestore sync fails | Verify API key and USER_ID |
| Upload fails | Install CH340 drivers (Windows) or check port selection |
| Can't find medicines | Ensure `linkedDeviceId` matches DEVICE_ID in Firestore |

---

## 💻 Test Medicine Dispensing

Edit esp32_pillbox.ino, uncomment this in loop():
```cpp
if (millis() % 30000 == 0) {
  handleMedicineDispensed(1, 1);  // Simulate every 30 seconds
}
```

Then:
1. Re-upload
2. Watch Serial Monitor for "💊 Medicine dispensed"
3. Check Flutter app - status should change to "taken"

---

