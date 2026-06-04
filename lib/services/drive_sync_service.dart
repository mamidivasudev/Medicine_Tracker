import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import '../services/auth_service.dart';
import '../services/vault_sync_service.dart';
import 'google_auth_client.dart';

class DriveSyncService {
  static final DriveSyncService instance = DriveSyncService._();
  DriveSyncService._();

  static const String _backupFileName = 'MecineTracker_Backup.json';

  Future<drive.DriveApi?> _getDriveApi() async {
    var account = AuthService().currentUser;
    if (account == null) {
      account = await AuthService().signInSilently();
    }
    if (account == null) throw Exception("User not signed in. Please sign in again.");

    final headers = await account.authHeaders;
    final client = GoogleAuthClient(headers);
    return drive.DriveApi(client);
  }

  Future<void> backupToDrive() async {
    final driveApi = await _getDriveApi();
    if (driveApi == null) throw Exception("Failed to get Drive API");

    // 1. Generate local encrypted backup
    final localBackupFile = await VaultSyncService.instance.backup();

    // 2. Search for existing backup in Drive
    final fileList = await driveApi.files.list(
      q: "name = '$_backupFileName'",
      spaces: 'drive',
    );

    final drive.File fileToUpload = drive.File()..name = _backupFileName;
    final media = drive.Media(localBackupFile.openRead(), localBackupFile.lengthSync());

    if (fileList.files != null && fileList.files!.isNotEmpty) {
      // 3. Update existing file
      final fileId = fileList.files!.first.id!;
      await driveApi.files.update(fileToUpload, fileId, uploadMedia: media);
    } else {
      // 4. Create new file if it doesn't exist
      await driveApi.files.create(fileToUpload, uploadMedia: media);
    }
  }

  Future<void> restoreFromDrive() async {
    final driveApi = await _getDriveApi();
    if (driveApi == null) throw Exception("Failed to get Drive API");

    // 1. Search for the backup file in Drive
    final fileList = await driveApi.files.list(
      q: "name = '$_backupFileName'",
      spaces: 'drive',
    );

    if (fileList.files == null || fileList.files!.isEmpty) {
      throw Exception("No backup file found in Drive. Have you backed up yet?");
    }

    final fileId = fileList.files!.first.id!;

    // 2. Download the file
    final drive.Media media = await driveApi.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    // Save to temp local file
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$_backupFileName');
    final sink = tempFile.openWrite();
    await media.stream.pipe(sink);
    await sink.close();

    // 3. Restore via VaultSyncService
    await VaultSyncService.instance.restore(tempFile.path);
  }
}
