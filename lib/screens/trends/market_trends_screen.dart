import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../l10n/l10n.dart';
import '../../models/market.dart';
import '../../services/market_service.dart';
import '../../widgets/common.dart';

/// Median land price per perch by district over the last 12 months,
/// computed nightly by Cloud Functions from listings on Easy Idama.
class MarketTrendsScreen extends StatefulWidget {
  const MarketTrendsScreen({super.key, this.district});

  final String? district;

  @override
  State<MarketTrendsScreen> createState() => _MarketTrendsScreenState();
}

class _MarketTrendsScreenState extends State<MarketTrendsScreen> {
  final _stream = MarketService().watchTrends();
  late String? _district = widget.district;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.marketTrends)),
      body: StreamBuilder<LandTrends>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return const ErrorState();
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final trends = snap.data!;
          if (trends.districts.isEmpty) {
            return const EmptyState(
              icon: Icons.insights_outlined,
              title: 'Not enough listings yet',
              message: 'Trends appear once a district has a few land listings each month.',
            );
          }
          final districts = SriLanka.districts.where(trends.districts.containsKey).toList();
          final selected = _district != null && trends.districts.containsKey(_district) ? _district! : districts.first;
          final points = trends.districts[selected]!;
          final change = LandTrends.change(points);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'District'),
                items: [for (final d in districts) DropdownMenuItem(value: d, child: Text(d))],
                onChanged: (v) => setState(() => _district = v),
              ),
              const SizedBox(height: 16),
              Text('Land, median price per perch', style: theme.textTheme.titleMedium),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(Fmt.price(points.last.median), style: theme.textTheme.headlineSmall),
                  const SizedBox(width: 8),
                  if (change != null)
                    Text(
                      '${change >= 0 ? '▲' : '▼'} ${(change.abs() * 100).toStringAsFixed(1)}% since ${_label(points.first.month)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: change >= 0 ? Colors.green.shade700 : theme.colorScheme.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 180,
                child: CustomPaint(
                  painter: _LinePainter(points, theme.colorScheme.primary, theme.colorScheme.outlineVariant),
                ),
              ),
              const SizedBox(height: 16),
              for (final p in points.reversed)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(_label(p.month)),
                  subtitle: Text('${p.count} listings'),
                  trailing: Text(Fmt.price(p.median), style: theme.textTheme.titleSmall),
                ),
              const SizedBox(height: 8),
              Text(
                'Asking prices of land listed on Easy Idama, not sale prices. '
                'Updated ${Fmt.date(trends.updatedAt)}. Months with fewer than 3 listings are hidden.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          );
        },
      ),
    );
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _label(String month) {
    final parts = month.split('-');
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 1;
    return '${_months[(m - 1).clamp(0, 11)]} ${parts.first}';
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.color, this.grid);

  final List<TrendPoint> points;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (points.isEmpty) return;
    final values = points.map((p) => p.median).toList();
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (hi == lo) {
      hi += 1;
      lo -= 1;
    }
    Offset at(int i) => Offset(
      points.length == 1 ? size.width / 2 : size.width * i / (points.length - 1),
      size.height - (values[i] - lo) / (hi - lo) * (size.height - 16) - 8,
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    final dot = Paint()..color = color;
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(at(i), 3.5, dot);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.points != points || old.color != color;
}
