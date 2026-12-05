import 'package:adera_mobile/controllers/language_controller.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/services/sealing.dart';
import 'package:adera_mobile/widgets.dart';

/// Encrypts a file on this phone, uploads only the encrypted copy, and shows an integrity certificate.
class EvidenceScreen extends StatefulWidget {
  const EvidenceScreen({super.key});
  @override
  State<EvidenceScreen> createState() => _EvidenceScreenState();
}

class _EvidenceScreenState extends State<EvidenceScreen> {
  final phrase = TextEditingController();
  List<dynamic> items = [];
  Map<String, dynamic>? cert;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final l = await guard(context, () => Api.instance.evidenceList());
    if (mounted && l != null) setState(() => items = l);
  }

  Future<void> seal() async {
    if (phrase.text.trim().length < 12) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('evidence.use_a_recovery_phrase_of'))));
      return;
    }
    final picked = await FilePicker.platform.pickFiles(withData: true);
    final bytes = picked?.files.single.bytes;
    if (bytes == null || !mounted) return;
    setState(() => busy = true);
    try {
      final sealed = await sealBytes(bytes, phrase.text.trim());
      if (!mounted) return;
      final id = await guard(context, () => Api.instance.seal(sealed.cipherB64, sealed.fileHash));
      if (id != null && mounted) {
        final c = await guard(context, () => Api.instance.certificate(id));
        if (mounted) setState(() => cert = c);
        await refresh();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('evidence.seal_a_file'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Notice(context.t('evidence.the_file_is_locked_on')),
          gap(),
          TextField(controller: phrase, obscureText: true, decoration: InputDecoration(labelText: context.t('evidence.recovery_phrase_keep_it_somewhere'), border: OutlineInputBorder())),
          gap(),
          FilledButton(onPressed: busy ? null : seal, child: Text(busy ? context.t('evidence.sealing') : context.t('evidence.choose_and_seal'))),
          if (cert != null) ...[
            gap(20),
            Text(context.t('evidence.integrity_certificate'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            SelectableText(const JsonEncoder.withIndent('  ').convert(cert)),
          ],
          gap(20),
          Text(context.t('evidence.sealed_count', {'n': '${items.length}'}), style: const TextStyle(fontSize: 16)),
          Text(context.t('evidence.sharing_a_sealed_file_is'), style: TextStyle(color: Colors.black54)),
        ]),
      );
}
