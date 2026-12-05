import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/widgets.dart';

/// A witness (neighbour, teacher, relative) raises a concern. No account, no name.
class ConcernScreen extends StatefulWidget {
  const ConcernScreen({super.key});
  @override
  State<ConcernScreen> createState() => _ConcernScreenState();
}

class _ConcernScreenState extends State<ConcernScreen> {
  Map<String, dynamic>? guidance;
  String about = 'child';
  final saw = TextEditingController();
  final heard = TextEditingController();
  final told = TextEditingController();
  final guesses = TextEditingController();
  Map<String, dynamic>? result;

  @override
  void initState() {
    super.initState();
    guard(context, () => Api.instance.concernGuidance()).then((v) { if (mounted) setState(() => guidance = v); });
  }

  List<String> lines(TextEditingController c) => c.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  Future<void> send() async {
    final r = await guard(context, () => Api.instance.submitConcern(about, lines(saw), lines(heard), lines(told), lines(guesses)));
    if (r != null && mounted) setState(() => result = r);
  }

  Widget box(String label, TextEditingController c) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, maxLines: 3, decoration: InputDecoration(labelText: label, helperText: context.t('concern.one_per_line'), border: const OutlineInputBorder())),
      );

  @override
  Widget build(BuildContext context) {
    if (result != null) {
      return AderaPage(
        title: context.t('concern.received'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: SelectableText(result!['reference'] as String, style: const TextStyle(fontSize: 36, letterSpacing: 4, fontWeight: FontWeight.bold))),
          Text(context.t('concern.your_reference_it_only_shows'), textAlign: TextAlign.center),
          if (result!['next'] != null) Notice(result!['next'] as String),
          if (result!['guidance'] != null) Notice(result!['guidance'] as String),
          for (final d in (result!['dont'] as List? ?? [])) Text('• $d', style: TextStyle(fontSize: 16)),
          gap(20),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.t('concern.done'))),
        ]),
      );
    }
    return AderaPage(
      title: context.t('concern.worried_about_someone'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Notice((guidance?['urgent'] as String?) ?? context.t('safety.urgent'), urgent: true),
        SegmentedButton<String>(
          segments: [ButtonSegment(value: 'child', label: Text(context.t('concern.a_child'))), ButtonSegment(value: 'adult', label: Text(context.t('concern.an_adult')))],
          selected: {about},
          onSelectionChanged: (s) => setState(() => about = s.first),
        ),
        gap(),
        if (about == 'child') ...[
          for (final d in (guidance?['dont'] as List? ?? [])) Text('• $d'),
          gap(),
        ] else
          Notice(context.t('concern.if_you_are_worried_about')),
        box(context.t('concern.saw'), saw),
        box(context.t('concern.heard'), heard),
        box(context.t('concern.told'), told),
        box(context.t('concern.guesses'), guesses),
        Text(context.t('concern.no_name_needed_please_do'), style: TextStyle(color: Colors.black54)),
        gap(),
        FilledButton(onPressed: send, child: Text(context.t('concern.send'))),
      ]),
    );
  }
}
