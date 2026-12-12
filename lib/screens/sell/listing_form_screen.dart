import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../core/constants.dart';
import '../../core/formatters.dart';
import '../../core/ui.dart';
import '../../l10n/l10n.dart';
import '../../core/validators.dart';
import '../../models/listing.dart';
import '../../services/listing_service.dart';
import '../../state/session.dart';
import '../../widgets/app_image.dart';
import '../auth/auth_guard.dart';
import '../map/location_picker_screen.dart';
import '../../core/theme.dart';

/// Starts a new listing, asking the user to sign in and confirm their email
/// first if needed. Used by every "Sell" / "List your property" button.
Future<void> openSellFlow(BuildContext context) async {
  final ok = await requireAccount(context, reason: 'Sign in to list your property.', verified: true);
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute(builder: (_) => const ListingFormScreen()));
}

/// Create a listing, or edit one when [existing] is given. Every save sends
/// the listing to the review queue.
class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({super.key, this.existing});

  final Listing? existing;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _form = GlobalKey<FormState>();
  final _service = ListingService();
  final _picker = ImagePicker();

  late final Listing? _e = widget.existing;
  late final _title = TextEditingController(text: _e?.title);
  late final _description = TextEditingController(text: _e?.description);
  late final _price = TextEditingController(
    text: _e == null || _e.price <= 0 ? '' : Fmt.price(_e.price).replaceFirst('Rs ', ''),
  );
  late final _size = TextEditingController(text: _e?.size == null ? '' : _trim(_e!.size!));
  late final _location = TextEditingController(text: _e?.location);
  late final _phone = TextEditingController(text: _e?.contactPhone);
  final _customFeature = TextEditingController();

  late String _category = _e?.category ?? ListingCategories.land;
  late bool _negotiable = _e?.negotiable ?? false;
  late ListingPurpose _purpose = _e?.purpose ?? ListingPurpose.sale;
  late PricePeriod _period = _e?.pricePeriod ?? PricePeriod.total;
  late final List<_PlotRow> _plots = [for (final p in _e?.plots ?? const <Plot>[]) _PlotRow.from(p)];
  late SizeUnit _unit = _e?.sizeUnit ?? SizeUnit.perches;
  late String? _district = (_e?.district.isEmpty ?? true) ? null : _e!.district;
  late LatLng? _pin = _e != null && _e.hasLocation ? LatLng(_e.lat!, _e.lng!) : null;
  late final Set<String> _features = {...?_e?.features};
  late final List<String> _keptPhotos = [...?_e?.imageUrls];
  final List<XFile> _newPhotos = [];
  PickedDocument? _deed;
  PickedDocument? _plan;
  ListingDocuments _existingDocs = const ListingDocuments();
  bool _dirty = false;

  bool get _editing => _e != null;
  int get _photoCount => _keptPhotos.length + _newPhotos.length;

  static String _trim(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  void initState() {
    super.initState();
    if (_editing) {
      _service
          .getDocuments(_e!.id)
          .then((d) {
            if (mounted) setState(() => _existingDocs = d);
          })
          .catchError((_) {});
    } else {
      final phone = context.read<Session>().profile?.phone;
      if (phone != null) _phone.text = phone;
    }
  }

  @override
  void dispose() {
    for (final p in _plots) {
      p.dispose();
    }
    for (final c in [_title, _description, _price, _size, _location, _phone, _customFeature]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() => _dirty = true;

  Future<void> _addPhotos(ImageSource source) async {
    final remaining = AppConfig.maxListingPhotos - _photoCount;
    if (remaining <= 0) {
      showSnack('You can add up to ${AppConfig.maxListingPhotos} photos.');
      return;
    }
    try {
      final picked = source == ImageSource.camera
          ? [?await _picker.pickImage(source: source, imageQuality: 80, maxWidth: 2048)]
          : await _picker.pickMultiImage(imageQuality: 80, maxWidth: 2048, limit: remaining);
      if (picked.isEmpty) return;
      setState(() {
        _newPhotos.addAll(picked.take(remaining));
        _touch();
      });
      if (picked.length > remaining) {
        showSnack('Only the first $remaining photos were added (limit ${AppConfig.maxListingPhotos}).');
      }
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source != null) await _addPhotos(source);
  }

  Future<PickedDocument?> _pickDocument() async {
    const group = XTypeGroup(
      label: 'Documents',
      extensions: ['pdf', 'jpg', 'jpeg', 'png'],
      mimeTypes: ['application/pdf', 'image/jpeg', 'image/png'],
      uniformTypeIdentifiers: ['com.adobe.pdf', 'public.jpeg', 'public.png'],
    );
    try {
      final file = await openFile(acceptedTypeGroups: const [group]);
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > 20 * 1024 * 1024) {
        showSnack('That file is larger than 20 MB. Please choose a smaller scan.', error: true);
        return null;
      }
      return PickedDocument(name: file.name, bytes: bytes);
    } catch (e) {
      showError(e);
      return null;
    }
  }

  Future<void> _pickPin() async {
    final result = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: _pin)),
    );
    if (result != null) {
      setState(() {
        _pin = result;
        _touch();
      });
    }
  }

  void _addCustomFeature() {
    final f = _customFeature.text.trim();
    if (f.isEmpty) return;
    if (_features.length >= 30) {
      showSnack('You can add up to 30 features.');
      return;
    }
    setState(() {
      _features.add(f.length > 40 ? f.substring(0, 40) : f);
      _customFeature.clear();
      _touch();
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      showSnack('Please fix the highlighted fields.', error: true);
      return;
    }
    if (_photoCount == 0) {
      showSnack('Add at least one photo of the property.', error: true);
      return;
    }
    if (_district == null) {
      showSnack('Choose the district.', error: true);
      return;
    }
    final session = context.read<Session>();
    final uid = session.uid!;
    final profile = session.profile;
    final phone = _phone.text.trim();
    final draft = Listing(
      id: _e?.id ?? '',
      title: _title.text.trim(),
      description: _description.text.trim(),
      category: _category,
      price: Fmt.parsePrice(_price.text) ?? 0,
      negotiable: _negotiable,
      size: double.tryParse(_size.text.replaceAll(',', '').trim()),
      sizeUnit: _unit,
      district: _district!,
      location: _location.text.trim(),
      lat: _pin?.latitude,
      lng: _pin?.longitude,
      features: _features.toList(),
      ownerId: uid,
      ownerName: profile?.name ?? session.asParticipant?.name ?? '',
      ownerPhotoUrl: profile?.photoUrl,
      contactPhone: phone.isEmpty ? null : Validators.normalizePhone(phone),
      purpose: _purpose,
      pricePeriod: _purpose == ListingPurpose.sale ? PricePeriod.total : _period,
      plots: _category == ListingCategories.land && _purpose == ListingPurpose.sale
          ? [for (final p in _plots) p.toPlot()].where((p) => p.label.isNotEmpty).toList()
          : const [],
    );

    final progress = ValueNotifier<String>('Preparing…');
    final ok = await runWithProgress<bool>(context, () async {
      if (_editing) {
        await _service.update(
          original: _e!,
          edited: draft,
          keptPhotoUrls: _keptPhotos,
          newPhotos: _newPhotos,
          deed: _deed,
          plan: _plan,
          onProgress: (s) => progress.value = s,
        );
      } else {
        await _service.create(
          id: _service.newId(),
          uid: uid,
          draft: draft,
          photos: _newPhotos,
          deed: _deed,
          plan: _plan,
          onProgress: (s) => progress.value = s,
        );
      }
      return true;
    }, progress: progress);
    progress.dispose();
    if (ok != true || !mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.task_alt_rounded, size: 40),
        title: Text(_editing ? 'Changes submitted' : 'Listing submitted'),
        content: const Text(
          'Our team will review it shortly, usually within a day. '
          "We'll notify you as soon as it's live.",
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    return confirm(
      context,
      title: 'Discard changes?',
      message: "What you've entered will be lost.",
      confirmLabel: 'Discard',
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          _dirty = false;
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_editing ? 'Edit listing' : 'List your property')),
        body: Form(
          key: _form,
          onChanged: _touch,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.page, AppSpacing.sm, AppSpacing.page, AppSpacing.xxl),
            children: [
              if (_editing && _e!.status == ListingStatus.approved)
                _InfoCard(
                  icon: Icons.info_outline_rounded,
                  text: 'Saving changes sends your listing back for a quick review before it shows again.',
                ),
              if (_editing && _e!.status == ListingStatus.rejected && (_e.rejectionReason ?? '').isNotEmpty)
                _InfoCard(
                  icon: Icons.error_outline_rounded,
                  color: theme.colorScheme.error,
                  text: 'Requested changes: ${_e.rejectionReason}',
                ),
              _Section(
                title: 'Photos',
                subtitle: 'Add up to ${AppConfig.maxListingPhotos}. The first photo is the cover.',
                child: _PhotoStrip(
                  kept: _keptPhotos,
                  added: _newPhotos,
                  onAdd: _choosePhotoSource,
                  onRemoveKept: (u) => setState(() {
                    _keptPhotos.remove(u);
                    _touch();
                  }),
                  onRemoveAdded: (f) => setState(() {
                    _newPhotos.remove(f);
                    _touch();
                  }),
                ),
              ),
              _Section(
                title: 'Basics',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in ListingCategories.all)
                          ChoiceChip(
                            label: Text(c),
                            selected: _category == c,
                            onSelected: (_) => setState(() {
                              _category = c;
                              _touch();
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<ListingPurpose>(
                      segments: [
                        ButtonSegment(value: ListingPurpose.sale, label: Text(context.l10n.purposeSale)),
                        ButtonSegment(value: ListingPurpose.rent, label: Text(context.l10n.purposeRent)),
                        ButtonSegment(value: ListingPurpose.lease, label: Text(context.l10n.purposeLease)),
                      ],
                      selected: {_purpose},
                      onSelectionChanged: (v) => setState(() {
                        _purpose = v.first;
                        if (_purpose != ListingPurpose.sale && _period == PricePeriod.total) {
                          _period = _purpose == ListingPurpose.lease ? PricePeriod.year : PricePeriod.month;
                        }
                        _touch();
                      }),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'e.g. 20 perch residential land near Kandy town',
                      ),
                      validator: Validators.title,
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Price and size',
                child: Column(
                  children: [
                    TextFormField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _purpose == ListingPurpose.sale ? 'Price (Rs)' : 'Rent (Rs)',
                        hintText: _purpose == ListingPurpose.sale ? 'e.g. 12,500,000 or 12.5M' : 'e.g. 85,000',
                        prefixText: 'Rs ',
                      ),
                      validator: Validators.price,
                    ),
                    if (_purpose != ListingPurpose.sale)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: SegmentedButton<PricePeriod>(
                          segments: const [
                            ButtonSegment(value: PricePeriod.month, label: Text('Per month')),
                            ButtonSegment(value: PricePeriod.year, label: Text('Per year')),
                            ButtonSegment(value: PricePeriod.total, label: Text('Whole term')),
                          ],
                          selected: {_period},
                          onSelectionChanged: (v) => setState(() {
                            _period = v.first;
                            _touch();
                          }),
                        ),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Price is negotiable'),
                      value: _negotiable,
                      onChanged: (v) => setState(() {
                        _negotiable = v;
                        _touch();
                      }),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _size,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(labelText: 'Land size'),
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? (_category == ListingCategories.land ? 'Enter the land size' : null)
                                : Validators.positiveNumber(v, 'Size'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<SizeUnit>(
                            initialValue: _unit,
                            decoration: const InputDecoration(labelText: 'Unit'),
                            items: [for (final u in SizeUnit.values) DropdownMenuItem(value: u, child: Text(u.label))],
                            onChanged: (u) => setState(() {
                              _unit = u ?? SizeUnit.perches;
                              _touch();
                            }),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_category == ListingCategories.land && _purpose == ListingPurpose.sale)
                _Section(
                  title: 'Plots (optional)',
                  subtitle: 'Selling a block in lots? Add each plot so buyers see what is still available.',
                  child: Column(
                    children: [
                      for (final p in _plots)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: p.label,
                                  decoration: const InputDecoration(labelText: 'Lot', isDense: true),
                                  onChanged: (_) => _touch(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: p.perches,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'Perches', isDense: true),
                                  onChanged: (_) => _touch(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: p.price,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(labelText: 'Price', prefixText: 'Rs ', isDense: true),
                                  onChanged: (_) => _touch(),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove plot',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () => setState(() {
                                  _plots.remove(p..dispose());
                                  _touch();
                                }),
                              ),
                            ],
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _plots.length >= 100
                              ? null
                              : () => setState(() {
                                  _plots.add(_PlotRow.empty('Lot ${_plots.length + 1}'));
                                  _touch();
                                }),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add a plot'),
                        ),
                      ),
                    ],
                  ),
                ),
              _Section(
                title: 'Location',
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _district,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'District'),
                      items: [for (final d in SriLanka.districts) DropdownMenuItem(value: d, child: Text(d))],
                      validator: (v) => v == null ? 'Choose the district' : null,
                      onChanged: (v) => setState(() {
                        _district = v;
                        _touch();
                      }),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _location,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 200,
                      decoration: const InputDecoration(
                        labelText: 'Town or area',
                        hintText: 'e.g. Peradeniya, off Galaha Road',
                      ),
                      validator: (v) => Validators.required(v, 'Town or area'),
                    ),
                    Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: Icon(
                          _pin == null ? Icons.add_location_alt_outlined : Icons.location_on_rounded,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(_pin == null ? 'Pin it on the map' : 'Location pinned'),
                        subtitle: Text(
                          _pin == null
                              ? 'Recommended. Buyers can find it on the map and get directions.'
                              : '${_pin!.latitude.toStringAsFixed(5)}, ${_pin!.longitude.toStringAsFixed(5)}',
                        ),
                        trailing: _pin == null
                            ? const Icon(Icons.chevron_right_rounded)
                            : IconButton(
                                tooltip: 'Remove pin',
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () => setState(() {
                                  _pin = null;
                                  _touch();
                                }),
                              ),
                        onTap: _pickPin,
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Description',
                child: TextFormField(
                  controller: _description,
                  minLines: 5,
                  maxLines: 12,
                  maxLength: 5000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText:
                        'Describe the land: access road, utilities, surroundings, deed type, '
                        'how soon it can be transferred…',
                    alignLabelWithHint: true,
                  ),
                  validator: Validators.description,
                ),
              ),
              _Section(
                title: 'Features',
                subtitle: 'Tap to select, or add your own.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in {...ListingFeatures.suggestions, ..._features})
                          FilterChip(
                            label: Text(f),
                            selected: _features.contains(f),
                            onSelected: (on) => setState(() {
                              on ? _features.add(f) : _features.remove(f);
                              _touch();
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _customFeature,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) => _addCustomFeature(),
                      decoration: InputDecoration(
                        hintText: 'Add another feature',
                        suffixIcon: IconButton(
                          tooltip: 'Add',
                          icon: const Icon(Icons.add_rounded),
                          onPressed: _addCustomFeature,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Contact',
                child: TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone number (optional)',
                    hintText: '07X XXX XXXX',
                    helperText: 'Shown to buyers so they can call you. Leave empty to use chat only.',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: Validators.phone,
                ),
              ),
              _Section(
                title: 'Ownership documents (private)',
                subtitle:
                    'Only you and the Easy Idama review team can see these. '
                    'A deed is needed if you want the Verified badge.',
                child: Column(
                  children: [
                    _DocumentTile(
                      label: 'Deed',
                      picked: _deed,
                      existingName: _existingDocs.deedName,
                      onPick: () async {
                        final d = await _pickDocument();
                        if (d != null) {
                          setState(() {
                            _deed = d;
                            _touch();
                          });
                        }
                      },
                      onClear: () => setState(() => _deed = null),
                    ),
                    const SizedBox(height: 8),
                    _DocumentTile(
                      label: 'Survey plan',
                      picked: _plan,
                      existingName: _existingDocs.planName,
                      onPick: () async {
                        final d = await _pickDocument();
                        if (d != null) {
                          setState(() {
                            _plan = d;
                            _touch();
                          });
                        }
                      },
                      onClear: () => setState(() => _plan = null),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'By submitting you confirm you own this property or are authorised to sell it, '
                'and that the details are accurate.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.send_rounded),
                label: Text(_editing ? 'Save and submit for review' : 'Submit for review'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Card(
      color: c.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: c),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({
    required this.kept,
    required this.added,
    required this.onAdd,
    required this.onRemoveKept,
    required this.onRemoveAdded,
  });

  final List<String> kept;
  final List<XFile> added;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemoveKept;
  final ValueChanged<XFile> onRemoveAdded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tiles = <Widget>[
      for (final u in kept) _thumb(context, AppImage(u), () => onRemoveKept(u)),
      for (final f in added) _thumb(context, Image.file(File(f.path), fit: BoxFit.cover), () => onRemoveAdded(f)),
    ];
    final count = kept.length + added.length;
    return SizedBox(
      height: 104,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (count < AppConfig.maxListingPhotos)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(
                onTap: onAdd,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Container(
                  width: 104,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: theme.colorScheme.primary, width: 1.5),
                    color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: theme.colorScheme.primary),
                      const SizedBox(height: 6),
                      Text('$count/${AppConfig.maxListingPhotos}', style: theme.textTheme.labelMedium),
                    ],
                  ),
                ),
              ),
            ),
          for (var i = 0; i < tiles.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Stack(
                children: [
                  tiles[i],
                  if (i == 0)
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Text('Cover', style: TextStyle(color: Colors.white, fontSize: 10)),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _thumb(BuildContext context, Widget image, VoidCallback onRemove) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(AppRadius.md), child: image),
          Positioned(
            right: 4,
            top: 4,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({
    required this.label,
    required this.picked,
    required this.existingName,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final PickedDocument? picked;
  final String? existingName;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = picked?.name ?? existingName;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(
          name == null ? Icons.upload_file_outlined : Icons.description_rounded,
          color: name == null ? null : theme.colorScheme.primary,
        ),
        title: Text(label),
        subtitle: Text(
          name == null
              ? 'PDF or photo, up to 20 MB'
              : picked != null
              ? '$name (new)'
              : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: picked != null
            ? IconButton(tooltip: 'Remove', icon: const Icon(Icons.close_rounded), onPressed: onClear)
            : TextButton(onPressed: onPick, child: Text(name == null ? 'Upload' : 'Replace')),
        onTap: onPick,
      ),
    );
  }
}

/// Text fields for one plot in the plots editor.
class _PlotRow {
  _PlotRow(String label, String perches, String price)
    : label = TextEditingController(text: label),
      perches = TextEditingController(text: perches),
      price = TextEditingController(text: price);

  factory _PlotRow.empty(String label) => _PlotRow(label, '', '');

  factory _PlotRow.from(Plot p) => _PlotRow(
    p.label,
    p.perches == null ? '' : _ListingFormScreenState._trim(p.perches!),
    p.price == null ? '' : p.price!.round().toString(),
  );

  final TextEditingController label;
  final TextEditingController perches;
  final TextEditingController price;

  Plot toPlot() => Plot(
    label: label.text.trim(),
    perches: double.tryParse(perches.text.replaceAll(',', '').trim()),
    price: Fmt.parsePrice(price.text),
  );

  void dispose() {
    label.dispose();
    perches.dispose();
    price.dispose();
  }
}
