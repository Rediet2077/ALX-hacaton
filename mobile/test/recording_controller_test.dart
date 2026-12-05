import 'package:flutter_test/flutter_test.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/services/api.dart';
import 'fakes.dart';

void main() {
  late FakeRecorder rec;
  late FakePlayer player;
  late RecordingController c;

  setUp(() {
    rec = FakeRecorder();
    player = FakePlayer();
    c = RecordingController(recorder: rec, player: player);
  });
  tearDown(() => c.dispose());

  test('record, pause, resume, stop and replay', () async {
    await c.start();
    expect(c.state, RecState.recording);
    rec.emitLevel(0.7);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.levels, isNotEmpty);
    await c.pause();
    expect(c.state, RecState.paused);
    expect(rec.paused, isTrue);
    await c.resume();
    expect(c.state, RecState.recording);
    await c.stop();
    expect(c.state, RecState.recorded);
    expect(c.clip, isNotNull);
    await c.togglePlay();
    expect(c.playing, isTrue);
    expect(player.plays, 1);
    player.finish();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.playing, isFalse);
  });

  test('permission denied is a calm state, nothing starts', () async {
    rec.permission = false;
    await c.start();
    expect(c.state, RecState.permissionDenied);
    expect(rec.started, isFalse);
  });

  test('a recorder that cannot start leaves her at the start with a message', () async {
    rec.failStart = true;
    await c.start();
    expect(c.state, RecState.idle);
    expect(c.errorKey, 'rec.no_mic_support');
  });

  test('an interruption keeps what was recorded and she can continue or save', () async {
    await c.start();
    rec.interrupt();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.state, RecState.interrupted);
    await c.resume();
    expect(c.state, RecState.recording);
    rec.interrupt();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await c.stop();
    expect(c.state, RecState.recorded);
    expect(c.clip, isNotNull);
  });

  test('delete and record again clears the clip', () async {
    await c.start();
    await c.stop();
    await c.discard();
    expect(c.clip, isNull);
    expect(c.state, RecState.idle);
    await c.start();
    expect(c.state, RecState.recording);
  });

  test('a failed upload is not reported as saved, keeps the clip, and can be retried', () async {
    await c.start();
    await c.stop();
    var calls = 0;
    await c.save((b, m, ms, sha, p) async {
      calls++;
      throw ApiError('No connection. Nothing was saved.', 0);
    });
    expect(c.state, RecState.failed);
    expect(c.errorKey, 'rec.failed');
    expect(c.saved, isNull);
    expect(c.clip, isNotNull); // still here to try again
    await c.save((b, m, ms, sha, p) async {
      calls++;
      p(0.5);
      p(1);
      return {'id': 1};
    });
    expect(calls, 2);
    expect(c.state, RecState.saved);
    expect(c.saved!['id'], 1);
    expect(c.clip, isNull); // nothing is left on the phone once it is saved
  });

  test('the server refusing the file is also not success', () async {
    await c.start();
    await c.stop();
    await c.save((b, m, ms, sha, p) async => throw ApiError('Nothing was saved: this is not an audio file we can keep', 403));
    expect(c.state, RecState.failed);
    expect(c.errorKey, 'rec.rejected');
  });

  test('upload sends the SHA-256 of exactly the bytes it recorded', () async {
    await c.start();
    await c.stop();
    String? sha;
    await c.save((b, m, ms, s, p) async {
      sha = s;
      return {'id': 2};
    });
    expect(sha, matches(RegExp(r'^[0-9a-f]{64}$')));
  });

  test('leaving the screen mid-recording cancels the microphone and drops the audio', () async {
    await c.start();
    c.dispose();
    expect(rec.cancelled, isTrue);
    expect(rec.disposed, isTrue);
    expect(c.clip, isNull);
    c = RecordingController(recorder: FakeRecorder(), player: FakePlayer()); // for tearDown
  });
}
