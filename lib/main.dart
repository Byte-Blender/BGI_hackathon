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

