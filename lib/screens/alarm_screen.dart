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

    await AlarmService.instance.snoozeAlarm(
      id: widget.alarmId,
      title: 'Medicine Reminder 💊',
      body: '${widget.medicineName} - ${widget.dosage}',
      snoozeInterval: const Duration(minutes: 5),
    );

    if (mounted) {
      setState(() {
        _snoozeCount = newCount;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Snoozed for 5 minutes ($_snoozeCount/3)'),
          duration: const Duration(seconds: 2),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8F5E9),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // ALARM ICON
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.red.withOpacity(0.2),
                    ),
                    padding: const EdgeInsets.all(30),
                    child: const Icon(
                      Icons.notifications_active,
                      size: 80,
                      color: Colors.red,
                    ),
                  ),

                  const SizedBox(height: 40),

                  // TITLE
                  const Text(
                    'Time to take your medicine!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // MEDICINE DETAILS
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Text(
                          widget.medicineName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Dosage: ${widget.dosage}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // SNOOZE COUNT
                  if (_snoozeCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Text(
                        'Snoozed $_snoozeCount/3 times',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.orange.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                  // BUTTONS
                  Column(
                    children: [
                      // SNOOZE BUTTON
                      SizedBox(
                        width: double.infinity,
                        height: 60,
                        child: ElevatedButton(
                          onPressed: _snoozeAlarm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'SNOOZE (5 min)',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 15),

                      // STOP BUTTON
                      SizedBox(
                        width: double.infinity,
                        height: 60,
                        child: ElevatedButton(
                          onPressed: _stopAlarm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'STOP',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
