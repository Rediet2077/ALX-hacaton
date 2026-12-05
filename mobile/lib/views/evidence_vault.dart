import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/audio_evidence_controller.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/models/media.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/audio_recording_service.dart';
import 'package:adera_mobile/services/evidence_integrity_service.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/views/discreet_recorder.dart';
import 'package:adera_mobile/views/evidence.dart';
import 'package:adera_mobile/views/playback.dart';
import 'package:adera_mobile/views/recording_panel.dart';
import 'package:adera_mobile/views/shell.dart';
import 'package:adera_mobile/widgets.dart';

/// The Evidence Vault: sealed files and audio in one list, with filters. Nothing here is shared unless she shares it.
class EvidenceVaultScreen extends StatefulWidget {
  const EvidenceVaultScreen({super.key});
  @override
  State<EvidenceVaultScreen> createState() => _EvidenceVaultScreenState();
}

class _EvidenceVaultScreenState extends State<EvidenceVaultScreen> {
  final ctl = EvidenceController();
  static const filters = [('all', 'vault.all'), ('image', 'vault.images'), ('document', 'vault.documents'), ('audio', 'vault.audio')];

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

  IconData _icon(String t) => switch (t) { 'audio' => Icons.graphic_eq, 'image' => Icons.image_outlined, _ => Icons.description_outlined };

  Future<void> uploadFile() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.audio, withData: true);
    final f = picked?.files.single;
    if (f == null || f.bytes == null || !mounted) return;
    final ext = (f.extension ?? '').toLowerCase();
    const mimes = {'mp3': 'audio/mpeg', 'm4a': 'audio/mp4', 'mp4': 'audio/mp4', 'aac': 'audio/aac', 'wav': 'audio/wav', 'ogg': 'audio/ogg', 'opus': 'audio/ogg', 'webm': 'audio/webm', '3gp': 'audio/3gpp'};
    final mime = mimes[ext];
    if (mime == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('rec.rejected'))));
      return;
    }
    final lang = context.lang.code;
    final r = await guard(context, () => Api.instance.uploadAudioEvidence(f.bytes!, mime, 0, lang, title: f.name, sha256: EvidenceIntegrityService.sha256Hex(f.bytes!)));
    if (r != null) ctl.load();
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('shell.my_evidence'),
        heading: context.t('shell.my_evidence'),
        child: ListenableBuilder(
          listenable: ctl,
          builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final f in filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(key: Key('filter_${f.$1}'), label: Text(context.t(f.$2)), selected: ctl.filter == f.$1, selectedColor: Palette.lilac, onSelected: (_) => ctl.setFilter(f.$1)),
                  ),
              ]),
            ),
            gap(10),
            FilledButton.icon(
              key: const Key('record_evidence'),
              onPressed: () async {
                if (!await needCase(context) || !context.mounted) return;
                await push(context, const RecordAudioEvidenceScreen());
                ctl.load();
              },
              icon: const Icon(Icons.mic),
              label: Text(context.t('vault.record_audio')),
            ),
            gap(8),
            OutlinedButton.icon(
              key: const Key('vault_discreet'),
              onPressed: () => push(context, const DiscreetRecorderScreen()),
              icon: const Icon(Icons.notes),
              label: Text(context.t('discreet.home_title')),
            ),
            gap(8),
            OutlinedButton.icon(
              onPressed: () async { if (await needCase(context)) await uploadFile(); },
              icon: const Icon(Icons.upload_file),
              label: Text(context.t('vault.upload_audio')),
            ),
            gap(8),
            OutlinedButton.icon(
              onPressed: () async { if (await needCase(context) && context.mounted) { await push(context, const EvidenceScreen()); ctl.load(); } },
              icon: const Icon(Icons.lock_outline),
              label: Text(context.t('vault.seal_file')),
            ),
            gap(10),
            if (ctl.loading) const Center(child: CircularProgressIndicator()),
            if (!ctl.loading && ctl.items.isEmpty) Text(context.t('vault.empty'), style: const TextStyle(color: Palette.muted)),
            for (final i in ctl.items)
              RowCard(
                icon: _icon(i.type),
                title: i.title.isEmpty ? context.lang.date(i.createdAt) : i.title,
                subtitle: [
                  if (i.isAudio) '${context.t('vault.audio')} · ${context.lang.duration(i.durationMs)}',
                  context.lang.date(i.createdAt),
                  context.lang.size(i.sizeBytes),
                  context.t('vault.saved'),
                  context.t(i.integrityStatus == 'ok' ? 'vault.integrity_ok' : 'vault.integrity_bad'),
                  i.privacyStatus == 'private' ? context.t('vault.private') : context.t('vault.shared', {'n': i.privacyStatus.replaceAll('shared_with_', '')}),
                ].join(' · '),
                onTap: i.isAudio ? () async { await push(context, EvidenceDetailsScreen(id: i.id)); ctl.load(); } : null,
              ),
          ]),
        ),
      );
}

