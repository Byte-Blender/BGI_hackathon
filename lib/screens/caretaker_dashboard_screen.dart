import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/cloud_sync_service.dart';
import '../services/notification_service.dart';

class CaretakerDashboardScreen extends StatefulWidget {
  final String ownerId;
  final String ownerEmail;

  const CaretakerDashboardScreen({super.key, required this.ownerId, required this.ownerEmail});

  @override
  State<CaretakerDashboardScreen> createState() => _CaretakerDashboardScreenState();
}

class _CaretakerDashboardScreenState extends State<CaretakerDashboardScreen> {
  List<Map<String, dynamic>> medicines = [];
  bool isLoading = true;
  late Stream<dynamic> _medicinesStream;

  late Stream<List<Map<String, dynamic>>> _historyStream;
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _setupRealtimeListener();
    _setupHistoryStreamListener();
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

  void _setupRealtimeListener() {
    // Listen to real-time medicine changes for the owner
    _medicinesStream = CloudSyncService.instance.medicinesStreamForUser(widget.ownerId);
    
    _medicinesStream.listen((snapshot) {
      setState(() {
        medicines = List<Map<String, dynamic>>.from(snapshot ?? []);
        isLoading = false;
      });

      // Check for upcoming alarms and notify caretaker
      _checkForUpcomingAlarms();
    }, onError: (e) {
      print('Error listening to medicines: $e');
      setState(() {
        isLoading = false;
      });
    });
  }

  void _checkForUpcomingAlarms() {
    final now = DateTime.now();

    for (final medicine in medicines) {
      final timesList = medicine['times'].toString().split(',').map((e) => e.trim()).toList();

      for (final timeStr in timesList) {
        try {
          final alarmTime = _parseTime(timeStr);
          final diff = alarmTime.difference(now).inMinutes;

          // Notify if alarm is within the next 5 minutes or just passed
          if (diff >= -2 && diff <= 5) {
            _showAlarmNotification(medicine['name'], medicine['dosage'], timeStr);
          }
        } catch (e) {
          print('Error parsing alarm time: $e');
        }
      }
    }
  }

