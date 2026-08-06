import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../db/database.dart';
import '../models/medicine.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class AddMedicineScreen extends StatefulWidget {
  final int memberId;
  final Medicine? medicineToEdit;

  const AddMedicineScreen({super.key, required this.memberId, this.medicineToEdit});

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _dosageCtrl = TextEditingController(text: '1');
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _shopNameCtrl = TextEditingController();
  final _shopNumberCtrl = TextEditingController();
  final _shopAddressCtrl = TextEditingController();
  String _selectedType = 'Pills';
  String? _imagePath;
  String? _barcode;

  bool _hasMorning = false;
  bool _hasAfternoon = false;
  bool _hasEvening = false;
  bool _hasNight = false;

  final _morningCtrl = TextEditingController(text: '08:00');
  final _afternoonCtrl = TextEditingController(text: '13:00');
  final _eveningCtrl = TextEditingController(text: '20:00');
  final _nightCtrl = TextEditingController(text: '22:00');

  bool _isSaving = false;
  bool get _isEditing => widget.medicineToEdit != null;

  late Timer _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    NotificationService().requestPermissions();

    if (!_isEditing) {
      _startCtrl.text = DateFormat('dd-MM-yyyy').format(DateTime.now());
      _endCtrl.text = DateFormat('dd-MM-yyyy').format(DateTime.now());
    }

    if (_isEditing) {
      final med = widget.medicineToEdit!;
      _selectedType = med.medicineType;
      _nameCtrl.text = med.medicineName;
      _dosageCtrl.text = med.dosage ?? '';
      try {
        _startCtrl.text = DateFormat('dd-MM-yyyy').format(DateFormat('yyyy-MM-dd').parse(med.startDate));
        _endCtrl.text = DateFormat('dd-MM-yyyy').format(DateFormat('yyyy-MM-dd').parse(med.endDate));
      } catch (_) {
        _startCtrl.text = med.startDate;
        _endCtrl.text = med.endDate;
      }
      _notesCtrl.text = med.notes ?? '';
      _stockCtrl.text = med.currentStock.toString();
      _shopNameCtrl.text = med.shopName ?? '';
      _shopNumberCtrl.text = med.shopNumber ?? '';
      _shopAddressCtrl.text = med.shopAddress ?? '';
      _imagePath = med.imagePath;
      _barcode = med.barcode;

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
    _clockTimer.cancel();
    super.dispose();
  }

  Future<void> _selectDate(TextEditingController ctrl) async {
    DateTime initialDate = DateTime.now();
    try {
      initialDate = DateFormat('dd-MM-yyyy').parse(ctrl.text);
    } catch (_) {}

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            surface: AppColors.bgSurface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        ctrl.text = DateFormat('dd-MM-yyyy').format(picked);
      });
      if (ctrl == _startCtrl) {
        _updateEndDateBasedOnStock();
      }
    }
  }

  Future<void> _selectTime(TextEditingController ctrl) async {
    final parts = ctrl.text.split(':');
    final initialH = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final initialM = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialH, minute: initialM),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            surface: AppColors.bgSurface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        ctrl.text =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _save({bool addAnother = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final times = <String>[];
    if (_hasMorning) times.add(_morningCtrl.text);
    if (_hasAfternoon) times.add(_afternoonCtrl.text);
    if (_hasEvening) times.add(_eveningCtrl.text);
    if (_hasNight) times.add(_nightCtrl.text);

    if (times.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one reminder time'),
          backgroundColor: AppColors.coral,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      String dbStartDate = _startCtrl.text;
      String dbEndDate = _endCtrl.text;
      try {
        dbStartDate = DateFormat('yyyy-MM-dd').format(DateFormat('dd-MM-yyyy').parse(_startCtrl.text));
        dbEndDate = DateFormat('yyyy-MM-dd').format(DateFormat('dd-MM-yyyy').parse(_endCtrl.text));
      } catch (_) {}

      final med = Medicine(
        id: widget.medicineToEdit?.id,
        memberId: widget.memberId,
        medicineName: _nameCtrl.text.trim(),
        dosage: _dosageCtrl.text.trim(),
        reminderTime: times.join(','),
        startDate: dbStartDate,
        endDate: dbEndDate,
        notes: _notesCtrl.text.trim(),
        currentStock: _selectedType == 'Pills' ? (int.tryParse(_stockCtrl.text.trim()) ?? 0) : 0,
        shopName: _shopNameCtrl.text.trim().isEmpty ? null : _shopNameCtrl.text.trim(),
        shopNumber: _shopNumberCtrl.text.trim().isEmpty ? null : _shopNumberCtrl.text.trim(),
        shopAddress: _shopAddressCtrl.text.trim().isEmpty ? null : _shopAddressCtrl.text.trim(),
        medicineType: _selectedType,
        imagePath: _imagePath,
        barcode: _barcode,
      );

      final db = await AppDatabase().database;
      if (!_isEditing) {
        final id = await db.insert('medicine', med.toJson());
        med.id = id;
      } else {
        await db.update('medicine', med.toJson(), where: 'id = ?', whereArgs: [widget.medicineToEdit!.id]);
      }

      try {
        await NotificationService().scheduleDailyMedicineNotification(med);
      } catch (_) {
        // Notification scheduling failure should not block saving
      }
      if (addAnother) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${med.medicineName} saved successfully!'),
              backgroundColor: AppColors.teal,
            ),
          );
          _nameCtrl.clear();
          _dosageCtrl.clear();
          _notesCtrl.clear();
          _stockCtrl.clear();
          _shopNameCtrl.clear();
          _shopNumberCtrl.clear();
          _shopAddressCtrl.clear();
          _imagePath = null;
          _barcode = null;
          // Let the user know they can now add the next one.
          FocusScope.of(context).unfocus();
        }
      } else {
        if (mounted) Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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

  String _getOrdinal(int number) {
    if (number >= 11 && number <= 13) return 'th';
    switch (number % 10) {
      case 1: return 'st';
      case 2: return 'nd';
      case 3: return 'rd';
      default: return 'th';
    }
  }

  void _updateEndDateBasedOnStock() {
    if (_selectedType != 'Pills') return;
    if (_stockCtrl.text.isEmpty || _startCtrl.text.isEmpty) return;
    final stock = int.tryParse(_stockCtrl.text) ?? 0;
    if (stock <= 0) return;

    int timesPerDay = 0;
    if (_hasMorning) timesPerDay++;
    if (_hasAfternoon) timesPerDay++;
    if (_hasEvening) timesPerDay++;
    if (_hasNight) timesPerDay++;
    if (timesPerDay == 0) timesPerDay = 1;

    int dosagePerTime = 1;
    final dosageStr = _dosageCtrl.text.trim();
    final d = double.tryParse(dosageStr.split(' ')[0]);
    if (d != null && d > 0) {
      dosagePerTime = d.ceil();
    }

    final pillsPerDay = timesPerDay * dosagePerTime;
    final daysDuration = (stock / pillsPerDay).ceil();

    try {
      final start = DateFormat('dd-MM-yyyy').parse(_startCtrl.text);
      final end = start.add(Duration(days: daysDuration > 0 ? daysDuration - 1 : 0));
      setState(() {
        _endCtrl.text = DateFormat('dd-MM-yyyy').format(end);
      });
    } catch (_) {}
  }

  int get _daysCount {
    try {
      if (_startCtrl.text.isEmpty || _endCtrl.text.isEmpty) return 0;
      final start = DateFormat('dd-MM-yyyy').parse(_startCtrl.text);
      final end = DateFormat('dd-MM-yyyy').parse(_endCtrl.text);
      final diff = end.difference(start).inDays;
      return diff >= 0 ? diff + 1 : 0;
    } catch (_) {
      return 0;
    }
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
        title: Text(
          _isEditing ? 'Edit Medicine' : 'Add Medicine',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
          children: [
            // Date & Time Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF00B894), Color(0xFF0984E3)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.access_time_rounded, color: Colors.white70, size: 18),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_now.day}${_getOrdinal(_now.day)} ${DateFormat('MMMM yyyy').format(_now)} | ${DateFormat('EEE').format(_now)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        DateFormat('hh:mm:ss a').format(_now),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Medicine info section
            _SectionCard(
              title: 'Medicine Info',
              icon: Icons.medication_liquid_rounded,
              initiallyExpanded: true,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Medicine Name *',
                    hintText: 'e.g. Aspirin',
                    prefixIcon: Icon(Icons.medical_information_outlined),
                  ),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Medicine name is required';
                    return null;
                  },
                ),
                 DropdownButtonFormField<String>(
                  value: _selectedType,
                  dropdownColor: AppColors.bgSurface,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Medicine Form *',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: ['Pills', 'Syrup', 'Ointment', 'Tonic', 'Injection', 'Other']
                      .map((type) => DropdownMenuItem(
                            value: type,
                            child: Text(type, style: const TextStyle(color: AppColors.textOnDark)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _selectedType = v;
                        _updateEndDateBasedOnStock();
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _dosageCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Dosage',
                    hintText: 'e.g. 1 tablet, 5ml',
                    prefixIcon: Icon(Icons.scale_outlined),
                  ),
                  textInputAction: TextInputAction.next,
                  onChanged: (v) => _updateEndDateBasedOnStock(),
                ),
                if (_selectedType == 'Pills') ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _stockCtrl,
                    style: const TextStyle(color: AppColors.textOnDark),
                    decoration: const InputDecoration(
                      labelText: 'Total Stock (Pills/Units)',
                      hintText: 'e.g. 30',
                      prefixIcon: Icon(Icons.inventory_2_outlined),
                    ),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    onChanged: (v) => _updateEndDateBasedOnStock(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            // Media Section
            _SectionCard(
              title: 'Media & Barcode',
              icon: Icons.camera_alt_rounded,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final picker = ImagePicker();
                          final xfile = await picker.pickImage(source: ImageSource.camera);
                          if (xfile != null) {
                            setState(() => _imagePath = xfile.path);
                          }
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text('Take Photo'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primarySurface,
                          foregroundColor: AppColors.primary,
                          elevation: 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final res = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
                          );
                          if (res != null) {
                            setState(() => _barcode = res);
                          }
                        },
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: const Text('Scan Barcode'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primarySurface,
                          foregroundColor: AppColors.primary,
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_imagePath != null || _barcode != null) ...[
                  const SizedBox(height: 12),
                  if (_imagePath != null)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(_imagePath!),
                            height: 120,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          right: 8,
                          top: 8,
                          child: InkWell(
                            onTap: () => setState(() => _imagePath = null),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close, size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (_imagePath != null && _barcode != null) const SizedBox(height: 8),
                  if (_barcode != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.teal.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.qr_code_rounded, size: 16, color: AppColors.teal),
                          const SizedBox(width: 8),
                          Expanded(child: Text('Barcode: $_barcode', style: const TextStyle(color: AppColors.teal, fontSize: 13))),
                          InkWell(
                            onTap: () => setState(() => _barcode = null),
                            child: const Icon(Icons.close, size: 16, color: AppColors.teal),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            // Reminder times section
            _SectionCard(
              title: 'Reminder Times',
              icon: Icons.alarm_rounded,
              children: [
                Text(
                  'Select one or more times per day',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 12),
                _TimeSlotTile(
                  icon: Icons.wb_sunny_rounded,
                  color: AppColors.amber,
                  label: 'Morning',
                  isEnabled: _hasMorning,
                  timeText: _formatTime(_morningCtrl.text),
                  onToggle: (v) {
                    setState(() => _hasMorning = v);
                    _updateEndDateBasedOnStock();
                  },
                  onTimeTap: () => _selectTime(_morningCtrl),
                ),
                const SizedBox(height: 8),
                _TimeSlotTile(
                  icon: Icons.wb_cloudy_rounded,
                  color: AppColors.coral,
                  label: 'Afternoon',
                  isEnabled: _hasAfternoon,
                  timeText: _formatTime(_afternoonCtrl.text),
                  onToggle: (v) {
                    setState(() => _hasAfternoon = v);
                    _updateEndDateBasedOnStock();
                  },
                  onTimeTap: () => _selectTime(_afternoonCtrl),
                ),
                const SizedBox(height: 8),
                _TimeSlotTile(
                  icon: Icons.nights_stay_rounded,
                  color: AppColors.lavender,
                  label: 'Evening',
                  isEnabled: _hasEvening,
                  timeText: _formatTime(_eveningCtrl.text),
                  onToggle: (v) {
                    setState(() => _hasEvening = v);
                    _updateEndDateBasedOnStock();
                  },
                  onTimeTap: () => _selectTime(_eveningCtrl),
                ),
                const SizedBox(height: 8),
                _TimeSlotTile(
                  icon: Icons.dark_mode_rounded,
                  color: const Color(0xFF607D8B),
                  label: 'Night',
                  isEnabled: _hasNight,
                  timeText: _formatTime(_nightCtrl.text),
                  onToggle: (v) {
                    setState(() => _hasNight = v);
                    _updateEndDateBasedOnStock();
                  },
                  onTimeTap: () => _selectTime(_nightCtrl),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Date range section
            _SectionCard(
              title: 'Date Range',
              icon: Icons.date_range_rounded,
              trailingSubtitle: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.teal.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _selectedType == 'Pills'
                      ? '$_daysCount Days | ${_stockCtrl.text.isEmpty ? "0" : _stockCtrl.text} tablets'
                      : '$_daysCount Days',
                  style: const TextStyle(color: AppColors.teal, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              children: [
                TextFormField(
                  controller: _startCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Start Date *',
                    hintText: 'Tap to select',
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                    suffixIcon: Icon(Icons.edit_calendar_rounded),
                  ),
                  readOnly: true,
                  onTap: () => _selectDate(_startCtrl),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Start date is required';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _endCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'End Date *',
                    hintText: 'Tap to select',
                    prefixIcon: Icon(Icons.event_rounded),
                    suffixIcon: Icon(Icons.edit_calendar_rounded),
                  ),
                  readOnly: true,
                  onTap: () => _selectDate(_endCtrl),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'End date is required';
                    return null;
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Notes section
            _SectionCard(
              title: 'Notes',
              icon: Icons.notes_rounded,
              children: [
                TextFormField(
                  controller: _notesCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'e.g. Take after meals, with water',
                    prefixIcon: Icon(Icons.sticky_note_2_outlined),
                  ),
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  maxLength: 200,
                  buildCounter: (_, {required currentLength, required isFocused, maxLength}) {
                    return Text(
                      '$currentLength/$maxLength',
                      style: const TextStyle(fontSize: 10, color: AppColors.textSubtle),
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 16),
            
            // Medical Shop section
            _SectionCard(
              title: 'Medical Shop Details (Optional)',
              icon: Icons.storefront_rounded,
              children: [
                TextFormField(
                  controller: _shopNameCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Shop Name',
                    hintText: 'e.g. Sai Medical',
                    prefixIcon: Icon(Icons.local_pharmacy_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _shopNumberCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact Number',
                    hintText: 'Include country code (e.g. +91...)',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _shopAddressCtrl,
                  style: const TextStyle(color: AppColors.textOnDark),
                  decoration: const InputDecoration(
                    labelText: 'Shop Address',
                    hintText: 'e.g. Near bus stop',
                    prefixIcon: Icon(Icons.location_on_rounded),
                  ),
                  maxLines: 2,
                ),
              ],
            ),

            const SizedBox(height: 28),

            // Save button
            if (_isEditing)
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isSaving
                      ? null
                      : () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: Text('Update Medicine', style: Theme.of(context).textTheme.headlineMedium),
                              content: Text('Do you want to update this medicine?', style: Theme.of(context).textTheme.bodyLarge),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.teal),
                                  child: const Text('Update'),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true) _save();
                        },
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_rounded, size: 20),
                            SizedBox(width: 8),
                            Text('Save Changes'),
                          ],
                        ),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton(
                        onPressed: _isSaving ? null : () => _save(addAnother: true),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.teal),
                        ),
                        child: const Text(
                          'Add Another', 
                          style: TextStyle(color: AppColors.teal, fontSize: 13, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : () => _save(),
                        child: _isSaving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Text('Save', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      ),
    );
  }
}

// ──────────────────────────────────────────────
// Helper Widgets
// ──────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool initiallyExpanded;
  final Widget? trailingSubtitle;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
    this.initiallyExpanded = false,
    this.trailingSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primarySurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    if (trailingSubtitle != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: trailingSubtitle!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.borderLight),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _TimeSlotTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final bool isEnabled;
  final String timeText;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTimeTap;

  const _TimeSlotTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.isEnabled,
    required this.timeText,
    required this.onToggle,
    required this.onTimeTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isEnabled ? color.withOpacity(0.05) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isEnabled ? color.withOpacity(0.2) : AppColors.borderLight,
        ),
      ),
      child: ListTile(
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(icon, size: 20, color: isEnabled ? color : AppColors.textSubtle),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isEnabled ? AppColors.textOnDark : AppColors.textSubtle,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isEnabled)
              TextButton.icon(
                onPressed: onTimeTap,
                style: TextButton.styleFrom(
                  foregroundColor: color,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.access_time_rounded, size: 16),
                label: Text(timeText, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: isEnabled,
              onChanged: onToggle,
  }
}

class BarcodeScannerScreen extends StatelessWidget {
  const BarcodeScannerScreen({super.key});
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Barcode')),
      body: MobileScanner(
        onDetect: (capture) {
          final List<Barcode> barcodes = capture.barcodes;
          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
            Navigator.pop(context, barcodes.first.rawValue);
          }
        },
      ),
    );
  }
}
