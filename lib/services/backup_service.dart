import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';

class BackupService {
  Future<String> exportJson(Map<String, dynamic> data) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/mecine_backup_${DateTime.now().toIso8601String()}.json');
    await file.writeAsString(jsonEncode(data));
    return file.path;
  }

  Future<Map<String, dynamic>> importJson(File file) async {
    final contents = await file.readAsString();
    return jsonDecode(contents) as Map<String, dynamic>;
  }
}
