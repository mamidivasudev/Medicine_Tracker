import 'package:flutter/material.dart';
import '../models/medicine.dart';
import '../theme/app_theme.dart';
import '../screens/medicine_history_screen.dart';
import '../screens/subscription_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../db/database.dart';
import 'package:sqflite/sqflite.dart';

class MedicineCard extends StatefulWidget {
  final Medicine medicine;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onTapCard;
  final VoidCallback? onTaken;
  final VoidCallback? onHistoryChanged;
  final VoidCallback? onLongPress;
  final bool isSelected;

  const MedicineCard({
    super.key,
    required this.medicine,
    required this.onEdit,
    this.onDelete,
    this.onTapCard,
    this.onTaken,
    this.onHistoryChanged,
    this.onLongPress,
    this.isSelected = false,
  });

  @override
  State<MedicineCard> createState() => _MedicineCardState();
}

class _MedicineCardState extends State<MedicineCard> {
  Set<String> _takenTimesToday = {};
  bool _isPremium = false;

  @override
  void initState() {
    super.initState();
    _loadPremiumState();
    _loadTakenCount();
  }

  Future<void> _loadPremiumState() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isPremium = prefs.getBool('isPremium') ?? false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant MedicineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reload count if the underlying stock changed, indicating a dose was logged
    if (oldWidget.medicine.currentStock != widget.medicine.currentStock) {
      _loadTakenCount();
    }
  }

  Future<void> _loadTakenCount() async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    final rows = await db.query(
      'medicine_log',
      where: 'medicine_id = ? AND action_time >= ? AND action_time <= ? AND status LIKE ?',
      whereArgs: [widget.medicine.id, startOfDay, endOfDay, 'Taken%'],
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

    if (mounted) {
      setState(() {
        _takenTimesToday = takenTimes;
      });
    }
  }

  Future<void> _revertLatestDoseForToday() async {
    final db = await AppDatabase().database;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day).toIso8601String();
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();

    // Get the most recent log for today
    final logs = await db.query(
      'medicine_log',
      where: 'medicine_id = ? AND action_time >= ? AND action_time <= ?',
      whereArgs: [widget.medicine.id, startOfDay, endOfDay],
      orderBy: 'action_time DESC',
      limit: 1,
    );

      if (logs.isNotEmpty) {
      final log = logs.first;
      // Delete the log
      await db.delete('medicine_log', where: 'id = ?', whereArgs: [log['id']]);
      // Revert stock only if medicine is Pills
      if (log['status'].toString().startsWith('Taken') && widget.medicine.medicineType == 'Pills') {
        await db.rawUpdate(
          'UPDATE medicine SET current_stock = current_stock + 1 WHERE id = ?',
          [widget.medicine.id]
        );
      }
      
      // Reload count and history
      await _loadTakenCount();
      widget.onHistoryChanged?.call();
    }
  }

  bool get _isExpired {
    try {
      final end = DateTime.parse(widget.medicine.endDate);
      return DateTime.now().isAfter(end.add(const Duration(days: 1)));
    } catch (_) { return false; }
  }

  bool get _isLowStock => widget.medicine.medicineType == 'Pills' && widget.medicine.currentStock > 0 && widget.medicine.currentStock <= 5;

  List<_TimeSlot> get _timeSlots {
    final slots = <_TimeSlot>[];
    final times = widget.medicine.reminderTime.split(',');
    for (final t in times) {
      final trimmed = t.trim();
      if (trimmed.isEmpty) continue;
      final parts = trimmed.split(':');
      final h = int.tryParse(parts[0]) ?? 0;
      if (h < 12) {
        slots.add(_TimeSlot('Morning', Icons.wb_sunny_rounded, AppColors.amber, trimmed));
      } else if (h < 17) {
        slots.add(_TimeSlot('Afternoon', Icons.wb_cloudy_rounded, AppColors.coral, trimmed));
      } else if (h < 21) {
        slots.add(_TimeSlot('Evening', Icons.nights_stay_rounded, AppColors.lavender, trimmed));
      } else {
        slots.add(_TimeSlot('Night', Icons.dark_mode_rounded, const Color(0xFF607D8B), trimmed));
      }
    }
    return slots;
  }

  String _formatDate(String date) {
    try {
      final parts = date.split('-');
      if (parts.length == 3) {
        const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        final month = int.tryParse(parts[1]);
        if (month != null && month >= 1 && month <= 12) {
          return '${parts[2]} ${months[month - 1]} ${parts[0]}';
        }
      }
    } catch (_) {}
    return date;
  }

  String _formatTime(String time) {
    try {
      final parts = time.split(':');
      final h = int.parse(parts[0]);
      final m = parts[1];
      final period = h >= 12 ? 'PM' : 'AM';
      final hour = h > 12 ? h - 12 : (h == 0 ? 12 : h);
      return '$hour:$m $period';
    } catch (_) {
      return time;
    }
  }

  @override
  Widget build(BuildContext context) {
    final slots = _timeSlots;
    final expired = _isExpired;
    final lowStock = _isPremium && _isLowStock;

    // Border color priority: selected > expired > normal
    Color borderColor = AppColors.borderLight;
    if (widget.isSelected) borderColor = AppColors.primary;
    else if (expired) borderColor = AppColors.coral.withValues(alpha: 0.5);

    return GestureDetector(
      onTap: widget.onTapCard,
      onLongPress: widget.onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: widget.isSelected
              ? AppColors.primarySurface
              : expired
                  ? AppColors.coral.withValues(alpha: 0.04)
                  : AppColors.bgSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: widget.isSelected ? 2 : 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            // Status badges (expiry / low stock)
            if ((expired || lowStock) && !widget.isSelected)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: expired
                      ? AppColors.coral.withValues(alpha: 0.12)
                      : AppColors.amber.withValues(alpha: 0.12),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          expired ? Icons.event_busy_rounded : Icons.warning_amber_rounded,
                          size: 13,
                          color: expired ? AppColors.coral : AppColors.amber,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            expired
                                ? 'Course ended — update dates if still needed'
                                : 'Low stock — only ${widget.medicine.currentStock} unit${widget.medicine.currentStock > 1 ? 's' : ''} left',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: expired ? AppColors.coral : AppColors.amber,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (lowStock && widget.medicine.shopNumber != null && widget.medicine.shopNumber!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Call ${widget.medicine.shopName ?? 'Medical Shop'}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textOnDark),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 32,
                              child: ElevatedButton.icon(
                                onPressed: () => launchUrl(Uri.parse('tel:${widget.medicine.shopNumber}')),
                                icon: const Icon(Icons.call_rounded, size: 14),
                                label: const Text('Call', style: TextStyle(fontSize: 11)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.teal,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SizedBox(
                              height: 32,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final num = widget.medicine.shopNumber!.replaceAll(RegExp(r'[^\d+]'), '');
                                  launchUrl(Uri.parse('https://wa.me/$num'), mode: LaunchMode.externalApplication);
                                },
                                icon: const Icon(Icons.chat_rounded, size: 14),
                                label: const Text('WhatsApp', style: TextStyle(fontSize: 11)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF25D366),
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: widget.isSelected
                          ? AppColors.primary.withValues(alpha: 0.2)
                          : AppColors.primarySurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: widget.isSelected
                        ? const Icon(Icons.check_rounded, size: 22, color: AppColors.primary)
                        : const Icon(Icons.medication_liquid_rounded, size: 22, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.medicine.medicineName,
                          style: Theme.of(context).textTheme.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.medicine.dosage != null && widget.medicine.dosage!.isNotEmpty)
                          Text(
                            widget.medicine.dosage!,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Undo button
                  if (!widget.isSelected && _takenTimesToday.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.undo_rounded, size: 20, color: AppColors.coral),
                      tooltip: 'Undo last dose',
                      onPressed: _revertLatestDoseForToday,
                    ),
                  // History button
                  if (!widget.isSelected)
                    IconButton(
                      icon: Icon(Icons.history_rounded, size: 20, color: _isPremium ? AppColors.textSubtle : AppColors.textSubtle.withOpacity(0.5)),
                      tooltip: _isPremium ? 'Dose History' : 'Dose History (Premium)',
                      onPressed: () async {
                        if (_isPremium) {
                          final changed = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MedicineHistoryScreen(medicine: widget.medicine),
                            ),
                          );
                          if (changed == true) {
                            widget.onHistoryChanged?.call();
                          }
                        } else {
                          final res = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SubscriptionScreen(),
                            ),
                          );
                          if (res == true) _loadPremiumState();
                        }
                      },
                    ),

                  if (!widget.isSelected)
                    IconButton(
                      icon: const Icon(Icons.edit_rounded, size: 20, color: AppColors.teal),
                      tooltip: 'Edit Medicine',
                      onPressed: widget.onEdit,
                    ),
                  if (!widget.isSelected)
                    IconButton(
                      icon: const Icon(Icons.delete_rounded, size: 20, color: AppColors.coral),
                      tooltip: 'Delete Medicine',
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: Text('Delete Medicine', style: Theme.of(context).textTheme.headlineMedium),
                            content: Text('Do you want to delete this medicine?', style: Theme.of(context).textTheme.bodyLarge),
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
                        if (confirm == true) widget.onDelete?.call();
                      },
                    ),
                ],
              ),
            ),

            // Divider
            const Divider(height: 1, indent: 16, endIndent: 16),

            // Time slots row
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: slots.map((slot) => _TimeSlotChip(
                  slot: slot, 
                  formatTime: _formatTime,
                  isTaken: _takenTimesToday.contains(slot.timeRaw),
                )).toList(),
              ),
            ),

            // Date range
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_rounded, size: 13, color: AppColors.textSubtle),
                  const SizedBox(width: 5),
                  Text(
                    '${_formatDate(widget.medicine.startDate)} → ${_formatDate(widget.medicine.endDate)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),

            // Notes if any
            if (widget.medicine.notes != null && widget.medicine.notes!.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(
                  color: Color(0x08FFFFFF),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 13, color: AppColors.textSubtle),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.medicine.notes!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Stock and Taken Button
            if (widget.onTaken != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.bgSubtle,
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          widget.medicine.medicineType == 'Pills'
                              ? (widget.medicine.currentStock <= 0
                                  ? Icons.inventory_2_rounded
                                  : lowStock
                                      ? Icons.warning_amber_rounded
                                      : Icons.inventory_2_outlined)
                              : Icons.category_outlined,
                          size: 14,
                          color: widget.medicine.medicineType == 'Pills' && widget.medicine.currentStock <= 0
                              ? AppColors.coral
                              : widget.medicine.medicineType == 'Pills' && lowStock
                                  ? AppColors.amber
                                  : AppColors.textSubtle,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          widget.medicine.medicineType == 'Pills'
                              ? (widget.medicine.currentStock <= 0
                                  ? 'Out of stock'
                                  : _isPremium 
                                      ? 'Tablets Left : ${widget.medicine.currentStock}'
                                      : 'Stock: Premium Feature')
                              : 'Form: ${widget.medicine.medicineType}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: widget.medicine.medicineType == 'Pills' && widget.medicine.currentStock <= 0
                                ? AppColors.coral
                                : widget.medicine.medicineType == 'Pills' && lowStock
                                    ? AppColors.amber
                                    : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    _MarkTakenButton(
                      onTaken: widget.onTaken,
                      disabled: widget.medicine.medicineType == 'Pills' && widget.medicine.currentStock <= 0,
                      takenToday: _takenTimesToday.length,
                      totalSlots: slots.length,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimeSlot {
  final String label;
  final IconData icon;
  final Color color;
  final String time;
  const _TimeSlot(this.label, this.icon, this.color, this.time);
}

class _TimeSlotChip extends StatelessWidget {
  final _TimeSlot slot;
  final String Function(String) formatTime;
  final bool isTaken;
  const _TimeSlotChip({required this.slot, required this.formatTime, this.isTaken = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: slot.color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: slot.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isTaken ? Icons.check_circle_rounded : slot.icon, 
            size: 13, 
            color: isTaken ? Colors.green : slot.color
          ),
          const SizedBox(width: 5),
          Text(
            '${slot.label}  ${formatTime(slot.time)}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: slot.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkTakenButton extends StatefulWidget {
  final VoidCallback? onTaken;
  final bool disabled;
  final int takenToday;
  final int totalSlots;
  const _MarkTakenButton({required this.onTaken, required this.disabled, required this.takenToday, required this.totalSlots});

  @override
  State<_MarkTakenButton> createState() => _MarkTakenButtonState();
}

class _MarkTakenButtonState extends State<_MarkTakenButton> {
  bool _justTaken = false;

  @override
  Widget build(BuildContext context) {
    if (_justTaken) {
      return ElevatedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
        label: const Text('Taken!', style: TextStyle(color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primary,
          disabledForegroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          minimumSize: const Size(0, 32),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      );
    }
    
    return ElevatedButton(
      onPressed: widget.disabled ? null : () {
        if (widget.takenToday >= widget.totalSlots) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You have already marked all scheduled doses for today as taken!'),
              backgroundColor: AppColors.amber,
              duration: Duration(seconds: 3),
            )
          );
          return;
        }

        if (widget.onTaken != null) {
          widget.onTaken!();
          setState(() => _justTaken = true);
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) setState(() => _justTaken = false);
          });
        }
      },
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        minimumSize: const Size(0, 32),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      child: const Text('Mark Taken'),
    );
  }
}
