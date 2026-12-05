import 'package:adera_mobile/views/queued_requests.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/models/outbox_item.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/views/evidence_vault.dart';
import 'package:adera_mobile/views/playback.dart';
import 'package:adera_mobile/views/tell_story.dart';
import 'package:adera_mobile/views/welcome.dart';
import 'package:adera_mobile/widgets.dart';

/// "Saved on this phone": recordings made without a connection or kept to send later.
/// Each shows its status. Nothing is sent until she taps Send (or Send all).
class OutboxScreen extends StatefulWidget {
  const OutboxScreen({super.key, this.controller});
  final OfflineSyncController? controller;
  @override
  State<OutboxScreen> createState() => _OutboxScreenState();
}

class _OutboxScreenState extends State<OutboxScreen> {
  late final OfflineSyncController sync = widget.controller ?? OfflineSyncController.instance;

  @override
  void initState() {
    super.initState();
    sync.load();
    SupportRequestController.instance.load().then((_) => SupportRequestController.instance.flush());
  }

  Future<void> send(OutboxItem i) async {
    final s = await sync.send(i.id);
    if (!mounted) return;
    if (s == SyncStatus.requiresAction && i.lastError == 'sync.err.sign_in') await _askSignIn();
  }

  Future<void> sendAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('sync.send_all_title')),
        content: Text(ctx.t('sync.send_all_body', {'n': '${sync.pending}'})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
          FilledButton(key: const Key('confirm_send_all'), onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('sync.send_all'))),
        ],
      ),
    );
    if (ok == true) {
      await sync.sendAll();
      if (mounted && sync.items.any((i) => i.lastError == 'sync.err.sign_in')) await _askSignIn();
    }
  }

  Future<void> _askSignIn() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.cream,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(ctx.t('sync.sign_in_first'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          gap(6),
          Text(ctx.t('sync.sign_in_first_body'), style: const TextStyle(color: Palette.muted)),
          gap(14),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInScreen()));
            },
            child: Text(ctx.t('welcome.sign_in')),
          ),
        ]),
      ),
    );
  }

  Future<void> remove(OutboxItem i) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('sync.delete_title')),
        content: Text(ctx.t(i.status == SyncStatus.synced ? 'sync.delete_sent_body' : 'sync.delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
          TextButton(key: const Key('confirm_remove'), onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('common.delete'))),
        ],
      ),
    );
    if (yes == true) await sync.remove(i.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: sync,
        builder: (context, _) => AderaPage(
          title: context.t('sync.title'),
          heading: context.t('sync.heading'),
          subtitle: context.t('sync.subtitle'),
          bottom: sync.pending > 0
              ? FilledButton.icon(key: const Key('send_all'), onPressed: sendAll, icon: const Icon(Icons.cloud_upload_outlined), label: Text(context.t('sync.send_all')))
              : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!sync.loaded) const Center(child: CircularProgressIndicator()),
            // Recording here works with no connection and without signing in: it is kept on this phone.
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('outbox_record_story'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VoiceRecordingScreen())),
                  icon: const Icon(Icons.mic_none),
                  label: Text(context.t('sync.record_story')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('outbox_record_evidence'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecordAudioEvidenceScreen())),
                  icon: const Icon(Icons.graphic_eq),
                  label: Text(context.t('sync.record_evidence')),
                ),
              ),
            ]),
            gap(14),
            if (sync.loaded && sync.items.isEmpty) Text(context.t('sync.empty'), style: const TextStyle(color: Palette.muted)),
            for (final i in sync.items) _ItemCard(item: i, onSend: () => send(i), onRemove: () => remove(i), loader: () async => (await sync.audio(i.id))!),
            if (sync.items.any((i) => i.status == SyncStatus.synced))
              TextButton(onPressed: sync.clearSent, child: Text(context.t('sync.clear_sent'))),
            const QueuedRequestsSection(),
            gap(6),
            Notice(context.t('sync.consent_note'), tone: Tone.lilac),
            Notice(context.t('sync.storage_note')),
          ]),
        ),
      );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onSend, required this.onRemove, required this.loader});
  final OutboxItem item;
  final VoidCallback onSend;
  final VoidCallback onRemove;
  final Future<dynamic> Function() loader;

  (Color, Color, IconData) _look() => switch (item.status) {
        SyncStatus.savedLocally => (Palette.lilac, Palette.purple, Icons.phone_android),
        SyncStatus.waitingForConnection => (Palette.amber, Palette.amberInk, Icons.cloud_off),
        SyncStatus.uploading => (Palette.lilac, Palette.purple, Icons.cloud_upload_outlined),
        SyncStatus.synced => (Palette.mint, Palette.mintInk, Icons.cloud_done_outlined),
        SyncStatus.failed => (const Color(0xFFFDECE7), Palette.danger, Icons.error_outline),
        SyncStatus.requiresAction => (Palette.amber, Palette.amberInk, Icons.touch_app_outlined),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = _look();
    final kind = context.t(item.kind == 'audio_evidence' ? 'sync.kind.evidence' : 'sync.kind.story');
    final canSend = item.status == SyncStatus.savedLocally || item.status == SyncStatus.failed ||
        item.status == SyncStatus.requiresAction || item.status == SyncStatus.waitingForConnection;
    return Container(
      key: Key('outbox_${item.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title.isEmpty ? kind : item.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text('${context.t('sync.recorded')} ${context.lang.date(item.recordedAt)} · ${context.lang.duration(item.durationMs)} · ${context.lang.size(item.sizeBytes)}',
                  style: const TextStyle(fontSize: 13, color: Palette.muted)),
            ]),
          ),
        ]),
        gap(8),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (item.status == SyncStatus.uploading)
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
              else
                Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(context.t(kSyncStatusKeys[item.status]!), key: Key('status_${item.id}'), style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
            ]),
          ),
        ]),
        if (item.lastError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t(item.lastError!), style: const TextStyle(fontSize: 13.5))),
        if (item.status == SyncStatus.synced && item.syncedAt != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('sync.sent_at', {'when': context.lang.date(item.syncedAt!)}), style: const TextStyle(fontSize: 13, color: Palette.muted))),
        if (item.hasAudioOnPhone) ...[gap(8), PlaybackBar(loader: () async => await loader(), mime: item.mime, durationMs: item.durationMs)],
        gap(8),
        Row(children: [
          if (canSend)
            Expanded(child: FilledButton(key: Key('send_${item.id}'), onPressed: onSend, child: Text(context.t(item.status == SyncStatus.savedLocally ? 'sync.send' : 'common.try_again')))),
          if (canSend) const SizedBox(width: 10),
          Expanded(child: OutlinedButton(key: Key('remove_${item.id}'), onPressed: item.status == SyncStatus.uploading ? null : onRemove, child: Text(context.t('common.delete')))),
        ]),
      ]),
    );
  }
}
