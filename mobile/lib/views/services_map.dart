import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// The services on a real map (OpenStreetMap). It never asks for or uses her location: she moves the map herself.
/// Services without a known position stay in the list only. Synthetic services are labelled as demo places.
class ServicesMap extends StatefulWidget {
  const ServicesMap({super.key, required this.services, required this.onOpen});
  final List<Map<String, dynamic>> services;
  final void Function(Map<String, dynamic> provider) onOpen;
  @override
  State<ServicesMap> createState() => _ServicesMapState();
}

class _ServicesMapState extends State<ServicesMap> {
  Map<String, dynamic>? selected;

  static LatLng? at(Map p) =>
      p['latitude'] is num && p['longitude'] is num ? LatLng((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble()) : null;

  @override
  Widget build(BuildContext context) {
    final placed = widget.services.where((p) => at(p) != null).toList();
    final unplaced = widget.services.length - placed.length;
    final anyDemo = placed.any((p) => p['location_is_demo'] == true);
    final points = [for (final p in placed) at(p)!];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (anyDemo) Notice(context.t('map.demo_note'), tone: Tone.amber),
      if (placed.isEmpty)
        Notice(context.t('map.none_placed'))
      else
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            key: const Key('services_map_view'),
            height: 380,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: points.first,
                initialZoom: 13,
                initialCameraFit: points.length > 1 ? CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: const EdgeInsets.all(48)) : null,
                onTap: (_, __) => setState(() => selected = null),
              ),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'org.adera.prototype'),
                MarkerLayer(markers: [
                  for (final p in placed)
                    Marker(
                      point: at(p)!,
                      width: 44,
                      height: 44,
                      child: Semantics(
                        button: true,
                        label: '${p['name']}',
                        child: GestureDetector(
                          key: Key('pin_${p['id']}'),
                          onTap: () => setState(() => selected = p),
                          child: Icon(Icons.location_on, size: 44, color: selected == p ? Palette.terracotta : Palette.purple),
                        ),
                      ),
                    ),
                ]),
                // ignore: deprecated_member_use
                const SimpleAttributionWidget(source: Text('OpenStreetMap contributors')),
              ],
            ),
          ),
        ),
      if (selected != null) ...[
        gap(10),
        Container(
          key: const Key('map_selected'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${selected!['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text('${context.t('part.${selected!['type']}')} · ${selected!['area']}', style: const TextStyle(color: Palette.muted)),
            if (selected!['location_is_demo'] == true) Wrap(children: [Tag(context.t('map.demo_tag'), tone: Tone.amber)]),
            gap(8),
            FilledButton(onPressed: () => widget.onOpen(selected!), child: Text(context.t('map.open'))),
          ]),
        ),
      ],
      if (unplaced > 0) ...[gap(8), Text(context.t('map.unplaced', {'n': '$unplaced'}), style: const TextStyle(color: Palette.muted))],
      gap(6),
      Text(context.t('map.privacy'), style: const TextStyle(color: Palette.muted, fontSize: 13)),
    ]);
  }
}
