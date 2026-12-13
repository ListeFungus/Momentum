import 'package:flutter/foundation.dart';

import 'checklist_density_store.dart'
    if (dart.library.html) 'checklist_density_store_web.dart'
    as storage;

/// A visual preference kept outside the task database and its schema.
class ChecklistDensity extends ValueNotifier<bool> {
  ChecklistDensity._() : super(false);

  static final ChecklistDensity instance = ChecklistDensity._();
  Future<void>? _pendingLoad;

  Future<void> load() => _pendingLoad ??= _read();

  Future<void> _read() async {
    try {
      value = await storage.loadVeryCompact();
    } catch (_) {
      // Some widget hosts do not provide persistence. Standard is safe.
      value = false;
    }
  }

  Future<void> configure(bool veryCompact) async {
    await load();
    await storage.saveVeryCompact(veryCompact);
    value = veryCompact;
  }
}
