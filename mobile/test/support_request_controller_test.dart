import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/blob_store.dart';
import 'package:adera_mobile/services/local_vault.dart';

/// A fake server with two health questions and one service. It can be switched off.
class FakeSupport extends SupportApi {
  bool online = true;
  bool signedInNow = true;
  bool refuseShare = false;
  final Map<String, Map<String, int>> saved = {'health': {}};
  final List<(String, int)> shares = [];

  void _net() {
    if (!online) throw ApiError('No connection. Nothing was changed.', 0);
  }

  @override
  Future<Map<String, dynamic>> questions() async {
    _net();
    return {
      'health': [
        {'id': 'h1', 'text': 'Q1', 'options': ['a', 'b']},
        {'id': 'h2', 'text': 'Q2', 'options': ['a', 'b']},
      ]
    };
  }

  @override
  Future<Map<String, dynamic>> myParts() async {
    _net();
    final a = saved['health']!;
    return {'health': {'answers': Map<String, dynamic>.from(a), 'next': a.length == 2 ? -1 : a.length}};
  }

  @override
  Future<List<dynamic>> providersAll() async {
    _net();
    return [
      {'id': 4, 'name': 'Clinic A', 'type': 'health', 'area': 'Town'}
    ];
  }

  @override
  Future<void> saveAnswer(String part, String qid, int value) async {
    _net();
    saved[part]![qid] = value;
  }

  @override
  Future<String> share(String part, int providerId) async {
    _net();
    if (refuseShare) throw ApiError('Not available', 400);
    shares.add((part, providerId));
    return 'PASS${shares.length}';
  }

  @override
  bool get signedIn => signedInNow;
}

void main() {
  late SharedPreferences prefs;
  late FakeSupport api;
  SupportRequestController make() => SupportRequestController(vault: LocalVault(blobs: PrefsBlobStore(prefs), prefs: prefs), api: api);
  const clinic = {'id': 4, 'name': 'Clinic A', 'type': 'health', 'area': 'Town'};

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    api = FakeSupport();
  });

  test('services and questions seen once can be read offline; never seen means an honest error', () async {
    final c = make();
    api.online = false;
    expect(() => c.questions(), throwsA(isA<ApiError>()));
    api.online = true;
    await c.questions();
    await c.providersAll();
    api.online = false;
    expect((await c.questions())['health'], hasLength(2));
    expect((await c.providersAll()).single['name'], 'Clinic A');
  });

  test('answers given offline are kept on the phone (encrypted) and sent first when back online', () async {
    final c = make();
    await c.questions();
    api.online = false;
    expect(await c.saveAnswer('health', 'h1', 2), AnswerSaved.onPhone);
    expect(await c.saveAnswer('health', 'h2', 1), AnswerSaved.onPhone);
    final parts = await c.myParts();
    expect((parts['health'] as Map)['next'], -1, reason: 'offline answers count, so she can review');
    final stored = prefs.getKeys().map((k) => '${prefs.get(k)}').join();
    expect(stored.contains('h1'), isFalse, reason: 'answers on the phone are encrypted');
    api.online = true;
    await c.flush();
    expect(api.saved['health'], {'h1': 2, 'h2': 1});
    expect(c.pendingAnswers, isEmpty);
  });

  test('a request is only queued when she says so, and goes once the connection returns', () async {
    final c = make();
    api.online = false;
    expect(() => c.submit('health', clinic), throwsA(isA<ApiError>()));
    await c.flush();
    expect(api.shares, isEmpty, reason: 'nothing queued without her yes');
    await c.queueForLater('health', clinic);
    expect(c.waiting, 1);
    await c.flush();
    expect(api.shares, isEmpty);
    api.online = true;
    await c.flush();
    expect(api.shares, [('health', 4)]);
    expect(c.queue.single.pass, 'PASS1');
    expect(c.waiting, 0);
    await c.flush();
    expect(api.shares.length, 1, reason: 'never sent twice');
  });

  test('the queue survives a restart; signed out it waits', () async {
    api.online = false;
    await make().queueForLater('health', clinic);
    api.online = true;
    api.signedInNow = false;
    final again = make();
    await again.flush();
    expect(api.shares, isEmpty);
    expect(again.waiting, 1);
    api.signedInNow = true;
    await again.flush();
    expect(again.queue.single.sent, isTrue);
  });

  test('a refused request is marked, not retried forever; cancel and clear remove it from the phone', () async {
    final c = make();
    await c.queueForLater('health', clinic);
    api.refuseShare = true;
    await c.flush();
    expect(c.queue.single.error, 'support.err.refused');
    await c.remove(c.queue.single);
    expect(c.queue, isEmpty);
    api.online = false;
    await c.saveAnswer('health', 'h1', 1);
    await c.clear();
    final again = make();
    await again.load();
    expect(again.pendingAnswers, isEmpty);
    expect(again.queue, isEmpty);
  });

  test('queuing the same service and topic twice keeps one', () async {
    final c = make();
    await c.queueForLater('health', clinic);
    await c.queueForLater('health', clinic);
    expect(c.queue.length, 1);
  });
}
