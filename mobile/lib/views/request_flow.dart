import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:adera_mobile/views/queued_requests.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/illustrations.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';
import 'package:adera_mobile/views/questions.dart';

/// Step 1 of asking a service for help: her request. Shares ONE topic only; nothing else can be seen.
class RequestScreen extends StatefulWidget {
  const RequestScreen({super.key, required this.provider});
  final Map<String, dynamic> provider;
  @override
  State<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends State<RequestScreen> {
  List<dynamic>? questions;
  Map<String, dynamic>? answers;
  bool complete = false;

  String get part => widget.provider['type'] as String;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final q = await guard(context, () => SupportRequestController.instance.questions());
    if (!mounted) return;
    final parts = await guard(context, () => SupportRequestController.instance.myParts());
    if (!mounted || q == null || parts == null) return;
    final p = Map<String, dynamic>.from(parts[part] as Map);
    setState(() {
      questions = q[part] as List<dynamic>;
      answers = Map<String, dynamic>.from(p['answers'] as Map);
      complete = p['next'] == -1;
    });
  }

  String label(Map q) {
    final v = answers![q['id']];
    return v == null ? context.t('request_flow.not_answered') : (q['options'] as List)[(v as int) - 1] as String;
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('request_flow.request_support'),
        heading: context.t('request_flow.your_request'),
        subtitle: context.t('request_flow.to_name', {'name': '${widget.provider['name']}'}),
        bottom: FilledButton(
          onPressed: complete
              ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReviewScreen(provider: widget.provider, questions: questions!, answers: answers!)))
              : null,
          child: Text(context.t('request_flow.review_request')),
        ),
        child: questions == null
            ? const Center(child: CircularProgressIndicator())
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('request_flow.will_see_only', {'part': context.t('part.$part')}), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                gap(8),
                for (final q in questions!)
                  RowCard(icon: Icons.check_circle_outline, title: (q as Map)['text'] as String, subtitle: label(q)),
                if (!complete) Notice(context.t('request_flow.answer_the_short_questions_for')),
                OutlinedButton(
                  onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AskScreen(part: part, questions: questions!, answered: answers!)));
                    load();
                  },
                  child: Text(complete ? context.t('request_flow.change_answers') : context.t('request_flow.answer_questions')),
                ),
                Notice(context.t('request_flow.nothing_else_about_you_can'), tone: Tone.mint),
              ]),
      );
}

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.provider, required this.questions, required this.answers});
  final Map<String, dynamic> provider;
  final List<dynamic> questions;
  final Map<String, dynamic> answers;
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool busy = false;

  Future<void> submit() async {
    setState(() => busy = true);
    final part = widget.provider['type'] as String;
    String? pass;
    Object? err;
    try {
      pass = await SupportRequestController.instance.submit(part, widget.provider);
    } catch (e) {
      err = e;
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (err != null && !SupportRequestController.offline(err)) {
      await guard<void>(context, () => Future<void>.error(err!)); // the usual message (or back to sign in)
      return;
    }
    if (err != null && await _offlineChoice()) {
      await SupportRequestController.instance.queueForLater(part, widget.provider);
      if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => QueuedScreen(provider: widget.provider)));
      return;
    }
    final p = pass;
    if (p != null && mounted) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordedScreen(provider: widget.provider, pass: p)));
    }
  }

  /// No connection. Only her explicit yes queues it; otherwise nothing is sent.
  Future<bool> _offlineChoice() async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.t('support.offline_title')),
          content: Text(context.t('support.offline_body', {'name': '${widget.provider['name']}'})),
          actions: [
            TextButton(key: const Key('queue_no'), onPressed: () => Navigator.pop(ctx, false), child: Text(context.t('support.offline_no'))),
            FilledButton(key: const Key('queue_yes'), onPressed: () => Navigator.pop(ctx, true), child: Text(context.t('support.offline_yes'))),
          ],
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context) {
    final part = widget.provider['type'] as String;
    return AderaPage(
      title: context.t('request_flow.review'),
      heading: context.t('request_flow.check_before_sending'),
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? context.t('common.please_wait') : context.t('request_flow.submit'))),
        TextButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: Text(context.t('request_flow.cancel_do_not_send'))),
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RowCard(icon: Icons.business_outlined, title: context.t('request_flow.to'), subtitle: widget.provider['name'] as String),
        RowCard(icon: Icons.visibility_outlined, title: context.t('request_flow.what_they_will_see'), subtitle: context.t('request_flow.n_answers_about', {'n': '${widget.answers.length}', 'part': context.t('part.$part')})),
        RowCard(icon: Icons.key_outlined, title: context.t('request_flow.how_it_works'), subtitle: context.t('request_flow.you_get_a_one_time')),
        RowCard(icon: Icons.block, title: context.t('request_flow.you_stay_in_control'), subtitle: context.t('request_flow.you_can_stop_access_at')),
        Notice(context.t('safety.legal_note')),
      ]),
    );
  }
}

class RecordedScreen extends StatelessWidget {
  const RecordedScreen({super.key, required this.provider, required this.pass});
  final Map<String, dynamic> provider;
  final String pass;

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('request_flow.confirmation'),
        back: false,
        bottom: Column(mainAxisSize: MainAxisSize.min, children: [
          FilledButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: Text(context.t('request_flow.back_to_home'))),
        ]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          gap(10),
          Align(alignment: Alignment.centerLeft, child: aderaLogo(size: 64)),
          gap(10),
          Text(context.t('request_flow.request_recorded'), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          Wrap(children: [Tag(context.t('request_flow.recorded')), Tag(context.t('request_flow.not_sent_give_them_the'), tone: Tone.amber)]),
          gap(12),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Palette.lilac, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              SelectableText(pass, style: const TextStyle(fontSize: 38, letterSpacing: 4, fontWeight: FontWeight.w700, color: Palette.purple)),
              Text(context.t('request_flow.your_one_time_pass'), style: TextStyle(color: Palette.muted)),
            ]),
          ),
          Notice(context.t('request_flow.give_pass', {'name': '${provider['name']}', 'part': context.t('part.${provider['type']}')})),
        ]),
      );
}
