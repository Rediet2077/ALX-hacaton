import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:adera_mobile/models/outbox_item.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/evidence_integrity_service.dart';
import 'package:adera_mobile/services/local_vault.dart';

typedef OutboxUploader = Future<Map<String, dynamic>> Function(OutboxItem item, Uint8List bytes);
typedef ReceivedCheck = Future<Map<String, dynamic>> Function(String clientId);

/// Recordings kept on the phone until she chooses to send them.
///
/// Rules: nothing is sent unless she tapped Send for that item (or Send all). An item she asked to send while offline
/// waits and goes by itself when the connection returns: that was her choice. Retries never make a second copy
/// (the server knows each item's id). Her recording time is kept. The phone copy is deleted once the server confirms.
class OfflineSyncController extends ChangeNotifier {
  OfflineSyncController({LocalVault? vault, OutboxUploader? uploader, ReceivedCheck? check, bool Function()? signedIn})
      : _vault = vault ?? LocalVault(),
        _upload = uploader ?? _apiUpload,
        _check = check ?? Api.instance.syncStatus,
        _signedIn = signedIn ?? (() => Api.instance.signedIn);

  static OfflineSyncController instance = OfflineSyncController();

  final LocalVault _vault;
  final OutboxUploader _upload;
  final ReceivedCheck _check;
  final bool Function() _signedIn;

  final List<OutboxItem> items = [];
  final Set<String> _maybeArrived = {}; // uploads that were cut off: ask the server before sending again
  bool loaded = false;
  Timer? _retry;

  static const _index = 'outbox.index';
  static String _blob(String id) => 'a_$id';

  int get pending => items.where((i) => i.status != SyncStatus.synced).length;

  static Future<Map<String, dynamic>> _apiUpload(OutboxItem i, Uint8List bytes) => i.kind == 'audio_evidence'
      ? Api.instance.uploadAudioEvidence(bytes, i.mime, i.durationMs, i.language,
          title: i.title, notes: i.notes, sha256: i.sha256, clientId: i.id, recordedAt: i.recordedAt)
      : Api.instance.uploadVoiceStory(bytes, i.mime, i.durationMs, i.language,
          title: i.title, sha256: i.sha256, clientId: i.id, recordedAt: i.recordedAt);

  static String newId() {
    final r = Random.secure();
    String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-${hex(4)}-${hex(12)}';
  }

  Future<void> load() async {
    if (loaded) return;
    try {
      final list = await _vault.getJson(_index);
      if (list is List) {
        items
          ..clear()
          ..addAll(list.map((e) => OutboxItem.fromJson(Map<String, dynamic>.from(e as Map))));
      }
    } catch (_) {/* unreadable index: start empty rather than crash; audio files stay where they are */}
    for (final i in items.where((i) => i.status == SyncStatus.uploading)) {
      // The app stopped in the middle of an upload. It may have arrived: check before sending again.
      i.status = SyncStatus.waitingForConnection;
      _maybeArrived.add(i.id);
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    await _vault.putJson(_index, items.map((i) => i.toJson()).toList());
    notifyListeners();
  }

  OutboxItem? byId(String id) => items.where((i) => i.id == id).firstOrNull;

  /// Keep a recording on this phone, encrypted. Works with no connection and without signing in.
  Future<OutboxItem> saveLocal({
    required String kind,
    required Uint8List bytes,
    required String mime,
    required int durationMs,
    required String language,
    DateTime? recordedAt,
    String title = '',
    String notes = '',
  }) async {
    await load();
    final item = OutboxItem(
      id: newId(),
      kind: kind,
      mime: mime,
      durationMs: durationMs,
      sizeBytes: bytes.length,
      sha256: EvidenceIntegrityService.sha256Hex(bytes),
      language: language,
      recordedAt: (recordedAt ?? DateTime.now()).toUtc(),
      title: title,
      notes: notes,
    );
    await _vault.putBytes(_blob(item.id), bytes);
    items.insert(0, item);
    await _persist();
    return item;
  }

  Future<Uint8List?> audio(String id) => _vault.getBytes(_blob(id));

  /// She tapped Send. Safe to call again: the server returns the same result for the same item.
  Future<SyncStatus> send(String id) async {
    await load();
    final i = byId(id);
    if (i == null || i.status == SyncStatus.synced || i.status == SyncStatus.uploading) return i?.status ?? SyncStatus.failed;
    if (!_signedIn()) return _mark(i, SyncStatus.requiresAction, 'sync.err.sign_in');
    i.status = SyncStatus.uploading;
    i.attempts++;
    i.lastError = null;
    await _persist();
    try {
      if (_maybeArrived.contains(id)) {
        final r = await _check(id);
        _maybeArrived.remove(id);
        if (r['received'] == true) return _done(i, r['result_id']);
      }
      final bytes = await _vault.getBytes(_blob(id));
      if (bytes == null) return _mark(i, SyncStatus.requiresAction, 'sync.err.missing');
      if (EvidenceIntegrityService.sha256Hex(bytes) != i.sha256) return _mark(i, SyncStatus.requiresAction, 'sync.err.damaged');
      final r = await _upload(i, bytes);
      return _done(i, r['id']);
    } on ApiError catch (e) {
      if (e.signedOut) return _mark(i, SyncStatus.requiresAction, 'sync.err.sign_in');
      if (e.status == 0 || e.status >= 500 || e.locked) {
        _maybeArrived.add(id); // the reply may have been lost after the server saved it
        return _mark(i, SyncStatus.waitingForConnection, 'sync.err.no_connection');
      }
      return _mark(i, SyncStatus.failed, 'sync.err.refused');
    } catch (_) {
      // Decryption failed (the stored copy was changed) or storage could not be read.
      return _mark(i, SyncStatus.requiresAction, 'sync.err.damaged');
    }
  }

  Future<SyncStatus> _mark(OutboxItem i, SyncStatus s, String? err) async {
    i.status = s;
    i.lastError = err;
    await _persist();
    return s;
  }

  Future<SyncStatus> _done(OutboxItem i, Object? serverId) async {
    i.status = SyncStatus.synced;
    i.serverId = serverId is int ? serverId : int.tryParse('$serverId');
    i.syncedAt = DateTime.now().toUtc();
    i.lastError = null;
    await _vault.deleteBytes(_blob(i.id)); // the server has it now; nothing stays on the phone
    await _persist();
    return SyncStatus.synced;
  }

  /// Send everything not yet sent. Only when she taps "Send all".
  Future<void> sendAll() async {
    for (final i in List.of(items)) {
      if (i.status != SyncStatus.synced) await send(i.id);
    }
  }

  /// Items she already chose to send go when the connection is back. Nothing else is touched.
  Future<void> retryWaiting() async {
    if (!_signedIn()) return;
    for (final i in List.of(items.where((i) => i.status == SyncStatus.waitingForConnection))) {
      await send(i.id);
    }
  }

  void startAutoRetry([Duration every = const Duration(seconds: 30)]) {
    _retry?.cancel();
    _retry = Timer.periodic(every, (_) => retryWaiting());
  }

  void stopAutoRetry() => _retry?.cancel();

  /// Remove from the phone (and from the list). Something already sent stays on the server.
  Future<void> remove(String id) async {
    await _vault.deleteBytes(_blob(id));
    items.removeWhere((i) => i.id == id);
    _maybeArrived.remove(id);
    await _persist();
  }

  Future<void> clearSent() async {
    items.removeWhere((i) => i.status == SyncStatus.synced);
    await _persist();
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }
}
