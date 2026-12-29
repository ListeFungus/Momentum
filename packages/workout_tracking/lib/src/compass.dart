part of '../workout_tracking.dart';

String _elapsed(int? d, {bool short = false}) => switch (d) {
  null => '–',
  0 => 'Heute',
  1 => short ? '1 Tag' : 'Gestern',
  _ => short ? '$d Tage' : 'Vor $d Tagen',
};
String _span(int n) => n == 0 ? 'Gesamt' : '$n Tage';
String _parent(String path) =>
    path.contains('.') ? path.substring(0, path.lastIndexOf('.')) : '';
const _axes = {
  Group.movement: 'Bewegung',
  Group.area: 'Muskeln',
  Group.kind: 'Trainingsart',
};
const _mainKeys = {
  Group.movement: ['pull', 'hinge', 'push', 'core', 'squat'],
  Group.area: ['calves', 'back', 'chest', 'glutes', 'biceps'],
  Group.kind: ['stretch', 'mobility', 'endurance', 'strength', 'stability'],
};
typedef _Entry =
    ({String key, String name, WorkoutFilter filter, WorkoutStats data});

class _Compass extends StatefulWidget {
  const _Compass(this.diary, this.start, this.active);
  final Diary diary;
  final void Function(Exercise) start;
  final bool active;
  @override
  State<_Compass> createState() => _CompassState();
}

