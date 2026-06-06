import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/member.dart';
import '../models/medicine.dart';
import '../db/database.dart';
import '../theme/app_theme.dart';
import '../services/notification_service.dart';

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
      duration: const Duration(milliseconds: 300),
    );
    _expandAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _expandController, curve: Curves.easeInOut),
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

  Future<int> _getTakenCount(int medicineId) async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day).toIso8601String();
    final todayEnd =
        DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();
    final rows = await db.query(
      'medicine_log',
      where:
          'medicine_id = ? AND action_time >= ? AND action_time <= ? AND LOWER(status) = ?',
      whereArgs: [medicineId, todayStart, todayEnd, 'taken'],
    );
    return rows.length;
  }

  Future<void> _markAsTaken(Medicine medicine) async {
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
      'status': 'Taken',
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

  Future<void> _markAsSkipped(Medicine medicine) async {
    final db = await AppDatabase().database;
    await db.insert('medicine_log', {
      'medicine_id': medicine.id,
      'status': 'Missed',
      'action_time': DateTime.now().toIso8601String(),
    });

    widget.onRefresh();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⏭️ ${medicine.medicineName} marked as skipped'),
          duration: const Duration(seconds: 1),
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── HEADER (Fully Tappable) ──
          GestureDetector(
            onTap: _toggleExpand,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  // Avatar
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: _avatarColor,
                    child: Text(
                      _initials,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Member info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.member.name,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              widget.member.relation,
                              style: const TextStyle(
                                color: AppColors.textSubtle,
                                fontSize: 12,
                              ),
                            ),
                            if (widget.member.age != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                'Age: ${widget.member.age}',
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
                    itemBuilder: (BuildContext context) => [
                      const PopupMenuItem(
                        value: 1,
                        child: Row(
                          children: [
                            Icon(Icons.edit_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Edit'),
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
                    icon: const Icon(Icons.more_vert_rounded, color: AppColors.textPrimary),
                  ),
                  // Expand/Collapse icon
                  AnimatedRotation(
                    turns: _isExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: AppColors.teal,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // ── MEDICINES (Expandable) ──
          SizeTransition(
            sizeFactor: _expandAnimation,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 1, indent: 0, endIndent: 0),
                FutureBuilder<List<Medicine>>(
                  future: _loadMedicines(),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(color: AppColors.teal),
                      );
                    }
                    final medicines = snap.data ?? [];
                    if (medicines.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No medicines scheduled for today',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.teal,
                                ),
                                onPressed: () =>
                                    widget.onAddMedicine?.call(Medicine(
                                      memberId: widget.member.id,
                                      medicineName: '',
                                      reminderTime: '08:00',
                                      startDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                      endDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    )),
                                child: const Text(
                                  '+ Add Medicine',
                                  style: TextStyle(color: Colors.white),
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

                          return FutureBuilder<int>(
                            future: _getTakenCount(medicine.id!),
                            builder: (_, takenSnap) {
                              final takenCount = takenSnap.data ?? 0;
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            // Medicine name & dosage
                                            Row(
                                              children: [
                                                Icon(
                                                  Icons.medication_liquid_rounded,
                                                  size: 20,
                                                  color: isComplete
                                                      ? const Color(0xFF69F0AE)
                                                      : AppColors.teal,
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        medicine.medicineName,
                                                        style: const TextStyle(
                                                          color: AppColors
                                                              .textPrimary,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 16,
                                                        ),
                                                      ),
                                                      if (medicine.dosage
                                                          ?.isNotEmpty ==
                                                          true)
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .only(
                                                                  top: 4),
                                                          child: Text(
                                                            'Dosage: ${medicine.dosage}',
                                                            style:
                                                                const TextStyle(
                                                              color: AppColors
                                                                  .textSubtle,
                                                              fontSize: 12,
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            // Reminder times
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.teal
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '⏰ ${reminderTimes.join(', ')}',
                                                style: const TextStyle(
                                                  color: AppColors.teal,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            // Stock info
                                            if (medicine.currentStock >= 0 &&
                                                medicine.medicineType ==
                                                    'Pills')
                                              Padding(
                                                padding:
                                                    const EdgeInsets.only(
                                                        bottom: 10),
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        'Total: ${medicine.currentStock + takenCount} tablets',
                                                        style:
                                                            const TextStyle(
                                                          color: AppColors
                                                              .textSubtle,
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Text(
                                                        'Left: ${medicine.currentStock} tablets',
                                                        style:
                                                            const TextStyle(
                                                          color: AppColors
                                                              .textSubtle,
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            // Status & Action buttons
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                // Status badge
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isComplete
                                                        ? const Color(
                                                                0xFF69F0AE)
                                                            .withValues(
                                                                alpha: 0.15)
                                                        : AppColors.amber
                                                            .withValues(
                                                                alpha: 0.15),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                  ),
                                                  child: Text(
                                                    '$takenCount/$expected Done',
                                                    style: TextStyle(
                                                      color: isComplete
                                                          ? const Color(
                                                              0xFF69F0AE)
                                                          : AppColors.amber,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                // Action buttons
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    ElevatedButton.icon(
                                                      onPressed: () =>
                                                          _markAsTaken(
                                                              medicine),
                                                      style: ElevatedButton
                                                          .styleFrom(
                                                        backgroundColor:
                                                            const Color(
                                                                0xFF69F0AE),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                              horizontal: 12,
                                                              vertical: 8,
                                                            ),
                                                      ),
                                                      icon: const Icon(
                                                        Icons.check_rounded,
                                                        size: 16,
                                                        color: Colors.black87,
                                                      ),
                                                      label: const Text(
                                                        'Taken',
                                                        style: TextStyle(
                                                          color:
                                                              Colors.black87,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    ElevatedButton.icon(
                                                      onPressed: () =>
                                                          _markAsSkipped(
                                                              medicine),
                                                      style: ElevatedButton
                                                          .styleFrom(
                                                        backgroundColor:
                                                            AppColors.coral,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                              horizontal: 12,
                                                              vertical: 8,
                                                            ),
                                                      ),
                                                      icon: const Icon(
                                                        Icons.skip_next_rounded,
                                                        size: 16,
                                                        color: Colors.white,
                                                      ),
                                                      label: const Text(
                                                        'Skip',
                                                        style: TextStyle(
                                                          color:
                                                              Colors.white,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (!isLast)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                              left: 56),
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
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.teal,
                              ),
                              onPressed: () =>
                                  widget.onAddMedicine?.call(Medicine(
                                    memberId: widget.member.id,
                                    medicineName: '',
                                    reminderTime: '08:00',
                                    startDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                    endDate: DateFormat('yyyy-MM-dd').format(DateTime.now()),
                                  )),
                              icon: const Icon(Icons.add_rounded,
                                  color: Colors.white),
                              label: const Text(
                                'Add Medicine',
                                style: TextStyle(color: Colors.white),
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
        ],
      ),
    );
  }
}
