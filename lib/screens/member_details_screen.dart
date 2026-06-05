import 'package:flutter/material.dart';
import '../models/member.dart';
import '../models/medicine.dart';
import '../db/database.dart';
import '../theme/app_theme.dart';
import '../widgets/medicine_card.dart';
import 'add_medicine_screen.dart';

class MemberDetailsScreen extends StatefulWidget {
  final Member member;
  const MemberDetailsScreen({super.key, required this.member});

  @override
  State<MemberDetailsScreen> createState() => _MemberDetailsScreenState();
}

class _MemberDetailsScreenState extends State<MemberDetailsScreen> {
  final Set<int> _selectedMedicineIds = {};
  bool get _isSelectionMode => _selectedMedicineIds.isNotEmpty;

  Color get _avatarColor {
    final colors = AppColors.avatarColors;
    return colors[(widget.member.id ?? 0) % colors.length];
  }

  String get _initials {
    final parts = widget.member.name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return widget.member.name.isNotEmpty ? widget.member.name[0].toUpperCase() : '?';
  }

  Future<List<Medicine>> _loadMedicines() async {
    final db = await AppDatabase().database;
    final rows = await db.query(
      'medicine',
      where: 'member_id = ?',
      whereArgs: [widget.member.id],
    );
    return rows.map((r) => Medicine.fromJson(r)).toList();
  }

  Future<void> _deleteSelectedMedicines() async {
    final count = _selectedMedicineIds.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete $count Medicine${count > 1 ? 's' : ''}',
            style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'Remove ${count > 1 ? 'these $count medicines' : 'this medicine'} from ${widget.member.name}\'s list?',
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
    for (final id in _selectedMedicineIds) {
      await db.delete('medicine', where: 'id = ?', whereArgs: [id]);
    }
    setState(() => _selectedMedicineIds.clear());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$count medicine${count > 1 ? 's' : ''} removed'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _markTaken(Medicine med) async {
    if (med.currentStock <= 0) return;
    
    final db = await AppDatabase().database;
    
    // Decrement stock
    final newStock = med.currentStock - 1;
    await db.update(
      'medicine',
      {'current_stock': newStock},
      where: 'id = ?',
      whereArgs: [med.id],
    );
    
    // Log the action
    await db.insert('medicine_log', {
      'medicine_id': med.id,
      'status': 'Taken',
      'action_time': DateTime.now().toIso8601String(),
    });
    
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Dose logged! $newStock remaining.'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navyDark,
      body: CustomScrollView(
        slivers: [
          // Hero app bar — switches to selection mode bar
          SliverAppBar(
            expandedHeight: _isSelectionMode ? 0 : 200,
            pinned: true,
            backgroundColor: _isSelectionMode ? AppColors.navyMid : AppColors.navyDark,
            leading: _isSelectionMode
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, color: AppColors.textOnDark),
                    onPressed: () => setState(() => _selectedMedicineIds.clear()),
                  )
                : IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
            title: _isSelectionMode
                ? Text(
                    '${_selectedMedicineIds.length} Selected',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.textOnDark),
                  )
                : null,
            actions: _isSelectionMode
                ? [
                    TextButton(
                      onPressed: () async {
                        final meds = await _loadMedicines();
                        setState(() {
                          _selectedMedicineIds.clear();
                          _selectedMedicineIds.addAll(meds.map((m) => m.id!));
                        });
                      },
                      child: const Text('Select All', style: TextStyle(color: AppColors.teal)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_rounded, color: AppColors.coral),
                      onPressed: _deleteSelectedMedicines,
                      tooltip: 'Delete Selected',
                    ),
                  ]
                : null,
            flexibleSpace: _isSelectionMode
                ? null
                : FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _avatarColor.withOpacity(0.6),
                      AppColors.navyDark,
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 24),
                      // Avatar
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _avatarColor.withOpacity(0.2),
                          border: Border.all(color: _avatarColor.withOpacity(0.6), width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: _avatarColor.withOpacity(0.3),
                              blurRadius: 16,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            _initials,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: _avatarColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.member.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _InfoChip(label: widget.member.relation),
                          if (widget.member.age != null) ...[
                            const SizedBox(width: 8),
                            _InfoChip(label: '${widget.member.age} yrs'),
                          ],
                          if (widget.member.gender != null && widget.member.gender!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            _InfoChip(label: widget.member.gender!),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Medicines section header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Text(
                    'Medicines',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),

          // Medicines list
          FutureBuilder<List<Medicine>>(
            future: _loadMedicines(),
            builder: (ctx, snap) {
              if (!snap.hasData) {
                return const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator(color: AppColors.teal)),
                );
              }
              final meds = snap.data!;
              if (meds.isEmpty) {
                return SliverFillRemaining(
                  child: _EmptyMedicinesState(
                    memberName: widget.member.name,
                    onAdd: () async {
                      final res = await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AddMedicineScreen(memberId: widget.member.id!),
                        ),
                      );
                      if (res == true) setState(() {});
                    },
                  ),
                );
              }
              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    final med = meds[i];
                    final isSelected = _selectedMedicineIds.contains(med.id);
                    return MedicineCard(
                      medicine: med,
                      isSelected: isSelected,
                      onTapCard: _isSelectionMode ? () {
                        setState(() {
                          if (isSelected) {
                            _selectedMedicineIds.remove(med.id);
                          } else {
                            _selectedMedicineIds.add(med.id!);
                          }
                        });
                      } : null,
                      onEdit: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AddMedicineScreen(
                              memberId: widget.member.id!,
                              medicineToEdit: med,
                            ),
                          ),
                        ).then((res) { if (res == true) setState(() {}); });
                      },
                      onDelete: () async {
                        final db = await AppDatabase().database;
                        await db.delete('medicine', where: 'id = ?', whereArgs: [med.id]);
                        setState(() {});
                      },
                      onLongPress: () => setState(() => _selectedMedicineIds.add(med.id!)),
                      onTaken: _isSelectionMode ? null : () => _markTaken(med),
                      onHistoryChanged: () => setState(() {}),
                    );
                  },
                  childCount: meds.length,
                ),
              );
            },
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
      floatingActionButton: _isSelectionMode
          ? null
          : FloatingActionButton.extended(
              heroTag: 'add_medicine_fab',
              onPressed: () async {
                final res = await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AddMedicineScreen(memberId: widget.member.id!),
                  ),
                );
                if (res == true) setState(() {});
              },
              backgroundColor: Colors.transparent,
              elevation: 0,
              focusElevation: 0,
              hoverElevation: 0,
              highlightElevation: 0,
              label: const Text(
                '+ Add Medicine',
                style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  const _InfoChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _EmptyMedicinesState extends StatelessWidget {
  final String memberName;
  final VoidCallback onAdd;
  const _EmptyMedicinesState({required this.memberName, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.teal.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.medication_outlined, size: 52, color: AppColors.teal),
            ),
            const SizedBox(height: 20),
            Text(
              'No medicines for $memberName',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Add medicines to set up daily reminders and track dosage.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add First Medicine'),
            ),
          ],
        ),
      ),
    );
  }
}
