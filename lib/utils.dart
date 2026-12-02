import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'l10n/strings.dart';
import 'models/models.dart';

String _loc(BuildContext c) => Localizations.localeOf(c).languageCode;

String formatPrice(num p) => '${NumberFormat('#,##0', 'en_US').format(p)}₮';
String fmtDateTime(BuildContext c, DateTime d) =>
    DateFormat('EEE, MMM d · HH:mm', _loc(c)).format(d);
String fmtDate(BuildContext c, DateTime d) => DateFormat('EEE, MMM d', _loc(c)).format(d);
String fmtTime(DateTime d) => DateFormat('HH:mm').format(d);

String methodLabel(BuildContext c, String? m) => m == null ? '' : c.tr('method_$m');

String experienceText(BuildContext c, int? years) {
  if (years == null) return '';
  if (years < 1) return c.tr('exp_less_than_year');
  return c.tr('exp_years', {'n': '$years'});
}

/// Turns any error into a readable message in the current language.
String errorText(BuildContext c, Object e) {
  final msg = e is PostgrestException ? e.message : e.toString();
  final code = RegExp(r'ERR_[A-Z_]+').firstMatch(msg)?.group(0);
  if (code != null) return c.tr(code.toLowerCase());
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return c.tr('err_login');
    if (m.contains('already registered')) return c.tr('err_email_taken');
    if (m.contains('password')) return c.tr('err_weak_password');
    return e.message;
  }
  return c.tr('err_generic');
}

void showSnack(BuildContext c, String text) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));
}

/// Bookable start times for one day (every [stepMin] minutes, inside opening hours,
/// in the future, not overlapping [busy]).
List<DateTime> buildSlots({
  required DateTime dayStart,
  required DateTime dayEnd,
  required int durationMin,
  required List<BusySlot> busy,
  int stepMin = 30,
}) {
  final now = DateTime.now();
  final result = <DateTime>[];
  var t = dayStart;
  while (!t.add(Duration(minutes: durationMin)).isAfter(dayEnd)) {
    final end = t.add(Duration(minutes: durationMin));
    final clash = busy.any((b) => t.isBefore(b.end) && end.isAfter(b.start));
    if (t.isAfter(now) && !clash) result.add(t);
    t = t.add(Duration(minutes: stepMin));
  }
  return result;
}
