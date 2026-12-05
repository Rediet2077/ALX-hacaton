import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/local_vault.dart';

/// The server calls a support request needs. A port, so tests can switch the connection off.
class SupportApi {
  const SupportApi();
  Future<Map<String, dynamic>> questions() => Api.instance.questions();
  Future<Map<String, dynamic>> myParts() => Api.instance.myParts();
  Future<List<dynamic>> providersAll() => Api.instance.providersAll();
  Future<void> saveAnswer(String part, String qid, int value) => Api.instance.saveAnswer(part, qid, value);
  Future<String> share(String part, int providerId) => Api.instance.share(part, providerId);
  bool get signedIn => Api.instance.signedIn;
}

/// A request she confirmed while there was no connection. It goes when the connection returns.
class QueuedRequest {
  QueuedRequest({required this.part, required this.provider, required this.confirmedAt, this.pass, this.sentAt, this.error});
  final String part;
  final Map<String, dynamic> provider;
  final DateTime confirmedAt;
  String? pass; // the one-time pass, once sent
  DateTime? sentAt;
  String? error; // translation key

  int get providerId => provider['id'] as int;
  bool get sent => pass != null;

  Map<String, dynamic> toJson() => {
        'part': part,
        'provider': provider,
        'confirmed_at': confirmedAt.toIso8601String(),
        'pass': pass,
        'sent_at': sentAt?.toIso8601String(),
        'error': error,
      };

  static QueuedRequest fromJson(Map<String, dynamic> j) => QueuedRequest(
        part: j['part'] as String,
        provider: Map<String, dynamic>.from(j['provider'] as Map),
        confirmedAt: DateTime.parse(j['confirmed_at'] as String),
        pass: j['pass'] as String?,
        sentAt: j['sent_at'] == null ? null : DateTime.parse(j['sent_at'] as String),
        error: j['error'] as String?,
      );
}

enum AnswerSaved { onServer, onPhone }

/// Support requests that keep working when the connection drops.
///
/// - The list of services and the questions are kept on the phone (encrypted) the last time they were seen,
///   so she can read them and answer offline.
/// - An answer given offline is kept on the phone, encrypted, and sent before anything else when the connection returns.
/// - A request is only queued when she confirmed sending it without a connection. It never goes by itself otherwise.
/// - After it is sent, her answers are removed from the phone; the one-time pass is kept until she removes it.
class SupportRequestController extends ChangeNotifier {
  SupportRequestController({LocalVault? vault, SupportApi api = const SupportApi()})
      : _vault = vault ?? LocalVault(),
        _api = api;

  static SupportRequestController instance = SupportRequestController();

  final LocalVault _vault;
  final SupportApi _api;

  static const _kQuestions = 'cache.questions';
  static const _kProviders = 'cache.providers';
  static const _kAnswers = 'support.pending_answers';
  static const _kQueue = 'support.queue';

  /// part -> question id -> value, answered offline and not yet on the server.
  final Map<String, Map<String, int>> pendingAnswers = {};
  final List<QueuedRequest> queue = [];
  bool _loaded = false;
  bool _flushing = false;

  static bool offline(Object e) => e is ApiError && (e.status == 0 || e.status >= 500);

