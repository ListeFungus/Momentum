part of '../workout_tracking.dart';

class _SessionPage extends StatefulWidget {
  const _SessionPage(this.diary, this.id);
  final Diary diary;
  final String id;
  @override
  State<_SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<_SessionPage> {
  Diary get diary => widget.diary;
  // Keep the last snapshot readable during the exit animation after deletion.
  late Session current = diary.data.records['s.${widget.id}']!.value as Session;
  bool save(Session value) {
    if (!_persist(context, () => diary.saveSession(value))) return false;
    setState(
      () => current = diary.data.records['s.${widget.id}']!.value as Session,
    );
    return true;
  }

  bool replace(Activity a, {bool remove = false}) {
    final s = current;
    final rows = [
      for (final entry in s.entries)
        if (entry.id != a.id) entry else if (!remove) a,
    ];
    if (!s.entries.any((e) => e.id == a.id) && !remove) rows.add(a);
    return save(s.change(entries: rows));
  }

  Future<void> pick() async {
    final exercise = await _open<Exercise>(context, _Browse(diary));
    if (!mounted || exercise == null) return;
    final a = Activity(exercise, []);
    if (!current.finished && !replace(a)) return;
    await record(a);
  }

  Future<void> record(Activity a, {int? index}) async {
    final previous =
        diary.data.history
            .where(
              (s) => s.id != current.id && s.day.compareTo(current.day) <= 0,
            )
            .expand((s) => s.entries.reversed)
            .where(
              (item) =>
                  item.exercise.id == a.exercise.id &&
                  item.exercise.mode == a.exercise.mode,
            )
            .firstOrNull
            ?.sets
            .lastOrNull;
    final item = await showModalBottomSheet<Effort>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder:
          (c) => _SetForm(
            a.exercise,
            index == null ? a.sets.lastOrNull ?? previous : a.sets[index],
            index != null,
            fromHistory: index == null && a.sets.isEmpty && previous != null,
          ),
    );
    if (!mounted || item == null) return;
    final items = a.sets.toList();
    if (index == null) {
      items.add(item);
    } else {
      items[index] = item;
    }
    replace(a.withSets(items));
  }

  void repeat(Activity a) {
    final updated = a.withSets([...a.sets, a.sets.last]);
    if (!replace(updated)) return;
    final after = current;
    _message(
      context,
      'Satz wiederholt',
      undo: () {
        if (!mounted) return;
        if (!identical(current, after)) {
          _message(
            context,
            'Training wurde weiter bearbeitet. Tippe auf den Satz zum Ändern.',
          );
          return;
        }
        replace(a);
      },
    );
  }

  Future<void> remove(Activity a, [int? index]) async {
    final whole = index == null || current.finished && a.sets.length == 1;
    if (whole && current.finished && current.entries.length == 1) {
      _message(
        context,
        'Letzte Übung. Um das Training zu löschen, öffne das Menü oben.',
      );
      return;
    }
    if (!await _ask(
          context,
          whole ? 'Übung entfernen?' : 'Satz entfernen?',
          whole
              ? '${a.exercise.name} und die zugehörigen Angaben werden aus diesem Training entfernt.'
              : a.sets[index].label,
          'Entfernen',
        ) ||
        !mounted) {
      return;
    }
    if (whole) {
      replace(a, remove: true);
    } else {
      replace(a.withSets([...a.sets]..removeAt(index)));
    }
  }

  Future<void> date() async {
    final now = DateTime.now();
    final original = DateTime.parse(current.day);
    final d = await showDatePicker(
      context: context,
      initialDate: original.isAfter(now) ? now : original,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (d != null && mounted) save(current.change(day: dayKey(d)));
  }

  Future<void> note() async {
    String text = current.note;
    final next = await showDialog<String>(
      context: context,
      builder:
          (c) => AlertDialog(
            title: const Text('Trainingsnotiz'),
            scrollable: true,
            content: TextFormField(
              initialValue: text,
              maxLines: 4,
              maxLength: 1000,
              autofocus: true,
              onChanged: (v) => text = v,
              decoration: const InputDecoration(hintText: 'Wie lief es heute?'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, text.trim()),
                child: const Text('Speichern'),
              ),
            ],
          ),
    );
    if (next != null && mounted) save(current.change(note: next));
  }

