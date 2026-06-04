class MedicineLog {
  int? id;
  int medicineId;
  String status; // TAKEN|SKIPPED|SNOOZED
  String actionTime; // ISO 8601

  MedicineLog({this.id, required this.medicineId, required this.status, required this.actionTime});

  factory MedicineLog.fromJson(Map<String, dynamic> j) => MedicineLog(
        id: j['id'] as int?,
        medicineId: j['medicine_id'] as int,
        status: j['status'] as String,
        actionTime: j['action_time'] as String,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'medicine_id': medicineId,
        'status': status,
        'action_time': actionTime,
      };
}
