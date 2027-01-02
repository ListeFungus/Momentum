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
typedef _Entry =
    ({String key, String name, WorkoutFilter filter, WorkoutStats data});

class _Compass extends StatefulWidget {
  const _Compass(this.diary, this.start, this.active, this.openLibrary);
  final VoidCallback openLibrary;
  final Diary diary;
  final void Function(Exercise) start;
  final bool active;
  @override
  State<_Compass> createState() => _CompassState();
}

class _CompassState extends State<_Compass> {
  final catalog = compassCatalog;
  final nav = CompassNavigation();
  CompassPath get path => nav.local;
  List<CompassPath> get trail => nav.trail;
  bool counts = false;
  int days = 30, recent = 0;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void update(VoidCallback action) {
    setState(action);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void select(String k) => update(() => nav.pick(k));
  void up([int? to]) => update(() => nav.back(to));
  void pivot(String k) => update(() => nav.pivot(k));

  String scope() {
    final labels = <String>[];
    for (final t in CompassNavigation.tabs) {
      final p = nav.at(t);
      if (p.keys.isEmpty) continue;
      if (t == 'body') {
        final i = p.keys.lastIndexWhere(
          (k) => ['body', 'anatomy'].contains(catalog.axis(k)),
        );
        labels.addAll(p.keys.skip(math.max(0, i)).map(catalog.name));
      } else if (t == 'move' &&
          p.keys.length > 1 &&
          ['pull', 'push'].contains(p.keys.first) &&
          p.keys[1].startsWith('${p.keys.first}_')) {
        labels.add(
          '${catalog.name(p.keys[1])} ${catalog.name(p.keys.first).toLowerCase()}',
        );
        labels.addAll(p.keys.skip(2).map(catalog.name));
      } else {
        labels.addAll(p.keys.map(catalog.name));
      }
    }
    if (labels.isNotEmpty &&
        nav.at('type').keys.isEmpty &&
        labels.join().length < 22) {
      labels.add('alle Trainingsarten');
    }
    return labels.isEmpty ? 'Alle Einträge' : labels.join(' · ');
  }

  Future<void> browse({bool search = false}) async {
    final records = historyFor(nav.filter);
    final choice = await _open<String>(
      context,
      _CatalogPicker(
        search: search,
        options: path.options,
        exercises: {
          for (final x in records) x.a.exercise.id: x.a.exercise.name,
        },
        filters: {
          for (final t in CompassNavigation.tabs)
            t: nav.at(t).keys.map(catalog.name).join(' › '),
        },
      ),
    );
    if (!mounted || choice == null) return;
    if (choice.startsWith('exercise:')) {
      showRecords(nav.filter, id: choice.substring(9));
      return;
    }
    if (choice == 'help') {
      explain();
      return;
    }
    update(() {
      if (choice.startsWith('clear:')) {
        nav.clear(choice.substring(6));
      } else if (choice.startsWith('tab:')) {
        nav.tab = choice.substring(4);
      } else if (choice.startsWith('demo:')) {
        nav.example(choice.substring(5));
      } else if (choice == 'reset') {
        nav.reset();
      } else if (!search && path.options.contains(choice)) {
        nav.pivot(choice);
      } else {
        nav.jump(choice);
      }
    });
  }

  List<({Activity a, int age, int sets})> historyFor(
    WorkoutFilter filter, {
    bool unknown = false,
    int within = 0,
  }) {
    final result = <({Activity a, int age, int sets})>[];
    final now = DateTime.now();
    for (final s in widget.diary.data.history) {
      final age = ageOf(s.day, now);
      if (age < 0 || (within > 0 && age >= within)) continue;
      for (final a in s.entries) {
        final efforts = filter.matchingEfforts(a).toList();
        if (efforts.isEmpty) continue;
        if (unknown &&
            catalog
                .children(path.ring)
                .any((k) => k != 'all' && nav.option(k).matchesActivity(a))) {
          continue;
        }
        result.add((
          a: a,
          age: age,
          sets: efforts.where((e) => e.isSet).length,
        ));
      }
    }
    return result;
  }

  Future<void> showRecords(
    WorkoutFilter filter, {
    bool unknown = false,
    bool fromLibrary = false,
    int within = 0,
    String? id,
  }) async {
    final rows =
        historyFor(
          filter,
          unknown: unknown,
          within: within,
        ).where((r) => id == null || r.a.exercise.id == id).toList();
    final ids = rows.map((r) => r.a.exercise.id).toSet();
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (c) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(c).height * .77,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: _insets,
                children: [
                  Text(
                    unknown ? 'Ohne weitere Zuordnung' : 'Übungen im Verlauf',
                    style: c.fonts.titleLarge,
                  ),
                  _detail(
                    c,
                    unknown
                        ? nav.keys(peers: true).map(catalog.name).join(' · ')
                        : scope(),
                  ),
                  _detail(
                    c,
                    '${_count(rows.length, "Eintrag", "Einträge")} · ${within == 0 ? "Gesamter Verlauf" : _span(within)}',
                  ),
                  if (rows.isEmpty) const Text('Keine passenden Einträge.'),
                  for (final key in ids)
                    Builder(
                      builder: (c) {
                        final list =
                            rows.where((r) => r.a.exercise.id == key).toList();
                        final total = list.fold(0, (n, r) => n + r.sets);
                        return ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          initiallyExpanded: id != null,
                          title: Text(list.first.a.exercise.name),
                          subtitle: Text(
                            '${_elapsed(list.first.age)} · ${list.any((r) => r.sets > 0) ? _count(total, "Satz", "Sätze") : "Ohne Satzangabe"}',
                          ),
                          children: [
                            for (final r in list)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  '${_elapsed(r.age)} · ${r.sets == 0 ? "Ohne Satzangabe" : _count(r.sets, "Satz", "Sätze")}',
                                ),
                                subtitle: Text(
                                  [
                                    r.a.exercise.name,
                                    r.a.exercise.subtitle,
                                  ].join(' · '),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  if (!unknown && !fromLibrary)
                    TextButton(
                      onPressed: () {
                        Navigator.pop(c);
                        exercises(filter);
                      },
                      child: const Text('Zur Übungsauswahl'),
                    ),
                ],
              ),
            ),
          ),
    );
  }

