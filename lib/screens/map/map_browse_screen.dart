import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../l10n/l10n.dart';
import '../../models/listing.dart';
import '../../models/market.dart';
import '../../services/listing_service.dart';
import '../../services/location_service.dart';
import '../../services/market_service.dart';
import '../../widgets/common.dart';
import '../../widgets/listing_card.dart';
import 'map_widgets.dart';
import '../../core/theme.dart';

/// Browse listings on a map. Pass [listings] to show a search result set;
/// otherwise every live listing with a pinned location is loaded.
class MapBrowseScreen extends StatefulWidget {
  const MapBrowseScreen({super.key, this.listings});

  final List<Listing>? listings;

  @override
  State<MapBrowseScreen> createState() => _MapBrowseScreenState();
}

class _MapBrowseScreenState extends State<MapBrowseScreen> {
  final _map = MapController();
  List<Listing> _listings = const [];
  Listing? _selected;
  bool _loading = true;
  LatLng? _me;
  bool _showLandmarks = false;
  late final Stream<List<Landmark>> _landmarks = MarketService().watchLandmarks();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = widget.listings?.where((l) => l.hasLocation).toList() ??
          await ListingService().fetchWithLocation();
      if (!mounted) return;
      setState(() => _listings = items);
      if (items.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _fitAll());
      }
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fitAll() {
    if (_listings.isEmpty) return;
    if (_listings.length == 1) {
      _map.move(LatLng(_listings.first.lat!, _listings.first.lng!), 13);
      return;
    }
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: [for (final l in _listings) LatLng(l.lat!, l.lng!)],
        padding: const EdgeInsets.all(60),
        maxZoom: 14,
      ),
    );
  }

  Future<void> _locateMe() async {
    try {
      final here = await LocationService.current();
      setState(() => _me = here);
      _map.move(here, 13);
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_loading ? 'Map' : '${_listings.length} on the map'),
        actions: [
          PopupMenuButton<String>(
            tooltip: context.l10n.mapLayers,
            icon: const Icon(Icons.layers_outlined),
            onSelected: (v) => setState(() => _showLandmarks = !_showLandmarks),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: 'landmarks',
                checked: _showLandmarks,
                child: const Text('Landmarks (expressway exits, stations…)'),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: const LatLng(SriLanka.centerLat, SriLanka.centerLng),
              initialZoom: 7.3,
              minZoom: 6,
              maxZoom: 18,
              onTap: (_, _) => setState(() => _selected = null),
            ),
            children: [
              ...baseMapLayers(),
              if (_showLandmarks)
                StreamBuilder<List<Landmark>>(
                  stream: _landmarks,
                  builder: (context, snap) => MarkerLayer(
                    markers: [
                      for (final m in snap.data ?? const <Landmark>[])
                        Marker(
                          point: LatLng(m.lat, m.lng),
                          width: 160,
                          height: 44,
                          child: LandmarkMarker(landmark: m),
                        ),
                    ],
                  ),
                ),
              MarkerLayer(
                markers: [
                  for (final l in _listings)
                    Marker(
                      point: LatLng(l.lat!, l.lng!),
                      width: 110,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () => setState(() => _selected = l),
                        child: Center(
                          child: PriceMarker(
                            label: Fmt.priceShort(l.price),
                            selected: _selected?.id == l.id,
                            verified: l.isVerified,
                          ),
                        ),
                      ),
                    ),
                  if (_me != null)
                    Marker(
                      point: _me!,
                      width: 22,
                      height: 22,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (!_loading && _listings.isEmpty)
            const Center(
              child: Card(
                child: EmptyState(
                  icon: Icons.location_off_outlined,
                  title: 'No pinned listings here yet',
                  message: 'Listings appear on the map once sellers pin their location.',
                ),
              ),
            ),
          Positioned(
            right: 16,
            bottom: _selected == null ? 24 : 150,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'fit',
                  tooltip: 'Show all',
                  onPressed: _fitAll,
                  child: const Icon(Icons.zoom_out_map_rounded),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'me',
                  tooltip: 'My location',
                  onPressed: _locateMe,
                  child: const Icon(Icons.my_location_rounded),
                ),
              ],
            ),
          ),
          if (_selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 16,
              child: ListingTile(listing: _selected!),
            ),
        ],
      ),
    );
  }
}
