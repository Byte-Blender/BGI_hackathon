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

  Future<void> _stopAlarm() async {
    await DatabaseHelper.instance.recordMedicineHistoryForAlarmId(
      alarmId: widget.alarmId,
      status: 'taken',
    );
    await DatabaseHelper.instance.markMedicineTakenForAlarmId(widget.alarmId);
    await AlarmService.instance.stopAlarm(widget.alarmId);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _snoozeAlarm() async {
    final newCount = await DatabaseHelper.instance
        .incrementSnoozeCountForAlarmId(widget.alarmId);

    if (newCount >= 3) {
      await DatabaseHelper.instance.recordMedicineHistoryForAlarmId(
        alarmId: widget.alarmId,
        status: 'not taken',
      );
      await DatabaseHelper.instance.markMedicineNotTakenForAlarmId(
        widget.alarmId,
      );
      await AlarmService.instance.stopAlarm(widget.alarmId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Snoozed 3 times. Marked as not taken.'),
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.of(context).pop();
      }
      return;
    }

