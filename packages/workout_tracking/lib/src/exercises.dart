part of '../workout_tracking.dart';

class _Library extends StatefulWidget {
  const _Library(this.diary, {required this.onSelected, this.picking = false});
  final Diary diary;
  final bool picking;
  final void Function(Exercise) onSelected;
  @override
  State<_Library> createState() => _LibraryState();
}

class _LibraryState extends State<_Library> {
  final search = TextEditingController();
  String query = '';
  String filter = '';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> create() async {
    final exercise = await _open<Exercise>(
      context,
      _ExerciseForm(widget.diary, name: query),
    );
    if (!mounted || exercise == null) return;
    if (widget.picking) {
      widget.onSelected(exercise);
      return;
    }
    search.clear();
    setState(() {
      filter = '';
      query = '';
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
                      filter == 'mine' &&
                          e.id.startsWith('library.') == false ||
                      e.types.contains(filter)) &&
                  ('${e.name} ${e.subtitle} ${e.note}').toLowerCase().contains(
                    query.toLowerCase(),
                  ),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: TextField(
            controller: search,
            onChanged: (v) => setState(() => query = v.trim()),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Übung oder Muskel suchen',
              suffixIcon:
                  query.isEmpty
                      ? null
                      : IconButton(
                        tooltip: 'Suche löschen',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          search.clear();
                          setState(() => query = '');
                        },
                      ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              for (final pair
                  in {
                    '': 'Alle',
                    'mine': 'Eigene',
                    for (final k in kinds.keys)
                      if (all.any((e) => e.types.contains(k))) k: kinds[k]!,
                  }.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    showCheckmark: false,
                    selected: filter == pair.key,
                    label: Text(pair.value),
                    onSelected: (_) => setState(() => filter = pair.key),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: results.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (results.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 18, bottom: 6),
                        child: _detail(
                          context,
                          'Keine passende Übung. Ändere die Suche oder lege eine eigene an.',
                        ),
                      ),
                    if (widget.picking || results.isEmpty)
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
      maxLines: 2,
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
                            'Bewegungen': e.moves.map((k) => movements[k]),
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
    this.snapshot = false,
  });
  final Diary diary;
  final Exercise? original;
  final String name;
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
  late final moves = [...?old?.moves],
      areas = [...?old?.areas],
      types = [...?old?.types];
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
                      section('Trainingsart', kinds, types),
                      section('Bewegungen', movements, moves),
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
