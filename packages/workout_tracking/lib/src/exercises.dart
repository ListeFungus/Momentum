part of '../workout_tracking.dart';

class _Library extends StatefulWidget {
  const _Library(
    this.diary, {
    super.key,
    required this.onSelected,
    this.picking = false,
  });
  final Diary diary;
  final bool picking;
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
  String query = '', filter = '', movement = '';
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
    setState(() => movement = code);
  }

  Future<void> create() async {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final exercise = await _open<Exercise>(
      context,
      _ExerciseForm(
        widget.diary,
        name: query,
        initialMove: movement.replaceAll('?', ''),
        initialType: kinds.containsKey(filter) ? filter : '',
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
      if (!exercise.matchesSearch('', movement: movement)) movement = '';
      if (kinds.containsKey(filter) && !exercise.types.contains(filter)) {
        filter = '';
      }
    });
    _message(context, '${exercise.name} gespeichert.');
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.diary.data.exercises;
    final results =
        all
            .where(
              (e) =>
                  (filter.isEmpty ||
                      filter == 'mine' && !e.id.startsWith('library.') ||
                      e.types.contains(filter)) &&
                  e.matchesSearch(query, movement: movement),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    final types = {
      '': 'Alle Arten',
      'mine': 'Eigene Übungen',
      for (final k in kinds.keys)
        if (filter == k || all.any((e) => e.types.contains(k))) k: kinds[k]!,
    };
    final active = movement.isNotEmpty || filter.isNotEmpty;
    final typing = query.isNotEmpty && keyboardVisible;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: TextField(
            controller: search,
            maxLength: 100,
            buildCounter:
                (
                  context, {
                  required currentLength,
                  required isFocused,
                  required maxLength,
                }) => null,
            onChanged: searchFor,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Übung, Muskel oder Bewegung',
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
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: results.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (typing && active)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.tune_rounded),
                          onPressed: () => FocusScope.of(context).unfocus(),
                          label: Text(
                            [
                              if (movement.isNotEmpty)
                                movementLabel(movement.replaceAll('?', '')),
                              if (movement.endsWith('?')) 'Offen',
                              if (filter.isNotEmpty) types[filter]!,
                            ].join(' · '),
                          ),
                        ),
                      ),
                    if (!typing) ...[
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (movement.isEmpty)
                            Text('Bewegung', style: context.fonts.titleMedium)
                          else
                            _SelectedMovement(movement, () => selectMove('')),
                          PopupMenuButton<String>(
                            tooltip: 'Trainingsart oder eigene Übungen',
                            initialValue: filter,
                            onSelected: (v) => setState(() => filter = v),
                            itemBuilder:
                                (_) => [
                                  for (final v in types.entries)
                                    CheckedPopupMenuItem(
                                      value: v.key,
                                      checked: filter == v.key,
                                      child: Text(v.value),
                                    ),
                                ],
                            child: Semantics(
                              container: true,
                              button: true,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        types[filter]!,
                                        style: context.fonts.labelLarge
                                            ?.copyWith(
                                              color: context.colors.primary,
                                            ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.expand_more_rounded,
                                      color: context.colors.primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (movement.isEmpty)
                        _MovementFamilies(selectMove)
                      else
                        _MovementLevels(
                          movement,
                          selectMove,
                          filter: true,
                          includeOpen:
                              (k) =>
                                  movement == '$k?' ||
                                  all.any((e) => e.moves.contains(k)),
                        ),
                      const Divider(height: 22),
                    ],
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _count(results.length, 'Übung', 'Übungen'),
                            style: context.fonts.titleMedium,
                          ),
                        ),
                        if (results.isEmpty ||
                            !typing &&
                                (widget.picking || active || query.isNotEmpty))
                          TextButton.icon(
                            onPressed: create,
                            icon: const Icon(Icons.add),
                            label: const Text('Eigene Übung erstellen'),
                          ),
                      ],
                    ),
                    if (results.isEmpty) ...[
                      _gap,
                      _detail(context, 'Keine passende Übung gefunden.'),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () {
                            search.clear();
                            setState(() {
                              movement = '';
                              filter = '';
                              query = '';
                            });
                          },
                          child: const Text('Alle Übungen zeigen'),
                        ),
                      ),
                    ],
                    _sm,
                  ],
                );
              }
              final e = results[i - 1];
              return _ExerciseTile(e, () {
                FocusScope.of(context).unfocus();
                widget.onSelected(e);
              }, add: widget.picking);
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
    this.initialType = '',
    this.snapshot = false,
  });
  final Diary diary;
  final Exercise? original;
  final String name, initialMove, initialType;
  final bool snapshot;
  @override
  State<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends State<_ExerciseForm> {
  final form = GlobalKey<FormState>();
  late final old = widget.original;
  late String name = old?.name ?? widget.name;
  late String note = old?.note ?? '';
  late String mode = old?.mode ?? 'done';
  late final moves = [
        ...?old?.moves,
        if (widget.initialMove != '') widget.initialMove,
      ],
      areas = [...?old?.areas],
      types = [
        ...?old?.types,
        if (widget.initialType != '') widget.initialType,
      ];
  bool dirty = false;
  void save() {
    if (!form.currentState!.validate()) return;
    final e = Exercise(
      old?.id ?? newId(),
      name.trim(),
      mode: mode,
      note: note.trim(),
      types: types,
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
      _title(context, label),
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
                      section('Trainingsart', kinds, types),
                      section('Muskeln', muscles, areas),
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
