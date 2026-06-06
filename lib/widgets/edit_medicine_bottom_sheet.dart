import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/medicine.dart';
import '../models/member.dart';
import '../db/database.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class EditMedicineBottomSheet extends StatefulWidget {
  final Member member;
  final Medicine? medicine;
  final VoidCallback onSave;

  const EditMedicineBottomSheet({
    super.key,
    required this.member,
    this.medicine,
    required this.onSave,
  });

  @override
  State<EditMedicineBottomSheet> createState() =>
      _EditMedicineBottomSheetState();
}

class _EditMedicineBottomSheetState extends State<EditMedicineBottomSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _dosageCtrl;
  late TextEditingController _startCtrl;
  late TextEditingController _endCtrl;
  late TextEditingController _notesCtrl;
  late TextEditingController _stockCtrl;
  late TextEditingController _shopNameCtrl;
  late TextEditingController _shopNumberCtrl;
  late TextEditingController _shopAddressCtrl;

  String _selectedType = 'Pills';
  bool _hasMorning = false;
  bool _hasAfternoon = false;
  bool _hasEvening = false;
  bool _hasNight = false;

  late TextEditingController _morningCtrl;
  late TextEditingController _afternoonCtrl;
  late TextEditingController _eveningCtrl;
  late TextEditingController _nightCtrl;

  bool _isSaving = false;
  bool get _isEditing => widget.medicine != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _dosageCtrl = TextEditingController(text: '1');
    _startCtrl = TextEditingController();
    _endCtrl = TextEditingController();
    _notesCtrl = TextEditingController();
    _stockCtrl = TextEditingController();
    _shopNameCtrl = TextEditingController();
    _shopNumberCtrl = TextEditingController();
    _shopAddressCtrl = TextEditingController();

    _morningCtrl = TextEditingController(text: '08:00');
    _afternoonCtrl = TextEditingController(text: '13:00');
    _eveningCtrl = TextEditingController(text: '20:00');
    _nightCtrl = TextEditingController(text: '22:00');

    _startCtrl.text = DateFormat('dd-MM-yyyy').format(DateTime.now());
    _endCtrl.text = DateFormat('dd-MM-yyyy').format(DateTime.now());

    if (_isEditing) {
      final med = widget.medicine!;
      _selectedType = med.medicineType;
      _nameCtrl.text = med.medicineName;
      _dosageCtrl.text = med.dosage ?? '';
      try {
        _startCtrl.text = DateFormat('dd-MM-yyyy')
            .format(DateFormat('yyyy-MM-dd').parse(med.startDate));
        _endCtrl.text = DateFormat('dd-MM-yyyy')
            .format(DateFormat('yyyy-MM-dd').parse(med.endDate));
      } catch (_) {
        _startCtrl.text = med.startDate;
        _endCtrl.text = med.endDate;
      }
      _notesCtrl.text = med.notes ?? '';
      _stockCtrl.text = med.currentStock.toString();
      _shopNameCtrl.text = med.shopName ?? '';
      _shopNumberCtrl.text = med.shopNumber ?? '';
      _shopAddressCtrl.text = med.shopAddress ?? '';

      final times = med.reminderTime.split(',');
      for (final t in times) {
        final trimmed = t.trim();
        final parts = trimmed.split(':');
        if (parts.isNotEmpty) {
          final h = int.tryParse(parts[0]) ?? 0;
          if (h < 12) {
            _hasMorning = true;
            _morningCtrl.text = trimmed;
          } else if (h < 17) {
            _hasAfternoon = true;
            _afternoonCtrl.text = trimmed;
          } else if (h < 21) {
            _hasEvening = true;
            _eveningCtrl.text = trimmed;
          } else {
            _hasNight = true;
            _nightCtrl.text = trimmed;
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _notesCtrl.dispose();
    _stockCtrl.dispose();
    _shopNameCtrl.dispose();
    _shopNumberCtrl.dispose();
    _shopAddressCtrl.dispose();
    _morningCtrl.dispose();
    _afternoonCtrl.dispose();
    _eveningCtrl.dispose();
    _nightCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveMedicine() async {
    if (_nameCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter medicine name'),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }

    final times = <String>[];
    if (_hasMorning) times.add(_morningCtrl.text.trim());
    if (_hasAfternoon) times.add(_afternoonCtrl.text.trim());
    if (_hasEvening) times.add(_eveningCtrl.text.trim());
    if (_hasNight) times.add(_nightCtrl.text.trim());

    if (times.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one reminder time'),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final db = await AppDatabase().database;
      final medicine = Medicine(
        id: widget.medicine?.id,
        memberId: widget.member.id,
        medicineName: _nameCtrl.text.trim(),
        dosage: _dosageCtrl.text.trim().isEmpty ? null : _dosageCtrl.text.trim(),
        reminderTime: times.join(', '),
        startDate: DateFormat('yyyy-MM-dd')
            .format(DateFormat('dd-MM-yyyy').parse(_startCtrl.text)),
        endDate: DateFormat('yyyy-MM-dd')
            .format(DateFormat('dd-MM-yyyy').parse(_endCtrl.text)),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        currentStock: int.tryParse(_stockCtrl.text) ?? 0,
        shopName:
            _shopNameCtrl.text.trim().isEmpty ? null : _shopNameCtrl.text.trim(),
        shopNumber: _shopNumberCtrl.text.trim().isEmpty
            ? null
            : _shopNumberCtrl.text.trim(),
        shopAddress: _shopAddressCtrl.text.trim().isEmpty
            ? null
            : _shopAddressCtrl.text.trim(),
        medicineType: _selectedType,
      );

      if (_isEditing) {
        await db.update('medicine', medicine.toJson(),
            where: 'id = ?', whereArgs: [medicine.id]);
      } else {
        await db.insert('medicine', medicine.toJson());
      }

      if (mounted) {
        Navigator.pop(context);
        widget.onSave();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditing
                ? '✅ Medicine updated'
                : '✅ Medicine added successfully'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.coral,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteMedicine() async {
    if (!_isEditing) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete Medicine?',
            style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'Are you sure you want to delete ${_nameCtrl.text}?',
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
    if (confirm != true) return;

    try {
      final db = await AppDatabase().database;
      await db.delete('medicine', where: 'id = ?',
          whereArgs: [widget.medicine!.id]);
      if (mounted) {
        Navigator.pop(context);
        widget.onSave();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Medicine deleted'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.coral,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isEditing ? 'Edit Medicine' : 'Add Medicine for ${widget.member.name}',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Medicine Name
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'Medicine Name *',
                hintText: 'e.g., Aspirin',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.medication_rounded),
              ),
            ),
            const SizedBox(height: 12),

            // Dosage & Type
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dosageCtrl,
                    decoration: InputDecoration(
                      labelText: 'Dosage',
                      hintText: '1 tablet',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedType,
                    decoration: InputDecoration(
                      labelText: 'Type',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: ['Pills', 'Liquid', 'Injection', 'Syrup', 'Drops']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedType = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Reminder Times
            Text(
              'Reminder Times *',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            _ReminderCheckboxTile(
              label: 'Morning',
              icon: Icons.wb_sunny_rounded,
              value: _hasMorning,
              onChanged: (v) => setState(() => _hasMorning = v),
              timeCtrl: _morningCtrl,
            ),
            _ReminderCheckboxTile(
              label: 'Afternoon',
              icon: Icons.cloud_rounded,
              value: _hasAfternoon,
              onChanged: (v) => setState(() => _hasAfternoon = v),
              timeCtrl: _afternoonCtrl,
            ),
            _ReminderCheckboxTile(
              label: 'Evening',
              icon: Icons.light_mode_rounded,
              value: _hasEvening,
              onChanged: (v) => setState(() => _hasEvening = v),
              timeCtrl: _eveningCtrl,
            ),
            _ReminderCheckboxTile(
              label: 'Night',
              icon: Icons.dark_mode_rounded,
              value: _hasNight,
              onChanged: (v) => setState(() => _hasNight = v),
              timeCtrl: _nightCtrl,
            ),
            const SizedBox(height: 12),

            // Dates
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _startCtrl,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Start Date',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.calendar_today_rounded),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.today_rounded),
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: DateFormat('dd-MM-yyyy')
                                .parse(_startCtrl.text),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2099),
                          );
                          if (date != null) {
                            _startCtrl.text =
                                DateFormat('dd-MM-yyyy').format(date);
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _endCtrl,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'End Date',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.calendar_today_rounded),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.today_rounded),
                        onPressed: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate:
                                DateFormat('dd-MM-yyyy').parse(_endCtrl.text),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2099),
                          );
                          if (date != null) {
                            _endCtrl.text =
                                DateFormat('dd-MM-yyyy').format(date);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Stock
            TextField(
              controller: _stockCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Current Stock (pills)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.inventory_2_rounded),
              ),
            ),
            const SizedBox(height: 12),

            // Notes
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.note_rounded),
              ),
            ),
            const SizedBox(height: 12),

            // Shop Info
            Text(
              'Shop Information (optional)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _shopNameCtrl,
              decoration: InputDecoration(
                labelText: 'Shop Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _shopNumberCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Shop Phone',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _shopAddressCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Shop Address',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Action Buttons
            Row(
              children: [
                if (_isEditing)
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.coral,
                      ),
                      onPressed: _isSaving ? null : _deleteMedicine,
                      child: const Text(
                        'Delete',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                if (_isEditing) const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.teal,
                    ),
                    onPressed: _isSaving ? null : _saveMedicine,
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _isEditing ? 'Update' : 'Add',
                            style: const TextStyle(color: Colors.white),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderCheckboxTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;
  final TextEditingController timeCtrl;

  const _ReminderCheckboxTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.onChanged,
    required this.timeCtrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.borderLight),
        borderRadius: BorderRadius.circular(12),
        color: value ? AppColors.teal.withValues(alpha: 0.1) : Colors.transparent,
      ),
      child: Row(
        children: [
          Checkbox(
            value: value,
            onChanged: (v) => onChanged(v ?? false),
            fillColor: WidgetStatePropertyAll(
              value ? AppColors.teal : AppColors.borderLight,
            ),
          ),
          Icon(icon, color: AppColors.textPrimary, size: 20),
          const SizedBox(width: 8),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const Spacer(),
          if (value)
            SizedBox(
              width: 80,
              child: TextField(
                controller: timeCtrl,
                readOnly: true,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.access_time_rounded, size: 18),
                    onPressed: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay.fromDateTime(
                          DateFormat('HH:mm').parse(timeCtrl.text),
                        ),
                      );
                      if (time != null) {
                        timeCtrl.text = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                      }
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
