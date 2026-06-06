import 'package:flutter/material.dart';
import '../db/database.dart';
import '../models/member.dart';
import '../theme/app_theme.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  Future<List<Map<String, dynamic>>> _loadReport() async {
    final db = await AppDatabase().database;
    final members = await db.query('family_member', orderBy: 'id ASC');
    final List<Map<String, dynamic>> report = [];

    for (final m in members) {
      final memberId = m['id'] as int;
      final medicines = await db.query('medicine',
          where: 'member_id = ?', whereArgs: [memberId]);

      int totalStock = 0;
      int taken = 0;
      int missed = 0;
      final List<Map<String, dynamic>> medDetails = [];

      for (final med in medicines) {
        final medId = med['id'] as int;
        final stock = med['current_stock'] as int? ?? 0;
        totalStock += stock;

        final logs = await db.query('medicine_log',
            where: 'medicine_id = ?', whereArgs: [medId]);
        int t = 0, s = 0;
        for (final log in logs) {
          final status = (log['status'] as String?)?.toLowerCase();
          if (status == 'taken') t++;
          if (status == 'missed') s++;
        }
        taken += t;
        missed += s;

        medDetails.add({
          'name': med['medicine_name'],
          'dosage': med['dosage'] ?? '',
          'stock': stock,
          'taken': t,
          'missed': s,
        });
      }

      report.add({
        'member': Member.fromJson(m),
        'total_medicines': medicines.length,
        'total_stock': totalStock,
        'taken': taken,
        'missed': missed,
        'medicines': medDetails,
      });
    }
    return report;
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
        title: const Row(
          children: [
            Icon(Icons.analytics_rounded, color: AppColors.primary, size: 20),
            SizedBox(width: 8),
            Text('Health Report'),
          ],
        ),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _loadReport(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          final report = snap.data!;
          if (report.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.analytics_outlined,
                      size: 64, color: AppColors.textSubtle),
                  const SizedBox(height: 16),
                  Text('No data yet',
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text('Add family members & medicines to see the report.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center),
                ],
              ),
            );
          }

          // Overall totals
          int allTaken = 0, allMissed = 0, allStock = 0, allMeds = 0;
          for (final r in report) {
            allTaken += r['taken'] as int;
            allMissed += r['missed'] as int;
            allStock += r['total_stock'] as int;
            allMeds += r['total_medicines'] as int;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // --- Overall summary card removed per user request ---

              Text('Per Member Report',
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),

              // --- Per-member cards ---
              ...report.map((r) {
                final member = r['member'] as Member;
                final meds = r['medicines'] as List<Map<String, dynamic>>;
                final taken = r['taken'] as int;
                final missed = r['missed'] as int;
                final stock = r['total_stock'] as int;
                final total = taken + missed;
                final takenPct = total == 0 ? 0.0 : taken / total;

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.bgSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderLight),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      leading: CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primarySurface,
                        child: Text(
                          member.name.isNotEmpty
                              ? member.name[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 16),
                        ),
                      ),
                      title: Text(member.relation,
                          style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
                      subtitle: Text(member.name,
                          style: const TextStyle(
                              color: AppColors.textSubtle, fontSize: 12)),
                      children: [
                        // Stats row removed per user request
                        // Adherence bar
                        Row(
                          children: [
                            const Text('Adherence',
                                style: TextStyle(
                                    color: AppColors.textSubtle, fontSize: 11)),
                            const Spacer(),
                            Text('${(takenPct * 100).toStringAsFixed(0)}%',
                                style: TextStyle(
                                    color: takenPct >= 0.8
                                        ? const Color(0xFF69F0AE)
                                        : takenPct >= 0.5
                                            ? AppColors.amber
                                            : AppColors.coral,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: takenPct,
                            minHeight: 8,
                            backgroundColor: AppColors.borderLight,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              takenPct >= 0.8
                                  ? const Color(0xFF69F0AE)
                                  : takenPct >= 0.5
                                      ? AppColors.amber
                                      : AppColors.coral,
                            ),
                          ),
                        ),
                        if (meds.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Medicine Breakdown',
                                  style: TextStyle(
                                      color: AppColors.textSubtle, fontSize: 11)),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Spacer(),
                                  _MedTag('✓ Taken', const Color(0xFF69F0AE), width: 55),
                                  const SizedBox(width: 6),
                                  _MedTag('✗ Missed', AppColors.coral, width: 55),
                                  const SizedBox(width: 6),
                                  _MedTag('📦 Added', AppColors.amber, width: 55),
                                  const SizedBox(width: 6),
                                  _MedTag('💊 Left', Colors.blueAccent, width: 55),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ...meds.map((med) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    const Icon(Icons.medication_liquid_rounded,
                                        size: 14, color: AppColors.teal),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        med['name'] as String,
                                        style: const TextStyle(
                                            color: AppColors.textPrimary, fontSize: 13),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    _MedTag('✓ ${med['taken']}',
                                        const Color(0xFF69F0AE), width: 55),
                                    const SizedBox(width: 6),
                                    _MedTag('✗ ${med['missed']}',
                                        AppColors.coral, width: 55),
                                    const SizedBox(width: 6),
                                    _MedTag('📦 ${(med['stock'] as int) + (med['taken'] as int)}',
                                        AppColors.amber, width: 55),
                                    const SizedBox(width: 6),
                                    _MedTag('💊 ${med['stock']}',
                                        Colors.blueAccent, width: 55),
                                  ],
                                ),
                              )),
                        ],
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _SummaryTile(
      {required this.icon,
      required this.label,
      required this.value,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 18, fontWeight: FontWeight.w800)),
          Text(label,
              style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style:
                    const TextStyle(color: AppColors.textSubtle, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

Widget _MedTag(String text, Color color, {double? width}) {
  return Container(
    width: width,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(text,
        maxLines: 1,
        overflow: TextOverflow.visible,
        style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w600)),
  );
}
