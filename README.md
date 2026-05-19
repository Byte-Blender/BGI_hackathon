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

## Data model

Each Firebase user has a document at `users/{userId}`:

```text
users/{userId}
	uid
	email
	createdAt
	lastUpdated
	caretakers: [uid or normalized email]

	medicines/{medicineId}
		id
		name
		dosage
		frequency
		times
		notes
		compartmentNumber
		takenStatus
		snoozeCount
		lastSyncedAt
		linkedDeviceId        # optional ESP32 association

	medicine_history/{historyId}
		medicineId
		medicineName
		dosage
		compartmentNumber
		scheduledDateTime
		actionDateTime
		status
		snoozeCount
		notes
		lastSyncedAt
```

The local SQLite database is stored as `medicines.db`. Its `medicines` table
contains the medicine fields above, and its `medicine_history` table stores dose
events. Database version 3 includes the history table and the status, snooze,
and compartment fields.

## Authentication and synchronization

- Firebase is initialized from [lib/firebase_options.dart](lib/firebase_options.dart)
	for Android, iOS, macOS, web, and Windows. Linux is intentionally unsupported
	by the generated configuration.
- The implemented sign-in method is Firebase email/password.
- Google Sign-In is listed as a dependency, but its button is not implemented.
- Sign-up and forgot-password controls are currently placeholders.
- New, edited, deleted, and status-updated medicines are written to SQLite and
	then synchronized through `CloudSyncService`.
- On login, cloud medicines are restored only when the local medicine database
	is empty. Local data is therefore not automatically overwritten on every login.
- History reads prefer local history and use cloud history as a fallback.
- Caretaker dashboards read the owner's Firestore records directly and listen
	for live changes.
- Manual sync and restore exist in `sync_settings_screen.dart`, although the
	screen is not currently linked from the main dashboard.

## Alarm behavior

At startup, the app initializes the `alarm` package, Android Alarm Manager, and
local notifications, then reschedules future alarms found in SQLite. An alarm ID
is generated as:

```text
medicineId * 1000 + timeIndex
```

When an alarm rings, the app opens `AlarmScreen`:

1. `STOP` records the dose as `taken`, writes history, syncs the change, and stops the alarm.
2. `SNOOZE` schedules the reminder five minutes later.
3. After three snoozes, the dose is recorded as `not taken` and the alarm stops.

The Android callback also resets the local medicine state to `not taken` and
shows a notification. Alarm and notification behavior should be considered
Android-specific; equivalent iOS permission and background execution setup is
not present.

## Prerequisites

### Flutter application

- Flutter SDK with Dart SDK `^3.11.5`.
- Android Studio and an Android device/emulator for the complete alarm experience.
- A Firebase project. The repository is configured for project `bgi--login`.
- Firebase Authentication with Email/Password enabled.
- Cloud Firestore enabled.
- A test Firebase user before launching the login flow.

### ESP32 companion

- Arduino IDE 1.8.x or newer.
- An ESP32 board and USB cable.
- Wi-Fi access.
- Arduino libraries:
	- ArduinoJson
	- Adafruit MPU6050
	- Adafruit Unified Sensor
	- HTTPClient, normally included with ESP32 board support

The active sketch uses the two Adafruit MPU6050 dependencies even though the
older hardware README only lists ArduinoJson.

## Run the Flutter app

From the repository root:

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Useful release/build commands:

```bash
flutter build apk
flutter build ios
```

The Android Firebase file is [android/app/google-services.json](android/app/google-services.json).
If connecting this code to a different Firebase project, regenerate
`firebase_options.dart` and the platform Firebase configuration instead of
editing only the project ID.

## Firebase and Firestore setup

1. Create or select the Firebase project configured by the repository (`bgi--login` by default).
2. Enable Authentication and the Email/Password provider.
3. Create a Cloud Firestore database.
4. Install and authenticate the Firebase CLI:

	 ```bash
	 npm install -g firebase-tools
	 firebase login
	 firebase use --add
	 ```

	 Select project `bgi--login` when prompted.

5. Deploy the repository rules:

	 ```bash
	 firebase deploy --only firestore:rules
	 ```

More focused Firestore notes are available in [FIRESTORE_SETUP.md](FIRESTORE_SETUP.md).

### Security warning