  int get waiting => queue.where((q) => !q.sent).length;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final a = await _vault.getJson(_kAnswers);
      if (a is Map) {
        a.forEach((part, m) => pendingAnswers[part as String] = Map<String, int>.from(m as Map));
      }
      final q = await _vault.getJson(_kQueue);
      if (q is List) queue.addAll(q.map((e) => QueuedRequest.fromJson(Map<String, dynamic>.from(e as Map))));
    } catch (_) {/* unreadable: start empty */}
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    await _vault.putJson(_kAnswers, pendingAnswers);
    await _vault.putJson(_kQueue, queue.map((q) => q.toJson()).toList());
    notifyListeners();
  }

  Future<Object> _cached(String key, Future<Object> Function() live) async {
    try {
      final v = await live();
      await _vault.putJson(key, v);
      return v;
    } catch (e) {
      if (!offline(e)) rethrow;
      final c = await _vault.getJson(key);
      if (c == null) rethrow; // never seen before: nothing to show
      return c as Object;
    }
  }

  Future<Map<String, dynamic>> questions() async => Map<String, dynamic>.from(await _cached(_kQuestions, _api.questions) as Map);

  Future<List<dynamic>> providersAll() async => List<dynamic>.from(await _cached(_kProviders, _api.providersAll) as List);

  /// Her answers per topic, with offline answers added. Offline, built from what the phone has.
  Future<Map<String, dynamic>> myParts() async {
    await load();
    Map<String, dynamic> parts;
    try {
      parts = await _api.myParts();
    } catch (e) {
      if (!offline(e)) rethrow;
      final q = await questions();
      parts = {for (final p in q.keys) p: {'answers': <String, dynamic>{}, 'next': 0}};
    }
    final q = await questions();
    for (final part in parts.keys.toList()) {
      final p = Map<String, dynamic>.from(parts[part] as Map);
      final answers = Map<String, dynamic>.from(p['answers'] as Map)..addAll(pendingAnswers[part] ?? {});
      final list = (q[part] as List?) ?? const [];
      final done = list.every((x) => answers.containsKey((x as Map)['id']));
      parts[part] = {...p, 'answers': answers, 'next': done ? -1 : p['next']};
    }
    return parts;
  }

  /// Save one answer. Offline it is kept on the phone and sent later; she is told which happened.
  Future<AnswerSaved> saveAnswer(String part, String qid, int value) async {
    await load();
    try {
      await _flushAnswers();
      await _api.saveAnswer(part, qid, value);
      pendingAnswers[part]?.remove(qid);
      await _save();
      return AnswerSaved.onServer;
    } catch (e) {
      if (!offline(e)) rethrow;
      (pendingAnswers[part] ??= {})[qid] = value;
      await _save();
      return AnswerSaved.onPhone;
    }
  }

  Future<void> _flushAnswers() async {
    for (final part in pendingAnswers.keys.toList()) {
      final m = pendingAnswers[part]!;
      for (final qid in m.keys.toList()) {
        await _api.saveAnswer(part, qid, m[qid]!);
        m.remove(qid);
        await _save();
      }
      if (m.isEmpty) pendingAnswers.remove(part);
    }
    await _save();
  }

  /// Send now. Returns the one-time pass. Throws ApiError (status 0) when there is no connection.
  Future<String> submit(String part, Map<String, dynamic> provider) async {
    await load();
    await _flushAnswers();
    return _api.share(part, provider['id'] as int);
  }

  /// She confirmed: send this when the connection returns.
  Future<QueuedRequest> queueForLater(String part, Map<String, dynamic> provider) async {
    await load();
    final q = QueuedRequest(part: part, provider: provider, confirmedAt: DateTime.now().toUtc());
    queue.removeWhere((x) => !x.sent && x.part == part && x.providerId == q.providerId); // one per service and topic
    queue.insert(0, q);
    await _save();
    return q;
  }

  /// Send what she already confirmed. Called when the app returns and on a timer. Safe to call often.
  Future<void> flush() async {
    await load();
    if (_flushing || !_api.signedIn) return;
    _flushing = true;
    try {
      await _flushAnswers();
      for (final q in queue.where((q) => !q.sent && q.error == null).toList()) {
        try {
          q.pass = await _api.share(q.part, q.providerId);
          q.sentAt = DateTime.now().toUtc();
          q.error = null;
        } on ApiError catch (e) {
          if (offline(e)) rethrow;
          q.error = 'support.err.refused'; // the server said no (for example, the service is no longer listed)
        }
        await _save();
      }
    } catch (_) {
      // still offline: try later
    } finally {
      _flushing = false;
    }
  }

  Future<void> remove(QueuedRequest q) async {
    queue.remove(q);
    await _save();
  }

  /// Forget everything kept on this phone for requests (used when she deletes her case).
  Future<void> clear() async {
    pendingAnswers.clear();
    queue.clear();
    await _save();
  }
}
