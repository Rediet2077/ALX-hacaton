import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/models/media.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/audio_recording_service.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// Play a saved recording. The audio is fetched with her sign-in each time and is never cached or put in a link.
class PlaybackBar extends StatefulWidget {
  const PlaybackBar({super.key, required this.loader, required this.mime, required this.durationMs});
  final Future<Uint8List> Function() loader;
  final String mime;
  final int durationMs;
  @override
  State<PlaybackBar> createState() => _PlaybackBarState();
}

class _PlaybackBarState extends State<PlaybackBar> {
  late final PlayerPort player = MediaPorts.player();
  bool loading = false, playing = false, failed = false;
  Uint8List? bytes;

  @override
  void initState() {
    super.initState();
    player.onComplete.listen((_) {
      if (mounted) setState(() => playing = false);
    });
  }

  @override
  void dispose() {
    bytes = null;
    player.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    if (playing) {
      await player.pause();
      setState(() => playing = false);
      return;
    }
    setState(() { loading = true; failed = false; });
    try {
      bytes ??= await widget.loader();
      await player.playBytes(bytes!, widget.mime);
      if (mounted) setState(() { playing = true; loading = false; });
    } catch (_) {
      if (mounted) setState(() { failed = true; loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Column(children: [
            Semantics(
              button: true,
              label: context.t('rec.play'),
              child: Material(
                color: Palette.purple,
                shape: const CircleBorder(),
                child: InkWell(
                  key: const Key('play_saved'),
                  customBorder: const CircleBorder(),
                  onTap: loading ? null : toggle,
                  child: SizedBox(width: 84, height: 84, child: loading ? const Padding(padding: EdgeInsets.all(26), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)) : Icon(playing ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 44)),
                ),
              ),
            ),
            gap(6),
            Text(context.lang.duration(widget.durationMs), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ]),
        ),
        if (failed) Notice(context.t('play.error'), tone: Tone.amber),
      ]);
}

/// The facts she should see about a saved recording: date, length, size, saved, locked, unchanged, who can open it.
class MediaFacts extends StatelessWidget {
  const MediaFacts({super.key, required this.item});
  final RecordingMetadata item;
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Wrap(spacing: 0, runSpacing: 0, children: [
      Tag(context.lang.date(item.createdAt)),
      Tag(context.lang.size(item.sizeBytes)),
      Tag(t('vault.saved')),
      Tag(t('vault.encrypted')),
      Tag(t(item.intact ? 'vault.integrity_ok' : 'vault.integrity_bad'), tone: item.intact ? Tone.mint : Tone.amber),
      Tag(item.isShared ? t('vault.shared', {'n': item.privacyStatus.replaceAll('shared_with_', '')}) : t('vault.private'), tone: item.isShared ? Tone.amber : Tone.mint),
    ]);
  }
}

Future<bool?> confirmDelete(BuildContext context, String title, String body) => showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
          TextButton(key: const Key('confirm_delete_saved'), onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('common.delete'))),
        ],
      ),
    );

/// Sharing is her choice, one recording and one service at a time. She gets a one-time pass to hand over herself.
Future<void> shareRecording(BuildContext context, Future<String> Function(int providerId) share) async {
  final providers = await guard(context, () => Api.instance.providersAll());
  if (providers == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.cream,
    builder: (ctx) {
      String? pass;
      return StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (pass == null) ...[
                Text(ctx.t('story.share'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Notice(ctx.t('share.choose'), tone: Tone.lilac),
                for (final p in providers)
                  RowCard(
                    icon: Icons.business_outlined,
                    title: '${(p as Map)['name']}',
                    subtitle: '${p['area']}',
                    onTap: () async {
                      final r = await guard(ctx, () => share(p['id'] as int));
                      if (r != null) setS(() => pass = r);
                    },
                  ),
              ] else ...[
                Text(ctx.t('share.pass_title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                gap(),
                Center(child: SelectableText(pass!, style: const TextStyle(fontSize: 38, letterSpacing: 4, fontWeight: FontWeight.w700, color: Palette.purple))),
                Notice(ctx.t('share.pass_body')),
              ],
            ]),
          ),
        ),
      );
    },
  );
}
