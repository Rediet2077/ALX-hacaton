import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/discreet_recorder_controller.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/views/discreet_recorder.dart';
import 'fakes.dart';

class Kept {
  final List<(int, String, DateTime)> clips = [];
  bool fail = false;
  Future<void> keep(Uint8List bytes, String mime, int ms, DateTime at) async {
    if (fail) throw StateError('disk full');
    clips.add((bytes.length, mime, at));
  }
}

void main() {
  late FakeRecorder mic;
  late Kept kept;
  DiscreetRecorderController make() {
    mic = FakeRecorder();
    kept = Kept();
    return DiscreetRecorderController(rec: RecordingController(recorder: mic, player: FakePlayer()), keep: kept.keep);
  }

  test('nothing records until she taps Start', () async {
    final c = make();
    expect(c.active, isFalse);
    expect(mic.started, isFalse);
    await c.start();
    expect(c.active, isTrue);
    expect(mic.started, isTrue);
    await c.close();
  });

  test('stop keeps the clip on the phone with the time she started, and sends nothing', () async {
    final c = make();
    final before = DateTime.now();
    await c.start();
    expect(await c.stopAndKeep(), isTrue);
    expect(kept.clips.length, 1);
    expect(kept.clips.single.$1, 2000);
    expect(kept.clips.single.$3.isBefore(before), isFalse);
    expect(c.state, RecState.savedLocally);
    expect(c.keptCount, 1);
    // A second clip in the same visit.
    await c.start();
    expect(c.state, RecState.recording);
    await c.stopAndKeep();
    expect(kept.clips.length, 2);
    await c.close();
  });

  test('leaving the screen while recording stops and keeps what was recorded', () async {
    final c = make();
    await c.start();
    await c.pause();
    await c.close();
    expect(kept.clips.length, 1);
    expect(mic.disposed, isTrue);
    expect(mic.cancelled, isFalse, reason: 'the recording was kept, not thrown away');
  });

  test('leaving without recording keeps nothing', () async {
    final c = make();
    await c.close();
    expect(kept.clips, isEmpty);
    expect(mic.disposed, isTrue);
  });

  test('if the phone cannot store it, she is told and nothing claims it was kept', () async {
    final c = make();
    kept.fail = true;
    await c.start();
    expect(await c.stopAndKeep(), isFalse);
    expect(c.errorKey, 'sync.err.no_space');
    expect(c.keptCount, 0);
    await c.close();
  });

  test('a refused microphone is a calm state, nothing records', () async {
    final c = make();
    mic.permission = false;
    await c.start();
    expect(c.active, isFalse);
    expect(c.state, RecState.permissionDenied);
    await c.close();
  });

  testWidgets('the screen shows Recording the whole time it records', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final lang = LanguageController(prefs: await SharedPreferences.getInstance());
    await tester.runAsync(lang.init);
    Future<void> real() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    final c = make();
    await tester.pumpWidget(LanguageScope(controller: lang, child: MaterialApp(home: DiscreetRecorderScreen(controller: c))));
    await tester.pump();
    expect(find.byKey(const Key('discreet_indicator')), findsNothing);
    await tester.tap(find.byKey(const Key('discreet_start')));
    await real();
    expect(find.byKey(const Key('discreet_indicator')), findsOneWidget);
    await tester.tap(find.byKey(const Key('discreet_pause')));
    await real();
    expect(find.byKey(const Key('discreet_indicator')), findsOneWidget, reason: 'paused is still shown');
    await tester.tap(find.byKey(const Key('discreet_stop')));
    await real();
    expect(find.byKey(const Key('discreet_indicator')), findsNothing);
    expect(find.byKey(const Key('discreet_kept')), findsOneWidget);
    expect(kept.clips.length, 1);
    await tester.pumpWidget(const SizedBox());
    await real();
  });
}
