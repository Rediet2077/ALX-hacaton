import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/read_aloud_controller.dart';
import 'package:adera_mobile/services/tts_service.dart';
import 'package:adera_mobile/views/read_aloud.dart';

class FakeTts implements TtsPort {
  FakeTts(this.langs);
  List<String> langs;
  String? lang;
  double? speed;
  final spoken = <String>[];
  int stops = 0;
  final _done = StreamController<void>.broadcast();
  void finish() => _done.add(null);

  @override
  Future<List<String>> languages() async => langs;
  @override
  Future<void> setLanguage(String tag) async => lang = tag;
  @override
  Future<void> setSpeed(double s) async => speed = s;
  @override
  Future<void> speak(String text) async => spoken.add(text);
  @override
  Future<void> stop() async => stops++;
  @override
  Stream<void> get finished => _done.stream;
}

void main() {
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('reads in her language with the chosen speed, and a second tap stops', () async {
    final tts = FakeTts(['en-US', 'sw-KE', 'am-ET']);
    final c = ReadAloudController(tts: tts, prefs: prefs);
    await c.init();
    await c.setSpeed(1.25);
    expect(await c.toggle('a', 'Habari', 'sw'), ReadResult.speaking);
    expect(tts.lang, 'sw-KE');
    expect(tts.speed, 1.25);
    expect(tts.spoken, ['Habari']);
    expect(c.speakingId, 'a');
    expect(await c.toggle('a', 'Habari', 'sw'), ReadResult.stopped);
    expect(c.speaking, isFalse);
  });

  test('no voice for her language: it says so and reads nothing in another voice', () async {
    final tts = FakeTts(['en-US', 'fr-FR']);
    final c = ReadAloudController(tts: tts, prefs: prefs);
    expect(await c.toggle('a', 'Afaan Oromoo', 'om'), ReadResult.noVoice);
    expect(tts.spoken, isEmpty);
    expect(await c.hasVoice('om'), isFalse);
    expect(await c.hasVoice('en'), isTrue);
  });

  test('any regional voice for the language is accepted, written either way', () async {
    final c = ReadAloudController(tts: FakeTts(['so_KE', 'en-GB']), prefs: prefs);
    expect(await c.voiceFor('so'), 'so_KE');
    expect(await c.voiceFor('en'), 'en-GB');
    expect(await c.voiceFor('ti'), isNull);
  });

  test('the speed is kept on the phone; unknown speeds are ignored', () async {
    final c = ReadAloudController(tts: FakeTts([]), prefs: prefs);
    await c.setSpeed(0.75);
    await c.setSpeed(3.0);
    final again = ReadAloudController(tts: FakeTts([]), prefs: prefs);
    await again.init();
    expect(again.speed, 0.75);
  });

  test('when speaking ends by itself the speaker resets; a closing screen only stops its own reading', () async {
    final tts = FakeTts(['en-US']);
    final c = ReadAloudController(tts: tts, prefs: prefs);
    await c.toggle('a', 'one', 'en');
    await c.stopIf('b');
    expect(c.speakingId, 'a');
    tts.finish();
    await Future<void>.delayed(Duration.zero);
    expect(c.speaking, isFalse);
  });

  testWidgets('the speaker reads, then shows stop; with no voice she is told', (tester) async {
    final lang = LanguageController(prefs: prefs);
    await tester.runAsync(lang.init);
    final tts = FakeTts(['en-US']);
    ReadAloudController.instance = ReadAloudController(tts: tts, prefs: prefs);
    await tester.pumpWidget(LanguageScope(
      controller: lang,
      child: const MaterialApp(home: Scaffold(body: Center(child: ReadAloudButton(text: 'Hello there')))),
    ));
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
    await tester.tap(find.byKey(const Key('read_aloud')));
    await tester.pump();
    expect(tts.spoken, ['Hello there']);
    expect(find.byIcon(Icons.stop_circle_outlined), findsOneWidget);
    await tester.tap(find.byKey(const Key('read_aloud')));
    await tester.pump();
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);

    tts.langs = [];
    ReadAloudController.instance = ReadAloudController(tts: tts, prefs: prefs);
    await tester.tap(find.byKey(const Key('read_aloud')));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('no voice for English'), findsOneWidget);
  });
}
