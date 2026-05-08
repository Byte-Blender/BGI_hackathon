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

  // GET NEXT UPCOMING MEDICINE
  Map<String, dynamic>? getNextMedicine() {
    if (todaySchedule.isEmpty) {
      return null;
    }

    final now = DateTime.now();
    print(
      "CURRENT TIME: ${now.hour}:${now.minute} (${now.hour}:${now.minute.toString().padLeft(2, '0')})",
    );

    // FIND UPCOMING MEDICINE
    for (var medicine in todaySchedule) {
      final medicineTime = parseTime(medicine['time']);

      print(
        "Medicine: ${medicine['name']} at ${medicine['time']} -> Parsed: ${medicineTime.hour}:${medicineTime.minute.toString().padLeft(2, '0')} - After now? ${medicineTime.isAfter(now)}",
      );

      if (medicineTime.isAfter(now)) {
        print(
          "NEXT MEDICINE FOUND: ${medicine['name']} at ${medicine['time']}",
        );
        return medicine;
      }
    }

    // IF ALL MEDICINES ARE OVER
    print("NO UPCOMING MEDICINES TODAY");
    return null;
  }

  // GET TIME REMAINING UNTIL NEXT MEDICINE
  String getTimeRemaining(String medicineTime) {
    final now = DateTime.now();
    final nextTime = parseTime(medicineTime);

    final difference = nextTime.difference(now);

    if (difference.isNegative) {
      return 'Overdue';
    }

    final hours = difference.inHours;
    final minutes = difference.inMinutes % 60;

    if (hours == 0) {
      return 'In $minutes min';
    } else {
      return 'In $hours h ${minutes} min';
    }
  }

  // FETCH MEDICINES
  Future<void> fetchMedicines() async {
    try {
      final data = await DatabaseHelper.instance.getMedicines();

      List<Map<String, dynamic>> schedule = [];

      // CREATE FLAT SCHEDULE
      for (var medicine in data) {
        List<String> times = medicine['times']
            .toString()
            .split(',')
            .map((e) => e.trim())
            .toList();

        for (var time in times) {
          if (time.isEmpty) continue;

          schedule.add({
            'id': medicine['id'],
            'name': medicine['name'],
            'dosage': medicine['dosage'],
            'time': time,
            'notes': medicine['notes'],
            'frequency': medicine['frequency'],
          });
        }
      }

      // SORT BY TIME - NOW HANDLED BY SQLite ORDER BY
      // schedule.sort((a, b) {
      //   final timeA = parseTime(a['time']);
      //   final timeB = parseTime(b['time']);
      //   return timeA.compareTo(timeB);
      // });

      setState(() {
        medicines = data;
        todaySchedule = schedule;
      });
    } catch (e) {
      print("ERROR FETCHING MEDICINES: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    fetchMedicines();
    _historyFuture = DatabaseHelper.instance.getMedicineHistory();

    // Refresh UI every 30 seconds to update next medicine display
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() {});
        if (_currentIndex == 2 || _currentIndex == 3) {
          fetchHistory();
        }
      }
    });
  }

  Future<void> fetchHistory() async {
    setState(() {
      _historyFuture = _loadHistoryWithCloudFallback();
    });
  }

  Future<List<Map<String, dynamic>>> _loadHistoryWithCloudFallback() async {
    final localHistory = await DatabaseHelper.instance.getMedicineHistory();
    if (localHistory.isNotEmpty) {
      return localHistory;
    }

    return await CloudSyncService.instance.getMedicineHistoryFromCloud();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      body: _buildCurrentScreen(),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton(
              backgroundColor: const Color(0xFF11B5AE),
              child: const Icon(Icons.add, color: Colors.white, size: 30),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AddMedicineScreen(),
                  ),
                );
                fetchMedicines();
              },
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF11B5AE),
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });

          if (index == 2 || index == 3) {
            fetchHistory();
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(
            icon: Icon(Icons.medication),
            label: "Medicines",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: "History"),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: "Reports",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }

  Widget _buildCurrentScreen() {
    switch (_currentIndex) {
      case 0:
        return _buildHomeScreen();
      case 1:
        return const MedicinesScreen();
      case 2:
        return _buildHistoryScreen();
      case 3:
        return _buildReportsScreen();
      case 4:
        return _buildProfileScreen();
      default:
        return _buildHomeScreen();
    }
  }

  Widget _buildHomeScreen() {
    final nextMedicine = getNextMedicine();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              // HEADER
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,

                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      const Text(
                        "Hello, Shreyansh 👋",
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        "Take care and stay healthy!",
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),

                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'logout') {
                        _logout();
                      }
                    },
                    itemBuilder: (BuildContext context) => [
                      const PopupMenuItem(
                        value: 'logout',
                        child: Row(
                          children: [
                            Icon(Icons.logout, size: 18),
                            SizedBox(width: 8),
                            Text('Logout'),
                          ],
                        ),
                      ),
                    ],
                    child: const Icon(Icons.menu, size: 30),
                  ),
                ],
              ),

              const SizedBox(height: 25),

              // MEDIADHERE PILLBOX BUTTON
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MediAdherePillboxScreen(),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(20),

                  decoration: BoxDecoration(
                    color: const Color(0xFF11B5AE),

                    borderRadius: BorderRadius.circular(20),

                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),

                        blurRadius: 10,

                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),

                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,

                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            const Text(
                              "MediAdhere Pillbox",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),

                            const SizedBox(height: 8),

                            Text(
                              "View your medicine storage",
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Icon(
                        Icons.arrow_forward_ios,
                        color: Colors.white,
                        size: 24,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 25),

              // NEXT MEDICINE CARD
              if (nextMedicine != null)
                Container(
                  padding: const EdgeInsets.all(20),

                  decoration: BoxDecoration(
                    color: Colors.white,

                    borderRadius: BorderRadius.circular(20),

                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),

                        blurRadius: 10,

                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),

                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,

                        children: [
                          const Text(
                            "Next Medicine",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          Text(
                            "View All",
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),

                            decoration: BoxDecoration(
                              color: Colors.red.shade50,

                              borderRadius: BorderRadius.circular(15),
                            ),

                            child: const Icon(
                              Icons.medication,
                              color: Colors.red,
                            ),
                          ),

                          const SizedBox(width: 15),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,

                              children: [
                                Text(
                                  nextMedicine!['name'],
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),

                                const SizedBox(height: 5),

                                Text(
                                  nextMedicine!['dosage'],
                                  style: const TextStyle(color: Colors.grey),
                                ),
                              ],
                            ),
                          ),

                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatTimeForDisplay(nextMedicine!['time']),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  getTimeRemaining(nextMedicine!['time']),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 25),

              // TODAY'S SCHEDULE TITLE
              const Text(
                "Today's Schedule",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 15),

              // DYNAMIC SCHEDULE LIST
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(15),

                  decoration: BoxDecoration(
                    color: Colors.white,

                    borderRadius: BorderRadius.circular(20),

                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),

                        blurRadius: 10,

                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),

                  child: todaySchedule.isEmpty
                      ? const Center(
                          child: Text(
                            "No Medicines Added Yet",
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: todaySchedule.length,

                          itemBuilder: (context, index) {
                            final item = todaySchedule[index];

                            return ScheduleTile(
                              time: formatTimeForDisplay(item['time']),

                              medicine: item['name'],

                              dose: item['dosage'],

                              iconColor: Colors.orange,
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // HISTORY SCREEN PLACEHOLDER
  Widget _buildHistoryScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF11B5AE),
        title: const Text(
          'History',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
      ),
      body: RefreshIndicator(
        onRefresh: fetchHistory,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _historyFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return ListView(
                children: const [
                  SizedBox(height: 240),
                  Center(child: CircularProgressIndicator()),
                ],
              );
            }

            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 240),
                  Center(
                    child: Text('Failed to load history: ${snapshot.error}'),
                  ),
                ],
              );
            }

            final history = snapshot.data ?? const <Map<String, dynamic>>[];

            if (history.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 220),
                  Icon(Icons.history, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      'No history yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Taken and not taken logs will appear here',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  ),
                ],
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: history.length,
              itemBuilder: (context, index) {
                final entry = history[index];
                final status = (entry['status']?.toString() ?? 'not taken')
                    .toLowerCase();
                final actionDateTime = DateTime.tryParse(
                  entry['actionDateTime']?.toString() ?? '',
                );
                final scheduledDateTime = DateTime.tryParse(
                  entry['scheduledDateTime']?.toString() ?? '',
                );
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
                              status == 'taken'
                                  ? Icons.check_circle
                                  : Icons.cancel,
                              color: status == 'taken'
                                  ? Colors.green
                                  : Colors.red,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry['medicineName']?.toString() ??
                                      'Medicine',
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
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
                          _HistoryBadge(
                            label: 'Scheduled',
                            value: scheduledLabel,
                          ),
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
        ),
      ),
    );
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

  // REPORTS SCREEN PLACEHOLDER
  Widget _buildReportsScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF11B5AE),
        title: const Text(
          'Reports',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
      ),
      body: RefreshIndicator(
        onRefresh: fetchHistory,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _historyFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return ListView(
                children: const [
                  SizedBox(height: 240),
                  Center(child: CircularProgressIndicator()),
                ],
              );
            }

            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 240),
                  Center(
                    child: Text('Failed to load reports: ${snapshot.error}'),
                  ),
                ],
              );
            }

            final history = snapshot.data ?? const <Map<String, dynamic>>[];
            final report = _buildReportSummary(history);

            if (history.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 220),
                  Icon(Icons.bar_chart, size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 20),
                  Center(
                    child: Text(
                      'No history data yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Reports and predictions will appear after medicine activity is logged',
                      style: TextStyle(color: Colors.grey.shade500),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildReportHeroCard(report),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Adherence',
                        value: '${report.adherenceRate.toStringAsFixed(0)}%',
                        subtitle: '${report.takenCount}/${report.totalEntries} taken',
                        icon: Icons.check_circle,
                        iconColor: Colors.green,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Predicted',
                        value: '${report.predictedAdherence.toStringAsFixed(0)}%',
                        subtitle: 'Next dose success',
                        icon: Icons.auto_graph,
                        iconColor: const Color(0xFF11B5AE),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Missed',
                        value: report.missedCount.toString(),
                        subtitle: 'Logs not taken',
                        icon: Icons.cancel,
                        iconColor: Colors.red,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Tracked',
                        value: report.uniqueMedicines.toString(),
                        subtitle: 'Medicines in history',
                        icon: Icons.medication,
                        iconColor: Colors.orange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: '7-Day Trend',
                  child: report.dailyTrend.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text('Not enough recent data to show a trend'),
                        )
                      : SizedBox(
                          height: 190,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: report.dailyTrend.map((point) {
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${point.percentage.toStringAsFixed(0)}%',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        height: 110,
                                        alignment: Alignment.bottomCenter,
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade200,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: FractionallySizedBox(
                                          heightFactor: (point.percentage / 100).clamp(0.05, 1.0),
                                          widthFactor: 1,
                                          alignment: Alignment.bottomCenter,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: point.percentage >= 80
                                                  ? Colors.green
                                                  : point.percentage >= 60
                                                      ? const Color(0xFF11B5AE)
                                                      : Colors.orange,
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        point.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Prediction Summary',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.predictionLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        report.predictionDetail,
                        style: TextStyle(color: Colors.grey.shade700, height: 1.4),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          minHeight: 10,
                          value: report.predictedAdherence / 100,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            report.predictedAdherence >= 80
                                ? Colors.green
                                : report.predictedAdherence >= 60
                                    ? const Color(0xFF11B5AE)
                                    : Colors.orange,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Most active medicine: ${report.topMedicine}',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildSectionCard(
                  title: 'Recent Activity',
                  child: Column(
                    children: report.recentItems.map((entry) {
                      final status = entry['status']?.toString().toLowerCase() ?? 'not taken';
                      final actionDateTime = DateTime.tryParse(entry['actionDateTime']?.toString() ?? '');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: status == 'taken' ? Colors.green.shade50 : Colors.red.shade50,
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
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    actionDateTime == null
                                        ? 'Unknown time'
                                        : '${_formatDate(actionDateTime)} • ${_formatClock(actionDateTime)}',
                                    style: TextStyle(color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: status == 'taken' ? Colors.green : Colors.red,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

  }

  _ReportSummary _buildReportSummary(List<Map<String, dynamic>> history) {
    final normalizedHistory = history
        .where((entry) => (entry['actionDateTime']?.toString() ?? '').isNotEmpty)
        .toList();

    final totalEntries = normalizedHistory.length;
    final takenCount = normalizedHistory.where((entry) => _isTakenStatus(entry['status'])).length;
    final missedCount = totalEntries - takenCount;

    final medicineCounts = <String, int>{};
    final medicineTakenCounts = <String, int>{};
    final dailyBuckets = <DateTime, List<Map<String, dynamic>>>{};

    for (final entry in normalizedHistory) {
      final medicineName = entry['medicineName']?.toString().trim();
      final key = medicineName == null || medicineName.isEmpty ? 'Medicine' : medicineName;
      medicineCounts[key] = (medicineCounts[key] ?? 0) + 1;
      if (_isTakenStatus(entry['status'])) {
        medicineTakenCounts[key] = (medicineTakenCounts[key] ?? 0) + 1;
      }

      final actionDateTime = DateTime.tryParse(entry['actionDateTime']?.toString() ?? '');
      if (actionDateTime == null) continue;
      final dayKey = DateTime(actionDateTime.year, actionDateTime.month, actionDateTime.day);
      dailyBuckets.putIfAbsent(dayKey, () => []).add(entry);
    }

    final sortedDays = dailyBuckets.keys.toList()..sort();
    final recentDays = sortedDays.length <= 7 ? sortedDays : sortedDays.sublist(sortedDays.length - 7);
    final dailyTrend = recentDays.map((day) {
      final entries = dailyBuckets[day] ?? const <Map<String, dynamic>>[];
      final taken = entries.where((entry) => _isTakenStatus(entry['status'])).length;
      final percentage = entries.isEmpty ? 0.0 : (taken / entries.length) * 100;
      return _TrendPoint(label: _formatShortDay(day), percentage: percentage);
    }).toList();

    final recentEntries = normalizedHistory.reversed.take(10).toList();
    final recentTaken = recentEntries.where((entry) => _isTakenStatus(entry['status'])).length;
    final recentAdherence = recentEntries.isEmpty ? 0.0 : recentTaken / recentEntries.length;
    final overallAdherence = totalEntries == 0 ? 0.0 : takenCount / totalEntries;
    final predictedAdherence = ((recentAdherence * 0.7) + (overallAdherence * 0.3)) * 100;

    final topMedicine = medicineCounts.entries.isEmpty
        ? 'Medicine'
        : medicineCounts.entries
            .map((entry) {
              final taken = medicineTakenCounts[entry.key] ?? 0;
              final score = entry.value == 0 ? 0.0 : taken / entry.value;
              return MapEntry(entry.key, score);
            })
            .reduce((a, b) => a.value >= b.value ? a : b)
            .key;

    final predictionLabel = predictedAdherence >= 80
        ? 'Strong adherence pattern'
        : predictedAdherence >= 60
            ? 'Moderate adherence pattern'
            : 'Adherence risk detected';

    final predictionDetail = predictedAdherence >= 80
        ? 'History shows a consistent follow-through pattern. Based on the latest logs, the next dose cycle is likely to stay on track.'
        : predictedAdherence >= 60
            ? 'Your history is mixed but stable. A few reminders could improve the next cycle prediction.'
            : 'Recent logs show missed doses or repeated non-taken entries. Consider tighter reminders, caretaker support, or a simpler routine.';

    return _ReportSummary(
      totalEntries: totalEntries,
      takenCount: takenCount,
      missedCount: missedCount,
      uniqueMedicines: medicineCounts.length,
      adherenceRate: overallAdherence * 100,
      predictedAdherence: predictedAdherence,
      topMedicine: topMedicine,
      recentItems: recentEntries.reversed.toList(),
      dailyTrend: dailyTrend,
      predictionLabel: predictionLabel,
      predictionDetail: predictionDetail,
    );
  }

  bool _isTakenStatus(dynamic status) {
    return status?.toString().toLowerCase() == 'taken';
  }

  Widget _buildReportHeroCard(_ReportSummary report) {
    final accentColor = report.predictedAdherence >= 80
        ? Colors.green
        : report.predictedAdherence >= 60
            ? const Color(0xFF11B5AE)
            : Colors.orange;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accentColor.withOpacity(0.95), accentColor.withOpacity(0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Report Snapshot',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            report.predictionLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Predicted adherence: ${report.predictedAdherence.toStringAsFixed(0)}%',
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
          const SizedBox(height: 12),
          Text(
            report.predictionDetail,
            style: const TextStyle(color: Colors.white, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({required String title, required Widget child}) {
    return Container(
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
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  String _formatShortDay(DateTime dateTime) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[dateTime.weekday - 1];
  }

  // PROFILE SCREEN PLACEHOLDER
  Widget _buildProfileScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF11B5AE),
        title: const Text(
          'Profile',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        centerTitle: false,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            const Text(
              'Profile',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              'Manage sharing and caretaker access.',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.family_restroom,
                  color: Color(0xFF11B5AE),
                ),
                title: const Text('Link Caretaker'),
                subtitle: const Text(
                  'Add a caretaker by email so they can view your medicines',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LinkCaretakerScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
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
          Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
        }
      }
    } catch (e) {
      print('Error during logout: $e');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Logout failed: $e')));
    }
  }
}

class _ReportSummary {
  final int totalEntries;
  final int takenCount;
  final int missedCount;
  final int uniqueMedicines;
  final double adherenceRate;
  final double predictedAdherence;
  final String topMedicine;
  final List<Map<String, dynamic>> recentItems;
  final List<_TrendPoint> dailyTrend;
  final String predictionLabel;
  final String predictionDetail;

  const _ReportSummary({
    required this.totalEntries,
    required this.takenCount,
    required this.missedCount,
    required this.uniqueMedicines,
    required this.adherenceRate,
    required this.predictedAdherence,
    required this.topMedicine,
    required this.recentItems,
    required this.dailyTrend,
    required this.predictionLabel,
    required this.predictionDetail,
  });
}

class _TrendPoint {
  final String label;
  final double percentage;

  const _TrendPoint({required this.label, required this.percentage});
}

// OLD SCAFFOLD CODE (REMOVED - NOW SPLIT INTO SCREENS)
/*
OLD FLOATING ACTION BUTTON
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF11B5AE),

        child: const Icon(Icons.add, color: Colors.white, size: 30),

        onPressed: () async {
          await Navigator.push(
            context,

            MaterialPageRoute(builder: (context) => const AddMedicineScreen()),
          );

          fetchMedicines();
        },
      ),

      // BOTTOM NAVIGATION
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,

        selectedItemColor: const Color(0xFF11B5AE),

        unselectedItemColor: Colors.grey,

        type: BottomNavigationBarType.fixed,

        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),

          BottomNavigationBarItem(
            icon: Icon(Icons.medication),
            label: "Medicines",
          ),

          BottomNavigationBarItem(icon: Icon(Icons.history), label: "History"),

          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart),
            label: "Reports",
          ),

          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
*/

// SCHEDULE TILE WIDGET
class ScheduleTile extends StatelessWidget {
  final String time;
  final String medicine;
  final String dose;

  final Color iconColor;

  const ScheduleTile({
    super.key,
    required this.time,
    required this.medicine,
    required this.dose,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),

      child: Row(
        children: [
          SizedBox(
            width: 80,

            child: Text(
              time,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),

          Container(
            padding: const EdgeInsets.all(10),

            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),

              shape: BoxShape.circle,
            ),

            child: Icon(Icons.medication, color: iconColor),
          ),

          const SizedBox(width: 15),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  medicine,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 3),

                Text(dose, style: const TextStyle(color: Colors.grey)),
              ],
            ),
          ),

          const Icon(Icons.access_time, color: Colors.grey),
        ],
      ),
    );
  }
}

class _HistoryBadge extends StatelessWidget {
  final String label;
  final String value;

  const _HistoryBadge({required this.label, required this.value});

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
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
