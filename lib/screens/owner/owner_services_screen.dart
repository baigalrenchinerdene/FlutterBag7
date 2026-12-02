import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../utils.dart';
import '../../widgets.dart';

class OwnerServicesScreen extends StatefulWidget {
  final Salon salon;
  const OwnerServicesScreen({super.key, required this.salon});

  @override
  State<OwnerServicesScreen> createState() => _OwnerServicesScreenState();
}

class _OwnerServicesScreenState extends State<OwnerServicesScreen> {
  late Future<List<Service>> _future = Api.services(widget.salon.id, all: true);

  Future<void> _refresh() async {
    final f = Api.services(widget.salon.id, all: true);
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _edit([Service? s]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ServiceForm(salonId: widget.salon.id, service: s),
    );
    if (saved == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: Text(context.tr('add_service')),
      ),
      body: FutureBuilder<List<Service>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(error: snap.error!, onRetry: _refresh);
          }
          final list = snap.data!;
          if (list.isEmpty) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.tr('no_services_owner'),
                  textAlign: TextAlign.center),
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
                    title: Text(s.name),
                    subtitle: Text(
                        '${s.durationMinutes} ${context.tr('min')} · ${formatPrice(s.price)}'),
                    trailing: s.active
                        ? const Icon(Icons.edit_outlined)
                        : StatusChip(
                            context.tr('hidden'), Colors.grey.shade700),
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

class _ServiceForm extends StatefulWidget {
  final String salonId;
  final Service? service;
  const _ServiceForm({required this.salonId, this.service});

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.service?.name);
  late final _duration = TextEditingController(
      text: widget.service?.durationMinutes.toString() ?? '60');
  late final _price = TextEditingController(
      text: widget.service?.price.round().toString() ?? '');
  late final _description =
      TextEditingController(text: widget.service?.description);
  late bool _active = widget.service?.active ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _duration.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await Api.saveService(
        widget.salonId,
        id: widget.service?.id,
        name: _name.text.trim(),
        description: _description.text.trim(),
        duration: int.parse(_duration.text.trim()),
        price: num.parse(_price.text.trim()),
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
                context.tr(
                    widget.service == null ? 'add_service' : 'edit_service'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration:
                  InputDecoration(labelText: context.tr('service_name')),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? context.tr('required')
                  : null,
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: context.tr('duration_min')),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return (n == null || n <= 0)
                        ? context.tr('invalid_number')
                        : null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration:
                      InputDecoration(labelText: context.tr('price_mnt')),
                  validator: (v) {
                    final n = num.tryParse(v ?? '');
                    return (n == null || n < 0)
                        ? context.tr('invalid_number')
                        : null;
                  },
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 2,
              decoration: InputDecoration(labelText: context.tr('description')),
            ),
            if (widget.service != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('visible_to_customers')),
                subtitle: Text(context.tr('visible_hint')),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(context.tr('save')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
