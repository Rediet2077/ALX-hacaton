import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// Support requests she confirmed without a connection, and the passes they produced.
class QueuedRequestsSection extends StatelessWidget {
  const QueuedRequestsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final c = SupportRequestController.instance;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (c.queue.isEmpty && c.pendingAnswers.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          gap(10),
          Text(context.t('support.queue_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          gap(6),
          if (c.pendingAnswers.values.any((m) => m.isNotEmpty))
            Notice(context.t('support.answers_on_phone', {'n': '${c.pendingAnswers.values.fold<int>(0, (a, m) => a + m.length)}'}), tone: Tone.amber),
          for (final q in c.queue) _QueuedCard(q: q),
          if (c.waiting > 0 && !Api.instance.signedIn) Notice(context.t('support.sign_in_to_send'), tone: Tone.amber),
        ]);
      },
    );
  }
}

class _QueuedCard extends StatelessWidget {
  const _QueuedCard({required this.q});
  final QueuedRequest q;

  Future<void> remove(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.t(q.sent ? 'support.remove_pass_title' : 'support.cancel_title')),
        content: Text(context.t(q.sent ? 'support.remove_pass_body' : 'support.cancel_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.t('shell.keep_it'))),
          TextButton(key: const Key('queued_remove_yes'), onPressed: () => Navigator.pop(ctx, true), child: Text(context.t(q.sent ? 'support.remove' : 'support.cancel'))),
        ],
      ),
    );
    if (yes == true) await SupportRequestController.instance.remove(q);
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${q.provider['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          Text('${context.t('part.${q.part}')} · ${context.lang.date(q.confirmedAt.toLocal())}', style: const TextStyle(color: Palette.muted)),
          gap(6),
          Wrap(children: [
            Tag(context.t(q.sent ? 'support.st.sent' : q.error != null ? 'support.st.refused' : 'support.st.waiting'),
                tone: q.sent ? Tone.mint : q.error != null ? Tone.danger : Tone.amber),
          ]),
          if (q.error != null) Text(context.t(q.error!), style: const TextStyle(color: Palette.danger)),
          if (q.sent) ...[
            gap(8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Palette.lilac, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                SelectableText(q.pass!, key: const Key('queued_pass'), style: const TextStyle(fontSize: 30, letterSpacing: 4, fontWeight: FontWeight.w700, color: Palette.purple)),
                Text(context.t('request_flow.your_one_time_pass'), style: const TextStyle(color: Palette.muted)),
              ]),
            ),
            Text(context.t('request_flow.give_pass', {'name': '${q.provider['name']}', 'part': context.t('part.${q.part}')}), style: const TextStyle(fontSize: 13.5)),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => remove(context), child: Text(context.t(q.sent ? 'support.remove' : 'support.cancel'))),
          ),
        ]),
      );
}

/// Shown after she chose "send when connected".
class QueuedScreen extends StatelessWidget {
  const QueuedScreen({super.key, required this.provider});
  final Map<String, dynamic> provider;

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('request_flow.confirmation'),
        back: false,
        heading: context.t('support.queued_heading'),
        subtitle: context.t('support.queued_body', {'name': '${provider['name']}'}),
        bottom: FilledButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: Text(context.t('request_flow.back_to_home'))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(children: [Tag(context.t('support.st.waiting'), tone: Tone.amber)]),
          gap(8),
          Notice(context.t('support.queued_where'), tone: Tone.lilac),
          Notice(context.t('support.queued_cancel')),
        ]),
      );
}
