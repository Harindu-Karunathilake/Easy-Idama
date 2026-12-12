import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../config/app_config.dart';
import '../../core/theme.dart';
import '../../models/market.dart';

/// OpenStreetMap tiles with the attribution OSM requires.
List<Widget> baseMapLayers() => [
      TileLayer(
        urlTemplate: AppConfig.mapTileUrl,
        userAgentPackageName: AppConfig.mapUserAgentPackage,
        maxNativeZoom: 19,
      ),
      SimpleAttributionLayer(
        builder: (_) => const Text(AppConfig.mapAttribution, style: TextStyle(fontSize: 10)),
      ),
    ];

class PriceMarker extends StatelessWidget {
  const PriceMarker({super.key, required this.label, this.selected = false, this.verified = false});

  final String label;
  final bool selected;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = selected ? scheme.primary : Colors.white;
    final fg = selected ? Colors.white : scheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: scheme.primary, width: 1.4),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (verified) ...[
                Icon(Icons.verified_rounded, size: 12, color: selected ? Colors.white : AppColors.verified),
                const SizedBox(width: 3),
              ],
              Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        CustomPaint(size: const Size(10, 6), painter: _Pointer(scheme.primary)),
      ],
    );
  }
}

class _Pointer extends CustomPainter {
  _Pointer(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Pointer old) => old.color != color;
}

/// Small labelled icon for a landmark on the map's landmarks layer.
class LandmarkMarker extends StatelessWidget {
  const LandmarkMarker({super.key, required this.landmark});

  final Landmark landmark;

  static IconData iconFor(String type) => switch (type) {
    'expressway' => Icons.add_road_rounded,
    'railway' => Icons.train_rounded,
    'hospital' => Icons.local_hospital_rounded,
    'school' => Icons.school_rounded,
    _ => Icons.location_city_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: landmark.name,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: theme.colorScheme.tertiary,
            child: Icon(iconFor(landmark.type), size: 14, color: theme.colorScheme.onTertiary),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            color: theme.colorScheme.surface.withValues(alpha: 0.85),
            child: Text(landmark.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelSmall),
          ),
        ],
      ),
    );
  }
}
