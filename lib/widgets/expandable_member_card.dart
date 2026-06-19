import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/member.dart';
import '../models/medicine.dart';
import '../db/database.dart';
import '../theme/app_theme.dart';
import '../services/notification_service.dart';
import 'package:sticky_headers/sticky_headers.dart';

class ExpandableMemberCard extends StatefulWidget {
  final Member member;
  final VoidCallback onRefresh;
  final Function(Medicine)? onEditMedicine;
  final Function(Medicine)? onAddMedicine;
  final VoidCallback? onEditMember;
  final VoidCallback? onDeleteMember;

  const ExpandableMemberCard({
    super.key,
    required this.member,
    required this.onRefresh,
    this.onEditMedicine,
    this.onAddMedicine,
    this.onEditMember,
    this.onDeleteMember,
  });

  @override
  State<ExpandableMemberCard> createState() => _ExpandableMemberCardState();
}

class _ExpandableMemberCardState extends State<ExpandableMemberCard>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late AnimationController _expandController;
  late Animation<double> _expandAnimation;

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _expandAnimation = CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  void _toggleExpand() {
    setState(() => _isExpanded = !_isExpanded);
    if (_isExpanded) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  Future<List<Medicine>> _loadMedicines() async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final rows = await db.query(
      'medicine',
      where: 'member_id = ? AND start_date <= ? AND end_date >= ?',
      whereArgs: [widget.member.id, todayStr, todayStr],
    );
    return rows.map((r) => Medicine.fromJson(r)).toList();
  }

  Future<Set<String>> _getTakenTimes(int medicineId) async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();
    
    final rows = await db.query(
      'medicine_log',
      where: 'medicine_id = ? AND action_time >= ? AND action_time <= ? AND status LIKE ?',
      whereArgs: [medicineId, todayStart, todayEnd, 'Taken%'],
    );
    
    Set<String> takenTimes = {};
    for (var r in rows) {
      final status = r['status'] as String;
      if (status.startsWith('Taken_')) {
        takenTimes.add(status.substring(6));
      } else if (status == 'Taken') {
        takenTimes.add('legacy_${r['id']}');
      }
    }
    return takenTimes;
  }

  Future<void> _markAsTaken(Medicine medicine, String timeStr) async {
    final db = await AppDatabase().database;
    int? newStock;

    if (medicine.medicineType == 'Pills') {
      if (medicine.currentStock <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${medicine.medicineName} out of stock!'),
            backgroundColor: AppColors.coral,
          ),
        );
        return;
      }
      newStock = medicine.currentStock - 1;
      await db.update(
        'medicine',
        {'current_stock': newStock},
        where: 'id = ?',
        whereArgs: [medicine.id],
      );
    }

    await db.insert('medicine_log', {
      'medicine_id': medicine.id,
      'status': 'Taken_$timeStr',
      'action_time': DateTime.now().toIso8601String(),
    });

    widget.onRefresh();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ ${medicine.medicineName} marked as taken'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  void _showTakeMedicineDialog(Medicine medicine, Set<String> initialTakenTimes, List<String> reminderTimes) {
    Set<String> localTakenTimes = Set.from(initialTakenTimes);

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Select Time Slot'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: reminderTimes.map((timeStr) {
                  final isTaken = localTakenTimes.contains(timeStr);
                  return ListTile(
                    leading: Icon(
                      isTaken ? Icons.check_circle_rounded : Icons.circle_outlined,
                      color: isTaken ? const Color(0xFF00B894) : Colors.grey,
                    ),
                    title: Text(_formatTimeWithLabel(timeStr)),
                    trailing: isTaken
                        ? IconButton(
                            icon: const Icon(Icons.undo_rounded, size: 20, color: AppColors.coral),
                            onPressed: () async {
                              setState(() {
                                localTakenTimes.remove(timeStr);
                              });
                              await _revertTaken(medicine, timeStr);
                            },
                          )
                        : null,
                    onTap: isTaken
                        ? null
                        : () async {
                            setState(() {
                              localTakenTimes.add(timeStr);
                            });
                            await _markAsTaken(medicine, timeStr);
                          },
                  );
                }).toList(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _revertTaken(Medicine medicine, String timeStr) async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();
    final todayEnd =
        DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    final rows = await db.query(
      'medicine_log',
      where: 'medicine_id = ? AND action_time >= ? AND action_time <= ? AND status = ?',
      whereArgs: [medicine.id, todayStart, todayEnd, 'Taken_$timeStr'],
      orderBy: 'action_time DESC',
      limit: 1,
    );

    if (rows.isNotEmpty) {
      final logId = rows.first['id'];
      await db.delete(
        'medicine_log',
        where: 'id = ?',
        whereArgs: [logId],
      );

      if (medicine.medicineType == 'Pills') {
        int newStock = medicine.currentStock + 1;
        await db.update(
          'medicine',
          {'current_stock': newStock},
          where: 'id = ?',
          whereArgs: [medicine.id],
        );
      }

      widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Undo: ${_formatTimeWithLabel(timeStr)} unmarked'),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    }
  }

  Color get _avatarColor {
    final colors = AppColors.avatarColors;
    return colors[(widget.member.id ?? 0) % colors.length];
  }

  String get _initials {
    final parts = widget.member.name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return widget.member.name.isNotEmpty
        ? widget.member.name[0].toUpperCase()
        : '?';
  }

  String _formatTimeWithLabel(String time) {
    try {
      final trimmed = time.trim();
      if (trimmed.isEmpty) return time;
      final parts = trimmed.split(':');
      final h = int.tryParse(parts[0]) ?? 0;
      final m = parts.length > 1 ? parts[1] : '00';
      final period = h >= 12 ? 'PM' : 'AM';
      final hour = h > 12 ? h - 12 : (h == 0 ? 12 : h);
      
      String label = 'Morning';
      if (h >= 12 && h < 17) {
        label = 'Afternoon';
      } else if (h >= 17 && h < 21) {
        label = 'Evening';
      } else if (h >= 21 || h < 4) {
        label = 'Night';
      }
      return '$label $hour:$m $period';
    } catch (_) {
      return time;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: StickyHeader(
        header: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleExpand,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: _isExpanded
                  ? const BorderRadius.vertical(top: Radius.circular(20))
                  : BorderRadius.circular(20),
              border: Border.all(
                color: _isExpanded ? AppColors.primary.withOpacity(0.3) : AppColors.borderLight,
                width: _isExpanded ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(_isExpanded ? 0.08 : 0.04),
                  blurRadius: _isExpanded ? 16 : 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // Avatar with gradient ring when expanded
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _isExpanded
                        ? LinearGradient(
                            colors: [_avatarColor, _avatarColor.withOpacity(0.7)],
                          )
                        : null,
                    border: _isExpanded
                        ? Border.all(color: _avatarColor.withOpacity(0.4), width: 2.5)
                        : null,
                  ),
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: _avatarColor.withOpacity(_isExpanded ? 1.0 : 0.85),
                    child: Text(
                      _initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                // Member info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.member.name,
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _avatarColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              widget.member.relation,
                              style: TextStyle(
                                color: _avatarColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (widget.member.age != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              'Age ${widget.member.age}',
                              style: const TextStyle(
                                color: AppColors.textSubtle,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                // Action menu
                PopupMenuButton<int>(
                  onSelected: (value) {
                    if (value == 1) {
                      widget.onEditMember?.call();
                    } else if (value == 2) {
                      widget.onDeleteMember?.call();
                    }
                  },
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.textSubtle,
                    size: 22,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  itemBuilder: (BuildContext context) => [
                    const PopupMenuItem(
                      value: 1,
                      child: Row(
                        children: [
                          Icon(Icons.edit_rounded, size: 18, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('Edit Member'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 2,
                      child: Row(
                        children: [
                          Icon(Icons.delete_rounded, size: 18, color: AppColors.coral),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: AppColors.coral)),
                        ],
                      ),
                    ),
                  ],
                ),
                // Expand/Collapse icon
                AnimatedRotation(
                  turns: _isExpanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 320),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _isExpanded
                          ? AppColors.primary.withOpacity(0.12)
                          : AppColors.bgSubtle,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: _isExpanded ? AppColors.primary : AppColors.textSubtle,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        content: SizeTransition(
          sizeFactor: _expandAnimation,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bgSurface,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              border: Border(
                left: BorderSide(color: AppColors.primary.withOpacity(0.2), width: 1.5),
                right: BorderSide(color: AppColors.primary.withOpacity(0.2), width: 1.5),
                bottom: BorderSide(color: AppColors.primary.withOpacity(0.2), width: 1.5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Divider(height: 1, color: AppColors.borderLight),
                FutureBuilder<List<Medicine>>(
                  future: _loadMedicines(),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.teal,
                            strokeWidth: 2.5,
                          ),
                        ),
                      );
                    }
                    final medicines = snap.data ?? [];
                    if (medicines.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.info_outline_rounded,
                                    size: 16, color: AppColors.textSubtle),
                                const SizedBox(width: 8),
                                Text(
                                  'No medicines scheduled for today',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.teal,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () =>
                                    widget.onAddMedicine?.call(Medicine(
                                      memberId: widget.member.id,
                                      medicineName: '',
                                      reminderTime: '08:00',
                                      startDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                      endDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    )),
                                icon: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                                label: const Text(
                                  'Add Medicine',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ...medicines.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final medicine = entry.value;
                          final isLast = idx == medicines.length - 1;

                          return FutureBuilder<Set<String>>(
                            future: _getTakenTimes(medicine.id!),
                            builder: (_, takenSnap) {
                              final takenTimes = takenSnap.data ?? {};
                              final takenCount = takenTimes.length;
                              final reminderTimes =
                                  medicine.reminderTime.split(',');
                              final expected = reminderTimes.length;
                              final isComplete =
                                  expected > 0 && takenCount >= expected;

                              return GestureDetector(
                                onTap: () =>
                                    widget.onEditMedicine?.call(medicine),
                                child: Container(
                                  color: Colors.transparent,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            // Medicine header row
                                            Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                // Medicine icon badge
                                                Container(
                                                  width: 38,
                                                  height: 38,
                                                  decoration: BoxDecoration(
                                                    color: isComplete
                                                        ? const Color(0xFF00B894).withOpacity(0.12)
                                                        : AppColors.primarySurface,
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  child: Icon(
                                                    Icons.medication_liquid_rounded,
                                                    size: 20,
                                                    color: isComplete
                                                        ? const Color(0xFF00B894)
                                                        : AppColors.teal,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        medicine.medicineName,
                                                        style: const TextStyle(
                                                          color: AppColors.textPrimary,
                                                          fontWeight: FontWeight.w700,
                                                          fontSize: 15,
                                                        ),
                                                      ),
                                                      if (medicine.dosage?.isNotEmpty == true)
                                                        Padding(
                                                          padding: const EdgeInsets.only(top: 3),
                                                          child: Text(
                                                            'Dosage: ${medicine.dosage}',
                                                            style: const TextStyle(
                                                              color: AppColors.textSubtle,
                                                              fontSize: 12,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                // Completion badge
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isComplete
                                                        ? const Color(0xFF00B894).withOpacity(0.12)
                                                        : AppColors.amber.withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(20),
                                                    border: Border.all(
                                                      color: isComplete
                                                          ? const Color(0xFF00B894).withOpacity(0.3)
                                                          : AppColors.amber.withOpacity(0.3),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        isComplete
                                                            ? Icons.check_circle_rounded
                                                            : Icons.schedule_rounded,
                                                        size: 12,
                                                        color: isComplete
                                                            ? const Color(0xFF00B894)
                                                            : AppColors.amber,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        '$takenCount/$expected',
                                                        style: TextStyle(
                                                          color: isComplete
                                                              ? const Color(0xFF00B894)
                                                              : AppColors.amber,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),

                                            const SizedBox(height: 12),

                                            // Time slots row
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: reminderTimes.map((t) {
                                                final isTaken = takenTimes.contains(t);
                                                return Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isTaken
                                                        ? const Color(0xFF00B894).withOpacity(0.10)
                                                        : AppColors.bgSubtle,
                                                    borderRadius: BorderRadius.circular(10),
                                                    border: Border.all(
                                                      color: isTaken
                                                          ? const Color(0xFF00B894).withOpacity(0.4)
                                                          : AppColors.borderLight,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        isTaken
                                                            ? Icons.check_rounded
                                                            : Icons.alarm_rounded,
                                                        size: 12,
                                                        color: isTaken
                                                            ? const Color(0xFF00B894)
                                                            : AppColors.textSubtle,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Text(
                                                        _formatTimeWithLabel(t),
                                                        style: TextStyle(
                                                          color: isTaken
                                                              ? const Color(0xFF00B894)
                                                              : AppColors.textSecondary,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }).toList(),
                                            ),

                                            // Stock info (if pills)
                                            if (medicine.currentStock >= 0 &&
                                                medicine.medicineType == 'Pills') ...[
                                              const SizedBox(height: 10),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 10, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: medicine.currentStock <= 5
                                                      ? AppColors.amber.withOpacity(0.08)
                                                      : AppColors.bgSubtle,
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: medicine.currentStock <= 5
                                                        ? AppColors.amber.withOpacity(0.3)
                                                        : AppColors.borderLight,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.inventory_2_rounded,
                                                      size: 12,
                                                      color: medicine.currentStock <= 5
                                                          ? AppColors.amber
                                                          : AppColors.textSubtle,
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      'Stock: ${medicine.currentStock} tablets',
                                                      style: TextStyle(
                                                        color: medicine.currentStock <= 5
                                                            ? AppColors.amber
                                                            : AppColors.textSubtle,
                                                        fontSize: 11,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                    if (medicine.currentStock <= 5) ...[
                                                      const SizedBox(width: 4),
                                                      Icon(Icons.warning_amber_rounded,
                                                          size: 12, color: AppColors.amber),
                                                    ]
                                                  ],
                                                ),
                                              ),
                                            ],

                                            const SizedBox(height: 12),

                                            // Take medicine button
                                            SizedBox(
                                              width: double.infinity,
                                              child: ElevatedButton.icon(
                                                onPressed: isComplete
                                                    ? null
                                                    : () => _showTakeMedicineDialog(
                                                        medicine, takenTimes, reminderTimes),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: isComplete
                                                      ? const Color(0xFF00B894).withOpacity(0.12)
                                                      : AppColors.primary,
                                                  disabledBackgroundColor:
                                                      const Color(0xFF00B894).withOpacity(0.12),
                                                  foregroundColor: isComplete
                                                      ? const Color(0xFF00B894)
                                                      : Colors.white,
                                                  disabledForegroundColor:
                                                      const Color(0xFF00B894),
                                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(12),
                                                  ),
                                                  elevation: 0,
                                                ),
                                                icon: Icon(
                                                  isComplete
                                                      ? Icons.check_circle_rounded
                                                      : Icons.check_rounded,
                                                  size: 16,
                                                ),
                                                label: Text(
                                                  isComplete ? 'All Doses Taken ✓' : 'Mark as Taken',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!isLast)
                                        Padding(
                                          padding: const EdgeInsets.only(left: 16, right: 16),
                                          child: Divider(
                                            height: 1,
                                            color: AppColors.borderLight,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        }),

                        // Add Medicine button
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.primary, width: 1.5),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                foregroundColor: AppColors.primary,
                              ),
                              onPressed: () =>
                                  widget.onAddMedicine?.call(Medicine(
                                    memberId: widget.member.id,
                                    medicineName: '',
                                    reminderTime: '08:00',
                                    startDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    endDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                  )),
                              icon: const Icon(Icons.add_rounded, size: 16),
                              label: const Text(
                                'Add Medicine',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