  Future<void> discard() async {
    if (!await _ask(
          context,
          current.finished ? 'Training löschen?' : 'Training verwerfen?',
          'Alle Angaben dieser Einheit werden entfernt.',
          current.finished ? 'Löschen' : 'Verwerfen',
        ) ||
        !mounted) {
      return;
    }
    if (_persist(context, () => diary.removeSession(widget.id))) {
      Navigator.pop(context);
    }
  }

  Future<void> finish() async {
    final s = current;
    if (s.finished) {
      Navigator.pop(context);
      return;
    }
    final done = s.entries.where((e) => e.sets.isNotEmpty).toList();
    if (done.isEmpty) {
      _message(context, 'Bestätige zuerst eine Übung über „Eintragen“.');
      return;
    }
    if (done.length != s.entries.length &&
        !await _ask(
          context,
          'Unvollständige Übungen',
          'Übungen ohne bestätigten Eintrag werden ausgelassen. Training abschließen?',
          'Abschließen',
        )) {
      return;
    }
    if (!mounted) return;
    if (save(s.change(entries: done, finished: true))) {
      Navigator.pop(context);
      _message(context, 'Training im Verlauf gespeichert.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = current;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.finished ? 'Training bearbeiten' : 'Freies Training'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Trainingsoptionen',
            onSelected: (value) => value == 'note' ? note() : discard(),
            itemBuilder:
                (_) => [
                  const PopupMenuItem(
                    value: 'note',
                    child: Text('Notiz bearbeiten'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      s.finished ? 'Training löschen' : 'Training verwerfen',
                    ),
                  ),
                ],
          ),
        ],
      ),
      bottomNavigationBar:
          s.entries.isEmpty
              ? null
              : SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: _footer(
                      FilledButton.icon(
                        onPressed: finish,
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          s.finished ? 'Fertig' : 'Training abschließen',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      body: SafeArea(
        child: _narrow(
          Column(
            children: [
              Expanded(
                child: ListView(
                  padding: _insets,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: date,
                          icon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                          ),
                          label: Text(_date(context, s.day)),
                        ),
                        TextButton.icon(
                          onPressed: note,
                          icon: const Icon(Icons.edit_note),
                          label: const Text('Notiz'),
                        ),
                      ],
                    ),
                    if (s.note != '')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(s.note),
                      ),
                    if (s.entries.isEmpty) ...[
                      Text(
                        'Womit beginnst du?',
                        style: context.fonts.titleLarge,
                      ),
                      _sm,
                      _detail(
                        context,
                        'Wähle eine Übung. Bestätigte Einträge werden sofort auf diesem Gerät gespeichert.',
                      ),
                      _gap,
                    ] else ...[
                      _detail(
                        context,
                        s.finished
                            ? 'Änderungen werden sofort gespeichert.'
                            : 'Du kannst jederzeit zurückgehen und später fortsetzen.',
                      ),
                      _gap,
                      for (final a in s.entries) ...[
                        _activity(context, a),
                        _gap,
                      ],
                    ],
                    OutlinedButton.icon(
                      onPressed: pick,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Übung hinzufügen'),
                    ),
                    if (s.entries.isEmpty) ...[
                      _title(context, 'Schnelleinstieg'),
                      for (final e in diary.data.exercises.take(4))
                        _ExerciseTile(e, () {
                          final a = Activity(e, []);
                          if (replace(a)) record(a);
                        }, add: true),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activity(BuildContext c, Activity a) {
    final rows = a.sets;
    final lastSet = rows.lastIndexWhere((e) => e.isSet);
    return Material(
      color: c.colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(a.exercise.name, style: c.fonts.titleMedium),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Übungsoptionen',
                  onSelected: (k) async {
                    if (k == 'remove') {
                      await remove(a);
                      return;
                    }
                    final e = await _open<Exercise>(
                      c,
                      _ExerciseForm(
                        diary,
                        original: a.exercise,
                        snapshot: true,
                      ),
                    );
                    if (e != null && mounted) {
                      replace(Activity(e, a.sets, id: a.id));
                    }
                  },
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Zuordnung ändern'),
                        ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text('Übung entfernen'),
                        ),
                      ],
                ),
              ],
            ),
            if (a.exercise.subtitle != '') _detail(c, a.exercise.subtitle),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Ausführung für dieses Training',
                  initialValue: a.exercise.execution,
                  itemBuilder:
                      (_) => [
                        for (final opt in {'': 'Offen', ...executions}.entries)
                          PopupMenuItem(value: opt.key, child: Text(opt.value)),
                      ],
                  onSelected: (v) {
                    final e = a.exercise;
                    final updated = Exercise(
                      e.id,
                      e.name,
                      mode: e.mode,
                      note: e.note,
                      moves: e.moves,
                      areas: e.areas,
                      types: e.types,
                      details:
                          e.details
                              .where(
                                (k) =>
                                    !CompassCatalog.legacyExec.containsKey(k) ||
                                    CompassCatalog.legacyExec[k] == v,
                              )
                              .toList(),
                      revision: e.revision,
                      execution: v,
                    );
                    replace(Activity(updated, rows, id: a.id));
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ausführung',
                          style: TextStyle(color: c.colors.primary),
                        ),
                        Icon(Icons.expand_more, color: c.colors.primary),
                      ],
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Letzten Satz entfernen',
                      icon: const Icon(Icons.remove),
                      onPressed: lastSet < 0 ? null : () => remove(a, lastSet),
                    ),
                    Flexible(
                      child: Text(
                        _count(
                          rows.where((e) => e.isSet).length,
                          'Satz',
                          'Sätze',
                        ),
                        style: c.fonts.labelLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Satz ohne Messwerte hinzufügen',
                      icon: const Icon(Icons.add_circle_outline),
                      color: c.colors.primary,
                      onPressed:
                          () => replace(
                            a.withSets([...rows, const Effort(counted: true)]),
                          ),
                    ),
                  ],
                ),
              ],
            ),
            if (a.exercise.note != '') _detail(c, a.exercise.note),
            _sm,
            for (int i = 0; i < rows.length; i++) ...[
              const Divider(height: 1),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => record(a, index: i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Row(
                          children: [
                            Text(
                              '${i + 1}',
                              style: c.fonts.labelLarge?.copyWith(
                                color: c.colors.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                rows[i].label,
                                style: c.fonts.titleSmall,
                              ),
                            ),
                            const Icon(Icons.edit_outlined, size: 17),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Satz ${i + 1} entfernen',
                    onPressed: () => remove(a, i),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ],
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () => record(a),
                  icon: const Icon(Icons.add),
                  label: Text(rows.isEmpty ? 'Eintragen' : 'Weiterer Satz'),
                ),
                if (rows.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => repeat(a),
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text('Wie zuletzt'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SetForm extends StatefulWidget {
  const _SetForm(
    this.exercise,
    this.initial,
    this.edit, {
    required this.fromHistory,
  });
  final Exercise exercise;
  final Effort? initial;
  final bool edit, fromHistory;
  @override
  State<_SetForm> createState() => _SetFormState();
}

class _SetFormState extends State<_SetForm> {
  final key = GlobalKey<FormState>();
  late final item = widget.initial;
  late String side = item?.side ?? '';
  final values = <String, num?>{};
  bool all = false;
  late bool counted = widget.edit ? item!.isSet : (item?.isSet ?? false);
  bool changedCount = false;
  Widget field(String id, String label, num? value, {bool decimal = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextFormField(
        key: ValueKey(id),
        onChanged: (v) {
          if (!changedCount && !widget.edit && (id == 'kg' || id == 'reps')) {
            values[id] = num.tryParse(v.trim().replaceAll(',', '.'));
            setState(
              () =>
                  counted =
                      (values.containsKey('kg') ? values['kg'] : item?.kg) !=
                          null ||
                      (values.containsKey('reps')
                              ? values['reps']
                              : item?.reps) !=
                          null,
            );
          }
        },
        initialValue: value == null ? '' : number(value),
        decoration: InputDecoration(labelText: label),
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        textInputAction: TextInputAction.next,

        validator: (s) {
          final text = (s ?? '').trim().replaceAll(',', '.');
          if (text.isEmpty) {
            values[id] = null;
            return null;
          }
          if (!RegExp(r'^\d+([.]\d+)?$').hasMatch(text)) {
            return 'Bitte Zahl eingeben';
          }
          final v = decimal ? double.tryParse(text) : int.tryParse(text);
          if (v == null ||
              !v.isFinite ||
              v < 0 ||
              v > (id == 'min' ? 1666665 : 99999999) ||
              (v == 0 && id != 'kg')) {
            return decimal
                ? 'Bitte gültige Zahl eingeben'
                : 'Ganze Zahl größer als null';
          }
          values[id] = v;
          return null;
        },
      ),
    );
  }

  void submit() {
    if (!key.currentState!.validate()) return;
    final seconds =
        (values['min']?.toInt() ?? 0) * 60 + (values['sec']?.toInt() ?? 0);
    if (seconds > 99999999) {
      _message(context, 'Zeit ist zu groß.');
      return;
    }
    Navigator.pop(
      context,
      Effort(
        kg: values['kg']?.toDouble(),
        reps: values['reps']?.toInt(),
        meters: values['m']?.toDouble(),
        seconds: seconds == 0 ? null : seconds,
        side: side,
        counted: counted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = widget.exercise.mode;
    final t = item?.seconds;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Form(
          key: key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.exercise.name, style: context.fonts.titleLarge),
              _sm,
              _detail(
                context,
                widget.edit
                    ? 'Eintrag korrigieren'
                    : widget.fromHistory
                    ? 'Werte aus dem letzten Training. Bitte prüfen.'
                    : item != null
                    ? 'Letzter Satz als Vorlage.'
                    : 'Ohne Werte zählt die Übung als durchgeführt.',
              ),
              if (all || mode == 'load' || item?.kg != null)
                field('kg', 'Gewicht (kg)', item?.kg, decimal: true),
              if (all ||
                  mode == 'count' ||
                  mode == 'load' ||
                  item?.reps != null)
                field('reps', 'Wiederholungen', item?.reps),
              if (all || mode == 'distance' || item?.meters != null)
                field('m', 'Strecke (m)', item?.meters, decimal: true),
              if (all || mode == 'time' || mode == 'distance' || t != null)
                Row(
                  children: [
                    Expanded(
                      child: field(
                        'min',
                        'Minuten',
                        t == null || t < 60 ? null : t ~/ 60,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: field(
                        'sec',
                        'Sekunden',
                        t == null || t % 60 == 0 ? null : t % 60,
                      ),
                    ),
                  ],
                ),
              if (!all)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => all = true),
                    icon: const Icon(Icons.add),
                    label: const Text('Weitere Messwerte'),
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("Als Satz zählen"),
                subtitle: const Text(
                  "Ohne Satzangabe zählt der Eintrag für „Zuletzt“.",
                ),
                value: counted,
                onChanged:
                    (v) => setState(() {
                      changedCount = true;
                      counted = v;
                    }),
              ),
              _title(context, 'Körperseite'),
              Wrap(
                spacing: 8,
                children: [
                  for (final k in sides.keys)
                    ChoiceChip(
                      label: Text(sides[k]!),
                      showCheckmark: false,
                      selected: side == k,
                      onSelected: (_) => setState(() => side = k),
                    ),
                ],
              ),
              _gap,
              FilledButton.icon(
                onPressed: submit,
                icon: const Icon(Icons.check),
                label: Text(
                  widget.edit ? 'Änderung speichern' : 'Eintrag bestätigen',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
