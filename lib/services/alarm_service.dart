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

