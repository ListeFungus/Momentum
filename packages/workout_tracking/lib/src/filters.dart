part of '../workout_tracking.dart';

class _Browse extends StatelessWidget {
  const _Browse(
    this.diary, {
    this.filter = const WorkoutFilter(),
    this.onHistory,
  });
  final Diary diary;
  final WorkoutFilter filter;
  final VoidCallback? onHistory;
  @override
  Widget build(BuildContext context) {
    final key = GlobalKey<_LibraryState>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Übungen'),
        actions: [
          if (onHistory != null)
            IconButton(
              tooltip: 'Übungen im Verlauf',
              onPressed: onHistory,
              icon: const Icon(Icons.history),
            ),
          IconButton(
            tooltip: 'Bildauswahl',
            icon: const Icon(Icons.image_outlined),
            onPressed: () => key.currentState?.pictures(),
          ),
          IconButton(
            tooltip: 'Übung erstellen',
            icon: const Icon(Icons.add),
            onPressed: () => key.currentState?.create(),
          ),
        ],
      ),
      body: SafeArea(
        child: _narrow(
          _Library(
            diary,
            key: key,
            initial: filter,
            picking: true,
            onSelected: (e) => Navigator.pop(context, e),
          ),
        ),
      ),
    );
  }
}

class _Pictures extends StatefulWidget {
  const _Pictures();
  @override
  State<_Pictures> createState() => _PicturesState();
}

