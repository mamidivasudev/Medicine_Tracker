import 'package:encrypt/encrypt.dart';

class VaultCrypto {
  // Using a static key for now; in real app, derive from user password or secure storage.
  // Key must be 32 bytes for AES-256.
  final Key _key = Key.fromUtf8('my32lengthsupersecretnooneknows!');
  final IV _iv = IV.fromLength(16);

  String encrypt(String plainText) {
    final encrypter = Encrypter(AES(_key, mode: AESMode.cbc));
    final encrypted = encrypter.encrypt(plainText, iv: _iv);
    // Return base64 for storage
    return encrypted.base64;
  }

  String decrypt(String cipherText) {
    final encrypter = Encrypter(AES(_key, mode: AESMode.cbc));
    final decrypted = encrypter.decrypt64(cipherText, iv: _iv);
    return decrypted;
  }
}
