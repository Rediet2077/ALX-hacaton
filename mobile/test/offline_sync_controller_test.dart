import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/models/outbox_item.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/blob_store.dart';
import 'package:adera_mobile/services/local_vault.dart';

/// A fake server: remembers item ids like the real one, and can be switched off.
class FakeServer {
  bool online = true;
  bool loseReply = false; // save it, then drop the answer (an interrupted upload)
  int status = 200;
  final Map<String, int> saved = {};
  final List<String> uploads = [];
  DateTime? lastRecordedAt;
  int _next = 1;

  Future<Map<String, dynamic>> upload(OutboxItem i, Uint8List bytes) async {
    if (!online) throw ApiError('No connection. Nothing was saved.', 0);
    if (status == 403) throw ApiError('Sign in first', 403);
    if (status == 413) throw ApiError('This recording is too large', 403);
    uploads.add(i.id);
    lastRecordedAt = i.recordedAt;
    final id = saved.putIfAbsent(i.id, () => _next++);
    if (loseReply) throw ApiError('No connection. Nothing was saved.', 0);
    return {'id': id, 'duplicate': false};
  }

  Future<Map<String, dynamic>> check(String clientId) async {
    if (!online) throw ApiError('No connection.', 0);
    final id = saved[clientId];
    return id == null ? {'received': false} : {'received': true, 'result_id': id};
  }
}

void main() {
  late SharedPreferences prefs;
  late FakeServer server;
  late bool signedIn;

  OfflineSyncController make() => OfflineSyncController(
        vault: LocalVault(blobs: PrefsBlobStore(prefs), prefs: prefs),
        uploader: server.upload,
        check: server.check,
        signedIn: () => signedIn,
      );

  Uint8List clip([int seed = 1]) => Uint8List.fromList(List.generate(300, (i) => (i * seed) % 256));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    server = FakeServer();
    signedIn = true;
  });

  test('saving works offline and signed out, and nothing is sent until she taps Send', () async {
    signedIn = false;
    server.online = false;
    final c = make();
    final item = await c.saveLocal(kind: 'voice_story', bytes: clip(), mime: 'audio/webm', durationMs: 4000, language: 'am');
    expect(item.status, SyncStatus.savedLocally);
    expect(server.uploads, isEmpty);
    await c.retryWaiting(); // the auto-retry must not touch items she has not chosen to send
    expect(server.uploads, isEmpty);
  });

  test('the phone copy is encrypted: neither the audio nor the title appear in storage', () async {
    final c = make();
    await c.saveLocal(kind: 'audio_evidence', bytes: Uint8List.fromList(List.filled(64, 65)), mime: 'audio/webm', durationMs: 1000, language: 'en', title: 'kitchen night');
    final all = prefs.getKeys().map((k) => '${prefs.get(k)}').join();
    expect(all.contains('kitchen'), isFalse);
    expect(all.contains('QUFBQUFBQUFBQUFB'), isFalse); // base64 of AAAA… would mean plain audio was stored
    expect(await c.audio(c.items.single.id), Uint8List.fromList(List.filled(64, 65)));
  });

  test('send while offline waits; when the connection returns it goes, and the phone copy is deleted', () async {
    final c = make();
    final i = await c.saveLocal(kind: 'voice_story', bytes: clip(), mime: 'audio/webm', durationMs: 4000, language: 'en');
    server.online = false;
    expect(await c.send(i.id), SyncStatus.waitingForConnection);
    expect(c.byId(i.id)!.lastError, 'sync.err.no_connection');
    server.online = true;
    await c.retryWaiting();
    expect(c.byId(i.id)!.status, SyncStatus.synced);
    expect(c.byId(i.id)!.serverId, 1);
    expect(await c.audio(i.id), isNull);
  });

  test('her recording time is kept and sent', () async {
    final c = make();
    final when = DateTime.utc(2026, 11, 3, 7, 15);
    final i = await c.saveLocal(kind: 'voice_story', bytes: clip(), mime: 'audio/webm', durationMs: 4000, language: 'en', recordedAt: when);
    await c.send(i.id);
    expect(server.lastRecordedAt, when);
  });

  test('an interrupted upload is checked first, so it is never stored twice', () async {
    final c = make();
    final i = await c.saveLocal(kind: 'voice_story', bytes: clip(), mime: 'audio/webm', durationMs: 4000, language: 'en');
    server.loseReply = true;
    expect(await c.send(i.id), SyncStatus.waitingForConnection);
    expect(server.saved.length, 1);
    server.loseReply = false;
    expect(await c.send(i.id), SyncStatus.synced);
    expect(server.uploads.length, 1, reason: 'the second try asked the server and did not upload again');
  });

  test('an app stopped mid-upload resumes as waiting and checks before sending again', () async {
    final c = make();
    final i = await c.saveLocal(kind: 'voice_story', bytes: clip(), mime: 'audio/webm', durationMs: 4000, language: 'en');
    // Simulate a crash during upload: the stored state says uploading, and the server did receive it.
    c.byId(i.id)!.status = SyncStatus.uploading;
    await LocalVault(blobs: PrefsBlobStore(prefs), prefs: prefs).putJson('outbox.index', c.items.map((e) => e.toJson()).toList());
    server.saved[i.id] = 9;
    final restarted = make();
    await restarted.load();
    expect(restarted.byId(i.id)!.status, SyncStatus.waitingForConnection);
    await restarted.retryWaiting();
    expect(restarted.byId(i.id)!.status, SyncStatus.synced);
    expect(restarted.byId(i.id)!.serverId, 9);
    expect(server.uploads, isEmpty);
  });

  test('signed out means Needs you; a refusal means Not sent', () async {
    final c = make();
    final a = await c.saveLocal(kind: 'voice_story', bytes: clip(1), mime: 'audio/webm', durationMs: 1000, language: 'en');
    signedIn = false;
    expect(await c.send(a.id), SyncStatus.requiresAction);
    expect(c.byId(a.id)!.lastError, 'sync.err.sign_in');
    signedIn = true;
    server.status = 413;
    expect(await c.send(a.id), SyncStatus.failed);
    expect(c.byId(a.id)!.lastError, 'sync.err.refused');
    expect(await c.audio(a.id), isNotNull, reason: 'a refused item stays on the phone');
  });

  test('a changed phone copy is not sent', () async {
    final c = make();
    final i = await c.saveLocal(kind: 'voice_story', bytes: clip(), mime: 'audio/webm', durationMs: 1000, language: 'en');
    await prefs.setString('blob.a_${i.id}', 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA');
    expect(await c.send(i.id), SyncStatus.requiresAction);
    expect(c.byId(i.id)!.lastError, 'sync.err.damaged');
    expect(server.uploads, isEmpty);
  });

  test('the list survives a restart, and delete removes the phone copy', () async {
    final c = make();
    final i = await c.saveLocal(kind: 'audio_evidence', bytes: clip(), mime: 'audio/webm', durationMs: 1000, language: 'en', title: 't', notes: 'n');
    final again = make();
    await again.load();
    expect(again.items.single.title, 't');
    expect(again.items.single.notes, 'n');
    await again.remove(i.id);
    expect(again.items, isEmpty);
    expect(await again.audio(i.id), isNull);
  });

  test('item ids are unique and accepted by the server rule', () {
    final ids = {for (var k = 0; k < 200; k++) OfflineSyncController.newId()};
    expect(ids.length, 200);
    expect(ids.every((id) => RegExp(r'^[A-Za-z0-9-]{8,64}$').hasMatch(id)), isTrue);
  });
}
