import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

/// Server address. Override with --dart-define=ADERA_API=https://your-server
const apiBase = String.fromEnvironment('ADERA_API', defaultValue: 'http://10.0.2.2:8080');

class ApiError implements Exception {
  ApiError(this.message, this.status);
  final String message;
  final int status;
  bool get signedOut => status == 403 && message == 'Sign in first';
  bool get locked => status == 429;
  @override
  String toString() => message;
}

/// The session token lives in memory only: nothing about her case is written to the phone.
class Api {
  Api._();
  static final Api instance = Api._();
  String? _token;

  bool get signedIn => _token != null;
  void signOut() => _token = null;

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$apiBase$path'));
    req.headers['Content-Type'] = 'application/json';
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    if (body != null) req.body = jsonEncode(body);
    http.Response res;
    try {
      res = await http.Response.fromStream(await req.send()).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw ApiError('No connection. Nothing was changed.', 0);
    }
    dynamic data;
    try {
      data = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {
      data = null;
    }
    if (res.statusCode >= 400) {
      throw ApiError(data is Map && data['error'] is String ? data['error'] as String : 'Something went wrong', res.statusCode);
    }
    return data;
  }

  Future<Map<String, dynamic>> info() async => Map<String, dynamic>.from(await _send('GET', '/info'));

  // Safe Mode settings (never the PIN, which stays on the phone)
  Future<Map<String, dynamic>> getSafeMode() async => Map<String, dynamic>.from(await _send('GET', '/cases/me/safe-mode'));
  Future<Map<String, dynamic>> saveSafeMode(Map<String, dynamic> s) async =>
      Map<String, dynamic>.from(await _send('PUT', '/cases/me/safe-mode', s));

  Future<String> createCase(String pin) async {
    final r = await _send('POST', '/cases', {'pin': pin});
    _token = r['token'] as String;
    return r['code'] as String;
  }

  Future<void> signIn(String code, String pin) async {
    final r = await _send('POST', '/cases/session', {'code': code, 'pin': pin});
    _token = r['token'] as String;
  }

  Future<Map<String, dynamic>> questions() async => Map<String, dynamic>.from(await _send('GET', '/questions'));
  Future<Map<String, dynamic>> myParts() async => Map<String, dynamic>.from(await _send('GET', '/cases/me/parts'));
  Future<void> saveAnswer(String part, String qid, int value) =>
      _send('PUT', '/cases/me/parts/$part', {'answers': {qid: value}});

  Future<List<dynamic>> providers(String part) async => List<dynamic>.from(await _send('GET', '/providers?part=$part'));
  Future<List<dynamic>> providersAll() async => List<dynamic>.from(await _send('GET', '/providers'));
  Future<String> share(String part, int providerId) async =>
      (await _send('POST', '/cases/me/grants', {'part': part, 'provider_id': providerId}))['pass'] as String;
  Future<int> stopAccess() async => (await _send('POST', '/cases/me/stop-access', {}))['stopped'] as int;
  Future<Map<String, dynamic>> history() async => Map<String, dynamic>.from(await _send('GET', '/cases/me/history'));
  Future<void> deleteCase() async {
    await _send('DELETE', '/cases/me');
    _token = null;
  }

  // Evidence sealing
  Future<List<dynamic>> evidenceList() async => List<dynamic>.from(await _send('GET', '/cases/me/evidence'));
  Future<int> seal(String cipherB64, String fileHash) async =>
      (await _send('POST', '/cases/me/evidence', {'ciphertext_b64': cipherB64, 'file_hash': fileHash}))['evidence_id'] as int;
  Future<Map<String, dynamic>> certificate(int id) async =>
      Map<String, dynamic>.from(await _send('GET', '/cases/me/evidence/$id/certificate'));
  Future<String> shareEvidence(int id, int providerId, String wrappedKey) async => (await _send(
      'POST', '/cases/me/evidence/$id/share', {'provider_id': providerId, 'wrapped_key_for_provider': wrappedKey}))['pass'] as String;

