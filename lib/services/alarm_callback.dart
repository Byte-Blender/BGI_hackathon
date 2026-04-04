import '../database/database_helper.dart';
import 'notification_service.dart';

/// Callback handler for AndroidAlarmManager
/// This function is called when a system-level alarm triggers (even if app is killed)
/// Must be a top-level function with @pragma('vm:entry-point')
@pragma('vm:entry-point')
Future<void> androidAlarmCallback(int alarmId) async {
  print("╔═══ ANDROID ALARM TRIGGERED ═══╗");
  print("Alarm ID: $alarmId");

  try {
    // Get all medicines to find the one matching this alarm ID
    final medicines = await DatabaseHelper.instance.getMedicines();

    String medicineName = 'Medicine';
    String dosage = '';

    // Find medicine and time index from alarm ID
    // Alarm ID pattern: medicine_id * 1000 + time_index
    for (var medicine in medicines) {
      final medicineId = medicine['id'] as int;
      final List<String> times = medicine['times']
          .toString()
          .split(',')
          .map((e) => e.trim())
          .toList();

