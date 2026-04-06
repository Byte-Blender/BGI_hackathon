import 'package:alarm/alarm.dart';
import 'package:alarm/model/alarm_settings.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'alarm_callback.dart';

class AlarmService {
  AlarmService._privateConstructor();

  static final AlarmService instance = AlarmService._privateConstructor();

  Future<void> setAlarm({
    required int id,
    required String title,
    required String body,
    required DateTime alarmTime,
  }) async {
    // Schedule with alarm package (for in-app experience)
    final alarmSettings = AlarmSettings(
      id: id,
      dateTime: alarmTime,
      assetAudioPath: 'assets/alarm.mp3',
      loopAudio: true,
      vibrate: true,
      warningNotificationOnKill: true,
      androidFullScreenIntent: true,
      volumeSettings: VolumeSettings.fade(
        volume: 0.8,
        fadeDuration: const Duration(seconds: 3),
        volumeEnforced: true,
      ),
      notificationSettings: NotificationSettings(
        title: title,
        body: body,
        stopButton: 'STOP',
      ),
    );

    await Alarm.set(
      alarmSettings: alarmSettings,
    );

    // Also schedule with Android Alarm Manager for persistence
    // This ensures alarm works even if app is completely killed
    try {
      final Duration timeUntilAlarm = alarmTime.difference(DateTime.now());
      
      if (timeUntilAlarm.isNegative) {
        print("⚠ Alarm time is in the past, skipping AndroidAlarmManager");
        return;
      }
      
      // Schedule one-shot alarm at exact time with callback
      await AndroidAlarmManager.oneShotAt(
        alarmTime,
        id,
        androidAlarmCallback,
        exact: true,
        wakeup: true,
        rescheduleOnReboot: true,
      );
      
      print("✓ Alarm $id also scheduled with AndroidAlarmManager at $alarmTime");
    } catch (e) {
      print("⚠ AndroidAlarmManager scheduling note: $e");
      // Don't fail - alarm package will still work
    }

    print("✓ ALARM SET SUCCESSFULLY (ID: $id)");
  }

  Future<void> stopAlarm(int id) async {
    // Stop alarm package
    await Alarm.stop(id);
    
    // Also cancel Android alarm manager
    try {
      await AndroidAlarmManager.cancel(id);
      print("✓ Alarm $id cancelled from AndroidAlarmManager");
    } catch (e) {
      print("⚠ AndroidAlarmManager cancel note: $e");
    }
    
    print("✓ ALARM STOPPED (ID: $id)");
  }

  Future<void> snoozeAlarm({
    required int id,
    required String title,
    required String body,
    Duration snoozeInterval = const Duration(minutes: 5),
  }) async {
    // Stop the current alarm
    await stopAlarm(id);

    // Set a new alarm for 5 minutes later
    final snoozeTime = DateTime.now().add(snoozeInterval);
    
    await setAlarm(
      id: id,
      title: title,
      body: '$body (Snoozed)',
      alarmTime: snoozeTime,
    );

    print("ALARM SNOOZED FOR: $snoozeInterval");
  }
}
