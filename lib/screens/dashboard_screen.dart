import 'package:flutter/material.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../services/cloud_sync_service.dart';
import 'add_medicine_screen.dart';
import 'mediadhere_pillbox_screen.dart';
import 'medicines_screen.dart';
import 'link_caretaker_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // DATABASE MEDICINES
  List<Map<String, dynamic>> medicines = [];

  // TODAY'S SCHEDULE (FLATTENED)
  List<Map<String, dynamic>> todaySchedule = [];

  // TIMER FOR PERIODIC REFRESH
  Timer? _refreshTimer;

  // CURRENT NAVIGATION INDEX
  int _currentIndex = 0;

  // HISTORY FUTURE
  Future<List<Map<String, dynamic>>>? _historyFuture;

  // PARSE TIME STRING TO DATETIME
  DateTime parseTime(String time) {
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

      // Handle old 12-hour format (HH:MM AM/PM) for backwards compatibility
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

  // CONVERT 24-HOUR FORMAT TO 12-HOUR FORMAT FOR DISPLAY
  String formatTimeForDisplay(String time24) {
    try {
      // If it already has AM/PM, it's in old format, return as is
      if (time24.contains('AM') || time24.contains('PM')) {
        return time24;
      }

      final parts = time24.split(':');
      int hour = int.parse(parts[0]);
      final minute = parts[1];

      String period = 'AM';
      if (hour >= 12) {
        period = 'PM';
        if (hour > 12) {
          hour -= 12;
        }
      }
      if (hour == 0) {
        hour = 12;
      }

      return '$hour:$minute $period';
    } catch (e) {
      return time24;
    }
  }

