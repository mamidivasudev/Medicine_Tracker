class Medicine {
  int? id;
  int? memberId;
  String medicineName;
  String? dosage;
  String reminderTime; // HH:mm
  String startDate; // yyyy-MM-dd
  String endDate; // yyyy-MM-dd
  String? notes;
  int currentStock;
  String? shopName;
  String? shopNumber;
  String? shopAddress;
  String medicineType;
  String? imagePath;
  String? barcode;

  Medicine({
    this.id,
    this.memberId,
    required this.medicineName,
    this.dosage,
    required this.reminderTime,
    required this.startDate,
    required this.endDate,
    this.notes,
    this.currentStock = 0,
    this.shopName,
    this.shopNumber,
    this.shopAddress,
    this.medicineType = 'Pills',
    this.imagePath,
    this.barcode,
  });

  factory Medicine.fromJson(Map<String, dynamic> j) => Medicine(
        id: j['id'] as int?,
        memberId: j['member_id'] as int?,
        medicineName: j['medicine_name'] as String,
        dosage: j['dosage'] as String?,
        reminderTime: j['reminder_time'] as String,
        startDate: j['start_date'] as String,
        endDate: j['end_date'] as String,
        notes: j['notes'] as String?,
        currentStock: j['current_stock'] as int? ?? 0,
        shopName: j['shop_name'] as String?,
        shopNumber: j['shop_number'] as String?,
        shopAddress: j['shop_address'] as String?,
        medicineType: j['medicine_type'] as String? ?? 'Pills',
        imagePath: j['image_path'] as String?,
        barcode: j['barcode'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'member_id': memberId,
        'medicine_name': medicineName,
        'dosage': dosage,
        'reminder_time': reminderTime,
        'start_date': startDate,
        'end_date': endDate,
        'notes': notes,
        'current_stock': currentStock,
        'shop_name': shopName,
        'shop_number': shopNumber,
        'shop_address': shopAddress,
        'medicine_type': medicineType,
        'image_path': imagePath,
        'barcode': barcode,
      };
}
