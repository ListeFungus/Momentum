import 'package:flutter/material.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_description_text.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/presentation/task_edit_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_entry_dialogs.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import '../data/calendar_clock.dart';
import '../data/calendar_planning.dart';
import '../data/calendar_projection.dart';
import '../data/calendar_repository.dart';
import 'calendar_planning_field.dart';
import 'calendar_status_label.dart';
import 'calendar_timeline.dart';

String calendarDate(DateTime date) => '${date.day}.${date.month}.${date.year}';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.tasks,
    required this.projects,
    this.embedded = false,
  });
  final AufgabenRepository tasks;
  final ProjectRepository projects;
  final bool embedded;
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final CalendarRepository repository = widget.tasks.calendarRepository;
  late DateTime selected = calendarDay(repository.clock.now());
  CalendarFilter filter = const CalendarFilter();
  String view = 'week';
  Stream<CalendarRange>? stream;
  bool _listOpen = false;

  DateTime get start => switch (view) {
    'week' => calendarAddDays(selected, 1 - selected.weekday),
    'month' => calendarAddDays(
      DateTime(selected.year, selected.month),
      1 - DateTime(selected.year, selected.month).weekday,
    ),
    _ => selected,
  };
  int get days => switch (view) {
    'week' => 7,
    'month' => 42,
    'agenda' => 30,
    _ => 1,
  };
  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    final saved = await repository.settings();
    if (!mounted) return;
    if (saved != null) {
      filter = CalendarFilter(
        tasks: saved.showTasks,
        habits: saved.showHabits,
        trackers: saved.showTrackers,
      );
      view = saved.view;
    }
    _reload();
  }

  void _reload() => setState(
    () =>
        stream = repository.watchRange(
          start,
          calendarAddDays(start, days - 1),
          filter,
        ),
  );
  Future<void> _settings() async {
    _reload();
    try {
      await repository.saveSettings(filter, view);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Kalendereinstellungen konnten nicht gespeichert werden.',
            ),
          ),
        );
      }
    }
  }

  void _step(int direction) {
    selected =
        view == 'month'
            ? DateTime(selected.year, selected.month + direction, 1)
            : calendarAddDays(selected, direction * days);
    _reload();
  }

  Future<void> _change(
    CalendarOccurrence item,
    DateTime day,
    CalendarPlanning planning,
  ) async {
    try {
      await widget.tasks.calendarCommands.change(
        expectedTask: item.currentTask,
        expectedEntry: item.entry,
        day: day,
        planning: planning,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    if (mounted) _reload();
  }

  Future<void> _editDate(CalendarOccurrence item) async {
    var day = item.day ?? calendarDay(repository.clock.now());
    var planning = item.planning;
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, state) => AlertDialog(
                  title: const Text('Termin ändern'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          icon: const Icon(Icons.calendar_today),
                          label: Text(calendarDate(day)),
                          onPressed: () async {
                            final today = calendarDay(repository.clock.now());
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: day.isBefore(today) ? today : day,
                              firstDate: today,
                              lastDate: DateTime(today.year + 20),
                            );
                            if (picked != null) state(() => day = picked);
                          },
                        ),
                        CalendarPlanningField(
                          value: planning,
                          onChanged: (value) => state(() => planning = value),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Abbrechen'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Speichern'),
                    ),
                  ],
                ),
          ),
    );
    if (accepted == true) await _change(item, day, planning);
  }

  Future<void> _submitOccurrence(
    CalendarOccurrence item,
    BuildContext sheetContext, {
    bool? answer,
    TaskValueInput? value,
    VoidCallback? beforeClose,
  }) async {
    final day = item.day!;
    final isPositive =
        item.task.erfassungsmodus == TaskCaptureMode.checkbox ||
        value != null ||
        answer == item.task.successValue;
    final performedOn =
        isPositive
            ? await selectPerformedOnForPastEntry(sheetContext, day)
            : null;
    if (isPositive && performedOn == null) return;
    await widget.tasks.writeCalendarOccurrence(
      expectedTask: item.currentTask,
      expectedEntry: item.entry,
      date: day,
      answer: answer,
      numberValue: value?.numberValue,
      durationSeconds: value?.durationSeconds,
      timeMinutes: value?.timeMinutes,
      dayOffset: value?.dayOffset ?? 0,
      performedOn: performedOn,
    );
    if (!mounted || !sheetContext.mounted) return;
    beforeClose?.call();
    Navigator.pop(sheetContext);
    if (_listOpen) Navigator.pop(context);
    _reload();
  }

  Future<void> _submitWithMessage(
    CalendarOccurrence item,
    BuildContext sheetContext, {
    bool? answer,
  }) async {
    try {
      await _submitOccurrence(item, sheetContext, answer: answer);
    } catch (error) {
      if (sheetContext.mounted) {
        ScaffoldMessenger.of(sheetContext).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _deleteSingle(
    CalendarOccurrence item,
    BuildContext sheetContext,
  ) async {
    try {
      final preview = await widget.tasks.previewTaskDeletion(item.task.id);
      if (!sheetContext.mounted) return;
      final bundles =
          preview.affectedBundleNames.isEmpty
              ? ''
              : '\nBetroffene Bündel: ${preview.affectedBundleNames.join(', ')}.';
      final confirmed = await showDialog<bool>(
        context: sheetContext,
        builder:
            (context) => AlertDialog(
              title: const Text('Aufgabe in Papierkorb?'),
              content: Text(
                '„${item.task.name}“ verschwindet mit ihrer Historie aus den '
                'regulären Ansichten. Wiederherstellung ist bis '
                '${calendarDate(preview.purgeAt)} möglich.$bundles',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Abbrechen'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('In Papierkorb verschieben'),
                ),
              ],
            ),
      );
      if (confirmed != true) return;
      await widget.tasks.moveCalendarSingleToTrash(
        expectedTask: item.currentTask,
        expectedEntry: item.entry!,
        preview: preview,
      );
      if (!mounted || !sheetContext.mounted) return;
      Navigator.pop(sheetContext);
      if (_listOpen) Navigator.pop(context);
      _reload();
    } catch (error) {
      if (sheetContext.mounted) {
        ScaffoldMessenger.of(sheetContext).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
      }
    }
  }

  void _details(CalendarOccurrence item) {
    final dirty = ValueNotifier<bool>(false);
    final inputFuture =
        item.day == null
            ? null
            : widget.tasks.taskForDateIncludingPause(
              taskId: item.task.id,
              date: item.day!,
            );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder:
          (context) => ValueListenableBuilder<bool>(
            valueListenable: dirty,
            builder:
                (context, isDirty, child) => PopScope<void>(
                  canPop: !isDirty,
                  onPopInvokedWithResult: (didPop, _) async {
                    if (didPop || !isDirty) return;
                    final discard = await showDialog<bool>(
                      context: context,
                      builder:
                          (dialogContext) => AlertDialog(
                            title: const Text('Eingabe verwerfen?'),
                            content: const Text(
                              'Die ungespeicherte Eingabe geht verloren.',
                            ),
                            actions: [
                              TextButton(
                                onPressed:
                                    () => Navigator.pop(dialogContext, false),
                                child: const Text('Weiter bearbeiten'),
                              ),
                              FilledButton(
                                onPressed:
                                    () => Navigator.pop(dialogContext, true),
                                child: const Text('Verwerfen'),
                              ),
                            ],
                          ),
                    );
                    if (discard == true && context.mounted) {
                      dirty.value = false;
                      Navigator.pop(context);
                    }
                  },
                  child: child!,
                ),
            child: SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.task.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      item.day == null ? 'Ohne Datum' : calendarDate(item.day!),
                    ),
                    if (item.task.beschreibung.trim().isNotEmpty)
                      TaskDescriptionText(item.task.beschreibung),
                    Text(
                      item.project == null
                          ? 'Ohne Projekt'
                          : 'Projekt: ${item.project!.name}',
                    ),
                    Text(
                      item.isVirtual
                          ? 'Vorschau – kein gespeicherter Eintrag'
                          : 'Status: ${calendarStatusLabel(item.entry!.status)}',
                    ),
                    if (item.entry?.note.isNotEmpty == true)
                      Text(item.entry!.note),
                    Text(
                      item.planning.startMinute == null
                          ? 'Ohne Uhrzeit'
                          : 'Start: ${calendarTime(item.planning.startMinute!)}',
                    ),
                    if (item.planning.durationMinutes != null)
                      Text(
                        'Geplante Dauer: ${item.planning.durationMinutes} Minuten',
                      ),
                    if (item.bundleName != null)
                      Text(
                        'Bündel: ${item.bundleName} (Quelle, kein zusätzliches Ergebnis)',
                      ),
                    if (item.warning != null) Text(item.warning!),
                    if (item.day != null &&
                        item.day!.isBefore(
                          calendarDay(repository.clock.now()),
                        ) &&
                        item.entry?.status == 'pending')
                      Text(
                        'Überfällig · Missed Policy: ${item.task.missedPolicy}',
                      ),
                    if (item.lockReason != null) Text(item.lockReason!),
                    if (item.day != null &&
                        !item.day!.isAfter(
                          calendarDay(repository.clock.now()),
                        ) &&
                        (item.entry == null || item.entry!.status == 'pending'))
                      FutureBuilder(
                        future: inputFuture,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return const Text(
                              'Eingabe konnte nicht geladen werden.',
                            );
                          }
                          if (snapshot.connectionState ==
                                  ConnectionState.done &&
                              snapshot.data == null) {
                            return const Text(
                              'Der Eintrag hat sich geändert. Bitte erneut öffnen.',
                            );
                          }
                          if (!snapshot.hasData) {
                            return const CircularProgressIndicator();
                          }
                          if (item.task.erfassungsmodus ==
                              TaskCaptureMode.value) {
                            return ValueTaskInput(
                              task: snapshot.data!,
                              scheduledDate: item.day!,
                              onEdited: () => dirty.value = true,
                              onSave:
                                  (value) => _submitOccurrence(
                                    item,
                                    context,
                                    value: value,
                                    beforeClose: () => dirty.value = false,
                                  ),
                            );
                          }
                          if (item.task.erfassungsmodus ==
                              TaskCaptureMode.threeState) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (item.task.questionText.isNotEmpty)
                                  Text(item.task.questionText),
                                Wrap(
                                  children: [
                                    TextButton(
                                      onPressed:
                                          () => _submitWithMessage(
                                            item,
                                            context,
                                            answer: true,
                                          ),
                                      child: const Text('Ja'),
                                    ),
                                    TextButton(
                                      onPressed:
                                          () => _submitWithMessage(
                                            item,
                                            context,
                                            answer: false,
                                          ),
                                      child: const Text('Nein'),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }
                          return FilledButton.icon(
                            onPressed: () => _submitWithMessage(item, context),
                            icon: const Icon(Icons.check),
                            label: const Text('Erledigen'),
                          );
                        },
                      )
                    else
                      const Text(
                        'Dieser Eintrag kann hier nicht beantwortet werden.',
                      ),
                    if (item.canMove)
                      TextButton.icon(
                        icon: const Icon(Icons.edit_calendar),
                        label: const Text('Termin ändern'),
                        onPressed: () {
                          if (dirty.value) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Bitte die Eingabe zuerst speichern oder verwerfen.',
                                ),
                              ),
                            );
                            return;
                          }
                          Navigator.pop(context);
                          _editDate(item);
                        },
                      ),
                    TextButton(
                      onPressed: () {
                        if (dirty.value) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Bitte die Eingabe zuerst speichern oder verwerfen.',
                              ),
                            ),
                          );
                          return;
                        }
                        Navigator.pop(context);
                        Navigator.of(this.context).push(
                          MaterialPageRoute<void>(
                            builder:
                                (_) => TaskEditScreen(
                                  task: item.currentTask,
                                  repository: widget.tasks,
                                  projectRepository: widget.projects,
                                ),
                          ),
                        );
                      },
                      child: Text(
                        item.currentTask.recurrence == 'none'
                            ? 'Aufgabe bearbeiten'
                            : 'Serie bearbeiten',
                      ),
                    ),
                    if (item.currentTask.recurrence == 'none' &&
                        item.entry?.status == 'pending')
                      TextButton.icon(
                        onPressed: () {
                          if (dirty.value) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Bitte die Eingabe zuerst speichern oder verwerfen.',
                                ),
                              ),
                            );
                            return;
                          }
                          _deleteSingle(item, context);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Löschen'),
                      )
                    else if (item.currentTask.recurrence != 'none')
                      const Text(
                        'Einzelne Serientermine lassen sich hier nicht löschen. Die Serie kannst du in der Aufgabenverwaltung bearbeiten.',
                      ),
                    TextButton(
                      onPressed: () async {
                        if (dirty.value) {
                          final discard = await showDialog<bool>(
                            context: context,
                            builder:
                                (dialogContext) => AlertDialog(
                                  title: const Text('Eingabe verwerfen?'),
                                  content: const Text(
                                    'Die ungespeicherte Eingabe geht verloren.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed:
                                          () => Navigator.pop(
                                            dialogContext,
                                            false,
                                          ),
                                      child: const Text('Weiter bearbeiten'),
                                    ),
                                    FilledButton(
                                      onPressed:
                                          () => Navigator.pop(
                                            dialogContext,
                                            true,
                                          ),
                                      child: const Text('Verwerfen'),
                                    ),
                                  ],
                                ),
                          );
                          if (discard != true || !context.mounted) return;
                          dirty.value = false;
                        }
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Schließen'),
                    ),
                  ],
                ),
              ),
            ),
          ),
    ).whenComplete(dirty.dispose);
  }

  Widget _tile(CalendarOccurrence item) => ListTile(
    leading: Icon(item.canMove ? Icons.lock_open : Icons.lock_outline),
    title: Text(item.task.name),
    subtitle: Text(
      [
        if (item.day != null) calendarDate(item.day!),
        item.visibleStart == null
            ? 'Ohne Uhrzeit'
            : calendarTime(item.visibleStart!),
        if (item.planning.durationMinutes != null)
          '${item.planning.durationMinutes} Min.',
        calendarStatusLabel(item.entry?.status),
      ].join(' · '),
    ),
    onTap: () => _details(item),
  );
  void _list(String title, List<CalendarOccurrence> items) {
    _listOpen = true;
    showModalBottomSheet<void>(
      context: context,
      builder:
          (_) => SafeArea(
            child: Column(
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                Expanded(child: ListView(children: items.map(_tile).toList())),
              ],
            ),
          ),
    ).whenComplete(() => _listOpen = false);
  }

  Widget _month(CalendarRange range) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            for (final weekday in const [
              'Mo',
              'Di',
              'Mi',
              'Do',
              'Fr',
              'Sa',
              'So',
            ])
              Expanded(
                child: Text(
                  weekday,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.event_note, size: 12),
            Text(' Termine · ', style: Theme.of(context).textTheme.labelSmall),
            const Icon(Icons.check, size: 12),
            Text(': erledigt', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.all(4),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: .72,
          ),
          itemCount: 42,
          itemBuilder: (context, index) {
            final day = calendarAddDays(start, index);
            final items = range.onDay(day);
            final plus = range.unknown.where((u) => u.earliest == day).length;
            final closed =
                items
                    .where(
                      (e) => e.entry != null && e.entry!.status != 'pending',
                    )
                    .length;
            void openDay() {
              selected = day;
              view = 'day';
              _settings();
            }

            return Semantics(
              excludeSemantics: true,
              label:
                  '${calendarDate(day)}, ${items.length} Termine, '
                  '$closed erledigt${plus > 0 ? ', $plus frühestens' : ''}',
              button: true,
              selected: day == selected,
              onTap: openDay,
              child: InkWell(
                onTap: openDay,
                child: Card(
                  color:
                      day == selected
                          ? Theme.of(context).colorScheme.secondaryContainer
                          : null,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Column(
                      children: [
                        Text('${day.day}'),
                        if (items.isNotEmpty)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.event_note, size: 11),
                              Text(
                                '${items.length}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        if (closed > 0)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check, size: 11),
                              Text(
                                '$closed',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        if (plus > 0)
                          Text('+$plus?', style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children:
                ['day', 'week', 'month', 'agenda']
                    .map(
                      (key) => ChoiceChip(
                        label: Text(
                          const {
                            'day': 'Tag',
                            'week': 'Woche',
                            'month': 'Monat',
                            'agenda': 'Liste',
                          }[key]!,
                        ),
                        selected: view == key,
                        onSelected: (_) {
                          view = key;
                          _settings();
                        },
                      ),
                    )
                    .toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilterChip(
                label: const Text('Aufgaben'),
                selected: filter.tasks,
                onSelected: (v) {
                  filter = CalendarFilter(
                    tasks: v,
                    habits: filter.habits,
                    trackers: filter.trackers,
                  );
                  _settings();
                },
              ),
              FilterChip(
                label: const Text('Habits'),
                selected: filter.habits,
                onSelected: (v) {
                  filter = CalendarFilter(
                    tasks: filter.tasks,
                    habits: v,
                    trackers: filter.trackers,
                  );
                  _settings();
                },
              ),
              FilterChip(
                label: const Text('Tracker'),
                selected: filter.trackers,
                onSelected: (v) {
                  filter = CalendarFilter(
                    tasks: filter.tasks,
                    habits: filter.habits,
                    trackers: v,
                  );
                  _settings();
                },
              ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Vorheriger Zeitraum',
              onPressed: () => _step(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                calendarDate(selected),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () {
                selected = calendarDay(repository.clock.now());
                _reload();
              },
              child: const Text('Heute'),
            ),
            if (SharingScope.maybeOf(context) != null)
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
                              heightFactor: 0.75,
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
              tooltip: 'Nächster Zeitraum',
              onPressed: () => _step(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Expanded(
          child: StreamBuilder<CalendarRange>(
            key: ObjectKey(stream),
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Kalender konnte nicht geladen werden: ${snapshot.error}',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final range = snapshot.data!;
              if (!filter.tasks && !filter.habits && !filter.trackers) {
                return const Center(
                  child: Text('Alle Filter sind ausgeschaltet.'),
                );
              }
              return Column(
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        onPressed: () => _list('Überfällig', range.overdue),
                        child: Text('Überfällig: ${range.overdue.length}'),
                      ),
                      TextButton(
                        onPressed: () => _list('Ohne Datum', range.undated),
                        child: Text('Ohne Datum: ${range.undated.length}'),
                      ),
                      TextButton(
                        onPressed:
                            () => showModalBottomSheet<void>(
                              context: context,
                              builder:
                                  (_) => SafeArea(
                                    child: ListView(
                                      children: [
                                        const ListTile(
                                          title: Text(
                                            'Nächster Folgetermin unbestimmt',
                                          ),
                                        ),
                                        ...range.unknown.map(
                                          (u) => ListTile(
                                            title: Text(u.task.name),
                                            subtitle: Text(
                                              u.earliest == null
                                                  ? 'Abhängig vom Abschluss; noch kein Datum bestimmbar.'
                                                  : 'Frühestens ${calendarDate(u.earliest!)} (+1, kein fester Termin)',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                            ),
                        child: Text('Unbestimmt: ${range.unknown.length}'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: switch (view) {
                      'month' => _month(range),
                      'agenda' =>
                        range.occurrences.isEmpty
                            ? const Center(
                              child: Text('Keine Termine in diesen 30 Tagen.'),
                            )
                            : ListView(
                              children: range.occurrences.map(_tile).toList(),
                            ),
                      _ => CalendarTimeline(
                        start: start,
                        days: days,
                        range: range,
                        onDetails: _details,
                        onChange: _change,
                      ),
                    },
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
    return widget.embedded
        ? content
        : Scaffold(
          appBar: AppBar(title: const Text('Kalender')),
          body: content,
        );
  }
}

class _SharedCalendarDay extends StatefulWidget {
  const _SharedCalendarDay({required this.date, required this.filter});
  final DateTime date;
  final CalendarFilter filter;

  @override
  State<_SharedCalendarDay> createState() => _SharedCalendarDayState();
}

class _SharedCalendarDayState extends State<_SharedCalendarDay> {
  String? _owner;
  String? _project;
  @override
  Widget build(BuildContext context) => SharedDayBuilder(
    date: widget.date,
    builder: (context, day) {
      final entries = day.items.where((item) {
        if (item['mode'] == 'value' &&
            item['task']?['value_commitment'] == 'pure_tracking') {
          return widget.filter.trackers;
        }
        if (item['kind'] == 'bundle') {
          return widget.filter.trackers || widget.filter.habits;
        }
        return item['taskType'] == 'habit'
            ? widget.filter.habits
            : widget.filter.tasks;
      });
      final people = {
        for (final item in entries)
          item['owner'] as String: item['person'] as String,
      };
      final projects = {
        for (final item in entries)
          if (item['project'] != null)
            SharedDay.projectKey(item): item['projectName'] as String,
      };
      final owner = people.containsKey(_owner) ? _owner : null;
      final project = projects.containsKey(_project) ? _project : null;
      final visible = entries.where(
        (item) =>
            (owner == null || item['owner'] == owner) &&
            (project == null || SharedDay.projectKey(item) == project),
      );
      Widget filter(
        String label,
        String? selected,
        Map<String, String> values,
        ValueChanged<String?> edit,
      ) => DropdownButton<String>(
        value: selected ?? '',
        isExpanded: true,
        items: [
          DropdownMenuItem(value: '', child: Text(label)),
          for (final e in values.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => edit(v == '' ? null : v)),
      );
      return Column(
        children: [
          if (day.notice != null) day.notice!,
          if (people.length > 1)
            filter('Alle Personen', owner, people, (v) => _owner = v),
          if (projects.isNotEmpty)
            filter('Alle Projekte', project, projects, (v) => _project = v),
          if (visible.isEmpty && day.notice == null)
            const Text('Keine gemeinsamen Einträge für diese Auswahl.'),
          for (final item in visible) day.task(item),
        ],
      );
    },
  );
}
