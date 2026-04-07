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

      for (int i = 0; i < times.length; i++) {
        if (medicineId * 1000 + i == alarmId) {
          medicineName = medicine['name'] as String;
          dosage = medicine['dosage'] as String;
          print("✓ Found medicine: $medicineName at ${times[i]}");
          break;
        }
      }
    }

    // Reset the reminder state when the alarm actually rings.
    await DatabaseHelper.instance.markMedicinePendingForAlarmId(alarmId);

    // Show notification (works even if app is killed)
    await NotificationService.instance.showMedicineNotification(
      id: alarmId,
      title: 'Medicine Reminder 💊',
      body: '$medicineName - $dosage',
    );

    print("✓ Notification shown for alarm $alarmId");
    print("╚═══════════════════════════════╝");
  } catch (e) {
    print("✗ Error in androidAlarmCallback: $e");
    print("╚═══════════════════════════════╝");
  }
}
