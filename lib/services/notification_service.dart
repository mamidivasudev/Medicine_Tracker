import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    hide NotificationVisibility;
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    as fln show NotificationVisibility;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'dart:typed_data';
import '../models/medicine.dart';
import '../db/database.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:permission_handler/permission_handler.dart';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) async {
  if (notificationResponse.payload != null && notificationResponse.actionId != null) {
    try {
      final db = await AppDatabase().database;
      final payload = jsonDecode(notificationResponse.payload!);
      final medId = payload['medicineId'];
      final action = notificationResponse.actionId;
      
      if (action == 'id_take' && medId != null) {
        await db.insert('medicine_log', {
          'medicine_id': medId,
          'status': 'Taken',
          'action_time': DateTime.now().toIso8601String(),
        });
        await db.rawUpdate('UPDATE medicine SET current_stock = current_stock - 1 WHERE id = ? AND current_stock > 0', [medId]);
      } else if (action == 'id_skip' && medId != null) {
        await db.insert('medicine_log', {
          'medicine_id': medId,
          'status': 'Missed',
          'action_time': DateTime.now().toIso8601String(),
        });
      } else if (action == 'id_snooze') {
        // Simple snooze: Just schedule another notification in 10 mins
        final plugin = FlutterLocalNotificationsPlugin();
        await plugin.show(
          id: medId * 100, // random id
          title: '💊 Snoozed Reminder',
          body: 'Time to take your snoozed medicine!',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'medicine_alarm_channel',
              'Medicine Reminders',
              importance: Importance.max,
              priority: Priority.max,
            )
          ),
        );
      }
    } catch (_) {}
  }
}


// ─────────────────────────────────────────────────────────────────────────────
// Water Drink & Sedentary (Walk) alarm callbacks.
// ─────────────────────────────────────────────────────────────────────────────
@pragma('vm:entry-point')
void waterReminderCallback() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings settings =
        InitializationSettings(android: androidSettings);
    await plugin.initialize(settings: settings);

    const androidDetails = AndroidNotificationDetails(
      'water_reminder_channel',
      'Water Reminders',
      channelDescription: 'Reminders to stay hydrated',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    await plugin.show(
      id: 999998,
      title: '💧 Stay Hydrated!',
      body: 'Time to drink a glass of water.',
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  } catch (_) {}
}

@pragma('vm:entry-point')
void walkReminderCallback() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings settings =
        InitializationSettings(android: androidSettings);
    await plugin.initialize(settings: settings);

    const androidDetails = AndroidNotificationDetails(
      'walk_reminder_channel',
      'Active Break Reminders',
      channelDescription: 'Reminders to walk and avoid sitting too long',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    await plugin.show(
      id: 999999,
      title: '🚶 Active Break!',
      body: "You've been sitting for a while. Take a 2-minute walk!",
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  } catch (_) {}
}

// ─────────────────────────────────────────────────────────────────────────────
// Alarm callback — runs in a separate Dart isolate (no Flutter framework).
// Must be a top-level function annotated with @pragma('vm:entry-point').
// This MUST show the notification itself since flutter_local_notifications
// scheduled tasks may not fire reliably when the app is fully killed.
// ─────────────────────────────────────────────────────────────────────────────
@pragma('vm:entry-point')
void alarmCallback(int id, Map<String, dynamic> params) async {
  // Persist payload so the alarm screen can read it after opening.
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('alarm_payload', jsonEncode(params));
  } catch (_) {}

  // Show the notification from the alarm callback (works even when app is killed)
  try {
    final plugin = FlutterLocalNotificationsPlugin();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings settings =
        InitializationSettings(android: androidSettings);
    await plugin.initialize(settings: settings);

    final medicineName = params['medicineName'] ?? 'Medicine';
    final dosage = params['dosage'] ?? '';

    final androidDetails = AndroidNotificationDetails(
      'medicine_alarm_channel',
      'Medicine Reminders',
      channelDescription: 'Daily medicine alarm reminders',
      importance: Importance.max,
      priority: Priority.max,
      ticker: 'medicine_alarm',
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      additionalFlags: Int32List.fromList(<int>[4]),
      visibility: fln.NotificationVisibility.public,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 400, 200, 400]),
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction('id_take', 'Take'),
        const AndroidNotificationAction('id_skip', 'Skip'),
        const AndroidNotificationAction('id_snooze', 'Snooze (10m)'),
      ],
    );

    await plugin.show(
      id: id,
      title: '💊 Medicine Reminder',
      body: 'Time to take $medicineName${dosage.isNotEmpty ? ' ($dosage)' : ''}',
      notificationDetails: NotificationDetails(android: androidDetails),
    );
  } catch (_) {}
}

