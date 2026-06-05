import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:intl/intl.dart';
import '../models/medicine.dart';
import '../db/database.dart';
import 'dart:convert';

class AlarmOverlayScreen extends StatefulWidget {
  const AlarmOverlayScreen({super.key});

  @override
  State<AlarmOverlayScreen> createState() => _AlarmOverlayScreenState();
}

class _AlarmOverlayScreenState extends State<AlarmOverlayScreen> {
  String? medicineName;
  String? dosage;
  int? medicineId;
  String currentTime = DateFormat('hh:mm a').format(DateTime.now());

  @override
  void initState() {
    super.initState();
    // In a real scenario, you can pass data via FlutterOverlayWindow.shareData
    // We will parse the medicine details when the overlay starts
    FlutterOverlayWindow.overlayListener.listen((event) {
      if (event != null && event is String) {
        try {
          final data = jsonDecode(event);
          setState(() {
            medicineName = data['medicineName'];
            dosage = data['dosage'];
            medicineId = data['medicineId'];
          });
        } catch (e) {
          debugPrint('Error decoding overlay data: $e');
        }
      }
    });
  }

  void _closeOverlay() {
    FlutterOverlayWindow.closeOverlay();
  }

  void _takePill() async {
    // Record the pill as taken if we want to save it to DB
    if (medicineId != null) {
      // Implement DB logic here if necessary
      // For now we just close
    }
    _closeOverlay();
  }

  void _skipPill() {
    _closeOverlay();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Text(
                medicineName ?? 'Medicine',
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                dosage ?? '1 Pill',
                style: const TextStyle(
                  fontSize: 20,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 48),
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.medication,
                  size: 80,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 48),
              Text(
                currentTime,
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Time to take your pill',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: _takePill,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Take now',
                  style: TextStyle(fontSize: 18, color: Colors.white),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: _skipPill,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.grey[200],
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Skipped',
                  style: TextStyle(fontSize: 18, color: Colors.black54),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
