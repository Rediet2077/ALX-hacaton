import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/read_aloud_controller.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// A small speaker: tap to hear [text] in her language, tap again to stop.
class ReadAloudButton extends StatefulWidget {
  const ReadAloudButton({super.key, required this.text});
  final String text;
  @override
  State<ReadAloudButton> createState() => _ReadAloudButtonState();
}

class _ReadAloudButtonState extends State<ReadAloudButton> {
  final Object id = Object();
  ReadAloudController get c => ReadAloudController.instance;

  @override
  void dispose() {
    c.stopIf(id); // leaving the screen ends its reading
    super.dispose();
  }

  Future<void> tap() async {
    final lang = context.lang;
    final r = await c.toggle(id, widget.text, lang.code);
    if (!mounted) return;
    if (r == ReadResult.noVoice || r == ReadResult.failed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.t(r == ReadResult.noVoice ? 'tts.no_voice' : 'tts.failed', {'language': lang.language.nativeName})),
      ));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final on = c.speakingId == id;
          return IconButton(
            key: const Key('read_aloud'),
            tooltip: context.t(on ? 'tts.stop' : 'tts.read'),
            onPressed: tap,
            icon: Icon(on ? Icons.stop_circle_outlined : Icons.volume_up_outlined, color: Palette.purple),
          );
        },
      );
}

/// Profile > Read aloud: speed, a test, and whether this phone has a voice for her language.
class ReadAloudSettingsScreen extends StatefulWidget {
  const ReadAloudSettingsScreen({super.key});
  @override
  State<ReadAloudSettingsScreen> createState() => _ReadAloudSettingsScreenState();
}

class _ReadAloudSettingsScreenState extends State<ReadAloudSettingsScreen> {
  ReadAloudController get c => ReadAloudController.instance;
  Future<bool>? voice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    voice ??= c.hasVoice(context.lang.code);
  }

  static String _label(double s) => s < 1 ? 'tts.slower' : s > 1 ? 'tts.faster' : 'tts.normal';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) => AderaPage(
          title: context.t('tts.title'),
          heading: context.t('tts.title'),
          subtitle: context.t('tts.subtitle'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t('tts.speed'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            gap(8),
            Wrap(spacing: 8, children: [
              for (final s in ReadAloudController.speeds)
                ChoiceChip(
                  key: Key('tts_speed_$s'),
                  label: Text(context.t(_label(s))),
                  selected: c.speed == s,
                  selectedColor: Palette.lilac,
                  onSelected: (_) => c.setSpeed(s),
                ),
            ]),
            gap(16),
            Row(children: [
              Expanded(child: Text(context.t('tts.try'), style: const TextStyle(fontSize: 16))),
              ReadAloudButton(text: context.t('tts.sample')),
            ]),
            gap(12),
            FutureBuilder<bool>(
              future: voice,
              builder: (context, snap) {
                if (!snap.hasData) return const SizedBox.shrink();
                return snap.data!
                    ? Notice(context.t('tts.voice_ok', {'language': context.lang.language.nativeName}), tone: Tone.mint)
                    : Notice(context.t('tts.no_voice', {'language': context.lang.language.nativeName}), tone: Tone.amber);
              },
            ),
            Notice(context.t('tts.privacy'), tone: Tone.lilac),
          ]),
        ),
      );
}