class _CompassState extends State<_Compass> {
  Group axis = Group.movement;
  String group = '', selected = '';
  bool counts = false, armsFirst = false;
  String arm = '';
  bool get upper => group == 'push' || group == 'pull';
  bool get byArms => upper && armsFirst && arm.isEmpty;
  int days = 30, recent = 0;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  bool get moves => axis == Group.movement;
  bool get terminal =>
      moves && group.isNotEmpty && movementChildren(group).isEmpty;
  Map<String, String> get labels => switch (axis) {
    Group.area => muscles,
    Group.kind => kinds,
    _ =>
      group.isEmpty
          ? movements
          : terminal || byArms
          ? executions
          : {for (final k in movementChildren(group)) k: movementParts[k]!},
  };
  void change(VoidCallback fn) {
    setState(fn);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void select(String k) => change(() {
    if (!moves) {
      selected = k;
      return;
    }
    if (byArms) {
      arm = k;
      selected = '';
      return;
    }
    if (terminal || arm.isNotEmpty) {
      selected = selected == k ? '' : k;
      return;
    }
    group = k;
    selected = '';
  });
  void up([String? jump]) => change(() {
    if (arm.isNotEmpty) {
      arm = '';
      selected = '';
      if (jump == null || jump == group) return;
    }
    final prev = movementRoot(group);
    group = jump ?? _parent(group);
    selected = group.isEmpty ? prev : '';
    if (group.isEmpty) armsFirst = false;
  });
  Future<void> period() async {
    final v = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (c) => SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    counts ? 'Sätze im Zeitraum' : 'Zuletzt trainiert',
                    style: c.fonts.titleLarge,
                  ),
                  for (final n in [7, 14, 28, 30, 90, 0])
                    ListTile(
                      title: Text(
                        n == 0 ? 'Gesamter Verlauf' : 'Letzte $n Tage',
                      ),
                      trailing:
                          n == (counts ? days : recent)
                              ? const Icon(Icons.check)
                              : null,
                      onTap: () => Navigator.pop(c, n),
                    ),
                  Padding(
                    padding: _insets,
                    child: _detail(
                      c,
                      'Heute ist eingeschlossen. Beide Ansichten behalten ihren eigenen Zeitraum.',
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
    if (mounted && v != null) {
      setState(() {
        if (counts) {
          days = v;
        } else {
          recent = v;
        }
      });
    }
  }

  Future<void> exercises(WorkoutFilter filter) async {
    final e = await _open<Exercise>(
      context,
      _Browse(widget.diary, filter: filter),
    );
    if (e != null && mounted) widget.start(e);
  }

  void log(_Entry item) {
    final useSets = counts;
    _open(
      context,
      Scaffold(
        appBar: AppBar(title: Text(item.name)),
        body: SafeArea(
          child: _narrow(
            ListenableBuilder(
              listenable: widget.diary,
              builder: (c, _) {
                final stats = item.filter.evaluate(
                  widget.diary.data,
                  DateTime.now(),
                  days: days,
                  recentDays: recent,
                );
                return _History(
                  widget.diary,
                  only: useSets ? stats.period : stats.recent,
                  match: (a) => item.filter.matches(a.exercise),
                  header: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (item.filter.move.isNotEmpty)
                        Text(
                          movementLabel(item.filter.move),
                          style: c.fonts.titleMedium,
                        ),
                      _detail(
                        c,
                        '${stats.noSets ? 'Ohne Satzangabe' : stats.setLabel} · ${_span(days)}',
                      ),
                      if (stats.other > 0)
                        _detail(
                          c,
                          '${_count(stats.other, 'Eintrag', 'Einträge')} ohne Satzangabe im Zeitraum.',
                        ),
                      _gap,
                      FilledButton(
                        onPressed: () {
                          Navigator.pop(c);
                          exercises(item.filter);
                        },
                        child: const Text('Übungen anzeigen'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void compare(List<_Entry> items) {
    final list =
        items.toList()..sort(
          (a, b) =>
              counts
                  ? b.data.sets.compareTo(a.data.sets)
                  : (b.data.last ?? -1).compareTo(a.data.last ?? -1),
        );
    final peak = list.fold(
      1,
      (v, e) => math.max(v, counts ? e.data.sets : e.data.recent.length),
    );
    _open(
      context,
      Scaffold(
        appBar: AppBar(title: Text(counts ? 'Satzvergleich' : 'Vergleich')),
        body: SafeArea(
          child: _narrow(
            ListView(
              padding: _insets,
              children: [
                if (group.isNotEmpty)
                  Text(movementLabel(group), style: context.fonts.titleMedium),
                _detail(
                  context,
                  counts
                      ? 'Sätze · ${_span(days)}. Jeder Satz zählt pro Gruppe einmal. „–“ steht für fehlende Satzangaben.'
                      : 'Trainings · ${_span(recent)}. Jede Einheit zählt pro Gruppe einmal.',
                ),
                for (final e in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.name),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _elapsed(counts ? e.data.last : _ageInRange(e.data)),
                        ),
                        _sm,
                        LinearProgressIndicator(
                          value:
                              (counts ? e.data.sets : e.data.recent.length) /
                              peak,
                        ),
                      ],
                    ),
                    trailing: Text(
                      counts
                          ? e.data.setLabel
                          : _count(
                            e.data.recent.length,
                            'Training',
                            'Trainings',
                          ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      select(e.key);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int? _ageInRange(WorkoutStats data) => data.recent.isEmpty ? null : data.last;
  String metric(WorkoutStats data) =>
      counts ? data.setLabel : _elapsed(_ageInRange(data), short: true);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final data = widget.diary.data;
    _Entry entry(String key, String name, WorkoutFilter f) => (
      key: key,
      name: name,
      filter: f,
      data: f.evaluate(data, now, days: days, recentDays: recent),
    );
    final items = [
      for (final e in labels.entries)
        entry(e.key, e.value, switch (axis) {
          Group.area => WorkoutFilter(area: e.key),
          Group.kind => WorkoutFilter(kind: e.key),
          _ =>
            terminal || byArms
                ? WorkoutFilter(move: group, execution: e.key)
                : WorkoutFilter(move: e.key, execution: arm),
        }),
    ];
    final main = _mainKeys[axis]!;
    final keys =
        group.isEmpty
            ? [...main]
            : upper && !byArms
            ? ['$group.vertical', '$group.diagonal', '$group.horizontal']
            : labels.keys.toList();
    if (group.isEmpty && selected.isNotEmpty && !keys.contains(selected)) {
      keys[0] = selected;
    }
    final ring = [for (final k in keys) items.firstWhere((e) => e.key == k)];
    final chosen = items.where((e) => e.key == selected).firstOrNull;
    final scope =
        group.isEmpty
            ? null
            : entry(
              group,
              arm.isEmpty ? movementParts[group]! : executions[arm]!,
              WorkoutFilter(move: group, execution: arm),
            );
    final focus =
        chosen ??
        scope ??
        (ring.toList()..sort((a, b) => _compareRank(a, b))).first;
    final center = scope ?? focus;
    final leaf = (terminal || arm.isNotEmpty) && chosen != null;
    final direct =
        moves && !terminal && !leaf ? shortcuts(data, entry, main) : <_Entry>[];
    final children =
        group.isNotEmpty
            ? items
            : moves
            ? [
              for (final k in movementChildren(focus.key))
                entry(k, movementParts[k]!, WorkoutFilter(move: k)),
            ]
            : [
              for (final opt in (axis == Group.area ? kinds : muscles).entries)
                entry(
                  opt.key,
                  opt.value,
                  WorkoutFilter(
                    area: axis == Group.area ? focus.key : opt.key,
                    kind: axis == Group.kind ? focus.key : opt.key,
                  ),
                ),
            ].where((e) => e.data.last != null).toList();
    final peak = children.fold(
      1,
      (v, e) => math.max(v, counts ? e.data.sets : e.data.recent.length),
    );
    final t = context.fonts;
    Widget see(_Entry e) => TextButton(
      onPressed: () => exercises(e.filter),
      child: const Text('Übungen →'),
    );
    return PopScope(
      canPop: !widget.active || group.isEmpty,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && widget.active) up();
      },
      child: SingleChildScrollView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kompass',
                          style: t.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          counts
                              ? 'Erfasste Sätze'
                              : data.history.isEmpty
                              ? 'Was liegt lange zurück?'
                              : _count(
                                data.history.length,
                                'Training',
                                'Trainings',
                              ),
                          style: t.bodySmall?.copyWith(color: _lavender),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: period,
                    child: Text('${_span(counts ? days : recent)} ⌄'),
                  ),
                  IconButton(
                    tooltip: 'Weitere Auswertungen',
                    onPressed:
                        () => _open(
                          context,
                          Scaffold(
                            appBar: AppBar(title: const Text('Überblick')),
                            body: SafeArea(
                              child: _narrow(
                                ListenableBuilder(
                                  listenable: widget.diary,
                                  builder:
                                      (c, _) => _Overview(widget.diary, (e) {
                                        Navigator.pop(c);
                                        widget.start(e);
                                      }),
                                ),
                              ),
                            ),
                          ),
                        ),
                    icon: const Icon(Icons.insights),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children:
                  group.isEmpty
                      ? [
                        for (final e in _axes.entries)
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  e.key == axis ? _lime : _lavender,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ),
                            onPressed:
                                () => change(() {
                                  axis = e.key;
                                  selected = '';
                                }),
                            child: Text(e.value),
                          ),
                      ]
                      : [
                        TextButton(
                          onPressed: () => up(''),
                          style: TextButton.styleFrom(
                            foregroundColor: _lavender,
                          ),
                          child: const Text('Bewegung'),
                        ),
                        for (final p in movementPath(group)) ...[
                          const Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: _lavender,
                          ),
                          if (p == group)
                            Text(
                              movementParts[p]!,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _lime,
                              ),
                            )
                          else
                            TextButton(
                              onPressed: () => up(p),
                              style: TextButton.styleFrom(
                                foregroundColor: _lavender,
                              ),
                              child: Text(movementParts[p]!),
                            ),
                        ],
                        if (upper && arm.isEmpty)
                          TextButton.icon(
                            onPressed:
                                () => change(() {
                                  armsFirst = !armsFirst;
                                  selected = '';
                                }),
                            icon: const Icon(Icons.swap_horiz, size: 18),
                            label: Text(
                              armsFirst ? 'Nach Richtung' : 'Nach Armzahl',
                            ),
                          ),
                      ],
            ),
            const Divider(height: 1, color: _edge),
            Center(
              child: Wrap(
                children: [
                  for (final v in [false, true])
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor:
                            counts == v ? const Color(0xff45435c) : _panel,
                        foregroundColor: counts == v ? Colors.white : _lavender,
                        minimumSize: const Size(90, 36),
                      ),
                      onPressed: () => setState(() => counts = v),
                      child: Text(v ? 'Häufigkeit' : 'Zuletzt'),
                    ),
                ],
              ),
            ),
            _Wheel(
              items: [
                for (final e in ring)
                  (
                    key: e.key,
                    name: e.name,
                    value: metric(e.data),
                    rank: rank(e.data),
                  ),
              ],
              selected: selected,
              onTap: select,
              back: scope == null ? null : () => up(),
              center: Center(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          center.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        if (scope != null)
                          Text(
                            metric(center.data),
                            style: const TextStyle(
                              color: _lavender,
                              fontSize: 14,
                            ),
                          )
                        else ...[
                          Text(
                            counts
                                ? center.data.noSets
                                    ? '–'
                                    : '${center.data.sets}'
                                : switch (_ageInRange(center.data)) {
                                  null => '–',
                                  0 => 'Heute',
                                  final d => '$d',
                                },
                            style: const TextStyle(
                              fontSize: 39,
                              height: 1.15,
                              fontWeight: FontWeight.bold,
                              color: _lime,
                            ),
                          ),
                          Text(
                            counts
                                ? center.data.sets == 1
                                    ? 'Satz'
                                    : 'Sätze'
                                : _ageInRange(center.data) == null
                                ? 'Ohne Eintrag'
                                : _ageInRange(center.data) == 0
                                ? ''
                                : _ageInRange(center.data) == 1
                                ? 'Tag her'
                                : 'Tage her',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!leaf &&
                ring.map((e) => rank(e.data)).whereType<int>().toSet().length >
                    1)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  counts
                      ? 'Weiter außen · weniger Sätze'
                      : 'Weiter außen · länger her',
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(color: _lavender),
                ),
              ),
            if (leaf)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: FilledButton(
                  onPressed: () => exercises(focus.filter),
                  child: Row(
                    children: [
                      const Icon(Icons.list_rounded),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('Übungen anzeigen')),
                      Text(
                        '${data.exercises.where(focus.filter.matches).length}',
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward, size: 20),
                    ],
                  ),
                ),
              ),
            if (direct.isNotEmpty) ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Direkt zu Übungen', style: t.titleMedium),
                  TextButton(
                    onPressed: () => allVariants(direct),
                    child: const Text('Alle Varianten'),
                  ),
                ],
              ),
              ...firstVariants(
                direct,
              ).map((e) => shortcutTile(e, () => exercises(e.filter))),
              const Divider(color: _edge),
            ],
            _Trend(focus, counts, days, now, () => log(focus)),
            const Divider(color: _edge, height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    terminal || byArms
                        ? 'Ausführung'
                        : group.isEmpty
                        ? focus.name
                        : ['push', 'pull'].contains(group)
                        ? 'Richtungen'
                        : 'Untergruppen',
                    style: t.titleMedium,
                  ),
                ),
                if (!leaf) see(focus),
              ],
            ),
            for (final e in children)
              InkWell(
                onTap: () => moves ? select(e.key) : exercises(e.filter),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 49),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _edge)),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              e.name,
                              style: TextStyle(
                                color:
                                    leaf && selected == e.key
                                        ? _lime
                                        : Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (terminal || byArms)
                              Text(
                                ['push', 'pull'].contains(movementRoot(group))
                                    ? e.key == 'uni'
                                        ? 'Einarmig'
                                        : 'Beidarmig'
                                    : e.key == 'uni'
                                    ? 'Einseitig'
                                    : 'Beidseitig',
                                style: t.bodySmall?.copyWith(color: _lavender),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            Text(
                              counts
                                  ? e.data.setLabel
                                  : '${e.data.recent.length}/${scope?.data.recent.length ?? focus.data.recent.length}',
                              style: t.bodySmall,
                            ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              backgroundColor: _edge,
                              color: _lavender,
                              value:
                                  (counts
                                      ? e.data.sets
                                      : e.data.recent.length) /
                                  peak,
                              minHeight: 3,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Text(
                          _elapsed(counts ? e.data.last : _ageInRange(e.data)),
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontSize: 13, color: _lime),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: _lavender,
                      ),
                    ],
                  ),
                ),
              ),
            if (moves && !byArms) _unassigned(scope ?? focus),
            TextButton.icon(
              icon: const Icon(Icons.bar_chart, size: 19),
              label: Text(
                terminal || byArms
                    ? 'Ausführungen vergleichen'
                    : group.isNotEmpty
                    ? 'Untergruppen vergleichen'
                    : 'Alle ${labels.length} ${switch (axis) {
                      Group.area => 'Muskelbereiche',
                      Group.kind => 'Trainingsarten',
                      _ => 'Bewegungen',
                    }} vergleichen',
              ),
              onPressed: () => compare(items),
            ),
          ],
        ),
      ),
    );
  }

  // A larger rank means further out. Never promote missing observations.
  int? rank(WorkoutStats s) =>
      counts ? (s.last == null || s.noSets ? null : -s.sets) : _ageInRange(s);

  int _compareRank(_Entry a, _Entry b) {
    final x = rank(a.data), y = rank(b.data);
    if (x == null) return y == null ? 0 : 1;
    return y == null ? -1 : y.compareTo(x);
  }

  List<_Entry> shortcuts(
    Journal data,
    _Entry Function(String, String, WorkoutFilter) entry,
    List<String> main,
  ) {
    final result = <_Entry>[];
    final seen = <(String, String)>{};
    final library = data.exercises;
    for (final session in data.history) {
      for (final activity in session.entries) {
        final e = activity.exercise;
        for (final move in e.moves) {
          final root = movementRoot(move);
          if (group.isEmpty
              ? !main.contains(root)
              : !underMovement(move, group)) {
            continue;
          }
          final arms = root == 'push' || root == 'pull';
          final execution = arms || root == 'hinge' ? e.execution : '';
          if (arm.isNotEmpty && execution != arm) continue;
          if (move == root && execution.isEmpty ||
              !seen.add((move, execution))) {
            continue;
          }
          final filter = WorkoutFilter(move: move, execution: execution);
          if (!library.any(filter.matches)) continue;
          final title = [
            movementLabel(move),
            if (execution.isNotEmpty)
              arms
                  ? (execution == 'uni' ? 'Einarmig' : 'Beidarmig')
                  : (execution == 'uni' ? 'Einbeinig' : 'Beidbeinig'),
          ].join(' · ');
          final item = entry(root, title, filter);
          if (rank(item.data) != null) result.add(item);
        }
      }
    }
    return result..sort(_compareRank);
  }

  Iterable<_Entry> firstVariants(List<_Entry> all) {
    final seen = <String>{};
    return all.where((e) => group.isNotEmpty || seen.add(e.key)).take(3);
  }

  Widget shortcutTile(_Entry e, VoidCallback onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      e.name,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              metric(e.data),
              style: const TextStyle(color: _lime, fontWeight: FontWeight.w600),
            ),
            Text(
              counts ? _elapsed(e.data.last, short: true) : e.data.setLabel,
              style: const TextStyle(fontSize: 12, color: _lavender),
            ),
          ],
        ),
        const Icon(Icons.chevron_right, size: 18, color: _lavender),
      ],
    ),
    onTap: onTap,
  );

  Future<void> allVariants(List<_Entry> all) async {
    final choice = await showModalBottomSheet<WorkoutFilter>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder:
          (c) => ColoredBox(
            color: _night,
            child: ListView(
              padding: _insets,
              children: [
                const Text(
                  'Direkt zu Übungen',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                for (final e in all)
                  shortcutTile(e, () => Navigator.pop(c, e.filter)),
              ],
            ),
          ),
    );
    if (mounted && choice != null) await exercises(choice);
  }

  Widget _unassigned(_Entry scope) {
    final entries = (counts ? scope.data.period : scope.data.recent)
        .expand((e) => e.entries)
        .where(
          (a) =>
              scope.filter.matches(a.exercise) &&
              (terminal
                  ? a.exercise.execution.isEmpty
                  : a.exercise.moves.contains(scope.key)),
        );
    if (entries.isEmpty || (!terminal && movementChildren(scope.key).isEmpty)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: _detail(
        context,
        '${_count(entries.length, 'Eintrag', 'Einträge')} ohne ${terminal ? 'Angabe zur Ausführung' : 'genauere Zuordnung'}.',
      ),
    );
  }
}

