import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Current UI locale (FR default), kept on the device so RTL survives a restart before
/// sign-in; the business profile language takes over once signed in.
final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class LocaleNotifier extends Notifier<Locale> {
  static const _key = 'karneti.locale';
  bool _touched = false;

  @override
  Locale build() {
    Future.microtask(_load);
    return const Locale('fr');
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (!_touched && (saved == 'fr' || saved == 'ar')) state = Locale(saved!);
    } catch (_) {
      // No preferences plugin (some tests): stay on the default.
    }
  }

  void set(Locale locale) {
    _touched = true;
    state = locale;
    SharedPreferences.getInstance()
        .then((p) => p.setString(_key, locale.languageCode))
        .ignore();
  }
}
