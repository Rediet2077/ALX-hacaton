import 'package:adera_mobile/controllers/language_controller.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// Simulated in the prototype: the server records the call and message but nothing is really sent.
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});
  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  final label = TextEditingController();
  final number = TextEditingController();
  bool agreed = false;
  bool? hasContact;
  bool practice = true; // practice mode on by default: contacts nobody
  int? alertId;
  int countdown = 0;
  Timer? timer;
  List<dynamic>? outbox;
  String? status;

  @override
  void initState() {
    super.initState();
    if (Api.instance.signedIn) {
      guard(context, () => Api.instance.contactSet()).then((v) { if (mounted) setState(() => hasContact = v ?? false); });
    } else {
      hasContact = false;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> setUp() async {
    final ok = await needCase(context);
    if (!ok || !mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const EmergencyScreen()));
  }

  Future<void> save() async {
    final ok = await guard(context, () async { await Api.instance.setContact(label.text, number.text, agreed); return true; });
    if (ok == true && mounted) setState(() => hasContact = true);
  }

  Future<void> press() async {
    final id = await guard(context, () => Api.instance.press(practice));
    if (id == null || !mounted) return;
    setState(() { alertId = id; countdown = 10; outbox = null; status = null; });
    timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) { t.cancel(); return; }
      if (countdown > 1) {
        setState(() => countdown--);
        return;
      }
      t.cancel();
      setState(() => countdown = 0);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      // Stands in for the calling service. In a real build the call result decides whether location is sent.
      final r = await guard(context, () => Api.instance.processAlert(id, false));
      if (r != null && mounted) setState(() { outbox = r['outbox'] as List<dynamic>; status = r['status'] as String; });
    });
  }

  Future<void> cancel() async {
    timer?.cancel();
    final id = alertId!;
    await guard(context, () => Api.instance.cancelAlert(id));
    if (mounted) setState(() { alertId = null; countdown = 0; });
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('emergency.emergency'),
        heading: context.t('emergency.emergency_help'),
        child: !Api.instance.signedIn
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Notice(context.t('safety.urgent'), urgent: true),
                Notice(context.t('emergency.the_emergency_button_calls_a'), tone: Tone.lilac),
                FilledButton(onPressed: setUp, child: Text(context.t('emergency.set_up_the_button'))),
              ])
            : hasContact == null
            ? const Center(child: CircularProgressIndicator())
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Notice(context.t('safety.urgent'), urgent: true),
                Notice(context.t('emergency.prototype_calls_and_messages_are')),
                if (hasContact == false) ...[
                  gap(),
                  TextField(controller: label, decoration: InputDecoration(labelText: context.t('emergency.trusted_person_a_name_only'), border: OutlineInputBorder())),
                  gap(),
                  TextField(controller: number, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: context.t('emergency.their_phone_number'), border: OutlineInputBorder())),
                  CheckboxListTile(value: agreed, onChanged: (v) => setState(() => agreed = v ?? false), title: Text(context.t('emergency.this_person_has_agreed_to'))),
                  FilledButton(onPressed: agreed ? save : null, child: Text(context.t('emergency.save'))),
                ] else ...[
                  SwitchListTile(value: practice, onChanged: (v) => setState(() => practice = v), title: Text(context.t('emergency.practice_mode_contacts_nobody'))),
                  gap(),
                  if (countdown > 0) ...[
                    Center(child: Text(context.t('emergency.sending_in', {'n': '$countdown'}), style: const TextStyle(fontSize: 28))),
                    gap(),
                    OutlinedButton(onPressed: cancel, child: Text(context.t('emergency.cancel'))),
                  ] else
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Palette.danger, minimumSize: const Size.fromHeight(80), textStyle: const TextStyle(fontSize: 22)),
                      onPressed: press,
                      child: Text(practice ? context.t('emergency.practice_press') : context.t('emergency.i_need_help')),
                    ),
                  if (outbox != null) ...[
                    gap(20),
                    Text(context.t('emergency.result', {'status': status ?? ''}), style: const TextStyle(fontWeight: FontWeight.w600)),
                    for (final o in outbox!) Text('• ${(o as Map)['body']}'),
                    Notice(context.t('emergency.if_a_call_or_message')),
                  ],
                  gap(20),
                  TextButton(
                    onPressed: () async {
                      final ok = await guard(context, () async { await Api.instance.removeContact(); return true; });
                      if (ok == true && mounted) setState(() { hasContact = false; alertId = null; outbox = null; });
                    },
                    child: Text(context.t('emergency.remove_my_trusted_person')),
                  ),
                ],
              ]),
      );
}
