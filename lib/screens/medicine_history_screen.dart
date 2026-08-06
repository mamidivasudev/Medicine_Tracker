import 'package:flutter/material.dart';
import '../db/database.dart';
import '../models/medicine.dart';
import '../theme/app_theme.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class MedicineHistoryScreen extends StatefulWidget {
  final Medicine medicine;
  const MedicineHistoryScreen({super.key, required this.medicine});

  @override
  State<MedicineHistoryScreen> createState() => _MedicineHistoryScreenState();
}

class _MedicineHistoryScreenState extends State<MedicineHistoryScreen> {
  Future<List<Map<String, dynamic>>> _loadLogs() async {
    final db = await AppDatabase().database;
    final rows = await db.query(
      'medicine_log',
      where: 'medicine_id = ?',
      whereArgs: [widget.medicine.id],
      orderBy: 'action_time DESC',
    );
    return rows;
  }

  String _formatDateTime(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      final months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      final days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
      final day = days[dt.weekday - 1];
      final month = months[dt.month - 1];
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      final period = dt.hour >= 12 ? 'PM' : 'AM';
      return '$day, ${dt.day} $month ${dt.year}  $h:$m $period';
    } catch (_) {
      return iso;
    }
  }

  bool _didChange = false;

  Future<void> _deleteLog(Map<String, dynamic> log) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Revert Dose?', style: Theme.of(context).textTheme.headlineMedium),
        content: Text(
          'This will remove this log entry and restore 1 pill to your stock.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.coral),
            child: const Text('Revert', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final db = await AppDatabase().database;
    await db.delete('medicine_log', where: 'id = ?', whereArgs: [log['id']]);
    
    if (log['status'] == 'Taken') {
      await db.rawUpdate(
        'UPDATE medicine SET current_stock = current_stock + 1 WHERE id = ?',
        [widget.medicine.id]
      );
    }
    
    if (mounted) {
      setState(() => _didChange = true);
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dose reverted successfully')),
      );
    }
  }

  Future<void> _exportPdf() async {
    final logs = await _loadLogs();
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('Medicine History Report', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.Text('Medicine: ${widget.medicine.medicineName}'),
              pw.Text('Dosage: ${widget.medicine.dosage ?? "N/A"}'),
              pw.Text('Generated on: ${_formatDateTime(DateTime.now().toIso8601String())}'),
              pw.SizedBox(height: 20),
              pw.Table.fromTextArray(
                context: context,
                data: const <List<String>>[
                  <String>['#', 'Status', 'Time'],
                ]..addAll(
                  List.generate(logs.length, (index) {
                    final log = logs[index];
                    return [
                      (logs.length - index).toString(),
                      log['status'].toString(),
                      _formatDateTime(log['action_time'].toString()),
                    ];
                  }),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: '${widget.medicine.medicineName}_history.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _didChange);
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.navyDark,
      appBar: AppBar(
        backgroundColor: AppColors.navyDark,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context, _didChange),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.medicine.medicineName,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              'Dose History',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 11,
                color: AppColors.textSubtle,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.teal),
            tooltip: 'Export PDF',
            onPressed: _exportPdf,
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadLogs(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppColors.teal));
          }
          final logs = snap.data!;
          if (logs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded, size: 64, color: AppColors.textSubtle.withValues(alpha: 0.4)),
                  const SizedBox(height: 16),
                  Text(
                    'No doses logged yet',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.textSubtle),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap "Mark Taken" on the medicine card\nto start tracking doses.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: logs.length,
            itemBuilder: (_, i) {
              final log = logs[i];
              final status = log['status'] as String;
              final isTaken = status == 'Taken';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.cardDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isTaken
                        ? AppColors.teal.withValues(alpha: 0.3)
                        : AppColors.coral.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isTaken
                            ? AppColors.teal.withValues(alpha: 0.12)
                            : AppColors.coral.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isTaken ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        color: isTaken ? AppColors.teal : AppColors.coral,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            status,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: isTaken ? AppColors.teal : AppColors.coral,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatDateTime(log['action_time'] as String),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '#${logs.length - i}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSubtle,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.undo_rounded, size: 20, color: AppColors.coral),
                      tooltip: 'Revert dose',
                      onPressed: () => _deleteLog(log),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ));
  }
}
