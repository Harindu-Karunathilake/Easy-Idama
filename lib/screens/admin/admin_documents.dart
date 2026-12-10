import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ui.dart';
import '../../services/listing_service.dart';

/// Buttons that open a listing's private deed and survey plan (admins only).
class ListingDocumentsRow extends StatefulWidget {
  const ListingDocumentsRow({super.key, required this.listingId});

  final String listingId;

  @override
  State<ListingDocumentsRow> createState() => _ListingDocumentsRowState();
}

class _ListingDocumentsRowState extends State<ListingDocumentsRow> {
  final _service = ListingService();
  late final Future<ListingDocuments> _docs = _service.getDocuments(widget.listingId);

  Future<void> _open(String path) async {
    try {
      final url = await _service.documentUrl(path);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ListingDocuments>(
      future: _docs,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(height: 36, child: Align(alignment: Alignment.centerLeft, child: Text('Loading documents…')));
        }
        final d = snap.data!;
        if (!d.hasDeed && !d.hasPlan) {
          return Text('No documents uploaded', style: Theme.of(context).textTheme.bodySmall);
        }
        return Wrap(
          spacing: 8,
          children: [
            if (d.hasDeed)
              ActionChip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: const Text('Deed'),
                onPressed: () => _open(d.deedPath!),
              ),
            if (d.hasPlan)
              ActionChip(
                avatar: const Icon(Icons.map_outlined, size: 18),
                label: const Text('Survey plan'),
                onPressed: () => _open(d.planPath!),
              ),
          ],
        );
      },
    );
  }
}
