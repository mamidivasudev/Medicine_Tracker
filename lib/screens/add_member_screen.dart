import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db/database.dart';
import '../models/member.dart';
import '../theme/app_theme.dart';

class AddMemberScreen extends StatefulWidget {
  final Member? memberToEdit;

  const AddMemberScreen({super.key, this.memberToEdit});

  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  String _relation = 'Self';
  String _gender = 'Male';
  bool _isSaving = false;

  static const List<String> _relations = [
    'Self', 'Father', 'Mother', 'Son', 'Daughter',
    'Wife', 'Husband', 'Grandfather', 'Grandmother', 'Other'
  ];

  static const List<String> _genders = ['Male', 'Female', 'Other'];

  bool get _isEditing => widget.memberToEdit != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      _nameCtrl.text = widget.memberToEdit!.name;
      _ageCtrl.text = widget.memberToEdit!.age?.toString() ?? '';
      _relation = widget.memberToEdit!.relation;
      _gender = widget.memberToEdit!.gender ?? 'Male';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final name = _nameCtrl.text.trim();
      final age = int.tryParse(_ageCtrl.text.trim());
      final db = await AppDatabase().database;

      if (!_isEditing) {
        await db.insert('family_member', {
          'name': name,
          'relation': _relation,
          'age': age,
          'gender': _gender,
        });
      } else {
        await db.update(
          'family_member',
          {'name': name, 'relation': _relation, 'age': age, 'gender': _gender},
          where: 'id = ?',
          whereArgs: [widget.memberToEdit!.id],
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navyDark,
      appBar: AppBar(
        backgroundColor: AppColors.navyDark,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _isEditing ? 'Edit Member' : 'Add Member',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // Avatar preview
            Center(
              child: Container(
                width: 80,
                height: 80,
                margin: const EdgeInsets.only(bottom: 28),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.teal.withOpacity(0.15),
                  border: Border.all(color: AppColors.teal.withOpacity(0.5), width: 2),
                ),
                child: Center(
                  child: _nameCtrl.text.isEmpty
                      ? const Icon(Icons.person_rounded, size: 36, color: AppColors.teal)
                      : Text(
                          _nameCtrl.text.trim().isNotEmpty
                              ? _nameCtrl.text.trim()[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: AppColors.teal,
                          ),
                        ),
                ),
              ),
            ),

            // Name field
            _SectionLabel(label: 'Full Name'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameCtrl,
              autofocus: !_isEditing,
              style: const TextStyle(color: AppColors.textOnDark),
              decoration: const InputDecoration(
                hintText: 'e.g. John Doe',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => setState(() {}),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Name is required';
                if (v.trim().length < 2) return 'Name must be at least 2 characters';
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Age field
            _SectionLabel(label: 'Age'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _ageCtrl,
              style: const TextStyle(color: AppColors.textOnDark),
              decoration: const InputDecoration(
                hintText: 'e.g. 45',
                prefixIcon: Icon(Icons.cake_outlined),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textInputAction: TextInputAction.done,
              validator: (v) {
                if (v != null && v.isNotEmpty) {
                  final age = int.tryParse(v);
                  if (age == null || age < 1 || age > 120) return 'Enter a valid age (1–120)';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),

            // Relation dropdown
            _SectionLabel(label: 'Relation'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: AppColors.navyLight.withOpacity(0.6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.navyLight),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _relation,
                  isExpanded: true,
                  dropdownColor: AppColors.navyMid,
                  style: const TextStyle(color: AppColors.textOnDark, fontFamily: 'Poppins'),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSubtle),
                  items: _relations.map((r) => DropdownMenuItem(
                    value: r,
                    child: Text(r),
                  )).toList(),
                  onChanged: (v) {
                    setState(() {
                      _relation = v!;
                      const maleRelations = ['Father', 'Son', 'Husband', 'Grandfather'];
                      const femaleRelations = ['Mother', 'Daughter', 'Wife', 'Grandmother'];
                      // 'Self' and 'Other' are excluded — gender stays as-is
                      if (maleRelations.contains(v)) {
                        _gender = 'Male';
                      } else if (femaleRelations.contains(v)) {
                        _gender = 'Female';
                      }
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Gender toggle
            _SectionLabel(label: 'Gender'),
            const SizedBox(height: 8),
            Row(
              children: _genders.map((g) {
                final isSelected = _gender == g;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _gender = g),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: EdgeInsets.only(right: g != _genders.last ? 8 : 0),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.teal.withOpacity(0.2)
                            : AppColors.navyLight.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? AppColors.teal : AppColors.navyLight,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        g,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? AppColors.teal : AppColors.textSubtle,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 36),

            // Save button
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        if (_isEditing) {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              backgroundColor: AppColors.navyMid,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              title: Text('Update Member', style: Theme.of(context).textTheme.headlineMedium),
                              content: Text('Do you want to update this member?', style: Theme.of(context).textTheme.bodyLarge),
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
                          if (confirm != true) return;
                        }
                        _save();
                      },
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_isEditing ? Icons.check_rounded : Icons.person_add_rounded, size: 20),
                          const SizedBox(width: 8),
                          Text(_isEditing ? 'Save Changes' : 'Add Member'),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: AppColors.textSubtle,
      ),
    );
  }
}
