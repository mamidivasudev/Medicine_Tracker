import 'package:flutter_local_notifications/flutter_local_notifications.dart' hide NotificationVisibility;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'dart:typed_data';
import '../models/medicine.dart';
import '../db/database.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'dart:convert';

@pragma('vm:entry-point')
void overlayAlarmCallback(int id, Map<String, dynamic> params) async {
  // Show the overlay window in full screen
  await FlutterOverlayWindow.showOverlay(
    enableDrag: false,
    flag: OverlayFlag.defaultFlag,
    alignment: OverlayAlignment.center,
    visibility: NotificationVisibility.visibilityPublic,
    positionGravity: PositionGravity.auto,
    height: WindowSize.matchParent,
    width: WindowSize.matchParent,
  );
  
  // Pass the medicine data to the overlay
  await FlutterOverlayWindow.shareData(jsonEncode(params));
}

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

    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings initializationSettings = InitializationSettings(android: initializationSettingsAndroid);
    
    try {
      await flutterLocalNotificationsPlugin.initialize(settings: initializationSettings);
    } catch (e) {
      print('Error initializing notifications: $e');
    }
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

      // Schedule the overlay alarm
      await AndroidAlarmManager.oneShotAt(
        scheduledDate,
        notificationId,
        overlayAlarmCallback,
        exact: true,
        wakeup: true,
        rescheduleOnReboot: true,
        params: {
          'medicineId': medicine.id,
          'medicineName': medicine.medicineName,
          'dosage': medicine.dosage,
        },
      );
    }
  }

  Future<void> rescheduleAllActiveMedicines() async {
    // 1. Cancel all existing to avoid duplicates
    await cancelAll();
    
    // 2. Fetch all medicines from DB
    try {
      final db = await AppDatabase().database;
      final List<Map<String, dynamic>> maps = await db.query('medicine');
      
      final now = DateTime.now();
      for (final map in maps) {
        final medicine = Medicine.fromJson(map);
        // Only schedule if the course hasn't expired
        final endDate = DateTime.parse(medicine.endDate);
        if (endDate.isAfter(DateTime(now.year, now.month, now.day))) {
          await scheduleDailyMedicineNotification(medicine);
        }
      }
    } catch (e) {
      print('Error rescheduling notifications: $e');
    }
  }
}
