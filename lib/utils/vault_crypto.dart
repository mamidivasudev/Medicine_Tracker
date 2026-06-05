import 'dart:convert';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class VaultCrypto {
  final _storage = const FlutterSecureStorage();
  static const String _keyName = 'medtracker_vault_key';

  Future<Key> _getKey() async {
    String? base64Key = await _storage.read(key: _keyName);
    
    if (base64Key == null) {
      // Generate a new secure 32-byte key
      final randomKey = Key.fromSecureRandom(32);
      base64Key = randomKey.base64;
      await _storage.write(key: _keyName, value: base64Key);
    }
    
    return Key.fromBase64(base64Key);
  }

  Future<String> encrypt(String plainText) async {
    final key = await _getKey();
    final encrypter = Encrypter(AES(key, mode: AESMode.cbc));
    
    // Generate a fresh random IV for every encryption
    final iv = IV.fromSecureRandom(16);
    
    final encrypted = encrypter.encrypt(plainText, iv: iv);
    
    // Prepend the 16-byte IV to the ciphertext bytes
    final combinedBytes = iv.bytes + encrypted.bytes;
    
    // Return base64 for storage
    return base64Encode(combinedBytes);
  }

  Future<String> decrypt(String cipherTextBase64) async {
    final combinedBytes = base64Decode(cipherTextBase64);
    
    // Extract the first 16 bytes as the IV
    final ivBytes = combinedBytes.sublist(0, 16);
    final cipherBytes = combinedBytes.sublist(16);
    
    final iv = IV(Uint8List.fromList(ivBytes));
    final encrypted = Encrypted(Uint8List.fromList(cipherBytes));
    
    final key = await _getKey();
    final encrypter = Encrypter(AES(key, mode: AESMode.cbc));
    
    final decrypted = encrypter.decrypt(encrypted, iv: iv);
    return decrypted;
  }
}
