part of 'task_card.dart';

const _shortDays = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _longDays = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];

String _rhythm(Aufgabe task) {
  final recurrence = task.recurrence;
  switch (recurrence) {
    case HabitRecurrence.chooseNext:
      return 'Beim Abhaken wählen';
    case HabitRecurrence.none:
      return 'Einmalig';
    case HabitRecurrence.daily:
      return 'Täglich';
    case HabitRecurrence.weeklyAfterCompletion:
      return '7 Tage nach Erledigung';
    case HabitRecurrence.weeklyFixedDays:
      final days = task.activeWeekdays.split(',');
      return [
        for (var i = 1; i <= 7; i++)
          if (days.contains('$i')) _shortDays[i - 1],
      ].join(', ');
    case HabitRecurrence.monthlyFixedDays:
      return 'Monatlich';
    default:
      if (HabitRecurrence.isCustomAfterCompletion(recurrence)) {
        final n = HabitRecurrence.customAfterCompletionDays(recurrence);
        return '$n ${n == 1 ? 'Tag' : 'Tage'} nach Erledigung';
      }
      return 'Wiederkehrend';
  }
}

String? _plannedTime(TaskForDate task) {
  final minutes =
      task.entry == null
          ? task.task.plannedStartMinute
          : task.entry!.plannedStartMinute;
  if (minutes == null) return null;
  return '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}

String _schedule(TaskForDate task) {
  final time = _plannedTime(task);
  final due = task.task.dueDate;
  if (task.task.recurrence == HabitRecurrence.none && due != null) {
    final date =
        DateUtils.isSameDay(due, DateTime.now())
            ? 'Heute'
            : '${due.day}.${due.month}.${due.year}';
    return time == null ? date : '$date, $time';
  }
  return [_rhythm(task.task), if (time != null) time].join(' · ');
}

class _TaskCardDetails extends StatelessWidget {
  const _TaskCardDetails({
    required this.card,
    required this.week,
    required this.selectedDate,
    required this.workState,
  });
  final TaskWork? workState;
  final TaskCard card;
  final TaskCardWeek? week;
  final DateTime selectedDate;

  @override
  Widget build(BuildContext context) {
    final palette = MinimalChecklistColors.of(context);
    final task = card.task;
    final muted = TextStyle(fontSize: 13, height: 1.35, color: palette.muted);
    final isHabit = task.task.taskType == TaskTypes.habit;
    final note = task.note.trim();
    final description = task.task.beschreibung.trim();
    final showOptions =
        card.sharedOwner == null ||
        card.onEdit != null ||
        card.onDelete != null;
    final analytics = card.sharedOwner == null && isHabit;
    final actionStyle = TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      foregroundColor: palette.accent,
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
    Widget line(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: palette.muted),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: muted)),
      ],
    );
    final fields = <Widget>[
      if (week case final week?)
        _WeekDetails(card: card, week: week, selectedDate: selectedDate)
      else
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          runSpacing: 5,
          children: [
            if (task.project != null)
              line(Icons.folder_outlined, task.project!.name),
            line(
              task.task.recurrence == HabitRecurrence.none
                  ? Icons.schedule
                  : Icons.repeat_rounded,
              _schedule(task),
            ),
          ],
        ),
      if (description.isNotEmpty)
        TaskDescriptionText(
          description,
          style: TextStyle(color: palette.text, fontSize: 14, height: 1.4),
        ),
      if (week == null &&
          TaskGoalType.canAnswerNo(
            task.task.taskType,
            task.task.erfassungsmodus,
          ))
        Text(
          'Erfolg in der Statistik · ${task.task.successValue ? 'Ja' : 'Nein'}',
          style: muted,
        ),
      for (final metric in task.cardMetrics)
        if (metric.week == null && !metric.implicitStatus)
          _InlineMetric(metric: metric),
      if (task.linkedValueBundle case final bundle?)
        line(Icons.link, 'Teil von ${bundle.version.name}'),
      if (card.accessHint case final hint?)
        line(Icons.visibility_outlined, hint),
      if (note.isNotEmpty) line(Icons.sticky_note_2_outlined, note),
      if (workState case final work?)
        WorkDetails(
          service: card.work!,
          state: work,
          onComplete: card.onCompletedChanged,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (week == null) Divider(color: palette.line, height: 12),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: fields,
          ),
        ),
        Divider(color: palette.line, height: 1),
        LayoutBuilder(
          builder: (context, constraints) {
            final short =
                constraints.maxWidth < 312 ||
                MediaQuery.textScalerOf(context).scale(14) > 16;
            Widget action(
              IconData icon,
              String label,
              VoidCallback onPressed,
            ) =>
                short
                    ? TextButton(
                      style: actionStyle,
                      onPressed: onPressed,
                      child: Text(label),
                    )
                    : TextButton.icon(
                      style: actionStyle,
                      onPressed: onPressed,
                      icon: Icon(icon, size: 19),
                      label: Text(label),
                    );
            return Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (card.onEditNote case final editNote?)
                    action(
                      note.isEmpty
                          ? Icons.note_add_outlined
                          : Icons.edit_outlined,
                      note.isEmpty ? 'Notiz' : 'Notiz ändern',
                      editNote,
                    ),
                  action(
                    analytics
                        ? Icons.bar_chart_rounded
                        : Icons.arrow_forward_rounded,
                    analytics ? 'Auswertung' : 'Details',
                    card.onOpenDetails,
                  ),
                  if (showOptions)
                    SizedBox.square(
                      dimension: 48,
                      child: card._optionsMenu(context),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({required this.metric});
  final TaskCardMetric metric;

  @override
  Widget build(BuildContext context) {
    final palette = MinimalChecklistColors.of(context);
    final color = switch (metric.tone) {
      TaskCardMetricTone.good => palette.accent,
      TaskCardMetricTone.bad => palette.failureOutline,
      TaskCardMetricTone.warning => Theme.of(context).colorScheme.tertiary,
      _ => palette.text,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              metric.label,
              style: TextStyle(
                color: palette.text,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              metric.value.replaceFirst(RegExp(r'(?<=\d)\.(?=\d)'), ','),
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (metric.detail case final detail?)
          Text(detail, style: TextStyle(fontSize: 13, color: palette.muted)),
      ],
    );
  }
}

class _WeekDetails extends StatelessWidget {
  const _WeekDetails({
    required this.card,
    required this.week,
    required this.selectedDate,
  });
  final TaskCard card;
  final TaskCardWeek week;
  final DateTime selectedDate;

  @override
  Widget build(BuildContext context) {
    final palette = MinimalChecklistColors.of(context);
    final mode = TaskGoalType.mode(week.task.goalType);
    final boolean = TaskGoalType.canAnswerNo(
      week.task.taskType,
      week.task.erfassungsmodus,
    );
    final answer =
        mode == GoalCountMode.negative || !week.task.successValue
            ? 'Nein'
            : 'Ja';
    final rule = switch (mode) {
      GoalCountMode.active =>
        boolean ? 'Ja und Nein zählen' : 'Eingaben zählen',
      GoalCountMode.success when !boolean => 'Erfolge zählen',
      _ => '„$answer“ zählt',
    };
    final summary = week.summary;
    final days = List.generate(7, (i) => calendarAddDays(week.period.start, i));
    final entries = {
      for (final e in card.recentEntries)
        DateUtils.dateOnly(e.scheduledDate): e,
      if (card.task.entry case final entry?)
        DateUtils.dateOnly(entry.scheduledDate): entry,
    };
    bool timeOff(DateTime day) => card.recentInterruptions.any(
      (item) => item.reason == 'timeOff' && item.fromDay == dayKey(day),
    );
    String? status(DateTime day) =>
        day.isAfter(selectedDate) || timeOff(day)
            ? null
            : entries[day]?.status ?? card.sharedHistory?[dayKey(day)];
    String? origin(DateTime day) =>
        card.sharedInputs[dayKey(day)]?.origin ??
        entries[day]?.resolutionOrigin;
    final past = days.where((d) => !d.isAfter(selectedDate));
    final count =
        summary?.countedEntries ??
        week.sharedCount(
          past.map(
            (d) => (
              status: status(d),
              origin: origin(d),
              negative:
                  card.sharedInputs[dayKey(d)]?.negative ??
                  (entries[d]?.checkboxValue == false),
            ),
          ),
        );
    final remaining = count == null ? null : week.target - count;
    final hasAutomaticFailure = past.any(
      (d) =>
          status(d) == TaskEntryStatus.failure &&
          origin(d) == TaskEntryResolutionOrigin.automatic,
    );
    final end = _longDays[week.period.end.weekday - 1];
    final sharedMissed =
        summary == null &&
        remaining != null &&
        remaining >
            past.where((d) => status(d) == TaskEntryStatus.pending).length +
                week.period.remainingDays(week.task, selectedDate);
    final hint = switch (summary?.state) {
      TaskGoalEvaluationState.notEvaluated => summary!.message,
      TaskGoalEvaluationState.noData => 'Noch keine Einträge in dieser Woche.',
      TaskGoalEvaluationState.missed => 'Wochenziel nicht mehr erreichbar.',
      _ when sharedMissed => 'Wochenziel nicht mehr erreichbar.',
      _ when remaining == null => 'Nur freigegebene Angaben sichtbar.',
      _ when remaining <= 0 => 'Wochenziel erreicht.',
      _ when mode == GoalCountMode.active =>
        'Noch $remaining ${remaining == 1 ? 'Eingabe' : 'Eingaben'} bis $end.',
      _ when !boolean =>
        'Noch $remaining ${remaining == 1 ? 'Erfolg' : 'Erfolge'} bis $end.',
      _ => 'Noch $remaining × „$answer“ bis $end.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Wochenziel · $rule',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
            Text(
              count == null ? '${week.target} ×' : '$count von ${week.target}',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: palette.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            for (final day in days)
              Expanded(
                child: _WeekDay(
                  day: day,
                  status: status(day),
                  timeOff: timeOff(day),
                  automatic: origin(day) == TaskEntryResolutionOrigin.automatic,
                  selected: day == selectedDate,
                  future: day.isAfter(selectedDate),
                  shared: card.sharedOwner != null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          hasAutomaticFailure && mode != GoalCountMode.success
              ? '$hint Automatische Fehlschläge zählen nicht.'
              : hint,
          style: TextStyle(color: palette.muted, fontSize: 13, height: 1.3),
        ),
      ],
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.day,
    required this.timeOff,
    required this.status,
    required this.selected,
    required this.future,
    required this.automatic,
    required this.shared,
  });
  final DateTime day;
  final String? status;
  final bool selected, future, shared, automatic;
  final bool timeOff;

  @override
  Widget build(BuildContext context) {
    final p = MinimalChecklistColors.of(context);
    final (symbol, background, label) = switch (status) {
      _ when timeOff => (Icons.pause, p.missing, 'Auszeit · ohne Wertung'),
      TaskEntryStatus.success => (Icons.check_rounded, p.success, 'Erfolg'),
      TaskEntryStatus.failure when automatic => (
        Icons.schedule,
        p.failure,
        'Automatischer Misserfolg · keine eigene Antwort',
      ),
      TaskEntryStatus.failure => (Icons.close_rounded, p.failure, 'Misserfolg'),
      TaskEntryStatus.recorded => (
        Icons.square_rounded,
        p.measured,
        'Wert erfasst',
      ),
      TaskEntryStatus.noEntry => (Icons.circle, p.missing, 'Kein Eintrag'),
      TaskEntryStatus.pending => (
        Icons.circle,
        selected ? p.open : p.control,
        'Offen',
      ),
      _ when future => (Icons.remove, Colors.transparent, 'Nach dem Stichtag'),
      _ when shared => (Icons.more_horiz, Colors.transparent, 'Keine Angabe'),
      _ => (Icons.remove, Colors.transparent, 'Nicht vorgesehen'),
    };
    final text =
        '${_longDays[day.weekday - 1]}, ${day.day}.${day.month}.${day.year} · $label';
    return Tooltip(
      message: text,
      excludeFromSemantics: true,
      child: Semantics(
        label: text,
        excludeSemantics: true,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected ? p.accent.withValues(alpha: .14) : null,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _shortDays[day.weekday - 1],
                  style: TextStyle(
                    color: selected ? p.accent : p.muted,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: background,
                  border:
                      selected ? Border.all(color: p.accent, width: 1.5) : null,
                ),
                child: Icon(
                  symbol,
                  size:
                      symbol == Icons.circle
                          ? 5
                          : status == TaskEntryStatus.recorded
                          ? 10
                          : 17,
                  color:
                      status == TaskEntryStatus.recorded
                          ? Colors.white
                          : status == TaskEntryStatus.pending
                          ? p.accent
                          : p.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
