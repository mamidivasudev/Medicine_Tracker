import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static final AppDatabase _instance = AppDatabase._internal();
  factory AppDatabase() => _instance;
  AppDatabase._internal();

  static Database? _db;

  static Future<void> closeDatabase() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'mecine_tracker.db');

    return await openDatabase(
      path,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  FutureOr<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE medicine ADD COLUMN current_stock INTEGER DEFAULT 0;');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE medicine ADD COLUMN shop_name TEXT;');
      await db.execute('ALTER TABLE medicine ADD COLUMN shop_number TEXT;');
      await db.execute('ALTER TABLE medicine ADD COLUMN shop_address TEXT;');
    }
    if (oldVersion < 4) {
      await db.execute("ALTER TABLE medicine ADD COLUMN medicine_type TEXT DEFAULT 'Pills';");
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE medicine ADD COLUMN image_path TEXT;');
      await db.execute('ALTER TABLE medicine ADD COLUMN barcode TEXT;');
      await db.execute('''
        CREATE TABLE appointment (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          doctor_name TEXT,
          appointment_time TEXT,
          notes TEXT
        );
      ''');
    }
  }

  FutureOr<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE family_member (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        relation TEXT,
        age INTEGER,
        gender TEXT
      );
    ''');

    await db.execute('''
      CREATE TABLE medicine (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        member_id INTEGER,
        medicine_name TEXT,
        dosage TEXT,
        reminder_time TEXT,
        start_date TEXT,
        end_date TEXT,
        notes TEXT,
        current_stock INTEGER DEFAULT 0,
        shop_name TEXT,
        shop_number TEXT,
        shop_address TEXT,
        medicine_type TEXT DEFAULT 'Pills',
        image_path TEXT,
        barcode TEXT
      );
    ''');

    await db.execute('''
      CREATE TABLE appointment (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        doctor_name TEXT,
        appointment_time TEXT,
        notes TEXT
      );
    ''');

    await db.execute('''
      CREATE TABLE medicine_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER,
        status TEXT,
        action_time TEXT
      );
    ''');

    await db.execute('''
      CREATE TABLE app_meta (
        key TEXT PRIMARY KEY,
        value TEXT
      );
    ''');
  }

  Future<void> syncMissedDoses() async {
    final db = await database;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Get last sync date from meta
    final meta = await db.query('app_meta', where: 'key = ?', whereArgs: ['last_sync_date']);
    DateTime lastSyncDate;
    if (meta.isNotEmpty) {
      lastSyncDate = DateTime.parse(meta.first['value'] as String);
    } else {
      // Default to yesterday if first time running to avoid massive retroactive logs
      lastSyncDate = today.subtract(const Duration(days: 1));
    }

    // Iterate through each day from lastSyncDate up to yesterday (not including today)
    for (var date = lastSyncDate; date.isBefore(today); date = date.add(const Duration(days: 1))) {
      final dateStr = date.toIso8601String();
      final endOfDayStr = date.add(const Duration(hours: 23, minutes: 59, seconds: 59)).toIso8601String();
      
      // Get all active medicines
      final medicines = await db.query('medicine');
      for (final med in medicines) {
        final startDate = DateTime.parse(med['start_date'] as String);
        final endDate = DateTime.parse(med['end_date'] as String).add(const Duration(hours: 23, minutes: 59, seconds: 59));
        
        // Skip if medicine wasn't active on this date
        if (date.isBefore(DateTime(startDate.year, startDate.month, startDate.day)) || date.isAfter(endDate)) {
          continue;
        }

        final medId = med['id'] as int;
        final reminderTimeStr = med['reminder_time'] as String;
        final expectedDoses = reminderTimeStr.isEmpty ? 0 : reminderTimeStr.split(',').length;
        if (expectedDoses <= 0) continue;

        // Count taken doses for this specific date
        final logs = await db.query(
          'medicine_log',
          where: 'medicine_id = ? AND action_time >= ? AND action_time <= ? AND LOWER(status) = ?',
          whereArgs: [medId, dateStr, endOfDayStr, 'taken'],
        );
        
        final takenDoses = logs.length;
        final missedDoses = expectedDoses - takenDoses;

        // Insert missed logs if needed
        if (missedDoses > 0) {
          // Note: we insert action_time at the end of that day (e.g. 23:59:00) 
          // to represent it was missed for that day
          for (int i = 0; i < missedDoses; i++) {
            await db.insert('medicine_log', {
              'medicine_id': medId,
              'status': 'Missed',
              'action_time': date.add(const Duration(hours: 23, minutes: 59)).toIso8601String(),
            });
          }
        }
      }
    }

    // Update last sync date to today
    await db.insert(
      'app_meta', 
      {'key': 'last_sync_date', 'value': today.toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
