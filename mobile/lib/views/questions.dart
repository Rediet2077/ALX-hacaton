import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/strings.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

class QuestionsScreen extends StatefulWidget {
  const QuestionsScreen({super.key});
  @override
  State<QuestionsScreen> createState() => _QuestionsScreenState();
}

class _QuestionsScreenState extends State<QuestionsScreen> {
  Map<String, dynamic>? questions;
  Map<String, dynamic>? parts;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final q = await guard(context, () => SupportRequestController.instance.questions());
    if (!mounted) return;
    final p = await guard(context, () => SupportRequestController.instance.myParts());
    if (mounted) setState(() { questions = q; parts = p; });
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('questions.short_questions'),
        child: questions == null || parts == null
            ? const Center(child: CircularProgressIndicator())
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('questions.choose_a_topic_each_answer'), style: TextStyle(fontSize: 16)),
                gap(),
                for (final part in S.partNames.keys) ...[
                  OutlinedButton(
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AskScreen(part: part, questions: questions![part] as List<dynamic>, answered: Map<String, dynamic>.from((parts![part] as Map)['answers'] as Map))));
                      load();
                    },
                    child: Text('${context.t('part.$part')}${(parts![part] as Map)['next'] == -1 ? '  ✓' : ''}'),
                  ),
                  gap(),
                ],
              ]),
      );
}

/// One question per screen, big buttons.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key, required this.part, required this.questions, required this.answered});
  final String part;
  final List<dynamic> questions;
  final Map<String, dynamic> answered;
  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  late int index = _first();
  int _first() {
    for (var i = 0; i < widget.questions.length; i++) {
      if (!widget.answered.containsKey((widget.questions[i] as Map)['id'])) return i;
    }
    return 0; // all answered: let her review and change from the start
  }

  bool _toldOffline = false;

  Future<void> choose(int value) async {
    final q = widget.questions[index] as Map;
    final r = await guard(context, () => SupportRequestController.instance.saveAnswer(widget.part, q['id'] as String, value));
    if (r == null || !mounted) return;
    if (r == AnswerSaved.onPhone && !_toldOffline) {
      _toldOffline = true; // say it once, not after every answer
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('support.answer_on_phone'))));
    }
    if (index + 1 < widget.questions.length) {
      setState(() => index++);
    } else {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('questions.saved_nothing_is_shared_yet'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.questions[index] as Map;
    final options = (q['options'] as List).cast<String>();
    return AderaPage(
      title: context.t('part.${widget.part}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('questions.progress', {'i': '${index + 1}', 'n': '${widget.questions.length}'}), style: const TextStyle(color: Colors.black54)),
        gap(8),
        Text(q['text'] as String, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
        gap(20),
        for (var i = 0; i < options.length; i++) ...[
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(60), side: const BorderSide(color: Palette.line), foregroundColor: Palette.ink, textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            onPressed: () => choose(i + 1),
            child: Text(options[i]),
          ),
          gap(10),
        ],
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t('questions.stop_for_now'))),
      ]),
    );
  }
}
