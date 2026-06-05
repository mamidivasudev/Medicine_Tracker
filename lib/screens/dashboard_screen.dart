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
import '../widgets/member_card.dart';
import '../widgets/stats_header.dart';
import 'add_member_screen.dart';
import 'subscription_screen.dart';
import 'member_details_screen.dart';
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
        backgroundColor: AppColors.navyMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
        backgroundColor: AppColors.navyMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
        backgroundColor: AppColors.navyMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
        backgroundColor: AppColors.navyMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
      backgroundColor: AppColors.navyDark,
      appBar: _isSelectionMode
          ? AppBar(
              backgroundColor: AppColors.navyMid,
              leading: IconButton(
                icon: const Icon(Icons.close_rounded, color: AppColors.textOnDark),
                onPressed: () => setState(() => _selectedMemberIds.clear()),
              ),
              title: Text(
                '${_selectedMemberIds.length} Selected',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.textOnDark),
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
              backgroundColor: AppColors.navyDark,
              title: _isSearching
                  ? TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search family members...',
                        hintStyle: const TextStyle(color: AppColors.textSubtle),
                        border: InputBorder.none,
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded,
                                    color: AppColors.textSubtle),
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
                        const Icon(Icons.medical_services_rounded, color: AppColors.teal, size: 28),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'MedTracker',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: AppColors.textOnDark,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                            Text(
                              dateLabel,
                              style: const TextStyle(color: AppColors.textSubtle, fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
              actions: [
                // Search toggle
                IconButton(
                  icon: Icon(
                    _isSearching
                        ? Icons.close_rounded
                        : Icons.search_rounded,
                    color: AppColors.textOnDark,
                  ),
                  tooltip: 'Search',
                  onPressed: () {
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
                IconButton(
                  icon: Icon(Icons.analytics_rounded,
                      color: _isPremium ? AppColors.textOnDark : AppColors.textSubtle),
                  tooltip: 'Health Report (Premium)',
                  onPressed: () {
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
              ],
            ),
      drawer: _isSelectionMode ? null : _buildDrawer(context),
      body: RefreshIndicator(
        color: AppColors.teal,
        backgroundColor: AppColors.navyMid,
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



                // Today's Medicines
                if (_searchQuery.isEmpty)
                  SliverToBoxAdapter(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: _loadTodayMedicines(),
                      builder: (_, medSnap) {
                        if (!medSnap.hasData || medSnap.data!.isEmpty) return const SizedBox.shrink();
                        final meds = medSnap.data!;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            ...(() {
                              final groupedMeds = <String, List<Map<String, dynamic>>>{};
                              for (final med in meds) {
                                final memberName = med['member_name'] as String;
                                groupedMeds.putIfAbsent(memberName, () => []).add(med);
                              }
                              return groupedMeds.entries.map((entry) {
                                final memberName = entry.key;
                                final memberMeds = entry.value;
                                final memberMap = memberMeds.first['member_map'] as Map<String, dynamic>;
                                final memberObj = Member.fromJson(memberMap);
                                
                                return GestureDetector(
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => MemberDetailsScreen(member: memberObj),
                                      ),
                                    );
                                    setState(() {}); // Refresh dashboard when coming back
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 16, left: 20, right: 20),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardDark,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.teal.withValues(alpha: 0.3)),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              memberMeds.first['member_relation'] as String? ?? 'Family Member',
                                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              memberName,
                                              style: const TextStyle(color: AppColors.textSubtle, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Divider(color: Colors.white.withValues(alpha: 0.05), height: 1),
                                      ...memberMeds.map((med) {
                                        final reminderStr = med['reminder_time'] as String;
                                        final expected = reminderStr.isEmpty ? 0 : reminderStr.split(',').length;
                                        final taken = med['taken_today'] as int? ?? 0;
                                        final isComplete = expected > 0 && taken >= expected;
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                          child: Row(
                                            children: [
                                              Icon(Icons.medication_liquid_rounded, size: 20, color: isComplete ? const Color(0xFF69F0AE) : AppColors.teal),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(med['medicine_name'] as String, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                                                    const SizedBox(height: 2),
                                                    Text(reminderStr.replaceAll(',', ', '), style: const TextStyle(color: AppColors.textSubtle, fontSize: 12)),
                                                  ],
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: isComplete ? const Color(0xFF69F0AE).withValues(alpha: 0.15) : AppColors.amber.withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Text(
                                                  '$taken/$expected Taken',
                                                  style: TextStyle(
                                                    color: isComplete ? const Color(0xFF69F0AE) : AppColors.amber,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ],
                                  ),
                                ),
                              );
                              }).toList();
                            }()),
                            const SizedBox(height: 8),
                          ],
                        );
                      },
                    ),
                  ),

                      // Section header
                      SliverToBoxAdapter(
                        child: Padding(
                          padding:
                              const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 4),
                          child: Row(
                            children: [
                              Text('Family Members',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium),
                              const Spacer(),
                              if (snap.hasData)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.teal
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${filteredMembers.length}',
                                    style: const TextStyle(
                                      color: AppColors.teal,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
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
                              final isSelected =
                                  _selectedMemberIds.contains(member.id);
                              return FutureBuilder<int>(
                                future: _getMedicineCount(member.id!),
                                builder: (_, countSnap) => MemberCard(
                                  member: member,
                                  medicineCount: countSnap.data ?? 0,
                                  isSelected: isSelected,
                                  onTap: () async {
                                    if (_isSelectionMode) {
                                      setState(() {
                                        if (isSelected) {
                                          _selectedMemberIds
                                              .remove(member.id);
                                        } else {
                                          _selectedMemberIds.add(member.id!);
                                        }
                                      });
                                    } else {
                                      await Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              MemberDetailsScreen(
                                                  member: member),
                                        ),
                                      );
                                      setState(() {});
                                    }
                                  },
                                  onLongPress: () {
                                    setState(() => _selectedMemberIds
                                        .add(member.id!));
                                  },
                                  onEdit: () async {
                                    final res =
                                        await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => AddMemberScreen(
                                            memberToEdit: member),
                                      ),
                                    );
                                    if (res == true) setState(() {});
                                  },
                                  onDelete: () async {
                                    final db = await AppDatabase().database;
                                    await db.delete('family_member', where: 'id = ?', whereArgs: [member.id]);
                                    setState(() {});
                                  },
                                ),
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
              backgroundColor: Colors.transparent,
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              label: const Text(
                '+ Add Member',
                style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700, fontSize: 16),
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
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1E1B4B), Color(0xFF312E81)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _userPhotoUrl.isNotEmpty
                      ? CircleAvatar(
                          radius: 28,
                          backgroundImage: NetworkImage(_userPhotoUrl),
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                        )
                      : Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.2),
                            border: Border.all(color: Colors.white54, width: 2),
                          ),
                          child: const Icon(Icons.person_rounded, color: Colors.white, size: 30),
                        ),
                  const SizedBox(height: 12),
                  Text(
                    _userName.isNotEmpty ? _userName : 'Family',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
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
                  color: _isPremium ? AppColors.textOnDark : AppColors.textSubtle,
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
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.teal),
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
                  color: _isPremium ? AppColors.textOnDark : AppColors.textSubtle,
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
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.teal),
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
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.teal),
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
                  applicationIcon: const Icon(Icons.medical_services_rounded, color: AppColors.teal, size: 36),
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
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.teal.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: AppColors.teal),
      ),
      title: Text(label, style: Theme.of(context).textTheme.titleMedium),
      subtitle: subtitle != null
          ? Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11))
          : null,
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.textSubtle, size: 18),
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
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.teal.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.family_restroom_rounded,
                size: 64,
                color: AppColors.teal,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No family members yet',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Add your first family member to start tracking medicines and reminders.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 28),
            ElevatedButton.icon(
              onPressed: onAddMember,
              icon: const Icon(Icons.person_add_rounded),
              label: const Text('Add First Member'),
            ),
          ],
        ),
      ),
    );
  }
}
