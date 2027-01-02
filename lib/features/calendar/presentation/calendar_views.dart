part of 'calendar_screen.dart';

extension _CalendarViews on _CalendarScreenState {
  Widget _header(CalendarRange? range) {
    final p = MinimalChecklistColors.of(context);
    final enabled = [
      if (filter.tasks) 'Aufgaben',
      if (filter.habits) 'Habits',
      if (filter.trackers) 'Tracker',
    ];
    final count = range?.overdue.length ?? 0;
    final label =
        enabled.length == 1
            ? enabled.single
            : enabled.length == 3
            ? 'Alle Kategorien'
            : '${enabled.length} Kategorien';
    final shared = SharingScope.maybeOf(context) != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(13, 2, 7, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickDay,
                  child: SizedBox(
                    height: 46,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            Text(
                              '${_months[selected.month - 1]} ${selected.year}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 23,
                                letterSpacing: -.6,
                                color: p.text,
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down, size: 19),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => _go(today),
                style: TextButton.styleFrom(
                  foregroundColor: p.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(44, 42),
                ),
                child: const Text('Heute'),
              ),
              IconButton(
                tooltip: 'Kalenderfilter',
                onPressed: range == null ? null : () => _filterSheet(range),
                icon: Badge(
                  isLabelVisible: count > 0,
                  label: Text(count > 99 ? '99+' : '$count'),
                  child: const Icon(Icons.tune),
                ),
              ),
              IconButton.filled(
                tooltip: 'Aufgabe planen',
                onPressed: () => _create(selected),
                style: IconButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.open,
                ),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          Row(
            children: [
              Flexible(
                flex: 5,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: PopupMenuButton<String>(
                    tooltip: 'Ansicht wählen',
                    initialValue: view,
                    onSelected: (v) => _go(selected, mode: v),
                    itemBuilder:
                        (_) => [
                          for (final v in _views.entries)
                            PopupMenuItem(value: v.key, child: Text(v.value)),
                        ],
                    child: SizedBox(
                      height: 42,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.layers_outlined,
                              size: 18,
                              color: p.accent,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _views[view]!,
                              style: TextStyle(
                                color: p.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Icon(Icons.expand_more, size: 17, color: p.accent),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (shared)
                IconButton(
                  tooltip: 'Gemeinsame Inhalte am gewählten Tag',
                  icon: const Icon(Icons.group_outlined),
                  onPressed:
                      () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder:
                            (_) => SafeArea(
                              child: FractionallySizedBox(
                                heightFactor: .75,
                                child: ListView(
                                  padding: const EdgeInsets.all(16),
                                  children: [
                                    Text(calendarDate(selected)),
                                    _SharedCalendarDay(
                                      date: selected,
                                      filter: filter,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ),
                ),
              IconButton(
                tooltip: 'Auszeit planen',
                icon: const Icon(Icons.pause_circle_outline),
                onPressed:
                    () => showTimeOff(
                      context,
                      repository.database,
                      day: selected,
                    ),
              ),
              Expanded(
                flex: 6,
                child: InkWell(
                  onTap: range == null ? null : () => _filterSheet(range),
                  child: SizedBox(
                    height: 42,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(color: p.muted, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Vorheriger Zeitraum',
                onPressed: () => _step(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Nächster Zeitraum',
                onPressed: () => _step(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickDay() async {
    final d = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(math.min(1900, selected.year)),
      lastDate: DateTime(math.max(2100, selected.year + 1)),
    );
    if (d != null && mounted) _go(d);
  }

  Future<void> _filterSheet(CalendarRange range) async {
    final tasks = [filter.tasks, filter.habits, filter.trackers];
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, update) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Kalenderfilter',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        for (int i = 0; i < 3; i++)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              const ['Aufgaben', 'Habits', 'Tracker'][i],
                            ),
                            value: tasks[i],
                            onChanged: (v) => update(() => tasks[i] = v!),
                          ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, 'apply'),
                          child: const Text('Auswahl übernehmen'),
                        ),
                        const SizedBox(height: 14),
                        const Divider(),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.calendar_today_outlined),
                          title: const Text('Gerätekalender'),
                          subtitle: Text(
                            _sourceCount == 0
                                ? 'Termine nur lesen · auf diesem Gerät'
                                : '$_sourceCount ausgewählt · nur lesen',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(ctx, 'device'),
                        ),
                        for (final pair in [
                          ('Überfällig', range.overdue.length),
                          ('Ohne Datum', range.undated.length),
                          ('Unbestimmt', range.unknown.length),
                        ])
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${pair.$1} · ${pair.$2}'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pop(ctx, pair.$1),
                          ),
                      ],
                    ),
                  ),
                ),
          ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'device':
        await _devices();
      case 'apply':
        filter = CalendarFilter(
          tasks: tasks[0],
          habits: tasks[1],
          trackers: tasks[2],
        );
        _focusId = null;
        _settings();
      case 'Überfällig':
        _list(choice, range.overdue);
      case 'Ohne Datum':
        _list(choice, range.undated);
      case 'Unbestimmt':
        showModalBottomSheet<void>(
          context: context,
          builder:
              (_) => SafeArea(
                child: ListView(
                  children: [
                    const ListTile(
                      title: Text('Nächster Folgetermin unbestimmt'),
                    ),
                    if (range.unknown.isEmpty)
                      const ListTile(
                        title: Text('Keine unbestimmten Termine.'),
                      ),
                    for (final u in range.unknown)
                      ListTile(
                        title: Text(u.task.name),
                        subtitle: Text(
                          u.earliest == null
                              ? 'Abhängig vom Abschluss; noch kein Datum bestimmbar.'
                              : 'Frühestens ${calendarDate(u.earliest!)} (+1, kein fester Termin)',
                        ),
                      ),
                  ],
                ),
              ),
        );
    }
  }

  void _untimedList(DateTime day, List<CalendarOccurrence> items) {
    _listOpen = true;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('Ohne Uhrzeit'),
                  subtitle: Text(calendarDate(day)),
                  trailing: IconButton(
                    tooltip: 'Aufgabe ohne Uhrzeit planen',
                    onPressed: () {
                      Navigator.pop(ctx);
                      _plan(day, const CalendarPlanning());
                    },
                    icon: const Icon(Icons.add),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: items.map(_tile).toList(),
                  ),
                ),
              ],
            ),
          ),
    ).whenComplete(() => _listOpen = false);
  }

  Widget _month(CalendarRange range) {
    final p = MinimalChecklistColors.of(context);
    final last = DateTime(selected.year, selected.month + 1, 0);
    final count = calendarDaysBetween(start, last) + 1 + 7 - last.weekday;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Row(
            children: [
              for (final name in _weekdays)
                Expanded(
                  child: Text(
                    name.substring(0, 2),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                ),
            ],
          ),
          for (int offset = 0; offset < count; offset += 7)
            Row(
              children: [
                for (int index = offset; index < offset + 7; index++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final day = calendarAddDays(start, index);
                        final entries = range.onDay(day);
                        final pause = range.timeOff.label(day);
                        final active = day == selected;
                        final done =
                            entries
                                .where(
                                  (e) =>
                                      e.entry != null &&
                                      e.entry!.status != 'pending',
                                )
                                .length;
                        final unknown =
                            range.unknown
                                .where((e) => e.earliest == day)
                                .length;
                        void select() => _go(day, mode: active ? 'day' : null);
                        return Semantics(
                          label:
                              '${calendarDate(day)}, ${entries.length} Termine, $done abgeschlossen, $unknown frühestens${pause == null ? '' : ', $pause'}',
                          button: true,
                          selected: active,
                          excludeSemantics: true,
                          onTap: select,
                          child: InkWell(
                            onTap: select,
                            child: SizedBox(
                              height: 45,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 29,
                                    height: 29,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: active ? p.accent : null,
                                      border:
                                          day == today
                                              ? Border.all(color: p.accent)
                                              : null,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${day.day}',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight:
                                              active
                                                  ? FontWeight.bold
                                                  : FontWeight.w500,
                                          color:
                                              active
                                                  ? p.open
                                                  : day.month == selected.month
                                                  ? p.text
                                                  : p.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: 13,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (pause != null)
                                            Icon(
                                              Icons.pause,
                                              size: 13,
                                              color: p.accent,
                                            ),
                                          for (final e in entries.take(3))
                                            _dot(e, 5),
                                          if (entries.length > 3)
                                            Text(
                                              '+${entries.length - 3}',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: p.muted,
                                              ),
                                            ),
                                          if (done > 0)
                                            Icon(
                                              Icons.check,
                                              size: 11,
                                              color: p.accent,
                                            ),
                                          if (unknown > 0)
                                            Text(
                                              '+$unknown?',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: p.muted,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          Divider(height: 3, color: p.line),
        ],
      ),
    );
  }

  Widget _dot(CalendarOccurrence e, double size) => Container(
    width: size,
    height: size,
    margin: const EdgeInsets.symmetric(horizontal: 1.5),
    decoration: BoxDecoration(color: eventColor(e), shape: BoxShape.circle),
  );

  Widget _agenda(CalendarRange range, CalendarOccurrence? focused) {
    final p = MinimalChecklistColors.of(context);
    final month = view == 'month';
    final groups = <DateTime, List<CalendarOccurrence>>{};
    if (month) {
      groups[selected] = range.onDay(selected);
    } else {
      for (final e in range.occurrences) {
        (groups[e.day!] ??= []).add(e);
      }
      if (!range.timeOff.isEmpty) {
        for (var i = 0; i < days; i++) {
          final day = calendarAddDays(start, i);
          if (range.timeOff.label(day) != null) {
            groups.putIfAbsent(day, () => []);
          }
        }
      }
    }
    final rows = <Widget>[];
    if (month) rows.add(_month(range));
    if (groups.isEmpty) {
      rows.add(const Center(child: Text('Keine Termine in diesen 30 Tagen.')));
    }
    for (final group
        in groups.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      final date = group.key, entries = group.value;
      final done =
          entries
              .where((e) => e.entry != null && e.entry!.status != 'pending')
              .length;
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _go(date, mode: 'day'),
                  child: Text(
                    '${_weekdays[date.weekday - 1]}, ${date.day}. ${_months[date.month - 1]}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.text,
                    ),
                  ),
                ),
              ),
              Text(
                '${entries.length} ${entries.length == 1 ? 'Eintrag' : 'Einträge'}${done == 0 ? '' : ' · ✓ $done'}',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      );
      if (range.timeOff.label(date) case final String label when !month) {
        rows.add(
          ListTile(
            leading: const Icon(Icons.pause_circle_outline),
            title: Text(label),
            onTap: () => showTimeOff(context, repository.database, day: date),
          ),
        );
      }
      if (entries.isEmpty && range.timeOff.label(date) == null) {
        rows.add(
          date.isBefore(today)
              ? const Center(child: Text('Keine Einträge'))
              : TextButton.icon(
                onPressed: () => _create(date),
                icon: const Icon(Icons.add),
                label: const Text('Freier Tag · Aufgabe planen'),
              ),
        );
      }
      int? end;
      for (final item in entries) {
        final time = item.visibleStart;
        final length = item.planning.durationMinutes;
        if (time != null) {
          final last = end;
          if (month &&
              last != null &&
              time - last >= 15 &&
              !date.isBefore(today)) {
            rows.add(
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 60),
                  child: TextButton.icon(
                    onPressed:
                        () => _create(date, last, math.min(60, time - last)),
                    icon: const Icon(Icons.add, size: 16),
                    label: Text('${durationText(time - last)} frei'),
                    style: TextButton.styleFrom(
                      foregroundColor: p.accent,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ),
            );
          }
          end = math.max(last ?? 0, time + length!);
        }
        final current = item == focused;
        final hint = [
          if (item.deviceEvent != null) item.deviceEvent!.calendar,
          if (item.project != null) item.project!.name,
          if (length != null) durationText(length),
          if (item.deviceEvent == null && item.entry?.status != 'pending')
            calendarStatusLabel(item.entry?.status),
          if (item.warning != null) item.warning!,
        ];
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Material(
              color: current ? p.recorded : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => _pick(item),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 48,
                        child:
                            time == null
                                ? Text(
                                  item.deviceEvent?.allDay == true
                                      ? 'Ganztägig'
                                      : 'Ohne Zeit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.muted,
                                  ),
                                )
                                : FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    children: [
                                      Text(
                                        calendarTime(time),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: p.text,
                                        ),
                                      ),
                                      Text(
                                        calendarTime(time + length!),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: p.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                      ),
                      const SizedBox(width: 8),
                      if (item.deviceEvent != null)
                        Icon(
                          Icons.calendar_today_outlined,
                          color: eventColor(item),
                          size: 17,
                        )
                      else
                        _dot(item, 9),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                color: current ? p.accent : p.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (hint.isNotEmpty)
                              Text(
                                hint.join(' · '),
                                style: TextStyle(color: p.muted, fontSize: 13),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        item.deviceEvent != null
                            ? Icons.open_in_new
                            : item.canMove
                            ? current
                                ? Icons.more_horiz
                                : Icons.chevron_right
                            : Icons.lock_outline,
                        color: p.muted,
                        size: 17,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return ListView.builder(
      key: ValueKey((view, selected)),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i],
    );
  }
}
