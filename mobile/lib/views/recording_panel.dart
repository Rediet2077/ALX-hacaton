import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/recording_controller.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// Bars that move with her voice. Purely visual.
class WaveformPainter extends CustomPainter {
  WaveformPainter(this.levels, this.color);
  final List<double> levels;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color..strokeCap = StrokeCap.round..strokeWidth = 4;
    const n = 48;
    final step = size.width / n;
    for (var i = 0; i < n; i++) {
      final idx = levels.length - n + i;
      final v = idx >= 0 && idx < levels.length ? levels[idx] : 0.04;
      final h = (size.height * v).clamp(3.0, size.height);
      final x = step * i + step / 2;
      canvas.drawLine(Offset(x, size.height / 2 - h / 2), Offset(x, size.height / 2 + h / 2), p);
    }
  }

  @override
  bool shouldRepaint(WaveformPainter oldDelegate) => true;
}

/// The recording screen body used for both "Tell your story" and "Record audio evidence".
/// Large buttons, few words, one thing to do at a time.
class RecordingPanel extends StatelessWidget {
  const RecordingPanel({super.key, required this.c, required this.onSave, this.beforeSave, this.onSaveLocal, this.onOpenOutbox});
  final RecordingController c;
  final Future<void> Function() onSave;
  final Widget? beforeSave;
  /// Keep it on this phone to send later (offline). Hidden when null.
  final Future<void> Function()? onSaveLocal;
  final VoidCallback? onOpenOutbox;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: c, builder: (context, _) => _body(context));

  Widget _timer(BuildContext context) => Center(
        child: Text(context.lang.duration(c.elapsedMs),
            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, color: Palette.purple, fontFeatures: [FontFeature.tabularFigures()])),
      );

  Widget _round(IconData icon, String label, VoidCallback onTap, {Color color = Palette.purple, double size = 72, Key? key}) => Column(children: [
        Semantics(
          button: true,
          label: label,
          child: Material(
            key: key,
            color: color,
            shape: const CircleBorder(),
            child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: SizedBox(width: size, height: size, child: Icon(icon, color: Colors.white, size: size * 0.5))),
          ),
        ),
        gap(6),
        Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ]);

  Widget _body(BuildContext context) {
    switch (c.state) {
      case RecState.idle:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          gap(10),
          if (c.errorKey != null) Notice(context.t(c.errorKey!), tone: Tone.amber),
          Center(child: _round(Icons.mic, context.t('rec.start'), c.start, size: 128, key: const Key('mic'))),
          gap(14),
          Center(child: Text(context.t('rec.tap_start'), style: const TextStyle(color: Palette.muted))),
        ]);
      case RecState.permissionDenied:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Notice('${context.t('rec.permission_title')}\n${context.t('rec.permission_body')}', tone: Tone.lilac),
          Notice(context.t('rec.denied'), tone: Tone.amber),
          gap(),
          FilledButton(onPressed: c.start, child: Text(context.t('rec.allow'))),
          gap(8),
          OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(context.t('common.back'))),
        ]);
      case RecState.recording:
      case RecState.paused:
      case RecState.interrupted:
        final live = c.state == RecState.recording;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          gap(6),
          if (c.state == RecState.interrupted) Notice(context.t('rec.interrupted'), tone: Tone.amber),
          Center(child: Text(context.t(live ? 'rec.recording' : 'rec.paused'), style: TextStyle(fontSize: 18, color: live ? Palette.danger : Palette.muted, fontWeight: FontWeight.w600))),
          _timer(context),
          gap(8),
          SizedBox(height: 70, child: CustomPaint(painter: WaveformPainter(c.levels, live ? Palette.terracotta : Palette.line))),
          gap(20),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            if (live) _round(Icons.pause, context.t('rec.pause'), c.pause, key: const Key('pause')) else _round(Icons.mic, context.t('rec.resume'), c.resume, key: const Key('resume')),
            _round(Icons.stop, context.t('rec.stop'), c.stop, color: Palette.danger, key: const Key('stop')),
          ]),
        ]);
      case RecState.recorded:
      case RecState.uploading:
      case RecState.failed:
        final busy = c.state == RecState.uploading;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t('rec.review_title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          gap(8),
          Center(child: Text(context.lang.duration(c.elapsedMs), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: Palette.purple))),
          gap(8),
          Center(child: _round(c.playing ? Icons.pause : Icons.play_arrow, context.t(c.playing ? 'rec.pause' : 'rec.play'), c.togglePlay, key: const Key('play'))),
          gap(14),
          if (c.state == RecState.failed) ...[
            Notice(context.t(c.errorKey ?? 'rec.failed'), tone: Tone.amber),
            Notice(context.t('rec.slow'), tone: Tone.lilac),
          ],
          if (beforeSave != null) beforeSave!,
          if (busy) ...[
            LinearProgressIndicator(value: c.progress == 0 ? null : c.progress, minHeight: 8, borderRadius: BorderRadius.circular(4), color: Palette.purple),
            gap(6),
            Center(child: Text(context.t('rec.uploading', {'percent': '${(c.progress * 100).round()}'}))),
          ] else ...[
            FilledButton(key: const Key('save'), onPressed: onSave, child: Text(context.t(c.state == RecState.failed ? 'common.try_again' : 'rec.save'))),
            gap(8),
            if (onSaveLocal != null) ...[
              OutlinedButton.icon(
                key: const Key('save_local'),
                onPressed: onSaveLocal,
                icon: const Icon(Icons.phone_android),
                label: Text(context.t('sync.save_on_phone')),
              ),
              gap(8),
            ],
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () async { await c.discard(); }, child: Text(context.t('rec.rerecord')))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(onPressed: () => _confirmDelete(context), child: Text(context.t('common.delete')))),
            ]),
          ],
        ]);
      case RecState.saved:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          gap(10),
          const Center(child: Icon(Icons.check_circle, color: Palette.teal, size: 84)),
          gap(8),
          Notice(context.t('rec.saved'), tone: Tone.mint),
          Notice(context.t('rec.private'), tone: Tone.lilac),
        ]);
      case RecState.savedLocally:
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          gap(10),
          const Center(child: Icon(Icons.phone_android, color: Palette.teal, size: 84)),
          gap(8),
          Notice(context.t('sync.saved_on_phone'), tone: Tone.mint),
          Notice(context.t('sync.not_sent_yet'), tone: Tone.lilac),
          if (onOpenOutbox != null) OutlinedButton(key: const Key('open_outbox'), onPressed: onOpenOutbox, child: Text(context.t('sync.open'))),
        ]);
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('rec.delete_title')),
        content: Text(ctx.t('rec.delete_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
          TextButton(key: const Key('confirm_delete'), onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('common.delete'))),
        ],
      ),
    );
    if (yes == true) await c.discard();
  }
}
