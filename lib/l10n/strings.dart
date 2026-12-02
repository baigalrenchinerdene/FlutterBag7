import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'strings_en.dart';
import 'strings_mn.dart';

/// Current app language. Mongolian is the default; the choice is remembered on the phone.
class Lang {
  static final ValueNotifier<String> code = ValueNotifier<String>('mn');

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('lang');
    if (saved == 'en' || saved == 'mn') code.value = saved!;
  }

  static Future<void> set(String c) async {
    code.value = c;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', c);
  }
}

const Map<String, Map<String, String>> _tables = {'en': stringsEn, 'mn': stringsMn};

/// Looks up [key] in the chosen language (falls back to English, then to the key itself).
String translate(String code, String key, [Map<String, String>? args]) {
  var s = _tables[code]?[key] ?? stringsEn[key] ?? key;
  args?.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s;
}

extension TrX on BuildContext {
  /// Translated text. Calling this makes the widget rebuild when the language changes.
  String tr(String key, [Map<String, String>? args]) =>
      translate(Localizations.localeOf(this).languageCode, key, args);
}
