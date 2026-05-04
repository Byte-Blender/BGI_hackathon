import 'package:flutter/material.dart';
import '../database/database_helper.dart';

class MediAdherePillboxScreen extends StatefulWidget {
  const MediAdherePillboxScreen({super.key});

  @override
  State<MediAdherePillboxScreen> createState() =>
      _MediAdherePillboxScreenState();
}

class _MediAdherePillboxScreenState extends State<MediAdherePillboxScreen> {
  List<Map<String, dynamic>> medicines = [];
  final List<String> daysOfWeek = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  final List<bool> selectedDays = [true, true, true, true, true, true, false];

  @override
  void initState() {
    super.initState();
    fetchMedicines();
  }

  Future<void> fetchMedicines() async {
    try {
      final data = await DatabaseHelper.instance.getMedicines();
      setState(() {
        medicines = data;
      });
    } catch (e) {
      print("ERROR FETCHING MEDICINES: $e");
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF11B5AE),
        title: const Text(
          'MediAdhere Pillbox',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // MEDICINE COMPARTMENTS GRID
              const Text(
                "Your Medicines",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 20),

