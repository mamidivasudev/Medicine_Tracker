import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

/// Full-screen alarm screen shown via fullScreenIntent when medicine time fires.
class AlarmOverlayScreen extends StatefulWidget {
  const AlarmOverlayScreen({super.key});

  @override
  State<AlarmOverlayScreen> createState() => _AlarmOverlayScreenState();
}

class _AlarmOverlayScreenState extends State<AlarmOverlayScreen>
    with SingleTickerProviderStateMixin {
  // ── medicine data ──────────────────────────────────────────────────────
  String _medicineName = '';
  String _dosage       = '';
  int?   _medicineId;

  // ── live clock ────────────────────────────────────────────────────────
  late String _currentTime;
  Timer?      _clockTimer;

  // ── pill pulse animation ──────────────────────────────────────────────
  late AnimationController _pulseCtrl;
  late Animation<double>   _pulseAnim;

  // ── busy flag (prevent double-tap) ────────────────────────────────────
  bool _actioning = false;

  @override
  void initState() {
    super.initState();

    _currentTime = DateFormat('hh:mm a').format(DateTime.now());

    // Pulse animation on the pill icon
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    // Tick the clock every second
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _currentTime = DateFormat('hh:mm a').format(DateTime.now());
        });
      }
    });

    // Load alarm payload from SharedPreferences (written by alarmCallback)
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('alarm_payload');
      if (raw != null && raw.isNotEmpty) {
        _applyData(raw);
        // Clear the payload immediately so the next launch does not get stuck in the alarm screen
        await prefs.remove('alarm_payload');
      }
    } catch (_) {}
  }

  void _applyData(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _medicineName = (data['medicineName'] as String?) ?? '';
          _dosage       = (data['dosage']       as String?) ?? '';
          _medicineId   = data['medicineId']    as int?;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── actions ────────────────────────────────────────────────────────────

  Future<void> _logAction(String status) async {
    try {
      if (_medicineId == null) return;
      final dbPath = p.join(await getDatabasesPath(), 'mecine_tracker.db');
      final db = await openDatabase(dbPath);
      await db.insert('medicine_log', {
        'medicine_id': _medicineId,
        'status':      status,
        'action_time': DateTime.now().toIso8601String(),
      });
      await db.close();
    } catch (_) {}
  }

  Future<void> _decrementStock() async {
    try {
      if (_medicineId == null) return;
      final dbPath = p.join(await getDatabasesPath(), 'mecine_tracker.db');
      final db = await openDatabase(dbPath);
      await db.rawUpdate(
        "UPDATE medicine SET current_stock = current_stock - 1 WHERE id = ? AND current_stock > 0 AND medicine_type = 'Pills'",
        [_medicineId],
      );
      await db.close();
    } catch (_) {}
  }

  Future<void> _finishOverlay() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.containsKey('gmail_id');
      if (mounted) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacementNamed(isLoggedIn ? '/dashboard' : '/login');
        }
      }
    } catch (_) {
      if (mounted) Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  Future<void> _onTakeNow() async {
    if (_actioning) return;
    setState(() => _actioning = true);
    await _logAction('Taken');
    await _decrementStock(); // Decrement tablet stock count
    await _finishOverlay();
  }

  Future<void> _onSkip() async {
    if (_actioning) return;
    setState(() => _actioning = true);
    await _logAction('Skipped');
    await _finishOverlay();
  }

  // ── build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final name   = _medicineName.isNotEmpty ? _medicineName : 'Medicine';
    final dosage = _dosage.isNotEmpty       ? _dosage       : '1 Pill';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 40),

              // ── Alarm icon row ──────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.alarm_rounded, color: Colors.black.withOpacity(0.8), size: 26),
                  const SizedBox(width: 14),
                  Icon(Icons.volume_up_rounded,
                      color: Colors.black.withOpacity(0.8), size: 24),
                ],
              ),

              const SizedBox(height: 40),

              // ── Medicine name ───────────────────────────────────────
              Text(
                name,
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Text(
                dosage,
                style: const TextStyle(
                  fontSize: 20,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 50),

              // ── Animated pill icon ──────────────────────────────────
              ScaleTransition(
                scale: _pulseAnim,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 140,
                      height: 140,
                      decoration: const BoxDecoration(
                        color: Color(0xFFCCCCCC),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Transform.rotate(
                          angle: -0.7, // Slanted pill icon to match screenshot
                          child: const Icon(
                            Icons.medication_rounded,
                            size: 80,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    // Blue alarm badge
                    Positioned(
                      right: 2,
                      top: 2,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2F80ED),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.alarm,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              // ── Live clock ──────────────────────────────────────────
              Text(
                _currentTime,
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF4F4F4F),
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 24),

              // ── Instruction ─────────────────────────────────────────
              Text(
                'Take ${_parsePillCount(dosage)} pill',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),

              const Spacer(),

              // ── Take now button ─────────────────────────────────────
              _buildTakeNowButton(),

              const SizedBox(height: 14),

              // ── Skipped button ──────────────────────────────────────
              _buildSkipButton(),

              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTakeNowButton() {
    return GestureDetector(
      onTap: _onTakeNow,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        height: 58,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF3B82F6), Color(0xFF6366F1)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF3B82F6).withOpacity(0.38),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Center(
          child: _actioning
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white),
                )
              : const Text(
                  'Take now',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSkipButton() {
    return GestureDetector(
      onTap: _onSkip,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text(
            'Skipped',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF718096),
            ),
          ),
        ),
      ),
    );
  }

  /// Extract a pill count number from dosage string, e.g. "2 Tablets" → "2"
  String _parsePillCount(String dosage) {
    final match = RegExp(r'(\d+)').firstMatch(dosage);
    return match?.group(1) ?? '1';
  }
}
