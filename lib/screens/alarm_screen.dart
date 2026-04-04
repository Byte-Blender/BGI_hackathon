import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../services/alarm_service.dart';

class AlarmScreen extends StatefulWidget {
  final int alarmId;
  final String medicineName;
  final String dosage;

  const AlarmScreen({
    super.key,
    required this.alarmId,
    required this.medicineName,
    required this.dosage,
  });

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> with WidgetsBindingObserver {
  late int _snoozeCount;

  @override
  void initState() {
    super.initState();
    _snoozeCount = 0;
    WidgetsBinding.instance.addObserver(this);
    _loadCurrentSnoozeCount();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadCurrentSnoozeCount() async {
    final medicine = await DatabaseHelper.instance.getMedicineByAlarmId(
      widget.alarmId,
    );
    if (!mounted || medicine == null) return;

    setState(() {
      _snoozeCount =
          int.tryParse(medicine['snoozeCount']?.toString() ?? '') ?? 0;
    });
  }