  // Emergency button (simulated on the server)
  Future<bool> contactSet() async => (await _send('GET', '/cases/me/emergency'))['contact_set'] as bool;
  Future<void> setContact(String label, String number, bool agreed) =>
      _send('PUT', '/cases/me/emergency/contact', {'label': label, 'number': number, 'contact_agreed': agreed});
  Future<void> removeContact() => _send('DELETE', '/cases/me/emergency/contact');
  Future<int> press(bool practice) async =>
      (await _send('POST', '/cases/me/emergency/press', {'practice': practice, 'location': null}))['alert_id'] as int;
  Future<void> cancelAlert(int id) => _send('POST', '/cases/me/emergency/$id/cancel', {});
  Future<Map<String, dynamic>> processAlert(int id, bool answered) async =>
      Map<String, dynamic>.from(await _send('POST', '/cases/me/emergency/$id/process', {'call_answered': answered}));

  // Witness concerns (no sign-in)
  Future<Map<String, dynamic>> concernGuidance() async => Map<String, dynamic>.from(await _send('GET', '/concerns/guidance'));
  Future<Map<String, dynamic>> submitConcern(String about, List<String> saw, List<String> heard, List<String> told, List<String> guesses) async =>
      Map<String, dynamic>.from(await _send('POST', '/concerns',
          {'about': about, 'saw': saw, 'heard': heard, 'told': told, 'guesses': guesses}));
  Future<String> concernStatus(String ref) async => (await _send('GET', '/concerns/$ref'))['status'] as String;

  // Language
  Future<List<dynamic>> languages() async => List<dynamic>.from((await _send('GET', '/languages'))['languages'] as List);
  Future<String> getLanguage() async => (await _send('GET', '/cases/me/language'))['language'] as String;
  Future<void> setLanguage(String code) => _send('PUT', '/cases/me/language', {'language': code});

