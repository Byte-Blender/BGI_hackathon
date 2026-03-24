import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../database/database_helper.dart';
import '../services/alarm_service.dart';

class AddMedicineScreen extends StatefulWidget {
  final Map<String, dynamic>? medicine;

  const AddMedicineScreen({super.key, this.medicine});

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  // Controllers
  final TextEditingController medicineController = TextEditingController();

  final TextEditingController dosageController = TextEditingController();

  final TextEditingController notesController = TextEditingController();

  // Edit Mode Flag
  bool isEdit = false;

  // Dropdown Value
  String frequency = "Twice a day";

  // Selected Date
  DateTime selectedDate = DateTime.now();

  // Time List
  List<String> medicineTimes = [];

  // Custom frequency count controller (1..50)
  final TextEditingController customCountController = TextEditingController();

  // Pill box assignment
  bool addToPillBox = false;
  int? selectedCompartmentNumber;
  List<int> availableCompartments = [1, 2, 3, 4, 5, 6];
  bool loadingCompartments = true;

  // Selected Days
  List<bool> selectedDays = [false, true, true, true, true, true, false];

  final List<String> days = ["S", "M", "T", "W", "T", "F", "S"];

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

        DateTime alarmDateTime = DateTime(
          now.year,
          now.month,
          now.day,
          hour,
          minute,
        );

        // If the time has already passed today, set it for tomorrow
        if (alarmDateTime.isBefore(now)) {
          alarmDateTime = alarmDateTime.add(const Duration(days: 1));
        }

        return alarmDateTime;
      }

