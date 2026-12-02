import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'l10n/strings.dart';
import 'models/models.dart';
import 'utils.dart';

class SalonImage extends StatelessWidget {
  final String? url;
  final double height;
  const SalonImage({super.key, this.url, this.height = 160});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      height: height,
      width: double.infinity,
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: const Icon(Icons.storefront, size: 48),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return Image.network(
      url!,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// Round stylist portrait; shows initials when there is no photo.
class StylistAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;
  const StylistAvatar(
      {super.key, this.url, required this.name, this.radius = 28});

  @override
  Widget build(BuildContext context) {
    final initials =
        name.trim().isEmpty ? '?' : name.trim().substring(0, 1).toUpperCase();
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
      child: Text(initials, style: TextStyle(fontSize: radius * 0.8)),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url!,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40),
              const SizedBox(height: 8),
              Text(errorText(context, error), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: onRetry, child: Text(context.tr('retry'))),
            ],
          ),
        ),
      );
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(36),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w600, fontSize: 12)),
      );
}

StatusChip appointmentChip(BuildContext c, Appointment a) {
  if (a.isDue) return StatusChip(c.tr('st_due'), Colors.orange.shade800);
  switch (a.status) {
    case 'confirmed':
      return StatusChip(c.tr('st_confirmed'), Colors.blue.shade700);
    case 'completed':
      return StatusChip(c.tr('st_completed'), Colors.green.shade700);
    case 'cancelled':
      return StatusChip(c.tr('st_cancelled'), Colors.grey.shade700);
    default:
      return StatusChip(c.tr('st_no_show'), Colors.red.shade700);
  }
}

StatusChip salonChip(BuildContext c, String status) {
  switch (status) {
    case 'approved':
      return StatusChip(c.tr('salon_approved'), Colors.green.shade700);
    case 'rejected':
      return StatusChip(c.tr('salon_rejected'), Colors.red.shade700);
    case 'suspended':
      return StatusChip(c.tr('salon_suspended'), Colors.grey.shade700);
    default:
      return StatusChip(c.tr('salon_pending'), Colors.orange.shade800);
  }
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: context.tr('language'),
        icon: const Icon(Icons.language),
        onSelected: Lang.set,
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'mn', child: Text('Монгол')),
          PopupMenuItem(value: 'en', child: Text('English')),
        ],
      );
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const InfoRow(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ]),
      );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.tr('no'))),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel ?? ctx.tr('yes'))),
      ],
    ),
  );
  return ok == true;
}

/// Owner picks how the customer paid at the salon.
Future<String?> pickOwnerMethod(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(ctx.tr('how_paid'),
              style: Theme.of(ctx).textTheme.titleMedium),
        ),
        for (final m in const ['cash', 'card_pos', 'bank_transfer'])
          ListTile(
            leading: Icon(m == 'cash'
                ? Icons.payments_outlined
                : m == 'card_pos'
                    ? Icons.credit_card
                    : Icons.account_balance_outlined),
            title: Text(ctx.tr('method_$m')),
            onTap: () => Navigator.pop(ctx, m),
          ),
      ]),
    ),
  );
}

/// Photo picker with preview. Calls [onChanged] with the picked JPEG/PNG bytes.
class PhotoPickerField extends StatefulWidget {
  final String label;
  final String? hint;
  final String? initialUrl;
  final bool round;
  final String? errorText;
  final ValueChanged<Uint8List?> onChanged;

  const PhotoPickerField({
    super.key,
    required this.label,
    required this.onChanged,
    this.hint,
    this.initialUrl,
    this.round = false,
    this.errorText,
  });

  @override
  State<PhotoPickerField> createState() => _PhotoPickerFieldState();
}

class _PhotoPickerFieldState extends State<PhotoPickerField> {
  Uint8List? _bytes;

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1000, imageQuality: 80);
    if (f == null) return;
    final b = await f.readAsBytes();
    setState(() => _bytes = b);
    widget.onChanged(b);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget preview;
    if (_bytes != null) {
      preview = Image.memory(_bytes!, fit: BoxFit.cover);
    } else if (widget.initialUrl != null && widget.initialUrl!.isNotEmpty) {
      preview = Image.network(widget.initialUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image));
    } else {
      preview = Icon(Icons.add_a_photo_outlined,
          size: 36, color: theme.colorScheme.primary);
    }
    final box = Container(
      width: widget.round ? 120 : double.infinity,
      height: widget.round ? 120 : 160,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(widget.round ? 60 : 12),
        border: widget.errorText != null
            ? Border.all(color: theme.colorScheme.error)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: preview,
    );
    return Column(
      crossAxisAlignment:
          widget.round ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        InkWell(
          onTap: _pick,
          borderRadius: BorderRadius.circular(widget.round ? 60 : 12),
          child: box,
        ),
        if (widget.hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(widget.hint!, style: theme.textTheme.bodySmall),
          ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(widget.errorText!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.error)),
          ),
        TextButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(context.tr(_bytes == null && widget.initialUrl == null
              ? 'choose_photo'
              : 'change_photo')),
        ),
      ],
    );
  }
}
