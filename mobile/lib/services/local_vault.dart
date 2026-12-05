import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/services/blob_store.dart';

/// Encrypted storage on the phone for recordings waiting to be sent (AES-256-GCM).
///
/// The key is random, made on this phone, and kept in the app's private storage. That stops the files being read
/// if they are copied off the phone on their own or opened by another app. It does not protect against someone who
/// has full use of the unlocked phone and this app. The app says so.
class LocalVault {
  LocalVault({BlobStore? blobs, SharedPreferences? prefs}) : _blobs = blobs ?? BlobStore.platformDefault(), _prefs = prefs;
  final BlobStore _blobs;
  SharedPreferences? _prefs;
  SecretKey? _key;
  final _aes = AesGcm.with256bits();

  Future<SharedPreferences> get _p async => _prefs ??= await SharedPreferences.getInstance();

  Future<SecretKey> _secret() async {
    if (_key != null) return _key!;
    final p = await _p;
    final saved = p.getString('vault.key');
    if (saved != null) return _key = SecretKey(base64Decode(saved));
    final k = await _aes.newSecretKey();
    await p.setString('vault.key', base64Encode(await k.extractBytes()));
    return _key = k;
  }

  Future<Uint8List> encrypt(List<int> plain) async {
    final box = await _aes.encrypt(plain, secretKey: await _secret());
    return Uint8List.fromList(box.concatenation()); // nonce | ciphertext | mac
  }

  Future<Uint8List> decrypt(List<int> sealed) async {
    final box = SecretBox.fromConcatenation(sealed, nonceLength: _aes.nonceLength, macLength: _aes.macAlgorithm.macLength);
    return Uint8List.fromList(await _aes.decrypt(box, secretKey: await _secret()));
  }

  Future<void> putBytes(String name, Uint8List plain) async => _blobs.write(name, await encrypt(plain));

  /// Null if missing. Throws if the stored copy was changed (the GCM check fails).
  Future<Uint8List?> getBytes(String name) async {
    final b = await _blobs.read(name);
    return b == null ? null : decrypt(b);
  }

  Future<void> deleteBytes(String name) => _blobs.delete(name);

  /// Small JSON records (the outbox list), also encrypted.
  Future<void> putJson(String name, Object value) => putBytes(name, Uint8List.fromList(utf8.encode(jsonEncode(value))));
  Future<dynamic> getJson(String name) async {
    final b = await getBytes(name);
    return b == null ? null : jsonDecode(utf8.decode(b));
  }
}
