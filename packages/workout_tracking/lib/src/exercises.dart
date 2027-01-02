part of '../workout_tracking.dart';

class _Library extends StatefulWidget {
  const _Library(
    this.diary, {
    super.key,
    required this.onSelected,
    this.picking = false,
    this.initial = const WorkoutFilter(),
    this.onAdd,
  });
  final Diary diary;
  final bool picking;
  final WorkoutFilter initial;
  final ValueChanged<Exercise>? onAdd;
  final void Function(Exercise) onSelected;
  @override
  State<_Library> createState() => _LibraryState();
}

class _LibraryState extends State<_Library>
    with WidgetsBindingObserver, _KeyboardAware<_Library> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  final search = TextEditingController();
  final scroll = ScrollController();
  String query = '';
  late _Filters f =
      _Filters()
        ..move = widget.initial.move
        ..execution = widget.initial.execution
        ..areas.addAll([if (widget.initial.area != '') widget.initial.area])
        ..types.addAll([if (widget.initial.kind != '') widget.initial.kind])
        ..loadPath(widget.initial.criteria);
  Future<void> pictures() async {
    FocusScope.of(context).unfocus();
    final k = await _open<String>(context, const _Pictures());
    if (mounted && k != null) selectMove(k);
  }

  Future<void> filters() async {
    FocusScope.of(context).unfocus();
    final next = await _open<_Filters>(
      context,
      _FilterSheet(f, widget.diary.data.exercises, query),
    );
    if (mounted && next != null) {
      setState(() => f = next);
      if (scroll.hasClients) scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void searchFor(String value) {
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => query = value.trim());
  }

  void selectMove(String code) {
    FocusScope.of(context).unfocus();
    setState(() => f.move = code);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> create() async {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final exercise = await _open<Exercise>(
      context,
      _ExerciseForm(
        widget.diary,
        name: query,
        initialMove: f.move.replaceAll('?', ''),
        initialTypes: f.types,
        initialAreas: f.areas,
        initialDetails: f.details,
        execution: f.execution,
      ),
    );
    if (!mounted || exercise == null) return;
    if (widget.picking) {
      widget.onSelected(exercise);
      return;
    }
    search.clear();
    setState(() {
      query = '';
      if (!f.matches(exercise, '')) f = _Filters();
    });
    _message(context, '${exercise.name} gespeichert.');
  }

  @override
  Widget build(BuildContext context) {
    final results =
        widget.diary.data.exercises.where((e) => f.matches(e, query)).toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final recent = <String>{};
    if (query.isEmpty && !f.active) {
      for (final session in widget.diary.data.history) {
        for (final a in session.entries) {
          if (recent.length < 5 && results.any((e) => e.id == a.exercise.id)) {
            recent.add(a.exercise.id);
          }
        }
        if (recent.length >= 5) break;
      }
    }
    final items = [
      for (final id in recent) results.firstWhere((e) => e.id == id),
      ...results.where((e) => !recent.contains(e.id)),
    ];
    final move = f.move.replaceAll('?', '');
    final root = movementRoot(move);
    Widget chip(String name, VoidCallback remove) =>
        InputChip(label: Text(name), onDeleted: () => setState(remove));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: search,
                  onChanged: searchFor,
                  maxLength: 100,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    counterText: '',
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Übung, Muskel, Bewegung',
                    suffixIcon:
                        query.isEmpty
                            ? null
                            : IconButton(
                              tooltip: 'Suche löschen',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                search.clear();
                                searchFor('');
                              },
                            ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Alle Filter',
                onPressed: filters,
                icon: Badge(
                  isLabelVisible: f.active,
                  child: const Icon(Icons.tune),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: items.length + 1,
            itemBuilder: (c, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!(keyboardVisible && query.isNotEmpty)) ...[
                      Wrap(
                        spacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (move.isEmpty)
                            for (final e in movements.entries.take(5))
                              ActionChip(
                                labelPadding: EdgeInsets.zero,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                ),
                                label: Text(
                                  e.value,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                onPressed: () => selectMove(e.key),
                              )
                          else ...[
                            _SelectedMovement(f.move, () => selectMove('')),
                            if (movementChildren(root).isNotEmpty)
                              ChoiceChip(
                                label: const Text('Alle'),
                                showCheckmark: false,
                                selected: f.move == root,
                                onSelected: (_) => selectMove(root),
                              ),
                            for (final parent in movementPath(move)) ...[
                              for (final k in movementChildren(parent))
                                ChoiceChip(
                                  label: Text(movementParts[k]!),
                                  showCheckmark: false,
                                  selected: underMovement(move, k),
                                  onSelected:
                                      (_) => selectMove(
                                        underMovement(move, k) ? parent : k,
                                      ),
                                ),
                              if (movementChildren(parent).isNotEmpty &&
                                  widget.diary.data.exercises.any(
                                    (e) => e.moves.contains(parent),
                                  ))
                                ChoiceChip(
                                  label: const Text('Offen'),
                                  selected: f.move == '$parent?',
                                  onSelected:
                                      (on) =>
                                          selectMove(on ? '$parent?' : parent),
                                ),
                            ],
                          ],
                          for (final k in f.details)
                            chip(
                              compassCatalog.name(k),
                              () => f.details.remove(k),
                            ),
                          if (f.own) chip('Eigene', () => f.own = false),
                          if (f.execution != '')
                            chip(executions[f.execution]!, () {
                              f.execution = '';
                              f.details.removeWhere(
                                CompassCatalog.legacyExec.containsKey,
                              );
                            }),
                          for (final k in f.areas)
                            chip(muscles[k]!, () => f.areas.remove(k)),
                          for (final k in f.types)
                            chip(kinds[k]!, () => f.types.remove(k)),
                        ],
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            recent.isEmpty
                                ? _count(items.length, 'Übung', 'Übungen')
                                : 'Zuletzt verwendet',
                            style: c.fonts.labelLarge,
                          ),
                          if (f.active || query.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                search.clear();
                                setState(() {
                                  f = _Filters();
                                  query = '';
                                });
                              },
                              child: const Text('Zurücksetzen'),
                            ),
                        ],
                      ),
                    ],
                    if (items.isEmpty)
                      _detail(c, 'Keine passende Übung gefunden.'),
                    if (items.isEmpty ||
                        !keyboardVisible &&
                            (widget.picking || f.active || query.isNotEmpty))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: create,
                          icon: const Icon(Icons.add),
                          label: const Text('Eigene Übung erstellen'),
                        ),
                      ),
                  ],
                );
              }
              final e = items[i - 1];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (i == recent.length + 1 && recent.isNotEmpty)
                    _title(c, 'Weitere Übungen'),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.name, style: c.fonts.titleMedium),
                    subtitle: Text(
                      e.subtitle.isEmpty ? modes[e.mode]! : e.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      widget.onSelected(e);
                    },
                    trailing: IconButton(
                      tooltip: '${e.name} hinzufügen',
                      color: c.colors.primary,
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        FocusScope.of(context).unfocus();
                        (widget.onAdd ?? widget.onSelected)(e);
                      },
                    ),
                  ),
                  const Divider(height: 1),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile(this.e, this.onTap, {this.add = false});
  final Exercise e;
  final VoidCallback onTap;
  final bool add;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: _Mark(_exerciseIcon(e)),
    title: Text(e.name, style: context.fonts.titleMedium),
    subtitle: Text(
      e.subtitle.isEmpty ? modes[e.mode]! : e.subtitle,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: Icon(
      add ? Icons.add_circle_outline_rounded : Icons.chevron_right_rounded,
      color: context.colors.primary,
    ),
    onTap: onTap,
  );
}

