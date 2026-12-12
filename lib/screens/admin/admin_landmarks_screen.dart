import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui.dart';
import '../../models/market.dart';
import '../../services/market_service.dart';
import '../../widgets/common.dart';
import '../map/location_picker_screen.dart';

/// Points shown on the map's landmarks layer (expressway exits, stations…).
class AdminLandmarksScreen extends StatelessWidget {
  const AdminLandmarksScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final name = await promptText(context, title: 'Landmark name', hint: 'e.g. Kadawatha interchange');
    if (name == null || !context.mounted) return;
    final type = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Type'),
        children: [
          for (final e in Landmark.types.entries)
            SimpleDialogOption(onPressed: () => Navigator.pop(context, e.key), child: Text(e.value)),
        ],
      ),
    );
    if (type == null || !context.mounted) return;
    final point = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (point == null) return;
    try {
      await MarketService().addLandmark(name: name, type: type, lat: point.latitude, lng: point.longitude);
      showSnack('Added $name.');
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = MarketService();
    return Scaffold(
      appBar: AppBar(title: const Text('Map landmarks')),
      floatingActionButton: FloatingActionButton(onPressed: () => _add(context), child: const Icon(Icons.add_rounded)),
      body: StreamBuilder<List<Landmark>>(
        stream: service.watchLandmarks(),
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!..sort((a, b) => a.name.compareTo(b.name));
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.place_outlined,
              title: 'No landmarks yet',
              message: 'Add expressway exits, stations and hospitals so buyers can judge a location.',
            );
          }
          return ListView(
            children: [
              for (final l in items)
                ListTile(
                  title: Text(l.name),
                  subtitle: Text(
                    '${Landmark.types[l.type] ?? l.type} · ${l.lat.toStringAsFixed(4)}, ${l.lng.toStringAsFixed(4)}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      if (!await confirm(
                        context,
                        title: 'Delete ${l.name}?',
                        message: 'It disappears from everyone\'s map.',
                        confirmLabel: 'Delete',
                        destructive: true,
                      )) {
                        return;
                      }
                      try {
                        await service.deleteLandmark(l.id);
                      } catch (e) {
                        showError(e);
                      }
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
