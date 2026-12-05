import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/controllers/voice_story_controller.dart';
import 'package:adera_mobile/models/media.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/audio_recording_service.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/views/playback.dart';
import 'package:adera_mobile/views/recording_panel.dart';
import 'package:adera_mobile/views/shell.dart';
import 'package:adera_mobile/widgets.dart';

/// "Tell your story": a calm intro, one big button, and her saved recordings.
class TellStoryScreen extends StatefulWidget {
  const TellStoryScreen({super.key});
  @override
  State<TellStoryScreen> createState() => _TellStoryScreenState();
}

class _TellStoryScreenState extends State<TellStoryScreen> {
  final ctl = VoiceStoryController();

  @override
  void initState() {
    super.initState();
    ctl.load();
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('story.title'),
        heading: context.t('story.intro_heading'),
        subtitle: context.t('story.intro_body'),
        bottom: FilledButton.icon(
          key: const Key('start_story'),
          onPressed: () async {
            await push(context, const VoiceRecordingScreen());
            ctl.load();
          },
          icon: const Icon(Icons.mic),
          label: Text(context.t('rec.start')),
        ),
        child: ListenableBuilder(
          listenable: ctl,
          builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Notice(context.t('story.intro_note'), tone: Tone.lilac),
            gap(8),
            Text(context.t('story.my_recordings'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            gap(8),
            if (ctl.loading) const Center(child: CircularProgressIndicator()),
            if (!ctl.loading && ctl.stories.isEmpty) Text(context.t('story.none'), style: const TextStyle(color: Palette.muted)),
            for (final s in ctl.stories)
              RowCard(
                icon: Icons.graphic_eq,
                title: s.title.isEmpty ? context.lang.date(s.createdAt) : s.title,
                subtitle: '${context.lang.duration(s.durationMs)} · ${context.lang.size(s.sizeBytes)} · ${context.t(s.intact ? 'vault.integrity_ok' : 'vault.integrity_bad')}',
                onTap: () async {
                  await push(context, StoryDetailsScreen(story: s, ctl: ctl));
                  ctl.load();
                },
              ),
          ]),
        ),
      );
}

/// Record, listen, delete or record again, then save.
class VoiceRecordingScreen extends StatefulWidget {
  const VoiceRecordingScreen({super.key});
  @override
  State<VoiceRecordingScreen> createState() => _VoiceRecordingScreenState();
}

class _VoiceRecordingScreenState extends State<VoiceRecordingScreen> {
  late final RecordingController rec = RecordingController(recorder: MediaPorts.recorder(), player: MediaPorts.player());

  @override
  void dispose() {
    rec.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final lang = context.lang.code;
    if (!Api.instance.signedIn) {
      await needCase(context);
      if (!Api.instance.signedIn || !mounted) return;
    }
    await rec.save((bytes, mime, ms, sha, onProgress) =>
        Api.instance.uploadVoiceStory(bytes, mime, ms, lang, sha256: sha, onProgress: onProgress));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: rec,
        builder: (context, _) => AderaPage(
          title: context.t('story.title'),
          bottom: rec.state == RecState.saved || rec.state == RecState.savedLocally ? FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t('common.continue'))) : null,
          child: RecordingPanel(
            c: rec,
            onSave: save,
            onSaveLocal: () {
              final lang = context.lang.code;
              return rec.saveLocally((bytes, mime, ms, at) => OfflineSyncController.instance
                  .saveLocal(kind: 'voice_story', bytes: bytes, mime: mime, durationMs: ms, language: lang, recordedAt: at));
            },
          ),
        ),
      );
}

/// One saved story: listen, optional words on paper, share with one service, delete.
class StoryDetailsScreen extends StatefulWidget {
  const StoryDetailsScreen({super.key, required this.story, required this.ctl});
  final VoiceStory story;
  final VoiceStoryController ctl;
  @override
  State<StoryDetailsScreen> createState() => _StoryDetailsScreenState();
}

class _StoryDetailsScreenState extends State<StoryDetailsScreen> {
  late VoiceStory s = widget.story;
  final words = TextEditingController();
  bool editing = false;
  String? note;

  @override
  void initState() {
    super.initState();
    words.text = s.transcript ?? '';
  }

  Future<void> saveWords() async {
    final r = await guard(context, () => widget.ctl.setTranscript(s.id, words.text));
    if (r != null && mounted) setState(() { s = r; editing = false; });
  }

  Future<void> auto() async {
    final r = await guard(context, () => widget.ctl.tryTranscribe(s.id));
    if (r == null || !mounted) return;
    setState(() {
      if (r.available && r.story != null) {
        s = r.story!;
        words.text = s.transcript ?? '';
        note = null;
      } else {
        note = context.t('story.auto_unavailable');
      }
    });
  }

  Future<void> delete() async {
    final yes = await confirmDelete(context, context.t('aev.delete_saved'), context.t('aev.delete_saved_body'));
    if (yes != true || !mounted) return;
    final ok = await guard(context, () async { await widget.ctl.delete(s.id); return true; });
    if (ok == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('play.title'),
        heading: s.title.isEmpty ? context.lang.date(s.createdAt) : s.title,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PlaybackBar(loader: () => Api.instance.voiceStoryAudio(s.id), mime: s.mime, durationMs: s.durationMs),
          gap(8),
          MediaFacts(item: s),
          Notice(context.t('vault.integrity_note'), tone: Tone.lilac),
          gap(8),
          Text(context.t('story.transcript_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text(context.t('story.transcript_note'), style: const TextStyle(color: Palette.muted, fontSize: 13.5)),
          gap(8),
          if (s.transcript != null && !editing) ...[
            Text(s.transcript!, style: const TextStyle(fontSize: 16)),
            Tag(context.t(s.transcriptSource == 'automatic_unreviewed' ? 'story.auto_label' : 'story.edited_label'), tone: Tone.amber),
          ],
          if (note != null) Notice(note!, tone: Tone.amber),
          if (editing) ...[
            TextField(controller: words, maxLines: 6),
            gap(8),
            FilledButton(onPressed: saveWords, child: Text(context.t('story.save_words'))),
          ] else ...[
            OutlinedButton(onPressed: () => setState(() => editing = true), child: Text(context.t('story.edit_words'))),
            gap(8),
            OutlinedButton(onPressed: auto, child: Text(context.t('story.try_auto'))),
          ],
          gap(14),
          OutlinedButton.icon(onPressed: () => shareRecording(context, (pid) => widget.ctl.share(s.id, pid)), icon: const Icon(Icons.share_outlined), label: Text(context.t('story.share'))),
          gap(8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Palette.danger, side: const BorderSide(color: Palette.danger)),
            onPressed: delete,
            icon: const Icon(Icons.delete_outline),
            label: Text(context.t('aev.delete_saved')),
          ),
        ]),
      );
}
