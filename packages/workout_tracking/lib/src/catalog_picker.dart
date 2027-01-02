part of '../workout_tracking.dart';

/// Used by the compass, the exercise editor and library filters. Selecting a
/// branch to explore it is distinct from assigning that branch to a profile.
class _CatalogPicker extends StatefulWidget {
  const _CatalogPicker({
    this.assign = false,
    this.search = false,
    this.options = const [],
    this.exercises = const {},
    this.filters = const {},
  });
  final bool assign, search;
  final List<String> options;
  final Map<String, String> exercises, filters;
  @override
  State<_CatalogPicker> createState() => _CatalogPickerState();
}

class _CatalogPickerState extends State<_CatalogPicker> {
  final c = compassCatalog;
  final field = TextEditingController();
  final trail = <String>[];
  String query = '';
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void done(String id) => Navigator.pop(context, id);
  void open(String id) {
    if (!widget.assign) {
      done(id);
      return;
    }
    if (c.selectable(id) && c.children(id).isEmpty) {
      done(id);
      return;
    }
    field.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      query = '';
      trail.add(id);
    });
  }

  void back() => setState(() {
    field.clear();
    query = '';
    trail.removeLast();
  });
  @override
  Widget build(BuildContext context) {
    final k = trail.lastOrNull;
    final history =
        query.isEmpty
            ? <String>[]
            : widget.exercises.keys
                .where(
                  (id) => widget.exercises[id]!.toLowerCase().contains(
                    query.toLowerCase(),
                  ),
                )
                .toList();
    final hits = query.isEmpty ? null : c.search(query);
    Widget line(String id) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(c.name(id)),
      subtitle:
          hits == null
              ? null
              : Text(c.path(id), maxLines: 3, overflow: TextOverflow.ellipsis),
      trailing: Icon(
        widget.assign && c.children(id).isEmpty
            ? Icons.add
            : Icons.chevron_right,
      ),
      onTap: () => open(id),
    );
    return PopScope<String>(
      canPop: k == null,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && trail.isNotEmpty) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: k == null ? null : BackButton(onPressed: back),
          title: Text(
            k != null
                ? c.name(k)
                : widget.assign
                ? 'Merkmal auswählen'
                : widget.search
                ? 'Kompass durchsuchen'
                : 'Alle Filter',
          ),
        ),
        body: SafeArea(
          child: _narrow(
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
                  child: TextField(
                    autofocus: widget.search,
                    controller: field,
                    onChanged: (v) => setState(() => query = v.trim()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Soleus, Ziehen, BWS …',
                    ),
                  ),
                ),
                Expanded(
                  child:
                      hits != null
                          ? hits.isEmpty && history.isEmpty
                              ? const Center(
                                child: Text('Kein Treffer im Katalog.'),
                              )
                              : ListView.builder(
                                padding: _insets,
                                itemCount: hits.length + history.length,
                                itemBuilder:
                                    (_, i) =>
                                        i < history.length
                                            ? ListTile(
                                              title: Text(
                                                widget.exercises[history[i]]!,
                                              ),
                                              subtitle: const Text(
                                                'Übung in deiner Auswahl',
                                              ),
                                              onTap:
                                                  () => done(
                                                    'exercise:${history[i]}',
                                                  ),
                                            )
                                            : line(hits[i - history.length]),
                              )
                          : ListView(
                            key: ValueKey(k),
                            padding: _insets,
                            children: [
                              if (k != null) ...[
                                if (c.info(k).isNotEmpty)
                                  _detail(context, c.info(k)),
                                if (c.selectable(k))
                                  TextButton.icon(
                                    onPressed: () => done(k),
                                    icon: const Icon(Icons.add),
                                    label: Text('${c.name(k)} übernehmen'),
                                  ),
                                for (final id in c.children(k)) line(id),
                              ] else ...[
                                if (widget.filters.isNotEmpty) ...[
                                  for (final pair in widget.filters.entries)
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(c.name(pair.key)),
                                      subtitle: Text(
                                        pair.value.isEmpty
                                            ? 'Alle'
                                            : pair.value,
                                      ),
                                      onTap: () => done('tab:${pair.key}'),
                                      trailing:
                                          pair.value.isEmpty
                                              ? const Icon(Icons.chevron_right)
                                              : IconButton(
                                                tooltip:
                                                    '${c.name(pair.key)} zurücksetzen',
                                                icon: const Icon(Icons.close),
                                                onPressed:
                                                    () => done(
                                                      'clear:${pair.key}',
                                                    ),
                                              ),
                                    ),
                                  if (widget.filters.values.any(
                                    (v) => v.isNotEmpty,
                                  ))
                                    TextButton(
                                      onPressed: () => done('reset'),
                                      child: const Text(
                                        'Alle Filter zurücksetzen',
                                      ),
                                    ),
                                  _title(context, 'Schnelleinstiege'),
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      for (final option
                                          in const {
                                            'shoulders': 'Schultern',
                                            'strength': 'Krafttag',
                                            'pull': 'Zugtag',
                                            'endurance': 'Ausdauer',
                                            'clear': 'Freie Auswahl',
                                          }.entries)
                                        ActionChip(
                                          label: Text(option.value),
                                          onPressed:
                                              () => done('demo:${option.key}'),
                                        ),
                                    ],
                                  ),
                                  _detail(
                                    context,
                                    'Diese Einstiege setzen die Filter neu und zeigen deinen eigenen Verlauf.',
                                  ),
                                  TextButton(
                                    onPressed: () => done('help'),
                                    child: const Text('So wird gezählt'),
                                  ),
                                ],
                                if (!widget.assign &&
                                    widget.options.isNotEmpty) ...[
                                  _title(context, 'Hier passend'),
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      for (final id in widget.options)
                                        ActionChip(
                                          label: Text(c.name(id)),
                                          onPressed: () => done(id),
                                        ),
                                    ],
                                  ),
                                ],
                                for (final section in c.sections.entries) ...[
                                  _title(context, section.key),
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      for (final id in section.value)
                                        ActionChip(
                                          label: Text(c.name(id)),
                                          onPressed: () => open(id),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ],
                          ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailChips extends StatelessWidget {
  const _DetailChips(this.values, this.remove, this.add);
  final Iterable<String> values;
  final ValueChanged<String> remove, add;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: [
      for (final id in values)
        InputChip(
          label: Text(compassCatalog.name(id)),
          tooltip: compassCatalog.path(id),
          onDeleted: () => remove(id),
        ),
      ActionChip(
        avatar: const Icon(Icons.add, size: 18),
        label: const Text('Merkmal hinzufügen'),
        onPressed: () async {
          final k = await _open<String>(
            context,
            const _CatalogPicker(assign: true),
          );
          if (k != null && context.mounted) add(k);
        },
      ),
    ],
  );
}

void _addUnique(
  Iterable<String> current,
  void Function(String) put,
  String value,
) {
  if (!current.contains(value)) put(value);
}

/// Preserve the established storage fields when coming from the new picker.
/// More specific observations are stored alongside them, never in the note.
void _assign(
  String id, {
  required void Function(String) move,
  required void Function(String) area,
  required void Function(String) type,
  required void Function(String) execution,
  required void Function(String) detail,
}) {
  final code = CompassCatalog.legacyMoves[id];
  if (code != null) {
    move(code);
    return;
  }
  if (muscles.containsKey(id)) {
    area(id);
    return;
  }
  if (kinds.containsKey(id)) {
    type(id);
    return;
  }
  final exec = CompassCatalog.legacyExec[id];
  if (exec != null) execution(exec);
  detail(id);
}
