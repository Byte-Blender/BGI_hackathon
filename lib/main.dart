import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:alarm/alarm.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'database/database_helper.dart';
import 'services/alarm_service.dart';
import 'services/notification_service.dart';
import 'services/alarm_callback.dart';

import 'firebase_options.dart';
import 'screens/auth_wrapper.dart';
import 'screens/alarm_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // FIREBASE
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // ALARM INIT
  await Alarm.init();

  // ANDROID ALARM MANAGER INIT (For persistent system-level alarms)
  await AndroidAlarmManager.initialize();

  // NOTIFICATION INIT
  await NotificationService.instance.initNotification();

  // RESCHEDULE ALARMS ON APP STARTUP
  await _rescheduleAlarmsOnStartup();

  runApp(const MediAdhereApp());
}

// RESCHEDULE ALL ALARMS FROM DATABASE ON APP STARTUP
Future<void> _rescheduleAlarmsOnStartup() async {
  try {
    print("═══ RESCHEDULING ALARMS ON STARTUP ═══");

    final medicines = await DatabaseHelper.instance.getMedicines();

    if (medicines.isEmpty) {
      print("No medicines found in database");
      return;
    }

    int totalAlarmsScheduled = 0;

    for (var medicine in medicines) {
      final List<String> times = medicine['times']
          .toString()
          .split(',')
          .map((e) => e.trim())
          .toList();

      for (int i = 0; i < times.length; i++) {
        try {
          final alarmTime = _parseTime(times[i]);
          final now = DateTime.now();

          // Only schedule if time is in the future
          if (alarmTime.isAfter(now)) {
            final alarmId = medicine['id'] * 1000 + i;

            await AlarmService.instance.setAlarm(
              id: alarmId,
              title: 'Medicine Reminder',
              body: '${medicine['name']} - ${medicine['dosage']}',
              alarmTime: alarmTime,
            );

            totalAlarmsScheduled++;
            print(
              "✓ Alarm scheduled: ${medicine['name']} at ${alarmTime.hour}:${alarmTime.minute.toString().padLeft(2, '0')}",
            );
          }
        } catch (e) {
          print("✗ Error scheduling alarm for ${medicine['name']}: $e");
        }
      }
    }

    print("═══ RESCHEDULING COMPLETE ═══");
    print("Total alarms scheduled: $totalAlarmsScheduled");
  } catch (e) {
    print("ERROR RESCHEDULING ALARMS: $e");
  }
}

// PARSE TIME STRING TO DATETIME (SAME LOGIC AS DASHBOARD)
DateTime _parseTime(String time) {
  final now = DateTime.now();

  try {
    final cleaned = time.trim().toUpperCase();

    // Handle 24-hour format (HH:MM)
    if (!cleaned.contains('AM') && !cleaned.contains('PM')) {
      final parts = cleaned.split(':');
      int hour = int.parse(parts[0]);
      int minute = int.parse(parts[1]);
      return DateTime(now.year, now.month, now.day, hour, minute);
    }

    // Handle old 12-hour format for backwards compatibility
    final parts = cleaned.split(' ');
    if (parts.length < 2) {
      return now;
    }

    final hm = parts[0].split(':');
    int hour = int.parse(hm[0]);
    int minute = int.parse(hm[1]);
    final period = parts[1].trim();

    if (period == 'PM' && hour != 12) {
      hour += 12;
    }
    if (period == 'AM' && hour == 12) {
      hour = 0;
    }

    return DateTime(now.year, now.month, now.day, hour, minute);
  } catch (e) {
    print("TIME PARSE ERROR: $e for time: $time");
    return now;
  }
}

class MediAdhereApp extends StatefulWidget {
  const MediAdhereApp({super.key});

  @override
  State<MediAdhereApp> createState() => _MediAdhereAppState();
}

class _MediAdhereAppState extends State<MediAdhereApp> {
  final navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    listenToAlarms();
  }

  void listenToAlarms() {
    Alarm.ringStream.stream.listen((alarmSettings) {
      // Extract medicine info from the notification body
      final parts = alarmSettings.notificationSettings.body.split(' - ');
      final medicineName = parts.isNotEmpty ? parts[0] : 'Medicine';
      final dosage = parts.length > 1 ? parts[1] : '';

      // Navigate to alarm screen
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (context) => AlarmScreen(
            alarmId: alarmSettings.id,
            medicineName: medicineName,
            dosage: dosage,
          ),
          fullscreenDialog: true,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      home: const AuthWrapper(),
    );
  }
}
