import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'dart:typed_data';
import '../models/medicine.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tz.initializeTimeZones();
    try {
      final String timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (e) {
      print('Could not get local timezone: $e');
    }

    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings = InitializationSettings(android: initializationSettingsAndroid);
    
    await flutterLocalNotificationsPlugin.initialize(settings: initializationSettings);
  }

  Future<void> requestPermissions() async {
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    await androidImplementation?.requestNotificationsPermission();
    await androidImplementation?.requestExactAlarmsPermission();
  }

  Future<void> cancelAll() async {
    await flutterLocalNotificationsPlugin.cancelAll();
  }

  Future<void> scheduleDailyMedicineNotification(Medicine medicine) async {
    final timeStrings = medicine.reminderTime.split(',');
    int index = 0;

    for (var timeStr in timeStrings) {
      final parts = timeStr.trim().split(':');
      if (parts.length != 2) continue;
      
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);

      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      // Generate a unique ID combining the medicine ID and the time index
      final baseId = medicine.id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000);
      final notificationId = (baseId * 10) + index;
      index++;

      await flutterLocalNotificationsPlugin.zonedSchedule(
        id: notificationId,
        title: 'Time for Medicine!',
        body: 'It is time to take ${medicine.medicineName} (${medicine.dosage ?? ''})',
        scheduledDate: scheduledDate,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'medicine_alarm_channel',
            'Medicine Reminders',
            channelDescription: 'Daily reminders to take medicines',
            importance: Importance.max,
            priority: Priority.max,
            ticker: 'ticker',
            fullScreenIntent: true,
            category: AndroidNotificationCategory.alarm,
            additionalFlags: Int32List.fromList(<int>[4]),
            groupKey: 'med_time_${hour}_$minute',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }
}
