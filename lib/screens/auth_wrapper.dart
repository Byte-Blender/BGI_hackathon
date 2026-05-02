import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'onboarding_screen.dart';
import 'dashboard_screen.dart';
import 'caretaker_select_owner_screen.dart';
import '../database/database_helper.dart';
import '../services/alarm_service.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  late Stream<User?> authStream;

  @override
  void initState() {
    super.initState();
    authStream = FirebaseAuth.instance.authStateChanges();
  }

  Future<String?> _getSavedRole() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('user_role');
    } catch (e) {
      print('Error getting saved role: $e');
      return null;
    }
  }

  // Restore and reschedule for patient login
  Future<void> _restoreCloudDataAndReschedule() async {
    try {
      final localMedicines = await DatabaseHelper.instance.getMedicines();
      print('📱 Local medicines count: ${localMedicines.length}');

      if (localMedicines.isNotEmpty) {
        print('Local medicines already exist, skipping cloud restore');
        return;
      }

      print('☁️ No local medicines found, attempting to restore from Firestore...');
      final restored = await DatabaseHelper.instance.restoreFromCloud();
      print('📥 Restore result: $restored');

      if (!restored) {
        print('Cloud restore failed or found no medicines');
        return;
      }

      final medicines = await DatabaseHelper.instance.getMedicines();
      print('📊 Restored ${medicines.length} medicines from cloud');

      // Reschedule all alarms
      for (var medicine in medicines) {
        final times = medicine['times'].toString().split(',').map((e) => e.trim()).toList();
        for (var i = 0; i < times.length; i++) {
          final alarmTime = _parseTime(times[i]);
          if (alarmTime.isBefore(DateTime.now())) continue;

          final alarmId = (medicine['id'] as int) * 1000 + i;
          print('⏰ Scheduling alarm $alarmId for ${medicine['name']}');

          await AlarmService.instance.setAlarm(
            id: alarmId,
            title: 'Medicine Reminder',
            body: '${medicine['name']} - ${medicine['dosage']}',
            alarmTime: alarmTime,
          );
        }
      }
      print('✓ All alarms rescheduled successfully');
    } catch (e) {
      print('Error during restore and reschedule: $e');
    }
  }

  DateTime _parseTime(String time) {
    final now = DateTime.now();
    try {
      final cleaned = time.trim().toUpperCase();

      if (!cleaned.contains('AM') && !cleaned.contains('PM')) {
        final parts = cleaned.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        return DateTime(now.year, now.month, now.day, hour, minute);
      }

      final parts = cleaned.split(' ');
      if (parts.length < 2) return now;

      final hm = parts[0].split(':');
      var hour = int.parse(hm[0]);
      final minute = int.parse(hm[1]);
      final period = parts[1].trim();

      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour = 0;

      return DateTime(now.year, now.month, now.day, hour, minute);
    } catch (e) {
      print('TIME PARSE ERROR: $e for time: $time');
      return now;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: authStream,
      builder: (context, snapshot) {
        // Loading state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // User not logged in
        if (!snapshot.hasData || snapshot.data == null) {
          return const OnboardingScreen();
        }

        // User is logged in - check saved role and route accordingly
        return FutureBuilder<String?>(
          future: _getSavedRole(),
          builder: (context, roleSnapshot) {
            if (roleSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final role = roleSnapshot.data ?? 'patient';

            if (role == 'caretaker') {
              return const CaretakerSelectOwnerScreen();
            } else {
              // Auto-restore for patient on login if needed
              _restoreCloudDataAndReschedule();
              return const DashboardScreen();
            }
          },
        );
      },
    );
  }
}