  // Recordings: upload with progress, listen with her sign-in only (the token never goes in a link).
  Future<Map<String, dynamic>> _upload(String path, Uint8List bytes, String mime, Map<String, String> fields,
      {String? sha256, void Function(double)? onProgress, String? clientId}) async {
    final mp = http.MultipartRequest('POST', Uri.parse('$apiBase$path'))
      ..fields.addAll(fields)
      ..files.add(http.MultipartFile.fromBytes('audio', bytes, filename: 'recording', contentType: MediaType.parse(mime)));
    if (_token != null) mp.headers['Authorization'] = 'Bearer $_token';
    if (sha256 != null) mp.headers['X-Content-SHA256'] = sha256;
    if (clientId != null) mp.headers['Idempotency-Key'] = clientId; // the same item sent twice is stored once
    final total = mp.contentLength;
    final body = mp.finalize(); // sets the multipart Content-Type header, so copy headers only after this
    final req = http.StreamedRequest('POST', mp.url)..headers.addAll(mp.headers)..contentLength = total;
    var sent = 0;
    body.listen((chunk) {
      req.sink.add(chunk);
      sent += chunk.length;
      onProgress?.call(sent / total);
    }, onDone: req.sink.close, onError: (_) => req.sink.close());
    http.Response res;
    try {
      res = await http.Response.fromStream(await req.send()).timeout(const Duration(minutes: 3));
    } catch (_) {
      throw ApiError('No connection. Nothing was saved.', 0);
    }
    dynamic data;
    try {
      data = jsonDecode(res.body);
    } catch (_) {}
    if (res.statusCode >= 400) {
      throw ApiError(data is Map && data['error'] is String ? data['error'] as String : 'Something went wrong', res.statusCode);
    }
    onProgress?.call(1);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Uint8List> _audio(String path) async {
    final req = http.Request('GET', Uri.parse('$apiBase$path'));
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    http.Response res;
    try {
      res = await http.Response.fromStream(await req.send()).timeout(const Duration(minutes: 2));
    } catch (_) {
      throw ApiError('No connection.', 0);
    }
    if (res.statusCode >= 400) throw ApiError('This recording cannot be played right now', res.statusCode);
    return res.bodyBytes;
  }

  Future<List<dynamic>> voiceStories() async => List<dynamic>.from(await _send('GET', '/cases/me/voice-stories'));
  Future<Map<String, dynamic>> uploadVoiceStory(Uint8List bytes, String mime, int durationMs, String language,
          {String title = '', String? sha256, void Function(double)? onProgress, String? clientId, DateTime? recordedAt}) =>
      _upload('/cases/me/voice-stories', bytes, mime,
          {'duration_ms': '$durationMs', 'language': language, 'title': title, if (recordedAt != null) 'recorded_at': _instant(recordedAt)},
          sha256: sha256, onProgress: onProgress, clientId: clientId);
  Future<Uint8List> voiceStoryAudio(int id) => _audio('/cases/me/voice-stories/$id/audio');
  Future<void> deleteVoiceStory(int id) => _send('DELETE', '/cases/me/voice-stories/$id');
  Future<Map<String, dynamic>> setTranscript(int id, String text) async =>
      Map<String, dynamic>.from(await _send('PUT', '/cases/me/voice-stories/$id/transcript', {'text': text}));
  Future<Map<String, dynamic>> transcribe(int id) async =>
      Map<String, dynamic>.from(await _send('POST', '/cases/me/voice-stories/$id/transcribe', {}));
  Future<String> shareVoiceStory(int id, int providerId) async =>
      (await _send('POST', '/cases/me/voice-stories/$id/share', {'provider_id': providerId}))['pass'] as String;

  // Offline outbox: did an interrupted upload arrive?
  Future<Map<String, dynamic>> syncStatus(String clientId) async => Map<String, dynamic>.from(await _send('GET', '/cases/me/sync/$clientId'));
  static String _instant(DateTime d) => '${d.toUtc().toIso8601String().split('.').first}Z';

  // Evidence vault
  Future<List<dynamic>> vault(String kind) async => List<dynamic>.from(await _send('GET', '/cases/me/vault?kind=$kind'));
  Future<Map<String, dynamic>> uploadAudioEvidence(Uint8List bytes, String mime, int durationMs, String language,
          {String title = '', String notes = '', String? sha256, void Function(double)? onProgress, String? clientId, DateTime? recordedAt}) =>
      _upload('/cases/me/audio-evidence', bytes, mime,
          {'duration_ms': '$durationMs', 'language': language, 'title': title, 'notes': notes, if (recordedAt != null) 'recorded_at': _instant(recordedAt)},
          sha256: sha256, onProgress: onProgress, clientId: clientId);
  Future<Map<String, dynamic>> audioEvidence(int id) async => Map<String, dynamic>.from(await _send('GET', '/cases/me/audio-evidence/$id'));
  Future<Uint8List> audioEvidenceAudio(int id) => _audio('/cases/me/audio-evidence/$id/audio');
  Future<Map<String, dynamic>> editAudioEvidence(int id, {String? title, String? notes}) async =>
      Map<String, dynamic>.from(await _send('PATCH', '/cases/me/audio-evidence/$id', {'title': title, 'notes': notes}));
  Future<Map<String, dynamic>> verifyAudioEvidence(int id) async =>
      Map<String, dynamic>.from(await _send('POST', '/cases/me/audio-evidence/$id/verify', {}));
  Future<void> deleteAudioEvidence(int id) => _send('DELETE', '/cases/me/audio-evidence/$id');
  Future<String> shareAudioEvidence(int id, int providerId) async =>
      (await _send('POST', '/cases/me/audio-evidence/$id/share', {'provider_id': providerId}))['pass'] as String;
}
