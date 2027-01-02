part of 'project_goal_editor.dart';

class _GoalForm extends StatefulWidget {
  const _GoalForm({
    required this.kind,
    required this.initial,
    required this.repository,
    required this.assigned,
    required this.projectId,
    required this.lockSource,
  });
  final ProjectGoalKind kind;
  final ProjectGoal? initial;
  final ProjectRepository repository;
  final String? projectId;
  final Set<String> assigned;
  final bool lockSource;
  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  ProjectGoalKind get kind => widget.kind;
  ProjectGoal? get old => widget.initial;
  late final _name = TextEditingController(text: old?.title);
  late final _target = TextEditingController(
    text: old == null ? '' : goalNumber(old!.target),
  );
  late final _unit = TextEditingController(text: old?.unit);
  late final _tasks = widget.repository.watchGoalSources(widget.projectId);
  late Set<String> _ids = {...?old?.sources};
  late bool _optional = old?.optional ?? false;
  late bool _atMost = old?.atMost ?? false;
  late bool _fixedEnd = old?.fixedEnd ?? false;
  late GoalMeasure _measure = old?.measure ?? GoalMeasure.latest;
  late GoalFrequency _frequency = old?.frequency ?? GoalFrequency.count;
  late DateTime? _start =
      old?.start ??
      (kind == ProjectGoalKind.period ? widget.repository.goals.today : null);
  late DateTime? _end =
      old?.end ??
      (kind == ProjectGoalKind.period ? calendarAddDays(_start!, 41) : null);
  bool _dirty = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _update(VoidCallback change) => setState(() {
    change();
    _error = null;
    _dirty = true;
  });

  Future<void> _select(List<Aufgabe> tasks) async {
    final result = await Navigator.push<Set<String>>(
      context,
      MaterialPageRoute(
        builder:
            (_) => _GoalSources(
              tasks:
                  tasks.where((task) => acceptsGoalSource(kind, task)).toList(),
              initial: _ids,
              kind: kind,
              assigned: widget.assigned,
              projectId: widget.projectId,
            ),
      ),
    );
    if (result == null || !mounted) return;
    _update(() {
      _ids = result;
      if (kind == ProjectGoalKind.measure) {
        _unit.text =
            _ids.isEmpty
                ? ''
                : goalSourceUnit(tasks.firstWhere((t) => t.id == _ids.first))!;
      }
    });
  }

  Future<void> _date(bool start) async {
    final date = await showDatePicker(
      context: context,
      initialDate:
          (start ? _start : _end) ?? _start ?? widget.repository.goals.today,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      helpText: start ? 'Start wählen' : 'Letzten Tag wählen',
    );
    if (date == null || !mounted) return;
    _update(() {
      if (start) {
        if (_end != null && _start != null && kind == ProjectGoalKind.period) {
          _end = calendarAddDays(date, calendarDaysBetween(_start!, _end!));
        }
        _start = date;
      } else {
        _end = date;
      }
    });
  }

