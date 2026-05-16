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

  void _showAlarmNotification(String medicineName, String dosage, String time) {
    // Show toast-like notification to caretaker
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Patient Alert: $medicineName ($dosage) at $time'),
          backgroundColor: const Color(0xFF11B5AE),
          duration: const Duration(seconds: 5),
        ),
      );
    }

    // Also send system notification
    NotificationService.instance.showMedicineNotification(
      id: medicineName.hashCode,
      title: 'Patient Alarm: $medicineName',
      body: '$medicineName ($dosage) - Scheduled at $time',
    );
  }

  void _setupHistoryStreamListener() {
    // Listen to real-time medicine history changes for the patient
    _historyStream = CloudSyncService.instance.medicineHistoryStreamForUser(widget.ownerId);
  }

  String _formatDate(DateTime dateTime) {
    return '${dateTime.day.toString().padLeft(2, '0')}/${dateTime.month.toString().padLeft(2, '0')}/${dateTime.year}';
  }

  String _formatClock(DateTime dateTime) {
    final hour = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Patient: ${widget.ownerEmail}'),
        backgroundColor: const Color(0xFF11B5AE),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedTabIndex = 0;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: _selectedTabIndex == 0
                                ? const Color(0xFF11B5AE)
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Medicines',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _selectedTabIndex == 0
                                ? const Color(0xFF11B5AE)
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedTabIndex = 1;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: _selectedTabIndex == 1
                                ? const Color(0xFF11B5AE)
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'History',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _selectedTabIndex == 1
                                ? const Color(0xFF11B5AE)
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _selectedTabIndex == 0
                ? _buildMedicinesTab()
                : _buildHistoryTab(),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicinesTab() {
    return isLoading
        ? const Center(child: CircularProgressIndicator())
        : medicines.isEmpty
            ? const Center(child: Text('No medicines found for this patient'))
            : ListView.builder(
                itemCount: medicines.length,
                itemBuilder: (context, index) {
                  final m = medicines[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: ListTile(
                      title: Text(m['name'] ?? 'Unknown'),
                      subtitle: Text('${m['dosage'] ?? ''} • ${m['times'] ?? ''}'),
                    ),
                  );
                },
              );
  }

  Widget _buildHistoryTab() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _historyStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Error loading history: ${snapshot.error}'),
          );
        }

        final history = snapshot.data ?? [];
        if (history.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.history,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 20),
                Text(
                  'No history yet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: history.length,
          itemBuilder: (context, index) {
            final entry = history[index];
            final status = (entry['status']?.toString() ?? 'not taken').toLowerCase();
            final actionDateTime = DateTime.tryParse(entry['actionDateTime']?.toString() ?? '');
            final scheduledDateTime = DateTime.tryParse(entry['scheduledDateTime']?.toString() ?? '');
            final actionLabel = actionDateTime == null
                ? 'Unknown time'
                : '${_formatDate(actionDateTime)} • ${_formatClock(actionDateTime)}';
            final scheduledLabel = scheduledDateTime == null
                ? 'Unknown'
                : '${_formatDate(scheduledDateTime)} • ${_formatClock(scheduledDateTime)}';

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: status == 'taken'
                              ? Colors.green.shade50
                              : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          status == 'taken' ? Icons.check_circle : Icons.cancel,
                          color: status == 'taken' ? Colors.green : Colors.red,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry['medicineName']?.toString() ?? 'Medicine',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              entry['dosage']?.toString() ?? '',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      Chip(
                        label: Text(
                          status.toUpperCase(),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        backgroundColor: status == 'taken'
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HistoryBadge(label: 'Scheduled', value: scheduledLabel),
                      _HistoryBadge(label: 'Actioned', value: actionLabel),
                      _HistoryBadge(
                        label: 'Compartment',
                        value: entry['compartmentNumber']?.toString() == '0'
                            ? 'Not assigned'
                            : 'Box ${entry['compartmentNumber']}',
                      ),
                      _HistoryBadge(
                        label: 'Snoozes',
                        value: entry['snoozeCount']?.toString() ?? '0',
                      ),
                    ],
                  ),
                  if ((entry['notes']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Notes: ${entry['notes']}',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _logout() async {
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Logout'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        // Clear saved role
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('user_role');
        print('✓ Cleared user role');

        // Sign out from Firebase
        await FirebaseAuth.instance.signOut();

        if (mounted) {
          Navigator.of(context).pushNamedAndRemoveUntil(
            '/',
            (route) => false,
          );
        }
      }
    } catch (e) {
      print('Error during logout: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logout failed: $e')),
      );
    }
  }
}

class _HistoryBadge extends StatelessWidget {
  final String label;
  final String value;

  const _HistoryBadge({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6ECEB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 140,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
