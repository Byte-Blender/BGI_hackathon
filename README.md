# MediAdhere

MediAdhere is a Flutter medication-adherence app with local medicine tracking,
scheduled reminders, adherence history, Firebase synchronization, caretaker
monitoring, and an ESP32 pillbox companion. The patient app works from a local
SQLite database and synchronizes changes to Firestore when a user is signed in.

This repository contains both the Flutter application and the Arduino firmware
for the optional ESP32 device.

## Features

### Patient experience

- Sign in with Firebase email and password.
- Add, edit, and delete medicines.
- Store dosage, frequency, notes, reminder times, and one of six pillbox compartments.
- Receive a full-screen medicine alarm with looping audio and vibration on Android.
- Mark a dose as taken, snooze it for five minutes, or let it expire after three snoozes.
- Review medicine status and adherence history.
- Sync medicine and history data to the patient's Firestore account.
- Link caretaker accounts by email.

### Caretaker experience

- Sign in as a caretaker.
- Select a patient who has linked the caretaker's Firebase UID or normalized email.
- View the patient's medicines and live medicine history from Firestore.
- Receive in-app and Android notifications for upcoming doses within the caretaker monitoring window.

### ESP32 pillbox

The optional firmware in [esp32_pillbox/esp32_pillbox.ino](esp32_pillbox/esp32_pillbox.ino)
connects to Wi-Fi, reads medicine records through the Firestore REST API, keeps
time with NTP, and uses an MPU6050 motion sensor to detect a dispensing gesture.
It can update medicine status and create history records through the companion
client in [esp32_pillbox/firestore_client.h](esp32_pillbox/firestore_client.h).

The active sketch supports up to 20 medicines and eight times per medicine. The
optional helpers in [esp32_pillbox/hardware_helper.h](esp32_pillbox/hardware_helper.h)
contain debounced sensor, button, buzzer, and LED utilities, but are not wired
into the active sketch by default.

## Architecture

```text
Flutter UI
	|
	+-- AuthWrapper -> Login / onboarding / patient or caretaker mode
	+-- Patient screens -> SQLite (primary local store)
	+-- AlarmService -> alarm package + Android Alarm Manager
	+-- NotificationService -> Android local notifications
	+-- CloudSyncService -> Firestore users/{uid}/...
	+-- Caretaker dashboard -> Firestore streams

ESP32 pillbox -> Wi-Fi -> Firestore REST API
```

### Important source files

| Area | Files | Responsibility |
| --- | --- | --- |
| Application bootstrap | [lib/main.dart](lib/main.dart) | Initializes Firebase, alarms, notifications, and startup rescheduling. |
| Authentication | [lib/screens/auth_wrapper.dart](lib/screens/auth_wrapper.dart), [lib/screens/login_screen.dart](lib/screens/login_screen.dart) | Routes signed-in users and handles login. |
| Patient dashboard | [lib/screens/dashboard_screen.dart](lib/screens/dashboard_screen.dart) | Main patient navigation and medicine status. |
| Medicine management | [lib/screens/medicines_screen.dart](lib/screens/medicines_screen.dart), [lib/screens/add_medicine_screen.dart](lib/screens/add_medicine_screen.dart) | Lists and edits medicines. |
| Alarm flow | [lib/services/alarm_service.dart](lib/services/alarm_service.dart), [lib/screens/alarm_screen.dart](lib/screens/alarm_screen.dart) | Schedules alarms and records take, snooze, and missed actions. |
| Local storage | [lib/database/database_helper.dart](lib/database/database_helper.dart) | SQLite schema, migrations, queries, and local-to-cloud writes. |
| Cloud synchronization | [lib/services/cloud_sync_service.dart](lib/services/cloud_sync_service.dart) | Reads and writes the signed-in user's Firestore data. |
| Caretaker sharing | [lib/screens/link_caretaker_screen.dart](lib/screens/link_caretaker_screen.dart), [lib/screens/caretaker_dashboard_screen.dart](lib/screens/caretaker_dashboard_screen.dart) | Links caretakers and displays owner data. |
| ESP32 client | [esp32_pillbox/firestore_client.h](esp32_pillbox/firestore_client.h) | Firestore REST requests from the device. |

