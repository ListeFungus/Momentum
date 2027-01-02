part of 'calendar_screen.dart';

typedef _PlanResult =
    ({DateTime day, CalendarPlanning plan, String name, String? projectId});

class _PlanSheet extends StatefulWidget {
  const _PlanSheet({
    required this.day,
    required this.initial,
    required this.item,
    required this.repository,
    required this.projects,
  });
  final DateTime day;
  final CalendarPlanning initial;
  final CalendarOccurrence? item;
  final CalendarRepository repository;
  final ProjectRepository projects;
  @override
  State<_PlanSheet> createState() => _PlanSheetState();
}

class _PlanSheetState extends State<_PlanSheet> {
  late DateTime day = widget.day;
  late bool untimed = widget.initial.startMinute == null;
  late int minute = widget.initial.startMinute ?? 600;
  final title = TextEditingController();
  late final duration = TextEditingController(
    text: widget.initial.durationMinutes?.toString() ?? '',
  );
  String? projectId, error;
  late final choices = widget.projects.watchProjects();
  late Future<CalendarRange> events;
  DateTime get today => calendarDay(widget.repository.clock.now());
  void load() =>
      events = widget.repository.loadRange(
        day,
        day,
        const CalendarFilter(habits: true, trackers: true),
      );
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    title.dispose();
    duration.dispose();
    super.dispose();
  }

  CalendarPlanning get plan => CalendarPlanning(
    startMinute: untimed ? null : minute,
    durationMinutes: int.tryParse(duration.text.trim()),
  );
  String? validate() {
    final length = plan.durationMinutes;
    if ((!untimed || duration.text.trim().isNotEmpty) &&
        (length == null || length < 1 || length > 1440)) {
      return 'Bitte eine Dauer von 1 bis 1440 Minuten angeben.';
    }
    if (!untimed && minute + length! > 1440) {
      return 'Der Block muss am selben Tag enden. Bitte die Dauer verkürzen.';
    }
    if (day.isBefore(today)) {
      return 'Bitte heute oder einen späteren Tag wählen.';
    }
    if (!widget.repository.clock.accepts(day, plan)) {
      return 'Diese Uhrzeit ist wegen der Zeitumstellung nicht eindeutig.';
    }
    return null;
  }

  Future<void> pickDate() async {
    final first = widget.item?.currentTask.startDate;
    final lower =
        first != null && first.isAfter(today) ? calendarDay(first) : today;
    final upper =
        widget.item?.currentTask.endDate ??
        DateTime(math.max(day.year, today.year) + 30);
    if (upper.isBefore(lower)) {
      setState(() => error = 'Der Planungszeitraum ist beendet.');
      return;
    }
    final result = await showDatePicker(
      context: context,
      initialDate:
          day.isBefore(lower)
              ? lower
              : day.isAfter(upper)
              ? upper
              : day,
      firstDate: lower,
      lastDate: upper,
    );
    if (result != null && mounted) {
      setState(() {
        day = result;
        load();
      });
    }
  }

  Future<void> pickTime({bool end = false}) async {
    final initial =
        end
            ? (minute + (plan.durationMinutes ?? 60)).clamp(0, 1440) % 1440
            : minute;
    final time = await showTimePicker(
      context: context,
      helpText: end ? 'Ende wählen · 00:00 entspricht 24:00' : 'Beginn wählen',
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      builder:
          (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
    );
    if (time != null && mounted) {
      final result = time.hour * 60 + time.minute;
      setState(() {
        if (end) {
          final finish = result == 0 ? 1440 : result;
          duration.text = finish > minute ? (finish - minute).toString() : '';
        } else {
          minute = result;
        }
      });
    }
  }

  void save() {
    if (widget.item == null && title.text.trim().isEmpty) {
      setState(() => error = 'Bitte einen Titel eingeben.');
      return;
    }
    if (validate() != null) return;
    Navigator.pop<_PlanResult>(context, (
      day: day,
      plan: plan,
      name: title.text.trim(),
      projectId: projectId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final issue = validate();
    final task = widget.item;
    final color = MinimalChecklistColors.of(context);
    Widget field(
      String label,
      String text,
      IconData icon,
      VoidCallback? onTap,
    ) => InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: Icon(icon),
          enabled: onTap != null,
        ),
        child: Text(text),
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          19,
          0,
          19,
          18 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    task == null ? 'Aufgabe planen' : 'Termin ändern',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Schließen',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (task == null)
              TextField(
                controller: title,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Titel',
                  border: const OutlineInputBorder(),
                  errorText: error,
                ),
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
              )
            else
              Text(
                task.task.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            field(
              task != null && task.currentTask.recurrence != 'none'
                  ? 'Nur dieser Eintrag'
                  : 'Fällig am',
              calendarDate(day),
              Icons.calendar_today_outlined,
              task != null && task.currentTask.recurrence != 'none'
                  ? null
                  : pickDate,
            ),
            Row(
              children: [
                Expanded(
                  child: field(
                    'Beginn',
                    untimed ? '–' : calendarTime(minute),
                    Icons.schedule,
                    untimed ? null : pickTime,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: duration,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Dauer',
                      suffixText: 'Min.',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            if (!untimed)
              field(
                'Ende',
                plan.durationMinutes != null &&
                        plan.durationMinutes! > 0 &&
                        minute + plan.durationMinutes! <= 1440
                    ? calendarTime(minute + plan.durationMinutes!)
                    : 'Bitte wählen',
                Icons.schedule,
                () => pickTime(end: true),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: untimed,
              title: const Text('Ohne Uhrzeit'),
              onChanged:
                  (v) => setState(() {
                    untimed = v;
                    if (!v && duration.text.isEmpty) duration.text = '60';
                  }),
            ),
            if (task == null)
              StreamBuilder<List<Project>>(
                stream: choices,
                builder: (context, snapshot) {
                  final projects = snapshot.data ?? [];
                  final available = projects.any((p) => p.id == projectId);
                  if (projectId != null && !available) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => projectId = null);
                    });
                    return const Text('Projekt nicht mehr verfügbar.');
                  }
                  return DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: projectId ?? '',
                    decoration: const InputDecoration(
                      labelText: 'Projekt',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Ohne Projekt'),
                      ),
                      for (final p in projects)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (id) => projectId = id == '' ? null : id,
                  );
                },
              ),
            if (issue != null)
              Text(issue, style: TextStyle(color: color.failureOutline))
            else if (!untimed)
              FutureBuilder<CalendarRange>(
                future: events,
                builder: (context, snapshot) {
                  final other =
                      snapshot.connectionState == ConnectionState.done &&
                      hasConflict(
                        snapshot.data?.occurrences ?? [],
                        day,
                        plan,
                        task?.task.id,
                      );
                  return Text(
                    [
                      timeSpan(plan),
                      if (other) 'Überschneidung mit anderem Termin',
                      if (snapshot.hasError)
                        'Überschneidungen konnten nicht geprüft werden.',
                    ].join(' · '),
                    style: TextStyle(
                      color: other ? color.failureOutline : color.muted,
                    ),
                  );
                },
              ),
            FilledButton(
              onPressed: issue == null ? save : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 49),
                backgroundColor: color.accent,
                foregroundColor: color.open,
              ),
              child: Text(task == null ? 'Aufgabe erstellen' : 'Speichern'),
            ),
          ],
        ),
      ),
    );
  }
}
