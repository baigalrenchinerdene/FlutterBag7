import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

class OwnerStylistsScreen extends StatefulWidget {
  final Salon salon;
  const OwnerStylistsScreen({super.key, required this.salon});

  @override
  State<OwnerStylistsScreen> createState() => _OwnerStylistsScreenState();
}

class _OwnerStylistsScreenState extends State<OwnerStylistsScreen> {
  late Future<List<Stylist>> _future = Api.stylists(widget.salon.id, all: true);

  Future<void> _refresh() async {
    final f = Api.stylists(widget.salon.id, all: true);
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _edit([Stylist? s]) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => StylistFormScreen(salonId: widget.salon.id, stylist: s),
    ));
    if (saved == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.person_add_alt),
        label: Text(context.tr('add_stylist')),
      ),
      body: FutureBuilder<List<Stylist>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _refresh);
          final list = snap.data!;
          if (list.isEmpty) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.tr('no_stylists_owner'), textAlign: TextAlign.center),
            ));
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final s = list[i];
                return Card(
                  child: ListTile(
                    leading: StylistAvatar(url: s.photoUrl, name: s.name, radius: 26),
                    title: Text(s.name),
                    subtitle: Text(experienceText(context, s.experienceYears)),
                    trailing: s.active
                        ? const Icon(Icons.edit_outlined)
                        : StatusChip(context.tr('hidden'), Colors.grey.shade700),
                    onTap: () => _edit(s),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class StylistFormScreen extends StatefulWidget {
  final String salonId;
  final Stylist? stylist;
  const StylistFormScreen({super.key, required this.salonId, this.stylist});

  @override
  State<StylistFormScreen> createState() => _StylistFormScreenState();
}

class _StylistFormScreenState extends State<StylistFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.stylist?.name);
  late final _year = TextEditingController(text: widget.stylist?.careerStartYear?.toString());
  late final _bio = TextEditingController(text: widget.stylist?.bio);
  late bool _active = widget.stylist?.active ?? true;
  Uint8List? _photo;
  bool _photoError = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final hasPhoto = _photo != null || (widget.stylist?.photoUrl ?? '').isNotEmpty;
    if (!hasPhoto) {
      setState(() => _photoError = true);
      return;
    }
    setState(() => _saving = true);
    try {
      var url = widget.stylist?.photoUrl;
      if (_photo != null) url = await Api.uploadPhoto(_photo!, 'stylist');
      await Api.saveStylist(
        widget.salonId,
        id: widget.stylist?.id,
        name: _name.text.trim(),
        photoUrl: url,
        careerStartYear: int.parse(_year.text.trim()),
        bio: _bio.text.trim(),
        active: _active,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(context, e));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nowYear = DateTime.now().year;
    return Scaffold(
      appBar: AppBar(
          title: Text(context.tr(widget.stylist == null ? 'add_stylist' : 'edit_stylist'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PhotoPickerField(
                round: true,
                label: context.tr('stylist_photo'),
                hint: context.tr('stylist_photo_hint'),
                initialUrl: widget.stylist?.photoUrl,
                errorText: _photoError ? context.tr('photo_required') : null,
                onChanged: (b) => setState(() {
                  _photo = b;
                  _photoError = false;
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: context.tr('stylist_name')),
                validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.tr('career_start_year'),
                  helperText: context.tr('career_start_hint'),
                ),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return (n == null || n < 1960 || n > nowYear) ? context.tr('invalid_year') : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bio,
                maxLines: 2,
                decoration: InputDecoration(labelText: context.tr('bio')),
              ),
              if (widget.stylist != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('visible_to_customers')),
                  subtitle: Text(context.tr('stylist_visible_hint')),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(context.tr('save')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