The current rules allow unrestricted read and write access to the `medicines`
and `medicine_history` subcollections to support development and ESP32 REST
requests. This is not suitable for production. The comments in
[firestore.rules](firestore.rules) describe device validation, but the current
rules do not actually enforce it. Harden the rules and add authenticated device
access before deploying a real patient-data system.

## Configure and upload the ESP32

The short path is documented in [esp32_pillbox/QUICKSTART.md](esp32_pillbox/QUICKSTART.md);
the full firmware notes are in [esp32_pillbox/README.md](esp32_pillbox/README.md).

1. Install Arduino IDE and the ESP32 board package from Espressif.
2. Install ArduinoJson, Adafruit MPU6050, and Adafruit Unified Sensor through the Library Manager.
3. Open [esp32_pillbox/config.h](esp32_pillbox/config.h) and set:

	 ```cpp
	 #define WIFI_SSID "your_wifi_name"
	 #define WIFI_PASSWORD "your_wifi_password"
	 #define FIREBASE_API_KEY "your_web_api_key"
	 #define FIREBASE_PROJECT_ID "bgi--login"
	 #define USER_ID "firebase_user_uid"
	 #define DEVICE_ID "pillbox_001"
	 ```

4. Add `linkedDeviceId` with the same value as `DEVICE_ID` to each medicine at
	 `users/{USER_ID}/medicines/{medicineId}` in Firestore.
5. Open [esp32_pillbox/esp32_pillbox.ino](esp32_pillbox/esp32_pillbox.ino), select
	 the correct ESP32 board and serial port, and upload it.
6. Open Serial Monitor at `115200` baud. A successful startup connects to Wi-Fi,
	 initializes the Firestore client, and reports the synchronized medicines.

The active MPU6050 flow considers pitch or roll above 30 degrees a dispensing
gesture and marks an active alert as `not taken` after 15 minutes. The device
polls Firestore approximately once per second by default. Verify the actual
hardware wiring and adjust the sketch before relying on those defaults.

Never commit Wi-Fi passwords or production credentials. The ESP32 uses a Firebase
API key and unauthenticated REST requests, so this integration needs a secure
backend/device-authentication design before production use.

## Known limitations

- Selected repeat days and start dates are currently UI data; they are not persisted or evaluated by the scheduler.
- Weekly frequency currently behaves like a daily time.
- Editing medicine times does not cancel and recreate existing alarms.
- Deleting a medicine does not cancel its previously scheduled alarms.
- Alarm callback status updates do not themselves create a history record.
- Caretaker notifications can repeat while a time remains inside the five-minute monitoring window.
- iOS does not have the Android notification, full-screen alarm, or background setup used by the main alarm flow.
- The active ESP32 sketch does not filter fetched medicines by `linkedDeviceId`; it can load all medicines under the configured user.
- ESP32-generated history currently has incomplete metadata and is not used by the active MPU6050 path in every flow.
- [lib/database/database_helper_enhanced.dart](lib/database/database_helper_enhanced.dart) is an alternate/duplicate helper and is not imported by the application entry point.

## Repository layout

```text
lib/
	main.dart                 App initialization and alarm routing
	screens/                  Authentication, patient, caretaker, and alarm UI
	services/                 Alarms, notifications, cloud sync, callbacks
	database/                 SQLite helpers and migrations
	firebase_options.dart     Generated Firebase platform configuration
test/                       Flutter tests
esp32_pillbox/              Arduino firmware and hardware documentation
android/, ios/, web/, ...   Flutter platform runners
firestore.rules             Firestore security rules
firebase.json               Firebase CLI project configuration
```

## Testing and development notes

Run `flutter analyze` and `flutter test` after Dart changes. Test alarms on a
physical Android device when possible because exact alarms, notification
permissions, battery restrictions, and full-screen intents are platform/device
behaviors that an emulator may not reproduce accurately.

The default Flutter test in [test/widget_test.dart](test/widget_test.dart) should
be reviewed as the product evolves; Firebase initialization and platform alarm
services mean that end-to-end behavior is not covered by widget tests alone.

## Further documentation

- [FIRESTORE_SETUP.md](FIRESTORE_SETUP.md): Firebase CLI and rules deployment notes.
- [esp32_pillbox/QUICKSTART.md](esp32_pillbox/QUICKSTART.md): fast device setup.
- [esp32_pillbox/README.md](esp32_pillbox/README.md): firmware and REST integration details.
- [Flutter documentation](https://docs.flutter.dev/): framework and platform guidance.
