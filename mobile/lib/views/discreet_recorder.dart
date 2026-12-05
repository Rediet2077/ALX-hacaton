import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/discreet_recorder_controller.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/services/audio_recording_service.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/views/outbox_screen.dart';
import 'package:adera_mobile/widgets.dart';

/// A plain "voice memo" screen. Few words, nothing that says what it is for.
/// Recording starts only when she taps Start, and the red "Recording" mark stays on screen the whole time.
/// Clips are kept on this phone, encrypted, in "Saved on this phone". Nothing is sent from here.
class DiscreetRecorderScreen extends StatefulWidget {
  const DiscreetRecorderScreen({super.key, this.controller});
  /// For tests. The app builds its own with the real microphone.
  final DiscreetRecorderController? controller;
  @override
  State<DiscreetRecorderScreen> createState() => _DiscreetRecorderScreenState();
}

class _DiscreetRecorderScreenState extends State<DiscreetRecorderScreen> {
  late final DiscreetRecorderController c;
  late String _lang;

  @override
  void initState() {
    super.initState();
    c = widget.controller ??
        DiscreetRecorderController(
          rec: RecordingController(recorder: MediaPorts.recorder(), player: MediaPorts.player()),
          keep: (bytes, mime, ms, at) => OfflineSyncController.instance
              .saveLocal(kind: 'audio_evidence', bytes: bytes, mime: mime, durationMs: ms, language: _lang, recordedAt: at),
        );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lang = context.lang.code;
  }

  @override
  void dispose() {
    // Back, quick exit or auto-lock while recording: stop and keep what was recorded. This finishes after the screen is gone.
    c.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: c,
        builder: (context, _) => AderaPage(
          title: context.t('discreet.title'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (c.active) _indicator(context),
            gap(28),
            Center(
              child: Text(context.lang.duration(c.elapsedMs),
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w600, color: Palette.ink, fontFeatures: [FontFeature.tabularFigures()])),
            ),
            gap(28),
            ..._controls(context),
            if (c.errorKey != null) ...[gap(12), Notice(context.t(c.errorKey!), tone: Tone.amber)],
            if (c.state == RecState.permissionDenied) ...[gap(12), Notice(context.t('rec.denied'), tone: Tone.amber)],
            if (c.keptCount > 0) ...[
              gap(16),
              Text(context.t('discreet.kept_count', {'n': '${c.keptCount}'}), key: const Key('discreet_kept'), textAlign: TextAlign.center, style: const TextStyle(color: Palette.muted)),
              TextButton(
                key: const Key('discreet_outbox'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OutboxScreen())),
                child: Text(context.t('sync.open')),
              ),
            ],
            gap(24),
            if (!c.active) ...[
              Notice(context.t('discreet.how'), tone: Tone.lilac),
              Notice(context.t('discreet.limits'), tone: Tone.amber),
            ],
          ]),
        ),
      );

  /// Always visible while the microphone is in use. The phone may show its own microphone sign too.
  Widget _indicator(BuildContext context) => Semantics(
        liveRegion: true,
        label: context.t(c.state == RecState.recording ? 'discreet.recording' : 'discreet.paused'),
        child: Container(
          key: const Key('discreet_indicator'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xFFFBE9E5), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c.state == RecState.recording ? const Color(0xFFD32F2F) : Palette.muted, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(context.t(c.state == RecState.recording ? 'discreet.recording' : 'discreet.paused'),
                style: const TextStyle(fontWeight: FontWeight.w600, color: Palette.danger)),
          ]),
        ),
      );

  List<Widget> _controls(BuildContext context) {
    if (!c.active) {
      return [
        FilledButton.icon(
          key: const Key('discreet_start'),
          onPressed: c.start,
          icon: const Icon(Icons.fiber_manual_record),
          label: Text(context.t(c.keptCount > 0 ? 'discreet.again' : 'discreet.start')),
        ),
      ];
    }
    final paused = c.state != RecState.recording;
    return [
      FilledButton.icon(
        key: const Key('discreet_stop'),
        onPressed: c.stopAndKeep,
        icon: const Icon(Icons.stop),
        label: Text(context.t('discreet.stop')),
      ),
      gap(10),
      OutlinedButton.icon(
        key: const Key('discreet_pause'),
        onPressed: paused ? c.resume : c.pause,
        icon: Icon(paused ? Icons.play_arrow : Icons.pause),
        label: Text(context.t(paused ? 'discreet.resume' : 'discreet.pause')),
      ),
    ];
  }
}
