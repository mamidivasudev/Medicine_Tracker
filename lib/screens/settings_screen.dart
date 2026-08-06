import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import '../services/notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  bool _lowStockAlerts = true;
  bool _expiryAlerts = true;
  int _lowStockThreshold = 5;
  bool _use24HourFormat = true;
  bool _useBiometric = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notif_enabled') ?? true;
      _lowStockAlerts = prefs.getBool('notif_low_stock') ?? true;
      _expiryAlerts = prefs.getBool('notif_expiry') ?? true;
      _lowStockThreshold = prefs.getInt('low_stock_threshold') ?? 5;
      _use24HourFormat = prefs.getBool('use_24hr_format') ?? true;
      _useBiometric = prefs.getBool('use_biometric') ?? false;
    });
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) await prefs.setBool(key, value);
    if (value is int) await prefs.setInt(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgWhite,
      appBar: AppBar(
        backgroundColor: AppColors.bgSurface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Settings', style: Theme.of(context).textTheme.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Notifications section
          _SectionHeader(title: 'NOTIFICATIONS'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _ToggleTile(
                icon: Icons.notifications_rounded,
                iconColor: AppColors.teal,
                title: 'Medicine Reminders',
                subtitle: 'Receive daily dose reminders',
                value: _notificationsEnabled,
                onChanged: (v) {
                  setState(() => _notificationsEnabled = v);
                  _saveSetting('notif_enabled', v);
                  if (!v) NotificationService().cancelAll();
                },
              ),
              const Divider(height: 1, indent: 56),
              _ToggleTile(
                icon: Icons.inventory_2_rounded,
                iconColor: AppColors.amber,
                title: 'Low Stock Alerts',
                subtitle: 'Warn when stock is running low',
                value: _lowStockAlerts,
                onChanged: (v) {
                  setState(() => _lowStockAlerts = v);
                  _saveSetting('notif_low_stock', v);
                },
              ),
              const Divider(height: 1, indent: 56),
              _ToggleTile(
                icon: Icons.event_busy_rounded,
                iconColor: AppColors.coral,
                title: 'Expiry Alerts',
                subtitle: 'Warn when medicine course ends',
                value: _expiryAlerts,
                onChanged: (v) {
                  setState(() => _expiryAlerts = v);
                  _saveSetting('notif_expiry', v);
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Stock threshold
          _SectionHeader(title: 'STOCK MANAGEMENT'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.amber.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.warning_amber_rounded, color: AppColors.amber, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Low Stock Warning Threshold',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Show warning when stock drops below $_lowStockThreshold units',
                                style: const TextStyle(color: AppColors.textSubtle, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: AppColors.amber,
                        thumbColor: AppColors.amber,
                        inactiveTrackColor: AppColors.borderLight,
                        overlayColor: AppColors.amber.withValues(alpha: 0.2),
                      ),
                      child: Slider(
                        value: _lowStockThreshold.toDouble(),
                        min: 1,
                        max: 20,
                        divisions: 19,
                        label: '$_lowStockThreshold units',
                        onChanged: (v) {
                          setState(() => _lowStockThreshold = v.toInt());
                          _saveSetting('low_stock_threshold', v.toInt());
                        },
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('1', style: TextStyle(color: AppColors.textSubtle, fontSize: 11)),
                        Text('20', style: TextStyle(color: AppColors.textSubtle, fontSize: 11)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Time Format section
          _SectionHeader(title: 'TIME FORMAT'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _ToggleTile(
                icon: Icons.schedule_rounded,
                iconColor: AppColors.primary,
                title: '24-Hour Format',
                subtitle: _use24HourFormat ? '24-hour format (e.g., 14:30)' : '12-hour format (e.g., 2:30 PM)',
                value: _use24HourFormat,
                onChanged: (v) {
                  setState(() => _use24HourFormat = v);
                  _saveSetting('use_24hr_format', v);
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Data section
          _SectionHeader(title: 'DATA & PRIVACY'),
          const SizedBox(height: 10),
          _SettingsCard(
            children: [
              _ToggleTile(
                icon: Icons.fingerprint_rounded,
                iconColor: AppColors.primary,
                title: 'Biometric App Lock',
                subtitle: 'Require authentication to open app',
                value: _useBiometric,
                onChanged: (v) {
                  setState(() => _useBiometric = v);
                  _saveSetting('use_biometric', v);
                },
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.teal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.lock_rounded, color: AppColors.primary, size: 20),
                ),
                title: const Text('Data Encryption', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('AES-256 encrypted backups', style: TextStyle(color: AppColors.textSubtle, fontSize: 11)),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primarySurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('Active', style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.coral.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.bug_report_rounded, color: AppColors.coral, size: 20),
                ),
                title: const Text('Reset Premium State (Debug)', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('Remove premium access for testing', style: TextStyle(color: AppColors.textSubtle, fontSize: 11)),
                onTap: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('isPremium', false);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Premium status reset to Free Tier. Restart app to see changes.')),
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.textSubtle,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      secondary: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(title, style: const TextStyle(
        color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle, style: const TextStyle(color: AppColors.textSubtle, fontSize: 11)),
      value: value,
      onChanged: onChanged,
      activeColor: AppColors.primary,
    );
  }
}