  Widget _dateTile(bool start) {
    final date = start ? _start : _end;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.calendar_today_outlined),
      title: Text(start ? 'Start' : 'Letzter Tag'),
      onTap: () => _date(start),
      subtitle: Text(
        date == null
            ? (start ? 'Gesamter Verlauf' : 'Offen')
            : displayGoalDay(date),
      ),
      trailing:
          date == null || kind == ProjectGoalKind.period
              ? const Icon(Icons.chevron_right)
              : IconButton(
                tooltip: start ? 'Start entfernen' : 'Ende entfernen',
                onPressed:
                    () => _update(() {
                      if (start) {
                        _start = null;
                      } else {
                        _end = null;
                      }
                    }),
                icon: const Icon(Icons.close),
              ),
    );
  }

  void _apply(List<Aufgabe> tasks) {
    final value = double.tryParse(_target.text.trim().replaceAll(',', '.'));
    final numeric =
        kind == ProjectGoalKind.measure || kind == ProjectGoalKind.regularity;
    try {
      if (_ids.any(
        (id) => !tasks.any((t) => t.id == id && acceptsGoalSource(kind, t)),
      )) {
        throw const GoalProblem(
          'Prüfe die Quellen. Eine Auswahl ist nicht mehr verfügbar.',
        );
      }
      if (kind == ProjectGoalKind.measure &&
          _ids.isNotEmpty &&
          goalSourceUnit(tasks.firstWhere((t) => t.id == _ids.first)) !=
              _unit.text.trim()) {
        throw const GoalProblem(
          'Die Einheit hat sich geändert. Wähle die Quelle erneut und prüfe den Zielwert.',
        );
      }
      if (numeric && (value == null || !value.isFinite)) {
        throw const GoalProblem('Gib einen Zielwert ein.');
      }
      final goal = ProjectGoal(
        id: old?.id ?? const Uuid().v4(),
        title: _name.text.trim(),
        kind: kind,
        sources: _ids.toList(),
        optional: _optional,
        start: _start,
        end: _end,
        measure: _measure,
        frequency: _frequency,
        unit: _unit.text.trim(),
        target: value ?? 1,
        atMost: _atMost,
        fixedEnd: kind == ProjectGoalKind.period && _fixedEnd,
      );
      goal.validate();
      Navigator.pop(context, goal);
    } on GoalProblem catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final delta =
        _measure == GoalMeasure.increase || _measure == GoalMeasure.decrease;
    final period = kind == ProjectGoalKind.period;
    final measure = kind == ProjectGoalKind.measure;
    return PopScope<ProjectGoal>(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, result) async {
        if (popped) return;
        if (await confirmGoalChange(
              context,
              'Eingaben verwerfen?',
              'Die Änderungen an diesem Ziel gehen verloren.',
              'Verwerfen',
            ) &&
            context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_kinds[kind]!.$2)),
        body: SafeArea(
          child: StreamBuilder<List<Aufgabe>>(
            stream: _tasks,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text('Quellen konnten nicht geladen werden.'),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final tasks = snapshot.data!;
              final selected = tasks.where((t) => _ids.contains(t.id));
              return SingleChildScrollView(
                padding: MomentumSpacing.formInsets(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _name,
                      onChanged: (_) => _update(() {}),
                      maxLength: 100,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Zielname',
                        hintText: switch (kind) {
                          ProjectGoalKind.measure => '100 km laufen',
                          ProjectGoalKind.tasks => 'Umzug vorbereiten',
                          ProjectGoalKind.regularity => 'Regelmäßig trainieren',
                          ProjectGoalKind.period => 'Sechs Wochen Keto',
                        },
                      ),
                    ),
                    if (!period) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(measure ? 'Messquelle' : 'Auswahl'),
                        subtitle: Text(
                          _ids.isEmpty
                              ? switch (kind) {
                                ProjectGoalKind.measure =>
                                  'Direkt im Projekt eintragen',
                                ProjectGoalKind.tasks => 'Alle Projektaufgaben',
                                _ => 'Habit oder Aufgabe auswählen',
                              }
                              : selected.length != _ids.length
                              ? 'Quelle prüfen'
                              : selected.map((t) => t.name).join(', '),
                        ),
                        trailing: Icon(
                          widget.lockSource
                              ? Icons.lock_outline
                              : Icons.chevron_right,
                        ),
                        onTap: widget.lockSource ? null : () => _select(tasks),
                      ),
                      if (widget.lockSource)
                        const Text(
                          'Quelle und Einheit bleiben für vorhandene Messwerte erhalten.',
                        ),
                      if (measure && _ids.isNotEmpty)
                        const Text(
                          'Im geteilten Projekt ist der Messwert sichtbar. Die Quelle behält ihre eigene Freigabe.',
                        ),
                      const SizedBox(height: 16),
                    ],
                    if (measure) ...[
                      _Choice<GoalMeasure>(
                        label: 'Auswertung',
                        value: _measure,
                        choices: const {
                          GoalMeasure.latest: 'Letzter Messwert',
                          GoalMeasure.sum: 'Summe',
                          GoalMeasure.increase: 'Zunahme seit Start',
                          GoalMeasure.decrease: 'Abnahme seit Start',
                        },
                        onChanged:
                            (v) => _update(() {
                              _measure = v;
                              _atMost = false;
                            }),
                      ),
                      const SizedBox(height: 16),
                      if (!delta) ...[
                        _Choice<bool>(
                          label: 'Ziel erreichen',
                          value: _atMost,
                          choices: const {
                            false: 'Mindestens',
                            true: 'Höchstens',
                          },
                          onChanged: (v) => _update(() => _atMost = v),
                        ),
                        const SizedBox(height: 16),
                      ] else ...[
                        const Text(
                          'Der erste Wert im Zeitraum ist der Startwert. Gib die gewünschte Veränderung als positive Zahl ein.',
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                    if (kind == ProjectGoalKind.regularity) ...[
                      _Choice<GoalFrequency>(
                        label: 'Auswertung',
                        value: _frequency,
                        choices: const {
                          GoalFrequency.count: 'Erfolgreiche Einträge',
                          GoalFrequency.percent: 'Erfolgsquote in %',
                          GoalFrequency.streak: 'Tage in Folge',
                        },
                        onChanged: (v) => _update(() => _frequency = v),
                      ),
                      const SizedBox(height: 8),
                      Text(switch (_frequency) {
                        GoalFrequency.count =>
                          'Jeder Erfolg zählt. Beim reinen Tracking zählt jede erfasste Messung.',
                        GoalFrequency.percent =>
                          'Alle geplanten Termine bis heute zählen mit, auch offene und verpasste.',
                        GoalFrequency.streak =>
                          'Ein Erfolg pro Kalendertag genügt. Die längste Serie zählt.',
                      }),
                      const SizedBox(height: 16),
                    ],
                    if (measure || kind == ProjectGoalKind.regularity)
                      TextField(
                        controller: _target,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        onChanged: (_) => _update(() {}),
                        decoration: InputDecoration(
                          labelText: delta ? 'Veränderung' : 'Zielwert',
                          suffixText:
                              measure
                                  ? (_ids.isEmpty && !widget.lockSource
                                      ? null
                                      : _unit.text)
                                  : switch (_frequency) {
                                    GoalFrequency.percent => '%',
                                    GoalFrequency.count => 'Mal',
                                    GoalFrequency.streak => 'Tage',
                                  },
                        ),
                      ),
                    if (measure && _ids.isEmpty && !widget.lockSource) ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: _unit,
                        maxLength: 24,
                        onChanged: (_) => _update(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Einheit (optional)',
                          hintText: 'kg, km, €',
                        ),
                      ),
                    ],
                    if (kind == ProjectGoalKind.tasks)
                      Text(
                        _ids.isEmpty
                            ? 'Neue Projektaufgaben zählen automatisch mit. Habits und reine Trackings bleiben außen vor.'
                            : 'Nur die ausgewählten Aufgaben zählen. Bei Wiederholungen müssen alle bisher fälligen Termine erledigt sein.',
                      ),
                    if (period) ...[
                      Text(
                        '${calendarDaysBetween(_start!, _end!) + 1} Tage',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Text(
                        'Das Ziel ist nach Ablauf des letzten Tages erreicht.',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final weeks in [2, 4, 6, 8])
                            ChoiceChip(
                              label: Text('$weeks Wochen'),
                              selected:
                                  calendarDaysBetween(_start!, _end!) + 1 ==
                                  weeks * 7,
                              onSelected:
                                  (_) => _update(
                                    () =>
                                        _end = calendarAddDays(
                                          _start!,
                                          weeks * 7 - 1,
                                        ),
                                  ),
                            ),
                        ],
                      ),
                      _dateTile(true),
                      _dateTile(false),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Festes Enddatum'),
                        subtitle: Text(
                          _fixedEnd
                              ? 'Das Datum bleibt auch bei einer Projektpause bestehen.'
                              : 'Bei einer Auszeit kannst du die Laufzeit pausieren.',
                        ),
                        value: _fixedEnd,
                        onChanged: (v) => _update(() => _fixedEnd = v),
                      ),
                    ] else if (kind != ProjectGoalKind.tasks)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text('Zeitraum'),
                        subtitle: Text(
                          _start == null && _end == null
                              ? 'Gesamter Verlauf'
                              : '${_start == null ? "Beginn" : displayGoalDay(_start!)} – ${_end == null ? "offen" : displayGoalDay(_end!)}',
                        ),
                        children: [_dateTile(true), _dateTile(false)],
                      ),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pflichtziel'),
                      subtitle: Text(
                        _optional
                            ? 'Zeigt nur den Fortschritt.'
                            : 'Zählt für den Projekterfolg.',
                      ),
                      value: !_optional,
                      onChanged: (v) => _update(() => _optional = !v),
                    ),
                    const SizedBox(height: 20),
                    if (_error != null) _GoalError(_error!),
                    FilledButton(
                      onPressed: () => _apply(tasks),
                      child: const Text('Ziel übernehmen'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GoalSources extends StatefulWidget {
  const _GoalSources({
    required this.kind,
    required this.tasks,
    required this.initial,
    required this.assigned,
    required this.projectId,
  });
  final ProjectGoalKind kind;
  final List<Aufgabe> tasks;
  final Set<String> initial, assigned;
  final String? projectId;
  @override
  State<_GoalSources> createState() => _GoalSourcesState();
}

class _GoalSourcesState extends State<_GoalSources> {
  late final _ids = widget.initial.intersection(
    widget.tasks.map((t) => t.id).toSet(),
  );
  String _query = '';
  bool _own(Aufgabe t) =>
      widget.projectId == null
          ? widget.assigned.contains(t.id)
          : t.projectId == widget.projectId;
  @override
  Widget build(BuildContext context) {
    final single = widget.kind == ProjectGoalKind.measure;
    final tasks =
        widget.tasks
            .where((t) => t.name.toLowerCase().contains(_query))
            .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Quelle wählen')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Suchen',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged:
                    (v) => setState(() => _query = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  if (widget.kind != ProjectGoalKind.regularity)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        single
                            ? 'Direkt im Projekt eintragen'
                            : 'Alle Projektaufgaben',
                      ),
                      leading: Icon(
                        _ids.isEmpty
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                      ),
                      onTap: () => Navigator.pop(context, <String>{}),
                    ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Die ausgewählten Inhalte bleiben in ihrem bisherigen Projekt.',
                    ),
                  ),
                  if (single)
                    const Text(
                      'Für Häkchen oder Ja/Nein wähle die Zielart „Regelmäßigkeit“.',
                    ),
                  if (tasks.isEmpty)
                    Text(
                      single
                          ? 'Keine passenden Zahlen oder Dauern gefunden.'
                          : 'Keine passenden Einträge gefunden.',
                    ),
                  for (final group in [true, false])
                    if (tasks.any((t) => _own(t) == group)) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          group ? 'In diesem Projekt' : 'Weitere Quellen',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      for (final t in tasks.where((t) => _own(t) == group))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(t.name),
                          subtitle: Text(
                            [
                              t.taskType == TaskTypes.habit
                                  ? 'Habit'
                                  : 'Aufgabe',
                              if ((goalSourceUnit(t) ?? '').isNotEmpty)
                                goalSourceUnit(t)!,
                            ].join(' · '),
                          ),
                          leading: Icon(
                            single
                                ? (_ids.contains(t.id)
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off)
                                : (_ids.contains(t.id)
                                    ? Icons.check_box
                                    : Icons.check_box_outline_blank),
                          ),
                          selected: _ids.contains(t.id),
                          onTap: () {
                            if (single) {
                              Navigator.pop(context, {t.id});
                            } else {
                              setState(() {
                                if (!_ids.remove(t.id)) _ids.add(t.id);
                              });
                            }
                          },
                        ),
                    ],
                ],
              ),
            ),
            if (!single)
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed:
                      _ids.isEmpty ? null : () => Navigator.pop(context, _ids),
                  child: Text('Auswahl übernehmen (${_ids.length})'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
