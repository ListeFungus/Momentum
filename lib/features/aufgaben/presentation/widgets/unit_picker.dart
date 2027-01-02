import 'package:flutter/material.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/unit_library.dart';

class UnitPicker extends StatefulWidget {
  const UnitPicker(this.repo, {super.key});
  final AufgabenRepository repo;
  @override
  State<UnitPicker> createState() => _UnitPickerState();
}

class _UnitPickerState extends State<UnitPicker> {
  late final library = UnitLibrary(widget.repo.preferences);
  late Future<List<CustomUnit>> units = library.all();
  late final existing = widget.repo.customUnits();

  Future<void> edit([CustomUnit? current]) async {
    var name = current?.name ?? '', symbol = current?.symbol ?? '';
    String? error;
    bool saving = false;
    final saved = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, update) {
              Future<void> write(bool remove) async {
                update(() => saving = true);
                try {
                  if (remove) {
                    await library.remove(current!.id);
                  } else {
                    await library.save(name, symbol, id: current?.id);
                  }
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (context.mounted) {
                    update(() {
                      error =
                          e is ArgumentError
                              ? e.message.toString()
                              : 'Speichern fehlgeschlagen.';
                      saving = false;
                    });
                  }
                }
              }

              return AlertDialog(
                scrollable: true,
                title: Text(
                  current == null ? 'Neue Einheit' : 'Einheit bearbeiten',
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      initialValue: name,
                      onChanged: (s) => name = s,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        hintText: 'Kilogramm',
                      ),
                    ),
                    TextFormField(
                      initialValue: symbol,
                      onChanged: (s) => symbol = s,
                      decoration: const InputDecoration(
                        labelText: 'Symbol',
                        hintText: 'kg',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Änderungen an der Auswahl gelten für neue Trackings. Bestehende Werte und Einheiten bleiben erhalten.',
                    ),
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
                actions: [
                  if (current != null)
                    TextButton(
                      onPressed: saving ? null : () => write(true),
                      child: const Text('Aus Auswahl entfernen'),
                    ),
                  TextButton(
                    onPressed: saving ? null : () => Navigator.pop(context),
                    child: const Text('Abbrechen'),
                  ),
                  FilledButton(
                    onPressed: saving ? null : () => write(false),
                    child: const Text('Speichern'),
                  ),
                ],
              );
            },
          ),
    );
    if (saved == true && mounted) {
      setState(() => units = library.all());
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: FutureBuilder<List<CustomUnit>>(
      future: units,
      builder: (context, snapshot) {
        final saved = snapshot.data ?? const <CustomUnit>[];
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            ListTile(
              title: Text(
                'Eigene Einheiten',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              subtitle: const Text(
                'Das Symbol wird ohne Umrechnung übernommen.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Neue Einheit'),
              onTap: () => edit(),
            ),
            for (final e in saved)
              ListTile(
                title: Text(e.name),
                subtitle: Text(e.symbol),
                trailing: IconButton(
                  tooltip: 'Einheit bearbeiten',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => edit(e),
                ),
                onTap: () => Navigator.pop(context, e.symbol),
              ),
            FutureBuilder<List<String>>(
              future: existing,
              builder: (_, snapshot) {
                final others = (snapshot.data ?? const <String>[]).where(
                  (s) => !saved.any((u) => u.symbol == s),
                );
                if (others.isEmpty) return const SizedBox.shrink();
                return Column(
                  children: [
                    const Divider(),
                    const ListTile(title: Text('In Trackings verwendet')),
                    for (final symbol in others)
                      ListTile(
                        title: Text(symbol),
                        onTap: () => Navigator.pop(context, symbol),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    ),
  );
}
