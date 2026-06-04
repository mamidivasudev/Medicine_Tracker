import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/models.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    String path = join(await getDatabasesPath(), 'family_medicine.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE family_member (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT,
          relation TEXT,
          age INTEGER,
          gender TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE medicine (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          member_id INTEGER,
          medicine_name TEXT,
          dosage TEXT,
          reminder_time TEXT,
          start_date TEXT,
          end_date TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE medicine_log (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medicine_id INTEGER,
          status TEXT,
          action_time TEXT
      )
    ''');
  }

  // Insert Family Member
  Future<int> insertFamilyMember(FamilyMember member) async {
    final db = await database;
    return await db.insert('family_member', member.toMap());
  }

  // Get all Family Members
  Future<List<FamilyMember>> getFamilyMembers() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('family_member');
    return List.generate(maps.length, (i) {
      return FamilyMember.fromMap(maps[i]);
    });
  }

  // Insert Medicine
  Future<int> insertMedicine(Medicine medicine) async {
    final db = await database;
    return await db.insert('medicine', medicine.toMap());
  }

  // Get Medicines for Member
  Future<List<Medicine>> getMedicinesForMember(int memberId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'medicine',
      where: 'member_id = ?',
      whereArgs: [memberId],
    );
    return List.generate(maps.length, (i) {
      return Medicine.fromMap(maps[i]);
    });
  }

  // Insert Medicine Log
  Future<int> insertMedicineLog(MedicineLog log) async {
    final db = await database;
    return await db.insert('medicine_log', log.toMap());
  }
}
