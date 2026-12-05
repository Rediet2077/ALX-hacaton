import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Fingerprint of a recording, taken on the phone before upload. The server must arrive at the same one,
/// otherwise nothing is saved. It shows the file was not damaged on the way. It says nothing about whether it is true.
class EvidenceIntegrityService {
  static String sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();
}