class _ExerciseDetail extends StatelessWidget {
  const _ExerciseDetail(this.diary, this.id, this.start);
  final Diary diary;
  final String id;
  final void Function(Exercise) start;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Übung')),
    body: SafeArea(
      child: _narrow(
        ListenableBuilder(
          listenable: diary,
          builder: (c, _) {
            final e = diary.data.exercises.where((e) => e.id == id).firstOrNull;
            if (e == null) return const SizedBox.shrink();
            final last =
                diary.data.history
                    .where((s) => s.entries.any((a) => a.exercise.id == e.id))
                    .firstOrNull;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: _insets,
                    children: [
                      Text(e.name, style: c.fonts.headlineMedium),
                      if (e.note.isNotEmpty) ...[_gap, _detail(c, e.note)],
                      _title(c, 'Erfassung'),
                      Text(modes[e.mode]!),
                      for (final pair
                          in {
                            if (e.execution.isNotEmpty)
                              'Ausführung': [executions[e.execution]],
                            'Trainingsart': e.types.map((k) => kinds[k]),
                            'Bewegungen': e.moves.map(movementLabel),
                            'Muskeln': e.areas.map((k) => muscles[k]),
                          }.entries)
                        if (pair.value.isNotEmpty) ...[
                          _title(c, pair.key),
                          Text(pair.value.join(' · ')),
                        ],
                      if (last != null) ...[
                        _gap,
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Zuletzt gemacht'),
                          subtitle: Text(_date(c, last.day)),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(c, _SessionPage(diary, last.id)),
                        ),
                      ],
                      _gap,
                      OutlinedButton.icon(
                        onPressed:
                            () => _open(c, _ExerciseForm(diary, original: e)),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Übung bearbeiten'),
                      ),
                      TextButton(
                        onPressed: () async {
                          if (await _ask(
                                c,
                                'Übung entfernen?',
                                'Deine bisherigen Trainings mit dieser Übung bleiben erhalten.',
                                'Entfernen',
                              ) &&
                              c.mounted &&
                              _persist(c, () => diary.removeExercise(e.id)) &&
                              c.mounted) {
                            Navigator.pop(c);
                          }
                        },
                        child: Text(
                          'Aus Bibliothek entfernen',
                          style: TextStyle(color: c.colors.error),
                        ),
                      ),
                    ],
                  ),
                ),
                _footer(
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(c);
                      start(e);
                    },
                    icon: const Icon(Icons.add),
                    label: Text(
                      diary.data.draft == null
                          ? 'Mit dieser Übung starten'
                          : 'Zum Training hinzufügen',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _ExerciseForm extends StatefulWidget {
  const _ExerciseForm(
    this.diary, {
    this.original,
    this.name = '',
    this.initialMove = '',
    this.initialTypes = const {},
    this.initialAreas = const {},
    this.initialDetails = const {},
    this.execution = '',
    this.snapshot = false,
  });
  final Diary diary;
  final Exercise? original;
  final String name, initialMove, execution;
  final Set<String> initialTypes, initialAreas, initialDetails;
  final bool snapshot;
  @override
  State<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends State<_ExerciseForm> {
  final form = GlobalKey<FormState>();
  late final old = widget.original;
  late String name = old?.name ?? widget.name;
  late String note = old?.note ?? '';
  late String execution = old?.execution ?? widget.execution;
  late String mode = old?.mode ?? 'done';
  late final moves = [
        ...?old?.moves,
        if (widget.initialMove != '') widget.initialMove,
      ],
      areas = [...?old?.areas, ...widget.initialAreas],
      types = [...?old?.types, ...widget.initialTypes];
  late final details = <String>{...?old?.details, ...widget.initialDetails};
  bool dirty = false;
  void addDetail(String k) => setState(() {
    dirty = true;
    _assign(
      k,
      move: (v) {
        moves.removeWhere(
          (existing) =>
              underMovement(existing, v) || underMovement(v, existing),
        );
        moves.add(v);
      },
      area: (v) => _addUnique(areas, areas.add, v),
      type: (v) => _addUnique(types, types.add, v),
      execution: (v) => execution = v,
      detail: (v) {
        final axis = compassCatalog.axis(v);
        if (CompassCatalog.legacyExec.containsKey(v)) {
          details.removeWhere(CompassCatalog.legacyExec.containsKey);
        }
        if (![
          'anatomy',
          'body',
          'move',
          'site',
          'spine',
          'region',
          'course',
          'goal',
          'contact',
          'phase',
          'muscleTask',
          'contraction',
        ].contains(axis)) {
          details.removeWhere((other) => compassCatalog.axis(other) == axis);
        }
        details.add(v);
      },
    );
  });
  void save() {
    if (!form.currentState!.validate()) return;
    final e = Exercise(
      old?.id ?? newId(),
      name.trim(),
      mode: mode,
      execution: execution,
      note: note.trim(),
      types: types,
      details: details.toList(),
      moves: moves,
      areas: areas,
      revision: old?.revision ?? 1,
    );
    if (widget.snapshot ||
        _persist(context, () => widget.diary.saveExercise(e))) {
      Navigator.pop(
        context,
        widget.snapshot
            ? e
            : widget.diary.data.exercises.firstWhere((v) => v.id == e.id),
      );
    }
  }

  Widget section(
    String label,
    Map<String, String> labels,
    List<String> items,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        children: [
          for (final k in labels.keys)
            FilterChip(
              label: Text(labels[k]!),
              selected: items.contains(k),
              onSelected:
                  (on) => setState(() {
                    dirty = true;
                    if (on) {
                      items.add(k);
                    } else {
                      items.remove(k);
                    }
                  }),
            ),
        ],
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => PopScope<Exercise>(
    canPop: !dirty,
    onPopInvokedWithResult: (popped, result) async {
      if (!popped &&
          await _ask(
            context,
            'Änderungen verwerfen?',
            'Die Eingaben dieser Übung gehen verloren.',
            'Verwerfen',
          ) &&
          context.mounted) {
        Navigator.pop(context);
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.snapshot
              ? 'Diese Ausführung'
              : old == null
              ? 'Neue Übung'
              : 'Übung bearbeiten',
        ),
      ),
      body: SafeArea(
        child: _narrow(
          Column(
            children: [
              Expanded(
                child: Form(
                  key: form,
                  onChanged: () {
                    if (!dirty) setState(() => dirty = true);
                  },
                  child: ListView(
                    padding: _insets,
                    children: [
                      TextFormField(
                        initialValue: name,
                        onChanged: (v) => name = v,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          hintText: 'z. B. Bankdrücken',
                        ),
                        validator:
                            (v) =>
                                v == null || v.trim().isEmpty
                                    ? 'Gib einen Namen ein.'
                                    : null,
                        maxLength: 100,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      if (!widget.snapshot) ...[
                        DropdownButtonFormField<String>(
                          value: mode,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Was möchtest du eintragen?',
                          ),
                          items: [
                            for (final item in modes.entries)
                              DropdownMenuItem(
                                value: item.key,
                                child: Text(
                                  item.value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged:
                              (v) => setState(() {
                                mode = v!;
                                dirty = true;
                              }),
                        ),
                        _gap,
                      ],
                      _detail(
                        context,
                        widget.snapshot
                            ? 'Gilt nur für dieses Training. Deine Vorlage bleibt unverändert.'
                            : old == null
                            ? 'Der Name reicht. Jede weitere Angabe hilft dir später beim Filtern.'
                            : 'Änderungen gelten ab dem nächsten Hinzufügen. Dein Verlauf bleibt erhalten.',
                      ),
                      _MovementEditor(moves, (next) {
                        FocusScope.of(context).unfocus();
                        setState(() {
                          dirty = true;
                          moves
                            ..clear()
                            ..addAll(next);
                        });
                      }),
                      _title(context, 'Ausführung'),
                      _Execution(
                        execution,
                        (v) => setState(() {
                          dirty = true;
                          execution = v;
                          details.removeWhere(
                            CompassCatalog.legacyExec.containsKey,
                          );
                        }),
                      ),
                      for (final pair in [
                        ('Trainingsart', kinds, types),
                        ('Muskeln', muscles, areas),
                      ])
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(pair.$1),
                          subtitle: Text(
                            pair.$3.isEmpty
                                ? 'Optional'
                                : pair.$3.map((k) => pair.$2[k]).join(', '),
                          ),
                          children: [section(pair.$1, pair.$2, pair.$3)],
                        ),
                      _title(context, 'Weitere Merkmale'),
                      _DetailChips(
                        details,
                        (k) => setState(() {
                          dirty = true;
                          details.remove(k);
                        }),
                        addDetail,
                      ),
                      _gap,
                      TextFormField(
                        initialValue: note,
                        onChanged: (v) => note = v,
                        maxLength: 1000,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Notiz zur Übung (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _footer(
                FilledButton(
                  onPressed: save,
                  child: Text(
                    widget.snapshot
                        ? 'Änderungen übernehmen'
                        : 'Übung speichern',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
