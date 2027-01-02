import 'package:momentum/core/settings/local_preferences.dart';
import 'package:uuid/uuid.dart';

typedef CustomUnit = ({String id, String name, String symbol});

/// Symbols are copied into new task definitions. Editing this local catalogue
/// never mutates a measurement, bundle or historical definition.
class UnitLibrary {
  UnitLibrary(this.preferences);
  final LocalPreferences preferences;
  Future<List<CustomUnit>> all() async {
    final entries = await preferences.read('units') as List? ?? const [];
    return [
      for (final e in entries)
        (
          id: e['id'] as String,
          name: e['name'] as String,
          symbol: e['symbol'] as String,
        ),
    ];
  }

  Future<void> _write(List<CustomUnit> entries) => preferences.put('units', [
    for (final e in entries) {'id': e.id, 'name': e.name, 'symbol': e.symbol},
  ]);

  Future<void> save(String name, String symbol, {String? id}) async {
    name = name.trim();
    symbol = symbol.trim();
    if (name.isEmpty || symbol.isEmpty) {
      throw ArgumentError('Bitte Name und Symbol eingeben.');
    }
    final list = await all();
    if (list.any((u) => u.id != id && u.symbol == symbol)) {
      throw ArgumentError('Dieses Symbol ist schon vorhanden.');
    }
    final unit = (id: id ?? const Uuid().v4(), name: name, symbol: symbol);
    if (id == null) {
      list.add(unit);
    } else {
      final index = list.indexWhere((u) => u.id == id);
      if (index < 0) throw StateError('Bitte neu laden.');
      list[index] = unit;
    }
    await _write(list);
  }

  Future<void> remove(String id) async {
    final units = await all();
    await _write(units..removeWhere((u) => u.id == id));
  }
}