class _Trend extends StatelessWidget {
  const _Trend(this.item, this.counts, this.days, this.now, this.open);
  final _Entry item;
  final bool counts;
  final int days;
  final DateTime now;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final data = item.data;
    final length =
        days == 0
            ? math.max(
              1,
              (data.last == null ? 0 : ageOf(data.period.last.day, now)) + 1,
            )
            : days;
    final bins = List.filled(math.min(45, length), 0);
    void add(int d, int n) {
      bins[bins.length - 1 - d * bins.length ~/ length] += n;
    }

    if (counts) {
      data.perDay.forEach(add);
    } else {
      for (final s in data.period) {
        add(ageOf(s.day, now), 1);
      }
    }
    final maxValue = bins.fold(1, math.max);
    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.name} · ${data.noSets ? 'Ohne Satzangabe' : data.setLabel}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  _span(days),
                  style: const TextStyle(color: _lavender, fontSize: 12),
                ),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
            _sm,
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final n in bins)
                  Expanded(
                    child: Container(
                      height: counts ? 3 + 16 * n / maxValue : 11,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: n > 0 ? _lime : const Color(0xff45435b),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _count(data.period.length, 'Training', 'Trainings'),
                    style: const TextStyle(color: _lavender, fontSize: 12),
                  ),
                ),
                const Text(
                  'Heute',
                  style: TextStyle(color: _lavender, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
