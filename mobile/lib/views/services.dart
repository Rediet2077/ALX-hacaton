import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';
import 'package:adera_mobile/views/request_flow.dart';
import 'package:adera_mobile/views/services_map.dart';

const _types = ['', 'health', 'counselling', 'legal', 'shelter'];

class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key, this.initialType = '', this.title});
  final String initialType;
  final String? title;
  @override
  Widget build(BuildContext context) =>
      AderaPage(title: title ?? context.t('services.find_support'), heading: context.t('services.find_services'), child: ServicesView(initialType: initialType));
}

/// Verified services. Browsing needs no account and sends nothing.
class ServicesView extends StatefulWidget {
  const ServicesView({super.key, this.initialType = ''});
  final String initialType;
  @override
  State<ServicesView> createState() => _ServicesViewState();
}

class _ServicesViewState extends State<ServicesView> {
  List<dynamic>? all;
  bool failed = false;
  late String type = widget.initialType;
  bool showMap = false;
  String query = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    final v = await guard(context, () => SupportRequestController.instance.providersAll());
    if (mounted) setState(() { all = v; failed = v == null; });
  }

  @override
  Widget build(BuildContext context) {
    final list = (all ?? []).where((p) {
      final m = p as Map;
      final okType = type.isEmpty || m['type'] == type;
      final q = query.trim().toLowerCase();
      return okType && (q.isEmpty || '${m['name']} ${m['area']}'.toLowerCase().contains(q));
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(hintText: context.t('services.name_or_area'), prefixIcon: Icon(Icons.search)),
      ),
      gap(10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final t in _types)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: Text(context.t(t.isEmpty ? 'services.all' : 'part.chip.$t')), selected: type == t, onSelected: (_) => setState(() => type = t), selectedColor: Palette.lilac),
            ),
        ]),
      ),
      gap(10),
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: false, icon: const Icon(Icons.list), label: Text(context.t('map.list'), key: const Key('services_list'))),
          ButtonSegment(value: true, icon: const Icon(Icons.map_outlined), label: Text(context.t('map.map'), key: const Key('services_map'))),
        ],
        selected: {showMap},
        onSelectionChanged: (v) => setState(() => showMap = v.first),
      ),
      Notice(context.t('services.we_do_not_use_your')),
      if (failed) ...[
        Notice(context.t('services.could_not_load_services_check')),
        OutlinedButton(onPressed: load, child: Text(context.t('services.try_again'))),
      ] else if (all == null) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      if (all != null && list.isEmpty) Notice('${context.t('services.none_confirmed')}\n${context.t('safety.urgent')}', urgent: true),
      if (showMap && all != null && list.isNotEmpty)
        ServicesMap(
          services: [for (final p in list) Map<String, dynamic>.from(p as Map)],
          onOpen: (p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProviderScreen(provider: p))),
        ),
      if (!showMap)
      for (final p in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Palette.line)),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProviderScreen(provider: Map<String, dynamic>.from(p)))),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${(p as Map)['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text('${context.t('part.${p['type']}')} · ${p['area']}', style: TextStyle(color: Palette.muted, fontSize: 13)),
                  Wrap(children: [Tag(context.t('services.verified_by_hand')), Tag(context.t('services.availability_not_confirmed'), tone: Tone.amber)]),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

class ProviderScreen extends StatelessWidget {
  const ProviderScreen({super.key, required this.provider});
  final Map<String, dynamic> provider;

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('services.provider'),
        heading: provider['name'] as String,
        subtitle: '${context.t('part.${provider['type']}')} · ${provider['area']}',
        bottom: FilledButton(
          onPressed: () async {
            if (await needCase(context) && context.mounted) {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => RequestScreen(provider: provider)));
            }
          },
          child: Text(context.t('services.request_support')),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(children: [Tag(context.t('services.verified_by_hand')), Tag(context.t('services.availability_not_confirmed'), tone: Tone.amber)]),
          gap(8),
          RowCard(icon: Icons.schedule, title: context.t('services.availability'), subtitle: context.t('services.not_confirmed_yet_in_this')),
          RowCard(icon: Icons.translate, title: context.t('services.languages'), subtitle: context.t('services.not_listed_yet')),
          Notice(context.t('services.verified_means_the_adera_team'), tone: Tone.lilac),
        ]),
      );
}
