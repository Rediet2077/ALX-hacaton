import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as c;
import 'package:cryptography/cryptography.dart';

/// Encrypts a file on the phone before upload. The server only ever receives ciphertext, so it cannot read it.
/// The key comes from her recovery phrase (PBKDF2). If she loses the phrase the file cannot be opened.
class SealedFile {
  SealedFile(this.cipherB64, this.fileHash);
  final String cipherB64;
  final String fileHash; // SHA-256 of the original file, hex
}

Future<SealedFile> sealBytes(Uint8List original, String recoveryPhrase) async {
  final salt = SecretKeyData.random(length: 16).bytes;
  final key = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 150000, bits: 256)
      .deriveKeyFromPassword(password: recoveryPhrase, nonce: salt);
  final box = await AesGcm.with256bits().encrypt(original, secretKey: key);
  // salt | nonce | ciphertext | mac
  final out = BytesBuilder()
    ..add(salt)
    ..add(box.nonce)
    ..add(box.cipherText)
    ..add(box.mac.bytes);
  return SealedFile(base64Encode(out.toBytes()), c.sha256.convert(original).toString());
}
