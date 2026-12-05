import 'dart:convert';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/services/blob_store_files.dart'
    if (dart.library.js_interop) 'package:adera_mobile/services/blob_store_web.dart' as platform;

/// Where encrypted bytes are kept on the phone. Files in the app's private folder on Android and iOS;
/// browser storage on the web (small items only). Everything written here is already encrypted.
abstract class BlobStore {
  Future<void> write(String name, Uint8List bytes);
  Future<Uint8List?> read(String name);
  Future<void> delete(String name);

  static BlobStore platformDefault() => platform.create();
}

/// Keeps blobs in SharedPreferences (base64). Used on the web and in tests.
class PrefsBlobStore implements BlobStore {
  PrefsBlobStore([this._prefs]);
  SharedPreferences? _prefs;
  Future<SharedPreferences> get _p async => _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<void> write(String name, Uint8List bytes) async => (await _p).setString('blob.$name', base64Encode(bytes));
  @override
  Future<Uint8List?> read(String name) async {
    final s = (await _p).getString('blob.$name');
    return s == null ? null : base64Decode(s);
  }

  @override
  Future<void> delete(String name) async => (await _p).remove('blob.$name');
}
