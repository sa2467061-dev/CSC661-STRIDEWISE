import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_scheduler.dart';

/// Android adapter. Other platforms remain usable without reminders.
class AndroidReminderBackend implements ReminderBackend {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  @override
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  @override
  Future<void> initialize() async {
    tzdata.initializeTimeZones();
    final success = await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stridewise_reminder'),
      ),
    );
    if (success != true) {
      throw StateError('Notification initialization failed');
    }
  }

  @override
  Future<bool> permissionGranted() async =>
      await _android.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _android.requestNotificationsPermission() ?? false;

  @override
  Future<Map<int, String?>> pending() async => {
    for (final row in await _plugin.pendingNotificationRequests())
      row.id: row.payload,
  };

  @override
  Future<void> cancel(int id) => _plugin.cancel(id);

  @override
  Future<void> schedule(WorkoutReminder reminder) async {
    // The planner has already resolved the device's local wall-clock time.
    // Schedule its absolute instant in UTC; re-sync on app resume if timezone changes.
    await _plugin.zonedSchedule(
      reminder.id,
      'StrideWise workout reminder',
      'Review your suggested workout in StrideWise. Train only if comfortable.',
      tz.TZDateTime.from(reminder.when, tz.UTC),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'stridewise_workout_reminders',
          'Workout reminders',
          channelDescription: 'Suggested workout reminders',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: reminder.payload,
    );
  }
}
