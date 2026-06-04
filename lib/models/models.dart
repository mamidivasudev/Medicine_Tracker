class FamilyMember {
  final int? id;
  final String name;
  final String relation;
  final int age;
  final String gender;

  FamilyMember({
    this.id,
    required this.name,
    required this.relation,
    required this.age,
    required this.gender,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'relation': relation,
      'age': age,
      'gender': gender,
    };
  }

  factory FamilyMember.fromMap(Map<String, dynamic> map) {
    return FamilyMember(
      id: map['id'],
      name: map['name'],
      relation: map['relation'],
      age: map['age'],
      gender: map['gender'],
    );
  }
}

class Medicine {
  final int? id;
  final int memberId;
  final String medicineName;
  final String dosage;
  final String reminderTime;
  final String startDate;
  final String endDate;
  final int currentStock;

  Medicine({
    this.id,
    required this.memberId,
    required this.medicineName,
    required this.dosage,
    required this.reminderTime,
    required this.startDate,
    required this.endDate,
    this.currentStock = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'member_id': memberId,
      'medicine_name': medicineName,
      'dosage': dosage,
      'reminder_time': reminderTime,
      'start_date': startDate,
      'end_date': endDate,
      'current_stock': currentStock,
    };
  }

  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'],
      memberId: map['member_id'],
      medicineName: map['medicine_name'],
      dosage: map['dosage'],
      reminderTime: map['reminder_time'],
      startDate: map['start_date'],
      endDate: map['end_date'],
      currentStock: map['current_stock'] ?? 0,
    );
  }
}

class MedicineLog {
  final int? id;
  final int medicineId;
  final String status;
  final String actionTime;

  MedicineLog({
    this.id,
    required this.medicineId,
    required this.status,
    required this.actionTime,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'medicine_id': medicineId,
      'status': status,
      'action_time': actionTime,
    };
  }

  factory MedicineLog.fromMap(Map<String, dynamic> map) {
    return MedicineLog(
      id: map['id'],
      medicineId: map['medicine_id'],
      status: map['status'],
      actionTime: map['action_time'],
    );
  }
}
