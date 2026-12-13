import 'package:flutter/foundation.dart';

import 'checklist_density_store.dart'
    if (dart.library.html) 'checklist_density_store_web.dart'
    as storage;

class ThemePreference extends ValueNotifier<bool> {
  ThemePreference._() : super(false);

  static final ThemePreference instance = ThemePreference._();
  Future<void>? _pendingLoad;

  Future<void> load() => _pendingLoad ??= _read();

  Future<void> _read() async {
    try {
      value = await storage.loadDarkTheme();
    } catch (_) {
      value = false;
    }
  }

  Future<void> configure(bool dark) async {
    await load();
    await storage.saveDarkTheme(dark);
    value = dark;
  }
}