// ─────────────────────────────────────────────────────────────────────────────

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tz.initializeTimeZones();
    try {
      final String timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (e) {
      // ignore — will fall back to UTC
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings settings =
        InitializationSettings(android: androidSettings);

    try {
      await _plugin.initialize(
        settings: settings,
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
        onDidReceiveNotificationResponse: (details) {
          // Handle foreground tap if needed
        },
      );
    } catch (_) {}

    // Create the notification channel with max importance
    await _createNotificationChannel();
  }

  Future<void> _createNotificationChannel() async {
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          'medicine_alarm_channel',
          'Medicine Reminders',
          description: 'Daily medicine alarm reminders',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
    } catch (_) {}
  }

  Future<void> requestPermissions() async {
    try {
      final impl = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await impl?.requestNotificationsPermission();
      await impl?.requestExactAlarmsPermission();

      // Request "Display over other apps" overlay permission
      if (await Permission.systemAlertWindow.isDenied) {
        await Permission.systemAlertWindow.request();
      }
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }

  Future<void> cancelMedicine(int medicineId) async {
    // Cancel up to 10 time slots per medicine
    for (int i = 0; i < 10; i++) {
      await _plugin.cancel(id: (medicineId * 10) + i);
      try {
        await AndroidAlarmManager.cancel((medicineId * 10) + i);
      } catch (_) {}
    }
  }

  Future<void> updateWaterReminder(bool enabled, int intervalMinutes) async {
    try {
      await AndroidAlarmManager.cancel(999998);
    } catch (_) {}

    if (enabled && intervalMinutes > 0) {
      try {
        await AndroidAlarmManager.periodic(
          Duration(minutes: intervalMinutes),
          999998,
          waterReminderCallback,
          wakeup: true,
          exact: true,
          rescheduleOnReboot: true,
        );
      } catch (_) {}
    }
  }

  Future<void> updateWalkReminder(bool enabled, int intervalMinutes) async {
    try {
      await AndroidAlarmManager.cancel(999999);
    } catch (_) {}

    if (enabled && intervalMinutes > 0) {
      try {
        await AndroidAlarmManager.periodic(
          Duration(minutes: intervalMinutes),
          999999,
          walkReminderCallback,
          wakeup: true,
          exact: true,
          rescheduleOnReboot: true,
        );
      } catch (_) {}
    }
  }

  // ── Schedule notifications + alarm-manager for one medicine ──────────────

  Future<void> scheduleDailyMedicineNotification(Medicine medicine) async {
    final timeStrings = medicine.reminderTime.split(',');
    int index = 0;

    for (final timeStr in timeStrings) {
      final parts = timeStr.trim().split(':');
      if (parts.length != 2) continue;

      final hour   = int.tryParse(parts[0]) ?? 0;
      final minute = int.tryParse(parts[1]) ?? 0;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate =
          tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (scheduledDate.isBefore(now)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      // Unique ID per (medicine, timeSlot)
      final baseId = medicine.id ??
          DateTime.now().millisecondsSinceEpoch.remainder(100000);
      final notificationId = (baseId * 10) + index;
      index++;

      // 1. System notification (shows on lock-screen, triggers fullScreenIntent)
      try {
        await _plugin.zonedSchedule(
          id: notificationId,
          title: '💊 Medicine Reminder',
          body:
              'Time to take ${medicine.medicineName} (${medicine.dosage ?? ''})',
          scheduledDate: scheduledDate,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'medicine_alarm_channel',
              'Medicine Reminders',
              channelDescription: 'Daily medicine alarm reminders',
              importance: Importance.max,
              priority: Priority.max,
              ticker: 'medicine_alarm',
              fullScreenIntent: true,
              category: AndroidNotificationCategory.alarm,
              // FLAG_INSISTENT (bit 4) — keeps alerting until dismissed
              additionalFlags: Int32List.fromList(<int>[4]),
              visibility: fln.NotificationVisibility.public,
              playSound: true,
              enableVibration: true,
              vibrationPattern: Int64List.fromList([0, 400, 200, 400]),
              actions: <AndroidNotificationAction>[
                const AndroidNotificationAction('id_take', 'Take'),
                const AndroidNotificationAction('id_skip', 'Skip'),
                const AndroidNotificationAction('id_snooze', 'Snooze (10m)'),
              ],
            ),
          ),
          payload: jsonEncode({'medicineId': medicine.id}),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } catch (_) {}

      // 2. AlarmManager — fires alarmCallback even if app is killed
      try {
        await AndroidAlarmManager.oneShotAt(
          scheduledDate,
          notificationId,
          alarmCallback,
          exact: true,
          wakeup: true,
          rescheduleOnReboot: true,
          params: {
            'medicineId':   medicine.id,
            'medicineName': medicine.medicineName,
            'dosage':       medicine.dosage ?? '',
          },
        );
      } catch (_) {}
    }
  }

  // ── Re-schedule everything from the DB (called on boot / app start) ──────

  Future<void> rescheduleAllActiveMedicines() async {
    await cancelAll();
    try {
      final db   = await AppDatabase().database;
      final maps = await db.query('medicine');

      final now = DateTime.now();
      for (final map in maps) {
        final medicine = Medicine.fromJson(map);
        try {
          final endDate  = DateTime.parse(medicine.endDate);
          if (endDate.isAfter(DateTime(now.year, now.month, now.day))) {
            await scheduleDailyMedicineNotification(medicine);
          }
        } catch (_) {}
      }
      
      // Also check stock when rescheduling
      await checkLowStock();
    } catch (_) {}
  }

  Future<void> checkLowStock() async {
    try {
      final db = await AppDatabase().database;
      final meds = await db.query('medicine', where: 'current_stock < ? AND current_stock > 0', whereArgs: [5]);
      for (int i = 0; i < meds.length; i++) {
        final med = meds[i];
        final name = med['medicine_name'];
        final stock = med['current_stock'];
        
        await _plugin.show(
          id: 999000 + i,
          title: '⚠️ Low Stock Alert',
          body: 'You only have $stock units of $name remaining. Time to refill!',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'low_stock_channel',
              'Low Stock Alerts',
              importance: Importance.high,
            )
          ),
        );
      }
    } catch (_) {}
  }
}
