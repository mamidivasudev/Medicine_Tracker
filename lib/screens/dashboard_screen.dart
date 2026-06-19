import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../db/database.dart';
import '../models/member.dart';
import 'package:sqflite/sqflite.dart';
import '../services/auth_service.dart';
import '../services/vault_sync_service.dart';
import '../services/drive_sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/stats_header.dart';
import '../widgets/expandable_member_card.dart';
import '../widgets/edit_medicine_bottom_sheet.dart';
import '../services/notification_service.dart';
import 'add_member_screen.dart';
import 'subscription_screen.dart';
import 'settings_screen.dart';
import 'analytics_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _userName = '';
  String _userEmail = '';
  String _userPhotoUrl = '';
  String _searchQuery = '';
  bool _isSearching = false;
  bool _isLoadingBackup = false;
  bool _isSyncingDrive = false;
  bool _isPremium = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final Set<int> _selectedMemberIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  bool get _isSelectionMode => _selectedMemberIds.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    if (await Permission.systemAlertWindow.isDenied) {
      final status = await Permission.systemAlertWindow.request();
      if (!status.isGranted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please grant "Display over other apps" permission to enable full-screen alarms.')),
        );
      }
    }
  }

  Future<void> _checkSubscriptionAndAddMember() async {
    final db = await AppDatabase().database;
    final countSq = await db.rawQuery('SELECT COUNT(*) FROM family_member');
    final count = Sqflite.firstIntValue(countSq) ?? 0;
    
    if (!_isPremium && count >= 2) {
      final res = await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
      );
      if (res == true) _loadUserInfo();
    } else {
      final res = await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AddMemberScreen()),
      );
      if (res == true) setState(() {});
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isPremium = prefs.getBool('isPremium') ?? false;
      _userName = prefs.getString('display_name') ?? '';
      _userEmail = prefs.getString('gmail_id') ?? '';
      _userPhotoUrl = prefs.getString('photo_url') ?? '';
    });
  }

  Future<List<Map<String, dynamic>>> _loadTodayMedicines() async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    final members = await db.query('family_member');
    final List<Map<String, dynamic>> results = [];
    for (final member in members) {
      final meds = await db.query(
        'medicine',
        where: 'member_id = ? AND start_date <= ? AND end_date >= ?',
        whereArgs: [member['id'], todayStr, todayStr],
      );
      for (final med in meds) {
        final logs = await db.query(
          'medicine_log',
          where: 'medicine_id = ? AND action_time >= ? AND action_time <= ? AND LOWER(status) = ?',
          whereArgs: [med['id'], todayStart, todayEnd, 'taken'],
        );
        results.add({...med, 'member_name': member['name'], 'member_relation': member['relation'], 'member_map': member, 'taken_today': logs.length});
      }
    }
    return results;
  }

  Future<List<Member>> _loadMembers() async {
    final db = await AppDatabase().database;
    final rows = await db.query('family_member', orderBy: 'id DESC');
    return rows.map((r) => Member.fromJson(r)).toList();
  }

  Future<int> _getMedicineCount(int memberId) async {
    final db = await AppDatabase().database;
    final rows = await db.query('medicine', where: 'member_id = ?', whereArgs: [memberId]);
    return rows.length;
  }

  Future<int> _getTodayMedicineCount() async {
    final db = await AppDatabase().database;
    final rows = await db.query('medicine');
    return rows.length; // simplified — counts all active medicines
  }

  Future<void> _deleteSelectedMembers() async {
    final count = _selectedMemberIds.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete $count Member${count > 1 ? 's' : ''}',
            style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'This will also delete all medicines for the selected member${count > 1 ? 's' : ''}. Continue?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final db = await AppDatabase().database;
    for (final id in _selectedMemberIds) {
      await db.delete('medicine', where: 'member_id = ?', whereArgs: [id]);
      await db.delete('family_member', where: 'id = ?', whereArgs: [id]);
    }
    setState(() => _selectedMemberIds.clear());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count member${count > 1 ? 's' : ''} deleted'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _backupLocal() async {
    setState(() => _isLoadingBackup = true);
    try {
      final file = await VaultSyncService.instance.backup();
      if (mounted) {
        Navigator.pop(context); // close drawer
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup saved: ${file.path.split('/').last}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup failed: $e'),
            backgroundColor: AppColors.coral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingBackup = false);
    }
  }

  Future<void> _syncLocal() async {
    try {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Syncing data...')),
      );
      final docsDir = await getApplicationDocumentsDirectory();
      await VaultSyncService.instance.exportToFolders(docsDir.path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Sync completed successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: $e'), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  Future<void> _restoreLocal() async {
    Navigator.pop(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Restore Backup', style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'This will overwrite your current data with the latest backup. Continue?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      final docsDir = await getApplicationDocumentsDirectory();
      await VaultSyncService.instance.importFromFolders(docsDir.path);
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Data restored from backup')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e'), backgroundColor: AppColors.coral),
        );
      }
    }
  }

  Future<void> _backupToDrive() async {
    setState(() => _isSyncingDrive = true);
    try {
      await DriveSyncService.instance.backupToDrive();
      if (mounted) {
        Navigator.pop(context); // close drawer
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Successfully backed up to Google Drive')),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // close drawer
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Drive Backup failed: $e'),
            backgroundColor: AppColors.coral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncingDrive = false);
    }
  }

  Future<void> _restoreFromDrive() async {
    Navigator.pop(context); // close drawer
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Restore from Drive', style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'This will overwrite your current data with the latest Google Drive backup. Continue?',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isSyncingDrive = true);
    try {
      await DriveSyncService.instance.restoreFromDrive();
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Data restored from Google Drive')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Drive Restore failed: $e'), backgroundColor: AppColors.coral),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncingDrive = false);
    }
  }

  Future<void> _signOut() async {
    Navigator.pop(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Sign Out', style: Theme.of(context).textTheme.headlineMedium),
        content: Text('Are you sure you want to sign out?', style: Theme.of(context).textTheme.bodyLarge),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await AuthService().signOut();
    if (mounted) Navigator.of(context).pushReplacementNamed('/login');
  }

  Future<void> _showWaterReminderDialog(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    bool enabled = prefs.getBool('water_reminder_enabled') ?? false;
    int interval = prefs.getInt('water_reminder_interval') ?? 30;

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.bgSurface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.water_drop_rounded, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('Water Reminder', style: TextStyle(color: AppColors.textPrimary)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    title: const Text('Enable Reminder', style: TextStyle(color: AppColors.textPrimary)),
                    value: enabled,
                    onChanged: (val) {
                      setDialogState(() {
                        enabled = val;
                      });
                    },
                    activeColor: AppColors.primary,
                  ),
                  if (enabled) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      dropdownColor: AppColors.bgSurface,
                      value: interval,
                      decoration: const InputDecoration(
                        labelText: 'Reminder Interval',
                        labelStyle: TextStyle(color: AppColors.textSubtle),
                        border: OutlineInputBorder(),
                      ),
                      style: const TextStyle(color: AppColors.textPrimary),
                      items: [1, 5, 15, 30, 45, 60, 90, 120, 180]
                          .map((val) => DropdownMenuItem<int>(
                                value: val,
                                child: Text('$val minutes', style: const TextStyle(color: AppColors.textPrimary)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            interval = val;
                          });
                        }
                      },
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel', style: TextStyle(color: AppColors.textSubtle)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    await prefs.setBool('water_reminder_enabled', enabled);
                    await prefs.setInt('water_reminder_interval', interval);
                    await NotificationService().updateWaterReminder(enabled, interval);
                    if (context.mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(enabled 
                              ? '💧 Water reminder set to every $interval minutes.' 
                              : '💧 Water reminder disabled.'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.teal),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showWalkReminderDialog(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    bool enabled = prefs.getBool('walk_reminder_enabled') ?? false;
    int interval = prefs.getInt('walk_reminder_interval') ?? 60;

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.bgSurface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.directions_walk_rounded, color: Colors.orange),
                  SizedBox(width: 8),
                  Text('Sedentary Reminder', style: TextStyle(color: AppColors.textPrimary)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    title: const Text('Enable Reminder', style: TextStyle(color: AppColors.textPrimary)),
                    value: enabled,
                    onChanged: (val) {
                      setDialogState(() {
                        enabled = val;
                      });
                    },
                    activeColor: AppColors.primary,
                  ),
                  if (enabled) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      dropdownColor: AppColors.bgSurface,
                      value: interval,
                      decoration: const InputDecoration(
                        labelText: 'Reminder Interval',
                        labelStyle: TextStyle(color: AppColors.textSubtle),
                        border: OutlineInputBorder(),
                      ),
                      style: const TextStyle(color: AppColors.textPrimary),
                      items: [1, 5, 15, 30, 45, 60, 90, 120, 180]
                          .map((val) => DropdownMenuItem<int>(
                                value: val,
                                child: Text('$val minutes', style: const TextStyle(color: AppColors.textPrimary)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            interval = val;
                          });
                        }
                      },
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel', style: TextStyle(color: AppColors.textSubtle)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    await prefs.setBool('walk_reminder_enabled', enabled);
                    await prefs.setInt('walk_reminder_interval', interval);
                    await NotificationService().updateWalkReminder(enabled, interval);
                    if (context.mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(enabled 
                              ? '🚶 Sedentary reminder set to every $interval minutes.' 
                              : '🚶 Sedentary reminder disabled.'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.teal),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    String getDayOfMonthSuffix(int day) {
      if (day >= 11 && day <= 13) return 'th';
      switch (day % 10) {
        case 1: return 'st';
        case 2: return 'nd';
        case 3: return 'rd';
        default: return 'th';
      }
    }
    final now = DateTime.now();
    final dateLabel = '${now.day}${getDayOfMonthSuffix(now.day)} ${DateFormat('MMMM yyyy').format(now)}';
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.bgWhite,
      appBar: _isSelectionMode
          ? AppBar(
              backgroundColor: AppColors.primarySurface,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, color: AppColors.primaryDark),
                onPressed: () => setState(() => _selectedMemberIds.clear()),
              ),
              title: Text(
                '${_selectedMemberIds.length} Selected',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    final members = await _loadMembers();
                    setState(() {
                      _selectedMemberIds.clear();
                      _selectedMemberIds.addAll(members.map((m) => m.id!));
                    });
                  },
                  child: const Text('Select All', style: TextStyle(color: AppColors.teal)),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_rounded, color: AppColors.coral),
                  onPressed: _deleteSelectedMembers,
                  tooltip: 'Delete Selected',
                ),
              ],
            )
          : AppBar(
              backgroundColor: AppColors.bgSurface,
              elevation: 0,
              leading: IconButton(
                icon: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.bgSubtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.menu_rounded, size: 20, color: AppColors.textPrimary),
                ),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              title: _isSearching
                  ? TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'Search members...',
                        hintStyle: const TextStyle(color: AppColors.textSubtle, fontSize: 15),
                        border: InputBorder.none,
                        filled: false,
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded,
                                    color: AppColors.textSubtle, size: 20),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                    )
                  : Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.medical_services_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'MedTracker',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            Text(
                              dateLabel,
                              style: const TextStyle(
                                color: AppColors.textSubtle,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
              actions: [
                // Water Reminder
                _AppBarIconBtn(
                  icon: Icons.water_drop_outlined,
                  tooltip: 'Water Reminder',
                  onTap: () => _showWaterReminderDialog(context),
                ),
                // Sedentary Reminder
                _AppBarIconBtn(
                  icon: Icons.airline_seat_recline_normal_rounded,
                  tooltip: 'Sedentary Reminder',
                  onTap: () => _showWalkReminderDialog(context),
                ),
                // Search
                _AppBarIconBtn(
                  icon: _isSearching ? Icons.close_rounded : Icons.search_rounded,
                  tooltip: 'Search',
                  onTap: () {
                    setState(() {
                      _isSearching = !_isSearching;
                      if (!_isSearching) {
                        _searchCtrl.clear();
                        _searchQuery = '';
                      }
                    });
                  },
                ),
                // Analytics
                _AppBarIconBtn(
                  icon: Icons.analytics_rounded,
                  tooltip: 'Health Report (Premium)',
                  color: _isPremium ? AppColors.textPrimary : AppColors.textSubtle,
                  onTap: () {
                    if (_isPremium) {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
                      );
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                      ).then((res) {
                        if (res == true) _loadUserInfo();
                      });
                    }
                  },
                ),
                const SizedBox(width: 4),
              ],
            ),
      drawer: _isSelectionMode ? null : _buildDrawer(context),
      body: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.bgSurface,
        onRefresh: () async => setState(() {}),
        child: Column(
          children: [
            // ── PINNED Stats Header (never scrolls away) ──
            FutureBuilder<Map<String, int>>(
              future: () async {
                final meds = await _getTodayMedicineCount();
                final db = await AppDatabase().database;
                final count = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM family_member'));
                return {'meds': meds, 'members': count ?? 0};
              }(),
              builder: (_, snap) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatsHeader(
                    userName: _userName.isNotEmpty ? _userName.split(' ').first : 'Family',
                    memberCount: snap.data?['members'] ?? 0,
                    todayMedicineCount: snap.data?['meds'] ?? 0,
                    dateLabel: dateLabel,
                  ),
                  if (_searchQuery.isEmpty && (snap.data?['meds'] ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                      child: Text(
                        'Today Medicines',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Member>>(
                future: _loadMembers(),
                builder: (ctx, snap) {
                  final members = snap.data ?? [];
                  final filteredMembers = members
                      .where((m) => m.name
                          .toLowerCase()
                          .contains(_searchQuery.toLowerCase()))
                      .toList();
                  return CustomScrollView(
                    slivers: [
                      // Section header
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                          child: Row(
                            children: [
                              Text(
                                'Family Members',
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              if (snap.hasData)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.teal.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.people_rounded,
                                          size: 13, color: AppColors.teal),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${filteredMembers.length}',
                                        style: const TextStyle(
                                          color: AppColors.teal,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      // Loading / Empty / List
                      if (!snap.hasData)
                        const SliverFillRemaining(
                          child: Center(
                            child: CircularProgressIndicator(
                                color: AppColors.teal),
                          ),
                        )
                      else if (filteredMembers.isEmpty)
                        SliverFillRemaining(
                          child: _EmptyState(
                            onAddMember: _checkSubscriptionAndAddMember,
                          ),
                        )
                      else
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (_, i) {
                              final member = filteredMembers[i];
                              return ExpandableMemberCard(
                                member: member,
                                onRefresh: () => setState(() {}),
                                onEditMedicine: (medicine) {
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: AppColors.bgSurface,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(24),
                                      ),
                                    ),
                                    builder: (_) => EditMedicineBottomSheet(
                                      member: member,
                                      medicine: medicine,
                                      onSave: () => setState(() {}),
                                    ),
                                  );
                                },
                                onAddMedicine: (_) {
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: AppColors.bgSurface,
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(24),
                                      ),
                                    ),
                                    builder: (_) => EditMedicineBottomSheet(
                                      member: member,
                                      onSave: () => setState(() {}),
                                    ),
                                  );
                                },
                                onEditMember: () async {
                                  final res = await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => AddMemberScreen(memberToEdit: member),
                                    ),
                                  );
                                  if (res == true) setState(() {});
                                },
                                onDeleteMember: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (_) => AlertDialog(
                                      title: Text('Delete Member?',
                                          style: Theme.of(context).textTheme.headlineMedium),
                                      content: Text(
                                        'Delete ${member.name} and all medicines? This cannot be undone.',
                                        style: Theme.of(context).textTheme.bodyLarge,
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(context, false),
                                          child: const Text('Cancel'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () => Navigator.pop(context, true),
                                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    final db = await AppDatabase().database;
                                    await db.delete('medicine', where: 'member_id = ?', whereArgs: [member.id]);
                                    await db.delete('family_member', where: 'id = ?', whereArgs: [member.id]);
                                    setState(() {});
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('${member.name} deleted')),
                                      );
                                    }
                                  }
                                },
                              );
                            },
                            childCount: filteredMembers.length,
                          ),
                        ),

                      const SliverToBoxAdapter(child: SizedBox(height: 80)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _isSelectionMode
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add_member_fab',
              onPressed: _checkSubscriptionAndAddMember,
              backgroundColor: AppColors.primary,
              elevation: 6,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              icon: const Icon(Icons.person_add_rounded, color: Colors.white, size: 20),
              label: const Text(
                'Add Member',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  letterSpacing: 0.2,
                ),
              ),
            ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // User header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 28),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, AppColors.teal],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _userPhotoUrl.isNotEmpty
                      ? CircleAvatar(
                          radius: 30,
                          backgroundImage: NetworkImage(_userPhotoUrl),
                          backgroundColor: Colors.white.withValues(alpha: 0.25),
                        )
                      : Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.25),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 2),
                          ),
                          child: const Icon(Icons.person_rounded, color: Colors.white, size: 32),
                        ),
                  const SizedBox(height: 14),
                  Text(
                    _userName.isNotEmpty ? _userName : 'Family',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_userEmail.isNotEmpty)
                    Text(
                      _userEmail,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                'DATA MANAGEMENT (PREMIUM)',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                  color: _isPremium ? AppColors.primary : AppColors.textSubtle,
                ),
              ),
            ),

            _DrawerItem(
              icon: Icons.backup_rounded,
              label: 'Backup Data',
              subtitle: 'Save data to local file',
              onTap: _isPremium 
                  ? (_isLoadingBackup ? null : _backupLocal)
                  : () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubscriptionScreen())).then((res) {
                        if (res == true) _loadUserInfo();
                      });
                    },
              trailing: _isLoadingBackup
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : (!_isPremium ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.textSubtle) : null),
            ),
            _DrawerItem(
              icon: Icons.sync_rounded,
              label: 'Export / Sync',
              subtitle: 'Export data to JSON files',
              onTap: _isPremium 
                  ? _syncLocal
                  : () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubscriptionScreen())).then((res) {
                        if (res == true) _loadUserInfo();
                      });
                    },
              trailing: !_isPremium ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.textSubtle) : null,
            ),
            _DrawerItem(
              icon: Icons.restore_rounded,
              label: 'Restore Data',
              subtitle: 'Import from exported files',
              onTap: _isPremium 
                  ? _restoreLocal
                  : () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubscriptionScreen())).then((res) {
                        if (res == true) _loadUserInfo();
                      });
                    },
              trailing: !_isPremium ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.textSubtle) : null,
            ),

            const Divider(indent: 16, endIndent: 16, height: 24),

            // Cloud Sync section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                'CLOUD SYNC (PREMIUM)',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                  color: _isPremium ? AppColors.primary : AppColors.textSubtle,
                ),
              ),
            ),
            _DrawerItem(
              icon: Icons.cloud_upload_rounded,
              label: 'Backup to Drive',
              subtitle: 'One-click cloud backup',
              onTap: _isPremium 
                  ? (_isSyncingDrive ? null : _backupToDrive)
                  : () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubscriptionScreen())).then((res) {
                        if (res == true) _loadUserInfo();
                      });
                    },
              trailing: _isSyncingDrive
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : (!_isPremium ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.textSubtle) : null),
            ),
            _DrawerItem(
              icon: Icons.cloud_download_rounded,
              label: 'Restore from Drive',
              subtitle: 'Restore latest cloud backup',
              onTap: _isPremium 
                  ? (_isSyncingDrive ? null : _restoreFromDrive)
                  : () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubscriptionScreen())).then((res) {
                        if (res == true) _loadUserInfo();
                      });
                    },
              trailing: _isSyncingDrive
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : (!_isPremium ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.textSubtle) : null),
            ),

            const Divider(indent: 16, endIndent: 16, height: 24),

            // App section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                'APP',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 10,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            
            _DrawerItem(
              icon: Icons.settings_rounded,
              label: 'Settings',
              subtitle: 'Notifications & preferences',
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
              },
            ),

            _DrawerItem(
              icon: Icons.info_outline_rounded,
              label: 'About',
              subtitle: 'Version 1.0.0',
              onTap: () {
                Navigator.pop(context);
                showAboutDialog(
                  context: context,
                  applicationName: 'MedTracker',
                  applicationVersion: '1.0.0',
                  applicationIcon: const Icon(Icons.medical_services_rounded, color: AppColors.primary, size: 36),
                  children: [
                    Text('Family Medicine Reminder App', style: Theme.of(context).textTheme.bodyLarge),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // Sign out
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _signOut,
                  icon: const Icon(Icons.logout_rounded, size: 18, color: AppColors.coral),
                  label: const Text('Sign Out', style: TextStyle(color: AppColors.coral)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.coral),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}




class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _DrawerItem({
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 11,
                          color: AppColors.textSubtle,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ?? const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textSubtle, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAddMember;
  const _EmptyState({required this.onAddMember});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Illustration
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.25),
                    blurRadius: 32,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.family_restroom_rounded,
                size: 56,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'No family members yet',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'Add your first family member to start tracking medicines and reminders.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSubtle,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onAddMember,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: const Icon(Icons.person_add_rounded, size: 20),
                label: const Text(
                  'Add First Member',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppBarIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  const _AppBarIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 36,
            height: 36,
            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.bgSubtle,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 18,
              color: color ?? AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
