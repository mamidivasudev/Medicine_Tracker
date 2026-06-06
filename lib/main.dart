import 'package:flutter/material.dart';
import 'db/database.dart';
import 'services/notification_service.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/alarm_overlay_screen.dart';
import 'theme/app_theme.dart';

import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AndroidAlarmManager.initialize();
  await NotificationService().init();
  await NotificationService().requestPermissions(); // Request permissions at startup
  runApp(const MecineTrackerApp());
}

class MecineTrackerApp extends StatelessWidget {
  const MecineTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Family Medicine Reminder',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const SplashScreen(),
      routes: {
        '/login': (_) => const LoginScreen(),
        '/dashboard': (_) => const DashboardScreen(),
        '/alarm': (_) => const AlarmOverlayScreen(),
      },
    );
  }
}
