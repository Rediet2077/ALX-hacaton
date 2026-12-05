import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:adera_mobile/services/blob_store.dart';

BlobStore create() => FileBlobStore();

/// Files in the app's private support folder (not the gallery, not shared storage).
class FileBlobStore implements BlobStore {
  Directory? _dir;

  Future<Directory> _folder() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}outbox');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<File> _file(String name) async => File('${(await _folder()).path}${Platform.pathSeparator}$name');

  @override
  Future<void> write(String name, Uint8List bytes) async {
    // Write to a temporary name first, then rename, so an interrupted write never leaves half a file under the real name.
    final f = await _file(name);
    final tmp = File('${f.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<Uint8List?> read(String name) async {
    final f = await _file(name);
    return await f.exists() ? await f.readAsBytes() : null;
  }

  @override
  Future<void> delete(String name) async {
    final f = await _file(name);
    if (!await f.exists()) return;
    // Overwrite before deleting. Flash storage may still keep old blocks; this is best effort, and the bytes were encrypted anyway.
    try {
      final n = await f.length();
      final r = Random.secure();
      await f.writeAsBytes(List<int>.generate(n, (_) => r.nextInt(256)), flush: true);
    } catch (_) {}
    await f.delete();
  }
}
