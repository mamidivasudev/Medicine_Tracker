import 'dart:convert';
import 'dart:io';

import 'package:sqflite/sqflite.dart';
import '../db/database.dart';

import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../utils/vault_crypto.dart';

class VaultSyncService {
  static final VaultSyncService instance = VaultSyncService._();
  VaultSyncService._();

  // Configurable encryption – can be toggled via Settings UI later
  bool encryptBackup = true;
  final _crypto = VaultCrypto();

  // ---------- Helper ----------
  Future<void> _atomicWrite(File file, String content) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(content);
    await tmp.rename(file.path);
  }

  // ---------- Backup (JSON snapshot) ----------
  Future<File> backup({String? folderPath}) async {
    final db = await AppDatabase().database;
    final members = await db.query('family_member');
    final medicines = await db.query('medicine');
    final logs = await db.query('medicine_log');
    final meta = await db.query('app_meta');

    final snapshot = {
      'family_member': members,
      'medicine': medicines,
      'medicine_log': logs,
      'app_meta': meta,
      'lastBackup': DateTime.now().toIso8601String(),
    };

    final jsonStr = json.encode(snapshot);
    final payload = encryptBackup ? await _crypto.encrypt(jsonStr) : jsonStr;

    final dir = folderPath != null ? Directory(folderPath) : await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'mecine_tracker_backup_${DateTime.now().millisecondsSinceEpoch}.json'));
    await _atomicWrite(file, payload);

    // store backup path / timestamp for quick reference
    await db.insert('app_meta', {'key': 'last_backup', 'value': file.path}, conflictAlgorithm: ConflictAlgorithm.replace);
    return file;
  }

  // ---------- Restore from a JSON snapshot ----------
  Future<void> restore(String backupFilePath) async {
    // close any open DB (prevents read‑only errors)
    await AppDatabase.closeDatabase();

    // remove old DB file
    final dbPath = await getDatabasesPath();
    final dbFile = File(p.join(dbPath, 'mecine_tracker.db'));
    if (await dbFile.exists()) await dbFile.delete();

    // read backup (decrypt if needed)
    final raw = await File(backupFilePath).readAsString();
    final jsonStr = encryptBackup ? await _crypto.decrypt(raw) : raw;
    final Map<String, dynamic> data = json.decode(jsonStr);

    final db = await AppDatabase().database;
    await _bulkInsert(db, 'family_member', data['family_member'] as List?);
    await _bulkInsert(db, 'medicine', data['medicine'] as List?);
    await _bulkInsert(db, 'medicine_log', data['medicine_log'] as List?);
    await _bulkInsert(db, 'app_meta', data['app_meta'] as List?);
  }

  // ---------- Folder based export / import (mirrors vault_notes) ----------
  Future<void> exportToFolders(String targetPath) async {
    // For brevity we only export members and medicines – expand as needed.
    final db = await AppDatabase().database;
    final members = await db.query('family_member');
    final medicines = await db.query('medicine');
    final dir = Directory(targetPath);
    if (!await dir.exists()) await dir.create(recursive: true);
    // members.json
    final membersFile = File(p.join(dir.path, 'members.json'));
    await _atomicWrite(membersFile, json.encode(members));
    // medicines.json
    final medFile = File(p.join(dir.path, 'medicines.json'));
    await _atomicWrite(medFile, json.encode(medicines));
  }

  Future<void> importFromFolders(String sourcePath) async {
    final db = await AppDatabase().database;
    // Clear existing tables first
    await db.delete('family_member');
    await db.delete('medicine');
    // members
    final membersFile = File(p.join(sourcePath, 'members.json'));
    if (await membersFile.exists()) {
      final List<dynamic> members = json.decode(await membersFile.readAsString());
      await _bulkInsert(db, 'family_member', members);
    }
    // medicines
    final medsFile = File(p.join(sourcePath, 'medicines.json'));
    if (await medsFile.exists()) {
      final List<dynamic> meds = json.decode(await medsFile.readAsString());
      await _bulkInsert(db, 'medicine', meds);
    }
  }

  // ---------- Bulk insert helper ----------
  Future<void> _bulkInsert(Database db, String table, List<dynamic>? rows) async {
    if (rows == null) return;
    final batch = db.batch();
    for (final row in rows) {
      batch.insert(table, Map<String, dynamic>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }
}