  void explain() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder:
        (c) => ListView(
          shrinkWrap: true,
          padding: _insets,
          children: [
            Text('So wird gezählt', style: c.fonts.titleLarge),
            _title(c, 'Drei Blickwinkel'),
            const Text(
              'Alle Filter müssen dieselbe Ausführung treffen. Jeder Satz zählt in der Auswahl einmal. Ein Wechsel behält die anderen Filter. Die Mitte führt im aktuellen Kompass zurück.',
            ),
            _title(c, 'Zuletzt und Sätze'),
            const Text(
              'Weiter außen liegt eine längere Pause oder eine kleinere Satzsumme. Beide Zeiträume schließen heute ein. Die Kontur zeigt den Hinweis des Rings. Nur die ausgefüllte Fläche mit Haken ist ausgewählt.',
            ),
            _title(c, 'Offene Angaben'),
            const Text(
              'Ein Strich bedeutet, dass es keine vergleichbare Angabe gibt. Aktivitäten ohne Satzangabe bleiben unter „Zuletzt“ sichtbar. Null Sätze setzt einen älteren Satzbeleg voraus. Nur ausdrücklich erfasste Ziele und Ausdauerformen werden ausgewertet. Sie können sich überschneiden.',
            ),
          ],
        ),
  );
  Future<void> info(String id) async {
    final n = catalog.nodes[id]!;
    final related = {
      ...catalog.links(id, 'related'),
      if (n['link'] != null) n['link'] as String,
      if (n['atlas'] != null) n['atlas'] as String,
    };
    final target = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (c) => ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * .74,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: _insets,
              children: [
                Text(catalog.name(id), style: c.fonts.titleLarge),
                _detail(c, catalog.path(id)),
                if (catalog.info(id).isNotEmpty) ...[
                  _gap,
                  Text(catalog.info(id)),
                ],
                if (n['position'] != null) ...[
                  _title(c, 'Gelenkstellung'),
                  Text(n['position']),
                ],
                if (catalog.links(id, 'profiles').isNotEmpty) ...[
                  _title(c, 'Mögliche Funktionen'),
                  _detail(
                    c,
                    'Eine mögliche Funktion belegt keine tatsächliche Beteiligung im Training.',
                  ),
                  for (final p in catalog.links(id, 'profiles'))
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        '$p · ${catalog.profile(p).split('\n').first}',
                      ),
                      children: [
                        _detail(
                          c,
                          catalog.profile(p).split('\n').skip(1).join('\n'),
                        ),
                      ],
                    ),
                ],
                if (related.isNotEmpty) _title(c, 'Verwandte Zugänge'),
                for (final k in related)
                  ListTile(
                    title: Text(catalog.name(k)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(c, k),
                  ),
              ],
            ),
          ),
    );
    if (mounted && target != null) update(() => nav.jump(target));
  }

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
                  for (final n in [7, 14, 28, 30, 60, 90, 180, 365, 0])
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
      update(() {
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
      _Browse(
        widget.diary,
        filter: filter,
        onHistory: () => showRecords(filter, fromLibrary: true),
      ),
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
                  match: item.filter.matchesActivity,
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

  void compare(List<_Entry> items, {bool allKinds = false}) {
    final list =
        items.where((e) => e.key != 'all').toList()..sort(_compareRank);
    final peak = list.fold(
      1,
      (v, e) => math.max(v, counts ? e.data.sets : e.data.recent.length),
    );
    _open(
      context,
      Scaffold(
        appBar: AppBar(
          title: Text(
            allKinds
                ? 'Alle Trainingsarten'
                : counts
                ? 'Satzvergleich'
                : 'Vergleich',
          ),
        ),
        body: SafeArea(
          child: _narrow(
            ListView(
              padding: _insets,
              children: [
                if (nav.keys(peers: true).isNotEmpty)
                  Text(
                    nav.keys(peers: true).map(catalog.name).join(' › '),
                    style: context.fonts.titleMedium,
                  ),
                if (allKinds)
                  ListTile(
                    title: const Text('Weitere Arten im Ring'),
                    onTap: () {
                      Navigator.pop(context);
                      pivot('moreType');
                    },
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
                      if (allKinds) {
                        update(() => nav.jump(e.key));
                      } else {
                        select(e.key);
                      }
                    },
                  ),
                _detail(
                  context,
                  counts
                      ? 'Sätze · ${_span(days)}. Je weniger Sätze, desto länger die Striche am Ring. Jeder Satz zählt pro Gruppe einmal. „–“ steht für fehlende Satzangaben.'
                      : 'Trainings · ${_span(recent)}. Je länger das letzte Training zurückliegt, desto länger die Striche am Ring. Jede Einheit zählt pro Gruppe einmal.',
                ),
                if (path.ring == 'move')
                  ListTile(
                    title: const Text('Weitere Bewegungen'),
                    onTap: () {
                      Navigator.pop(context);
                      pivot('moreMove');
                    },
                  ),
                ListTile(title: const Text('So wird gezählt'), onTap: explain),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int? _ageInRange(WorkoutStats data) => data.recent.isEmpty ? null : data.last;
  String metric(WorkoutStats data) {
    if (counts) {
      if (data.noSets) return '–';
      return data.setLabel;
    }
    final age = _ageInRange(data);
    if (age == null && data.last != null) return 'Außerhalb';
    return age == null
        ? '–'
        : age == 1
        ? 'Gestern'
        : _elapsed(age, short: true);
  }

  void overview() {
    _open(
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
    );
  }

  void _openStep(String tab, String key) {
    update(() {
      nav.tab = tab;
      if (key == path.current) return;
      final index = trail.lastIndexWhere((p) => p.current == key);
      if (index >= 0) {
        nav.back(index);
      } else {
        // A course shortcut can supply several criteria in one step.
        nav.jump(key);
      }
    });
  }

  static const _rule = SizedBox(
    width: double.infinity,
    height: 1,
    child: ColoredBox(color: _edge),
  );

  Widget _pathRow(String t) {
    final active = nav.tab == t;
    final label = catalog.name(t);
    final state = nav.at(t);
    final keys = state.keys;
    final empty = keys.isEmpty;
    void activate() => update(() => nav.tab = t);
    return LayoutBuilder(
      builder: (context, bounds) {
        final narrow = bounds.maxWidth < 335;
        final wideType = MediaQuery.textScalerOf(context).scale(14) > 17;
        final lane = Semantics(
          selected: active,
          button: true,
          child: InkWell(
            onTap: activate,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  if (active) ...[
                    const Icon(Icons.circle, color: _lime, size: 6),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: narrow ? 11.5 : 12.5,
                        color: active ? _lime : _muted,
                        fontVariations: active ? _strong : _medium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        Widget step(String? k, int i) {
          final isLast = k != null && k == keys.last;
          return Semantics(
            button: true,
            child: InkWell(
              key: ValueKey('compass.path.$t.${k ?? "all"}'),
              onTap: k == null ? activate : () => _openStep(t, k),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (i != 0)
                      const Icon(Icons.chevron_right, size: 14, color: _muted),
                    Flexible(
                      child: Text(
                        k == null ? 'Alle' : catalog.name(k),
                        style: TextStyle(
                          color: active && isLast ? _lime : _ink,
                          fontSize: narrow ? 12.5 : 14,
                          fontVariations: isLast ? _strong : _medium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final crumbs = Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (empty) step(null, 0),
            for (final (i, k) in keys.indexed) step(k, i),
          ],
        );
        final toggle = IconButton(
          tooltip: empty ? '$label auswählen' : '$label zurücksetzen',
          onPressed: empty ? activate : () => update(() => nav.clear(t)),
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          padding: EdgeInsets.zero,
          icon: Icon(empty ? Icons.add : Icons.close, size: 18, color: _muted),
        );
        return Row(
          children: [
            if (wideType)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [lane, crumbs],
                ),
              )
            else ...[
              SizedBox(width: narrow ? 85 : 98, child: lane),
              Expanded(child: crumbs),
            ],
            toggle,
          ],
        );
      },
    );
  }

  Widget _controls() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Transform(
                      transform: Matrix4.skewX(-.42),
                      alignment: Alignment.center,
                      child: Row(
                        children: [
                          for (var i = 0; i < 3; i++)
                            Container(
                              margin: const EdgeInsets.only(left: 3),
                              width: 4,
                              height: 14,
                              color: _lime,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Transform(
                      transform: Matrix4.skewX(-.11),
                      alignment: Alignment.center,
                      child: Text.rich(
                        TextSpan(
                          text: 'KOMPASS',
                          children: const [
                            TextSpan(text: '.', style: TextStyle(color: _lime)),
                          ],
                        ),
                        style: _display.copyWith(fontSize: 31),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (nav.keys().isNotEmpty || trail.isNotEmpty)
            IconButton(
              tooltip: 'Alle Filter zurücksetzen',
              color: _ink,
              icon: const Icon(Icons.restart_alt),
              onPressed: () => update(nav.reset),
            )
          else
            IconButton(
              tooltip: 'Weitere Auswertungen',
              color: _ink,
              icon: const Icon(Icons.insights, size: 21),
              onPressed: overview,
            ),
          IconButton(
            tooltip: 'Kompass durchsuchen',
            color: _ink,
            icon: const Icon(Icons.search_rounded, size: 24),
            onPressed: () => browse(search: true),
          ),
          IconButton(
            tooltip: 'Alle Filter',
            color: _ink,
            icon: const Icon(Icons.tune_rounded, size: 22),
            onPressed: browse,
          ),
        ],
      ),
      _rule,
      for (final t in CompassNavigation.tabs) ...[_pathRow(t), _rule],
      Row(
        children: [
          Expanded(
            flex: 2,
            child: Row(
              children: [
                for (final mode in [false, true])
                  Flexible(
                    child: Semantics(
                      selected: counts == mode,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.only(right: 14),
                          minimumSize: const Size(0, 44),
                          foregroundColor: counts == mode ? _ink : _muted,
                        ),
                        onPressed: () => update(() => counts = mode),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (counts == mode) ...[
                                const Icon(Icons.circle, color: _lime, size: 6),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                mode ? 'Sätze' : 'Zuletzt',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontVariations:
                                      counts == mode ? _strong : _medium,
                                ),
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
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: period,
                style: TextButton.styleFrom(
                  foregroundColor: _muted,
                  padding: EdgeInsets.zero,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _span(counts ? days : recent),
                        style: const TextStyle(
                          fontVariations: _bold,
                          fontSize: 13,
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _ringHeading(VoidCallback openList) {
    final title =
        const {
          'goal_0': 'Kraftziele',
          'method': 'Dehnmethoden',
          'shoulder': 'Schultermuskeln',
          'type': 'Trainingsarten',
          'move': 'Bewegungen',
          'body': 'Körperbereiche',
          'push': 'Druckrichtung',
          'pull': 'Zugrichtung',
          'arms': 'Arme',
          'legs': 'Beine',
          'coreMove': 'Rumpfaufgabe',
        }[path.ring] ??
        catalog.name(path.ring);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _showPath,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      title.toUpperCase(),
                      style: _display.copyWith(
                        fontSize: 21,
                        letterSpacing: .45,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down,
                    color: _muted,
                    size: 17,
                  ),
                ],
              ),
            ),
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: _muted,
          ),
          onPressed: openList,
          icon: const Icon(Icons.format_list_bulleted, size: 18),
          label: const Text(
            'Liste',
            style: TextStyle(fontSize: 13, fontVariations: _bold),
          ),
        ),
      ],
    );
  }

  Widget _hub(_Entry? item, bool hasData) {
    final back = trail.isNotEmpty;
    final stats = item?.data;
    final value =
        stats == null || rank(stats) == null
            ? null
            : counts
            ? stats.sets
            : stats.last;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 102),
          child: Text(
            item?.name ?? (hasData ? 'Gleichauf' : 'Kein Eintrag'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.3,
              fontVariations: _strong,
              color: _ink,
            ),
          ),
        ),
        Text(
          value?.toString() ?? '–',
          style: _display.copyWith(
            color: value == null ? _muted : _lime,
            fontSize: 54,
            height: .95,
          ),
        ),
        Text(
          value == null
              ? (hasData && item == null ? 'Gleiche Werte' : 'Kein Wert')
              : counts
              ? (value == 1 ? 'Satz' : 'Sätze')
              : value == 0
              ? 'heute'
              : value == 1
              ? 'Tag her'
              : 'Tage her',
          style: const TextStyle(
            fontSize: 12.5,
            color: _ink,
            fontVariations: _medium,
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (back) const Icon(Icons.arrow_back, size: 14, color: _muted),
            Text(
              back
                  ? 'Zurück'
                  : item == null
                  ? 'Liste'
                  : 'Öffnen',
              style: const TextStyle(
                fontSize: 11.5,
                color: _muted,
                fontVariations: _bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _actions(int recorded) {
    final f = nav.filter;
    final qty = widget.diary.data.exercises.where(f.matches).length;
    final empty = recorded == 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _rule,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 49),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  onPressed: empty ? explain : () => showRecords(f),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          empty
                              ? 'Kein passender Eintrag'
                              : '${_count(recorded, "Übung", "Übungen")} im Verlauf',
                          style: const TextStyle(
                            fontVariations: _strong,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        empty ? Icons.info_outline : Icons.arrow_forward,
                        size: 21,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Übungen anzeigen',
                child: OutlinedButton(
                  onPressed: () => exercises(f),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _ink,
                    side: const BorderSide(color: _edge),
                    minimumSize: const Size(54, 49),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  child: Semantics(
                    label:
                        '${_count(qty, "Übung", "Übungen")} in der Bibliothek',
                    excludeSemantics: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.fitness_center, size: 19),
                        const SizedBox(width: 6),
                        Text(
                          '$qty',
                          style: const TextStyle(fontVariations: _bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> selectionSheet(_Entry entry) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder:
          (c) => ListView(
            shrinkWrap: true,
            padding: _insets,
            children: [
              Text('Deine Auswahl', style: c.fonts.titleLarge),
              ListTile(
                title: const Text('Übungen anzeigen'),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () => Navigator.pop(c, 'browse'),
              ),
              for (final t in CompassNavigation.tabs)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(catalog.name(t)),
                  subtitle: Text(
                    nav.at(t).keys.isEmpty
                        ? 'Alle'
                        : nav.at(t).keys.map(catalog.name).join(' › '),
                  ),
                  onTap: () => Navigator.pop(c, t),
                  trailing:
                      nav.at(t).keys.isEmpty
                          ? null
                          : IconButton(
                            tooltip: '${catalog.name(t)} zurücksetzen',
                            onPressed: () => Navigator.pop(c, '-$t'),
                            icon: const Icon(Icons.close),
                          ),
                ),
              ListTile(
                title: const Text('Übungen im Verlauf'),
                leading: const Icon(Icons.history),
                onTap: () => Navigator.pop(c, 'history'),
              ),
              ListTile(
                title: const Text('Trainingstage anzeigen'),
                leading: const Icon(Icons.calendar_month),
                onTap: () => Navigator.pop(c, 'log'),
              ),
              ListTile(
                title: const Text('So wird gezählt'),
                leading: const Icon(Icons.info_outline),
                onTap: () => Navigator.pop(c, 'info'),
              ),
            ],
          ),
    );
    if (!mounted || result == null) return;
    switch (result) {
      case 'browse':
        await exercises(entry.filter);
      case 'history':
        await showRecords(entry.filter);
      case 'log':
        log(entry);
      case 'info':
        explain();
      default:
        update(() {
          if (result.startsWith('-')) {
            nav.clear(result.substring(1));
          } else {
            nav.tab = result;
          }
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now(), data = widget.diary.data;
    final cache = <String, WorkoutStats>{};
    _Entry entry(String key, String name, WorkoutFilter f) => (
      key: key,
      name: name,
      filter: f,
      data: cache.putIfAbsent(
        [f.move, f.execution, f.kind, ...f.criteria].join('|'),
        () => f.evaluate(data, now, days: days, recentDays: recent),
      ),
    );
    final ring = path.ring;
    final base = nav.keys(peers: true);
    final items = [
      for (final k in catalog.children(ring))
        entry(k, catalog.name(k), nav.option(k)),
    ];
    final pivotIds = path.options;
    final selected = items.where((e) => e.key == path.selected).firstOrNull;
    final parent =
        base.isEmpty
            ? null
            : entry(
              path.base.lastOrNull ?? base.last,
              catalog.name(path.base.lastOrNull ?? base.last),
              WorkoutFilter(criteria: base),
            );
    // The ring only ranks comparable peers. If every detail is unknown,
    // the hub can still show the explicitly named group total.
    final ranked =
        items.where((e) => e.key != 'all' && rank(e.data) != null).toList()
          ..sort(_compareRank);
    final tied = ranked.length > 1 && _compareRank(ranked[0], ranked[1]) == 0;
    final best = tied ? null : ranked.firstOrNull;
    final center = selected ?? best ?? (ranked.isEmpty ? parent : null);
    final highlighted = selected?.key ?? best?.key;
    final focus = selected ?? parent;
    final main = ring == 'move' || ring == 'body' || ring == 'type';

    final direct =
        path.selected.isNotEmpty || ring == 'arms' || ring == 'legs'
            ? <_Entry>[]
            : [
              'move',
              'pull',
              'push',
              'hinge',
              'bend',
              'coreMove',
            ].contains(ring)
            ? shortcuts(data, entry, ['pull', 'push', 'hinge', 'squat', 'core'])
            : ranked
                .where((e) => data.exercises.any(e.filter.matches))
                .toList();
    String short(String k) {
      const labels = {
        'm2655': 'Wade',
        'm2472': 'Langer Kopf',
        'm2473': 'Äußerer Kopf',
        'm2474': 'Innerer Kopf',
        'm2303': 'Brustbein & Rippen',
        'm2461': 'Manschette',
        'm2597': 'Oberflächlich',
        'm2603': 'Tiefe Gruppe',
      };
      final brief = catalog.nodes[k]!['short'] as String?;
      return labels[k] ??
          (brief != null && brief.isNotEmpty ? brief : catalog.name(k));
    }

    String choiceName(String k) {
      if (k == catalog.atlas(path.last('body') ?? '')) return 'Anatomie';
      if (k == 'arms') return 'Arme';
      if (k == 'push' || k == 'pull') {
        return 'Richtung';
      }
      return const {
            'coreMove': 'Rumpfaufgabe',
            'work': 'Arbeitsform',
            'spine': 'HWS · BWS · LWS',
            'role': 'Übungsart',
            'method': 'Methode',
            'joints': 'Gelenke',
            'regionCore': 'Muskeln',
          }[k] ??
          catalog.name(k);
    }

    final extra =
        const {'move': 'moreMove', 'type': 'moreType', 'body': 'anatomy'}[ring];
    final window = counts ? days : recent;
    final peerFilter = WorkoutFilter(criteria: base);
    final records = historyFor(nav.filter);
    final recorded = records.map((r) => r.a.exercise.id).toSet().length;
    final checkCoverage =
        !main &&
        parent != null &&
        !['moreType', 'moreMove', 'anatomy'].contains(ring);
    final peerCount =
        checkCoverage ? historyFor(peerFilter, within: window).length : 0;
    final untyped =
        peerCount == 0
            ? 0
            : historyFor(peerFilter, unknown: true, within: window).length;
    final detail =
        const {
          'goal_0': 'Kraftziel',
          'endMethod': 'Ausdauerform',
          'interval': 'Intervalllänge',
          'method': 'Dehnmethode',
          'arms': 'Armausführung',
          'legs': 'Beinausführung',
          'spine': 'Wirbelsäulenabschnitt',
          'push': 'Richtung',
          'pull': 'Richtung',
          'role': 'Übungsart',
          'shoulder': 'Einzelmuskel',
        }[ring] ??
        'genauere Zuordnung';
    final hasShortcut = catalog.links(path.current, 'shortcut').isNotEmpty;
    final active = focus;
    final options =
        pivotIds
            .where(
              (k) =>
                  k != ring &&
                  !['type', 'moreType', 'body', 'move'].contains(k),
            )
            .toList();
    final trend = active ?? center;

    final allTypes = [
      if (ring == 'type')
        for (final k in [
          ...catalog.children('type'),
          ...catalog.children('moreType'),
        ])
          entry(k, catalog.name(k), nav.option(k)),
    ];
    final missing = records.isEmpty;
    final current = active?.data;
    final outside =
        current != null &&
        current.last != null &&
        window > 0 &&
        current.last! >= window;
    final noSets =
        !missing && !outside && counts && current != null && current.noSets;
    final onlyBroad = selected == null && peerCount > 0 && untyped == peerCount;
    final unavailable = missing || outside || noSets || onlyBroad;
    Widget subheading(String label, String link, VoidCallback onTap) => Row(
      children: [
        Expanded(
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.05,
              color: _muted,
              fontVariations: _strong,
            ),
          ),
        ),
        Flexible(
          child: Align(
            widthFactor: 1,
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onTap,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 39),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      link,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontVariations: _strong,
                      ),
                    ),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final helpers = <Widget>[];
    // Coverage uses the comparison group, independent of the selected leaf.
    final findings = <Widget>[];
    if (data.history.isEmpty && nav.keys().isEmpty) {
      findings.add(
        _summary(
          'Was liegt lange zurück?',
          'Deine Werte erscheinen nach dem ersten Training.',
          '',
          explain,
        ),
      );
    } else if (missing) {
      findings.add(
        _summary(
          untyped > 0
              ? 'Keine eindeutige Zuordnung'
              : 'Kein gemeinsamer Eintrag',
          untyped > 0
              ? '${_count(untyped, "Eintrag", "Einträge")} ohne $detail in der Obergruppe.'
              : 'Keine Ausführung hat alle gewählten Merkmale.',
          '',
          explain,
        ),
      );
    } else if (outside) {
      findings.add(
        _summary(
          counts && !current.noSets
              ? '0 Sätze im Zeitraum'
              : 'Außerhalb des Zeitraums',
          'Zuletzt ${_elapsed(current.last).toLowerCase()} · ${_span(window)}',
          '',
          () => showRecords(nav.filter),
        ),
      );
    } else if (noSets) {
      findings.add(
        _summary(
          'Ohne Satzangabe',
          'Durchführung erfasst, Satzzahl nicht angegeben.',
          '',
          () => showRecords(nav.filter),
        ),
      );
    } else if (onlyBroad) {
      findings.add(
        _summary(
          '${detail[0].toUpperCase()}${detail.substring(1)} nicht erfasst',
          '${_count(untyped, "Eintrag", "Einträge")} ohne $detail.',
          '',
          () => showRecords(peerFilter, unknown: true, within: window),
        ),
      );
    } else if (selected == null && best != null) {
      findings.add(
        _summary(
          '${counts ? "Wenigste Sätze" : "Am längsten her"} · ${best.name}',
          '${counts ? metric(best.data) : _elapsed(best.data.last)} · Noch nicht ausgewählt',
          '',
          () => compare(items),
        ),
      );
    } else if (active != null) {
      final stats = active.data;
      final span = days == 0 ? 'insgesamt' : 'in $days Tagen';
      findings.add(
        _summary(
          selected?.name ?? scope(),
          [
            'Zuletzt ${_elapsed(stats.last).toLowerCase()}',
            if (!stats.noSets) '${stats.setLabel} $span',
          ].join(' · '),
          '',
          () => selectionSheet(active),
        ),
      );
    } else {
      findings.add(
        _summary(
          tied ? 'Gleiche Werte' : 'Keine vergleichbaren Angaben',
          'Vergleich als Liste öffnen',
          '',
          () => compare(items),
        ),
      );
    }
    if (!unavailable && untyped > 0) {
      findings.add(
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: _muted,
              padding: EdgeInsets.zero,
            ),
            onPressed:
                () => showRecords(peerFilter, unknown: true, within: window),
            icon: const Icon(Icons.info_outline, size: 16),
            label: Text(
              '${peerCount - untyped} von $peerCount Einträgen mit $detail',
              style: const TextStyle(fontVariations: _medium, fontSize: 12.5),
            ),
          ),
        ),
      );
    }
    if (main) {
      helpers.add(
        subheading(
          'Katalog',
          ring == 'type'
              ? 'Alle ${allTypes.length} Arten'
              : catalog.name(extra!),
          () {
            if (ring == 'type') {
              compare(allTypes, allKinds: true);
            } else {
              pivot(extra!);
            }
          },
        ),
      );
    }
    if (selected != null) {
      helpers.add(
        TextButton.icon(
          onPressed: () => info(selected.key),
          icon: const Icon(Icons.info_outline),
          label: Text('Details zu ${selected.name}'),
        ),
      );
    }
    if (!main && options.isNotEmpty) {
      helpers.add(
        Row(
          children: [
            for (final k in options.take(3))
              Expanded(
                child: TextButton(
                  onPressed: () => pivot(k),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    foregroundColor: _ink,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(choiceName(k)),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    if (hasShortcut) {
      helpers.add(
        TextButton(
          onPressed: () => update(() => nav.push(path.course(path.current))),
          child: const Text('Passende Bewegungen'),
        ),
      );
    }
    void tapCenter() {
      if (trail.isNotEmpty) {
        up();
      } else if (highlighted != null) {
        select(highlighted);
      } else {
        compare(items);
      }
    }

    Widget primary(BoxConstraints bounds) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ringHeading(
          () =>
              ring == 'type'
                  ? compare(allTypes, allKinds: true)
                  : compare(items),
        ),
        Center(
          child: SizedBox.square(
            dimension: math.min(
              bounds.maxWidth,
              (bounds.maxHeight -
                      (findings.length > 1
                          ? 158
                          : unavailable
                          ? 134
                          : 118))
                  .clamp(278.0, 380.0),
            ),
            child: _Wheel(
              ring: ring,
              depth: trail.length,
              counts: counts,
              items: [
                for (final e in items)
                  (
                    key: e.key,
                    name: short(e.key),
                    value: e.key == 'all' ? 'Übersicht' : metric(e.data),
                    rank: e.key == 'all' ? null : rank(e.data),
                  ),
              ],
              selected: path.selected,
              focus: highlighted,
              onTap: select,
              center: _hub(center, ranked.isNotEmpty),
              onCenter: tapCenter,
              centerHint:
                  trail.isNotEmpty
                      ? 'Eine Ebene zurück'
                      : highlighted != null
                      ? '${catalog.name(highlighted)} öffnen'
                      : 'Alle vergleichen',
            ),
          ),
        ),
        const SizedBox(height: 8),
        _rule,
        ...findings,
      ],
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...helpers,
        if (selected != null && parent != null)
          _summary(
            '${parent.name} gesamt',
            _description(parent.data),
            metric(parent.data),
            () => log(parent),
          ),
        TextButton.icon(
          onPressed: () => exercises(nav.filter),
          icon: const Icon(Icons.fitness_center),
          label: const Text('Übungen anzeigen'),
        ),
        if (nav.keys().isNotEmpty || trail.isNotEmpty)
          TextButton.icon(
            onPressed: overview,
            icon: const Icon(Icons.insights),
            label: const Text('Weitere Auswertungen'),
          ),
        if (trend != null) _Trend(trend, counts, days, now, () => log(trend)),
        if (!unavailable && direct.isNotEmpty) ...[
          subheading(
            counts ? 'Wenige Sätze' : 'Lange zurück',
            'Alle',
            () => allVariants(direct),
          ),
          ...firstVariants(
            direct,
          ).map((e) => shortcutTile(e, () => exercises(e.filter))),
        ],
        if (!main && ring != 'arms' && ring != 'legs')
          for (final e in items)
            _summary(
              e.name,
              _description(e.data),
              metric(e.data),
              () => select(e.key),
            ),
        TextButton.icon(
          onPressed: () => compare(items),
          icon: const Icon(Icons.bar_chart),
          label: const Text('Alle vergleichen'),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => pivot('course'),
              child: const Text('Kraftkurs'),
            ),
            if (trail.isNotEmpty)
              TextButton(
                onPressed: () => update(() => nav.clear(nav.tab)),
                child: const Text('Zur Übersicht'),
              ),
          ],
        ),
      ],
    );
    return PopScope(
      canPop: !widget.active || trail.isEmpty,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && widget.active) up();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, outer) {
                  if (outer.biggest.isEmpty) return const SizedBox.shrink();
                  final pin =
                      outer.maxHeight >= 535 &&
                      outer.maxWidth >= 320 &&
                      MediaQuery.textScalerOf(context).scale(14) <= 16 &&
                      CompassNavigation.tabs.every(
                        (t) =>
                            nav.at(t).keys.map(catalog.name).join().length < 28,
                      );
                  return Column(
                    children: [
                      if (pin) _controls(),
                      Expanded(
                        child: LayoutBuilder(
                          builder:
                              (context, bounds) => SingleChildScrollView(
                                controller: scroll,
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (!pin) _controls(),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: bounds.maxHeight,
                                      ),
                                      child: primary(bounds),
                                    ),
                                    details,
                                  ],
                                ),
                              ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            _actions(recorded),
          ],
        ),
      ),
    );
  }

  String _description(WorkoutStats data) {
    if (data.last == null) return 'Ohne Eintrag';
    if (counts) return 'Zuletzt ${_elapsed(data.last).toLowerCase()}';
    final sets = data.noSets ? 'Ohne Satzangabe' : data.setLabel;
    return '$sets · ${_span(days)}';
  }

  Widget _summary(
    String title,
    String subtitle,
    String value,
    VoidCallback onTap,
  ) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontVariations: _strong,
                    fontSize: 15,
                    color: _ink,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _muted,
                      fontVariations: _medium,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (value.isNotEmpty)
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontVariations: _strong,
                    fontSize: 14,
                    color: _ink,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 6),
          const Icon(Icons.arrow_forward, size: 18, color: _ink),
        ],
      ),
    ),
  );
  Future<void> _showPath() async {
    final index = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder:
          (c) => ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(catalog.name(path.current)),
                subtitle: const Text('Details zur Auswahl'),
                onTap: () => Navigator.pop(c, -1),
              ),
              for (final (i, p) in trail.indexed)
                ListTile(
                  title: Text(catalog.name(p.current)),
                  subtitle: Text(catalog.name(p.ring)),
                  onTap: () => Navigator.pop(c, i),
                ),
            ],
          ),
    );
    if (index != null && mounted) {
      if (index < 0) {
        await info(path.current);
      } else {
        up(index);
      }
    }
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
    final group =
        const {'bend': 'squat', 'coreMove': 'core', 'move': ''}[path.ring] ??
        path.ring;
    final arm = CompassCatalog.legacyExec[path.last('arms')] ?? '';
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
          final filter = WorkoutFilter(
            move: move,
            execution: execution,
            criteria: nav.keys(peers: true),
          );
          if (!library.any(filter.matches)) continue;
          final title = [
            switch (move.split('.')) {
              ['pull', _] => '${movementLabel(move).split(' › ').last} ziehen',
              ['push', _] => '${movementLabel(move).split(' › ').last} drücken',
              _ => movementLabel(move),
            },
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
    return all.where((e) => path.ring != 'move' || seen.add(e.key)).take(3);
  }

  Widget shortcutTile(_Entry e, VoidCallback onTap) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      e.name,
      style: const TextStyle(
        color: Colors.white,
        fontVariations: _medium,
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
              style: const TextStyle(color: _lime, fontVariations: _medium),
            ),
            Text(
              counts ? _elapsed(e.data.last, short: true) : e.data.setLabel,
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
          ],
        ),
        const Icon(Icons.chevron_right, size: 18, color: _muted),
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
                    style: const TextStyle(fontVariations: _medium),
                  ),
                ),
                Text(
                  _span(days),
                  style: const TextStyle(color: _muted, fontSize: 12),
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
                        color: n > 0 ? _lime : _edge,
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
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ),
                const Text(
                  'Heute',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