class _PicturesState extends State<_Pictures> {
  String selected = '';
  @override
  Widget build(BuildContext context) {
    const colors = {
      'push': 0xffece5ff,
      'pull': 0xfffce5d8,
      'hinge': 0xffdceee4,
      'squat': 0xfff9edce,
      'core': 0xffe1e9fa,
      'more': 0xffebe8e3,
    };
    final children =
        selected == 'more'
            ? movements.keys.skip(5)
            : movementChildren(selected);
    return Scaffold(
      appBar: AppBar(
        title: Text(movementParts[selected] ?? 'Bildauswahl'),
        leading: BackButton(
          onPressed: () {
            if (selected.isEmpty) {
              Navigator.pop(context);
            } else {
              setState(() => selected = _parent(selected));
            }
          },
        ),
      ),
      body: SafeArea(
        child: _narrow(
          ListView(
            padding: _insets,
            children: [
              if (selected.isEmpty) ...[
                _detail(context, 'Welche Bewegung suchst du?'),
                _gap,
                LayoutBuilder(
                  builder:
                      (c, b) => Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final e in colors.entries)
                            SizedBox(
                              width: (b.maxWidth - 12) / 2,
                              child: Material(
                                color: Color(e.value),
                                clipBehavior: Clip.antiAlias,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  onTap: () => setState(() => selected = e.key),
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      children: [
                                        Image.asset(
                                          'assets/${e.key}.png',
                                          package: 'workout_tracking',
                                          fit: BoxFit.contain,
                                        ),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                movements[e.key] ?? 'Weitere',
                                                style: const TextStyle(
                                                  color: _night,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            const Icon(
                                              Icons.chevron_right,
                                              color: _night,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                ),
              ] else ...[
                if (selected == 'push' || selected == 'pull')
                  _title(context, 'Richtung relativ zum Rumpf'),
                for (final k in children)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(movementParts[k]!),
                    subtitle: switch (k) {
                      'pull.vertical' => const Text('Klimmzug, Latzug'),
                      'pull.horizontal' => const Text('Rudern am Kabel'),
                      'push.vertical' => const Text('Schulterdrücken'),
                      'push.horizontal' => const Text(
                        'Bankdrücken, Liegestütz',
                      ),
                      _ => null,
                    },
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      if (movementChildren(k).isEmpty) {
                        Navigator.pop(context, k);
                      } else {
                        setState(() => selected = k);
                      }
                    },
                  ),
                if (selected != 'more')
                  FilledButton(
                    onPressed: () => Navigator.pop(context, selected),
                    child: Text('Alle · ${movementParts[selected]}'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet(this.initial, this.all, this.query);
  final _Filters initial;
  final List<Exercise> all;
  final String query;
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _Filters {
  String move = '', execution = '';
  bool own = false;
  final areas = <String>{}, types = <String>{}, details = <String>{};
  _Filters();
  _Filters.copy(_Filters f)
    : move = f.move,
      execution = f.execution,
      own = f.own {
    details.addAll(f.details);
    areas.addAll(f.areas);
    types.addAll(f.types);
  }
  void loadPath(List<String> keys) {
    for (final k in compassCatalog.compact(keys)) {
      add(k);
    }
    if (move.isNotEmpty) {
      final root = movementRoot(move);
      if (['pull', 'push', 'hinge', 'squat'].contains(root)) {
        details.removeWhere(
          (k) =>
              compassCatalog.axis(k) ==
              (['pull', 'push'].contains(root) ? 'arms' : 'legs'),
        );
      }
    }
  }

  void add(String k) {
    _assign(
      k,
      move: (v) => move = v,
      area: areas.add,
      type: types.add,
      execution: (v) => execution = v,
      detail: (v) {
        if (CompassCatalog.legacyExec.containsKey(v)) {
          details.removeWhere(CompassCatalog.legacyExec.containsKey);
        }
        details.add(v);
      },
    );
  }

  bool get active =>
      details.isNotEmpty ||
      own ||
      move.isNotEmpty ||
      execution.isNotEmpty ||
      areas.isNotEmpty ||
      types.isNotEmpty;
  bool matches(Exercise e, String q) =>
      (!own || !e.id.startsWith('library.')) &&
      areas.every(e.catalogKeys.contains) &&
      details.every(e.catalogKeys.contains) &&
      (types.isEmpty || types.any(e.types.contains)) &&
      (execution.isEmpty || e.execution == execution) &&
      e.matchesSearch(q, movement: move);
}

class _FilterSheetState extends State<_FilterSheet> {
  late _Filters f = _Filters.copy(widget.initial);
  Group axis = Group.area;
  @override
  Widget build(BuildContext c) {
    final map =
        axis == Group.area
            ? muscles
            : axis == Group.kind
            ? kinds
            : movements;
    final hits = widget.all.where((e) => f.matches(e, widget.query)).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Filter'),
        actions: [
          TextButton(
            onPressed: () => setState(() => f = _Filters()),
            child: const Text('Leeren'),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: _footer(
          FilledButton(
            onPressed: () => Navigator.pop(c, f),
            child: Text('${_count(hits, 'Übung', 'Übungen')} anzeigen'),
          ),
        ),
      ),
      body: SafeArea(
        child: _narrow(
          ListView(
            padding: _insets,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: f.own,
                onChanged: (v) => setState(() => f.own = v!),
                title: const Text('Nur eigene Übungen'),
              ),
              _title(c, 'Weitere Merkmale'),
              _DetailChips(
                f.details,
                (k) => setState(() => f.details.remove(k)),
                (k) => setState(() => f.add(k)),
              ),
              _title(c, 'Ausführung'),
              _Execution(
                f.execution,
                (v) => setState(() {
                  f.execution = v;
                  f.details.removeWhere(CompassCatalog.legacyExec.containsKey);
                }),
                filter: true,
              ),
              _gap,
              Wrap(
                spacing: 6,
                children: [
                  for (final e in _axes.entries)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(e.value),
                      selected: axis == e.key,
                      onSelected: (_) => setState(() => axis = e.key),
                    ),
                ],
              ),
              _sm,
              _detail(c, switch (axis) {
                Group.area => 'Alle gewählten Muskelbereiche müssen vorkommen.',
                Group.kind => 'Eine der gewählten Trainingsarten genügt.',
                _ => 'Die Richtung wählst du in der Liste.',
              }),
              for (final e in map.entries)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.value),
                  value:
                      axis == Group.movement
                          ? movementRoot(f.move.replaceAll('?', '')) == e.key
                          : (axis == Group.area ? f.areas : f.types).contains(
                            e.key,
                          ),
                  onChanged:
                      (v) => setState(() {
                        if (axis == Group.movement) {
                          f.move = v! ? e.key : '';
                          return;
                        }
                        final set = axis == Group.area ? f.areas : f.types;
                        if (v!) {
                          set.add(e.key);
                        } else {
                          set.remove(e.key);
                        }
                      }),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Execution extends StatelessWidget {
  const _Execution(this.value, this.changed, {this.filter = false});
  final String value;
  final ValueChanged<String> changed;
  final bool filter;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 5,
    children: [
      for (final option
          in {'': filter ? 'Alle' : 'Offen', ...executions}.entries)
        ChoiceChip(
          label: Text(option.value),
          showCheckmark: false,
          selected: option.key == value,
          onSelected: (_) => changed(option.key),
        ),
    ],
  );
}