/// Record audio, add a title and notes, then save. Saving seals it.
class RecordAudioEvidenceScreen extends StatefulWidget {
  const RecordAudioEvidenceScreen({super.key});
  @override
  State<RecordAudioEvidenceScreen> createState() => _RecordAudioEvidenceScreenState();
}

class _RecordAudioEvidenceScreenState extends State<RecordAudioEvidenceScreen> {
  late final RecordingController rec = RecordingController(recorder: MediaPorts.recorder(), player: MediaPorts.player());
  final title = TextEditingController();
  final notes = TextEditingController();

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
    await rec.save((bytes, mime, ms, sha, onProgress) => Api.instance
        .uploadAudioEvidence(bytes, mime, ms, lang, title: title.text, notes: notes.text, sha256: sha, onProgress: onProgress));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: rec,
        builder: (context, _) => AderaPage(
          title: context.t('vault.record_audio'),
          bottom: rec.state == RecState.saved || rec.state == RecState.savedLocally ? FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t('common.continue'))) : null,
          child: RecordingPanel(
            c: rec,
            onSave: save,
            onSaveLocal: () {
              final lang = context.lang.code;
              return rec.saveLocally((bytes, mime, ms, at) => OfflineSyncController.instance.saveLocal(
                  kind: 'audio_evidence', bytes: bytes, mime: mime, durationMs: ms, language: lang, recordedAt: at, title: title.text, notes: notes.text));
            },
            beforeSave: rec.state == RecState.uploading
                ? null
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TextField(controller: title, decoration: InputDecoration(labelText: context.t('aev.title_label'))),
                    gap(8),
                    TextField(controller: notes, maxLines: 3, decoration: InputDecoration(labelText: context.t('aev.notes_label'))),
                    Notice(context.t('aev.seal_note'), tone: Tone.lilac),
                  ]),
          ),
        ),
      );
}

/// One saved audio item: listen, see its status, check it is unchanged, share with one service, or delete.
class EvidenceDetailsScreen extends StatefulWidget {
  const EvidenceDetailsScreen({super.key, required this.id});
  final int id;
  @override
  State<EvidenceDetailsScreen> createState() => _EvidenceDetailsScreenState();
}

class _EvidenceDetailsScreenState extends State<EvidenceDetailsScreen> {
  final ctl = AudioEvidenceController();
  AudioEvidence? item;
  String? verdictKey;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final a = await guard(context, () => ctl.get(widget.id));
    if (a != null && mounted) setState(() => item = a);
  }

  Future<void> verify() async {
    final ok = await guard(context, () => ctl.verify(widget.id));
    if (ok != null && mounted) {
      setState(() => verdictKey = ok ? 'aev.verify_ok' : 'aev.verify_bad');
      load();
    }
  }

  Future<void> delete() async {
    final yes = await confirmDelete(context, context.t('aev.delete_saved'), context.t('aev.delete_saved_body'));
    if (yes != true || !mounted) return;
    final ok = await guard(context, () async { await ctl.delete(widget.id); return true; });
    if (ok == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final a = item;
    return AderaPage(
      title: context.t('aev.details'),
      heading: a == null ? null : (a.title.isEmpty ? context.lang.date(a.createdAt) : a.title),
      child: a == null
          ? const Center(child: CircularProgressIndicator())
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PlaybackBar(loader: () => Api.instance.audioEvidenceAudio(a.id), mime: a.mime, durationMs: a.durationMs),
              gap(8),
              MediaFacts(item: a),
              if (a.notes.isNotEmpty) ...[gap(8), Text(a.notes, style: const TextStyle(fontSize: 16))],
              Notice(context.t('vault.integrity_note'), tone: Tone.lilac),
              if (verdictKey != null) Notice(context.t(verdictKey!), tone: verdictKey == 'aev.verify_ok' ? Tone.mint : Tone.amber),
              OutlinedButton(key: const Key('verify'), onPressed: verify, child: Text(context.t('aev.verify'))),
              gap(8),
              OutlinedButton.icon(onPressed: () => shareRecording(context, (pid) async { final p = await ctl.share(a.id, pid); load(); return p; }), icon: const Icon(Icons.share_outlined), label: Text(context.t('story.share'))),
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
}
