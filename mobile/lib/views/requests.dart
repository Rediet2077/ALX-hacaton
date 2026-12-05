import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';
import 'package:adera_mobile/views/welcome.dart';

/// My requests and who has seen what. The same view backs "My permissions".
class RequestsView extends StatefulWidget {
  const RequestsView({super.key, this.permissions = false});
  final bool permissions;
  @override
  State<RequestsView> createState() => _RequestsViewState();
}

class _RequestsViewState extends State<RequestsView> {
  Map<String, dynamic>? h;
  bool signedIn = Api.instance.signedIn;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    signedIn = Api.instance.signedIn;
    if (!signedIn) return;
    final v = await guard(context, () => Api.instance.history());
    if (mounted) setState(() => h = v);
  }

  Future<void> stop() async {
    final n = await guard(context, () => Api.instance.stopAccess());
    if (n != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? context.t('common.nothing_to_stop') : context.t('common.all_stopped', {'n': '$n'}))));
      load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Api.instance.signedIn) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Notice(context.t('requests.requests_are_saved_in_a'), tone: Tone.lilac),
        FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateAccountScreen())), child: Text(context.t('requests.create_a_private_account'))),
        gap(10),
        OutlinedButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInScreen())), child: Text(context.t('requests.sign_in'))),
      ]);
    }
    if (h == null) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    var shares = (h!['shares'] as List);
    if (widget.permissions) shares = shares.where((s) => (s as Map)['active'] == true).toList();
    final events = (h!['events'] as List).reversed.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // One step, no confirmation: she may be in a hurry.
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: Palette.danger, minimumSize: const Size.fromHeight(58)),
        onPressed: stop,
        icon: const Icon(Icons.block),
        label: Text(context.t('requests.stop_all_sharing_now')),
      ),
      gap(14),
      Text(widget.permissions ? context.t('requests.who_can_open') : context.t('requests.your_requests'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      gap(8),
      if (shares.isEmpty) Notice(context.t('requests.nothing_shared'), tone: Tone.lilac),
      for (final s in shares)
        RowCard(
          icon: Icons.outbox_outlined,
          title: context.t('requests.part_with', {'part': context.t('part.${(s as Map)['part']}'), 'provider': '${s['provider']}'}),
          subtitle: s['reply'] ?? (s['active'] == true ? context.t('requests.waiting', {'status': '${s['status']}'}) : context.t('requests.stopped')),
          tint: s['active'] == true ? Palette.mint : Palette.lilac,
          iconColor: s['active'] == true ? Palette.teal : Palette.muted,
        ),
      if (!widget.permissions) ...[
        gap(14),
        Text(context.t('requests.every_time_something_was_opened'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        gap(8),
        if (events.isEmpty) Text(context.t('requests.nothing_yet'), style: TextStyle(color: Palette.muted)),
        for (final e in events)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${(e as Map)['who']}: ${e['action']}'),
            subtitle: Text('${e['at']} · ${e['result']}${(e['detail'] as String).isEmpty ? '' : ' · ${e['detail']}'}'),
          ),
      ],
      TextButton(onPressed: load, child: Text(context.t('requests.refresh'))),
    ]);
  }
}

class PermissionsScreen extends StatelessWidget {
  PermissionsScreen({super.key});
  @override
  Widget build(BuildContext context) => AderaPage(title: context.t('requests.permissions'), heading: context.t('requests.my_permissions'), child: RequestsView(permissions: true));
}
