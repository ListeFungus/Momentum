import '../../aufgaben/presentation/widgets/next_occurrence_sheet.dart';
import '../../aufgaben/data/flexible_series.dart';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:momentum/core/settings/day_budget.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_description_text.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/presentation/task_edit_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_entry_dialogs.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import '../data/calendar_clock.dart';
import '../data/calendar_planning.dart';
import '../data/calendar_projection.dart';
import '../data/calendar_repository.dart';
import '../data/device_calendar.dart';
import 'device_calendar_picker.dart';
import 'package:momentum/features/auszeiten/presentation/auszeiten.dart';
import 'calendar_planning_field.dart';
import 'calendar_status_label.dart';
import 'calendar_timeline.dart';

import 'package:path_provider/path_provider.dart';
import 'package:momentum/core/database/app_database.dart' show Project;
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import 'calendar_time_controls.dart';
part 'calendar_views.dart';
part 'calendar_plan_sheet.dart';

String _message(Object e) => e
    .toString()
    .replaceFirst('Bad state: ', '')
    .replaceFirst('Invalid argument(s): ', '');
const _months = [
  'Januar',
  'Februar',
  'März',
  'April',
  'Mai',
  'Juni',
  'Juli',
  'August',
  'September',
  'Oktober',
  'November',
  'Dezember',
];
const _weekdays = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];
const _views = {
  'day': 'Tag',
  'three': '3 Tage',
  'week': 'Woche',
  'month': 'Monat',
  'agenda': 'Liste',
};

// A device-local zoom for the existing week setting keeps the backup and
// synchronization format compatible with older clients.
Future<File> _zoomFile() async =>
    File('${(await getApplicationSupportDirectory()).path}/calendar_zoom.txt');
Future<bool> _threeDays() async {
  try {
    return await (await _zoomFile()).readAsString() == 'three';
  } catch (_) {
    return false;
  }
}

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

class _CalendarScreenState extends State<CalendarScreen>
    with WidgetsBindingObserver {
  late final _device = DeviceCalendar(widget.tasks.preferences);
  List<DeviceCalendarEvent> _external = [];
  int _loadVersion = 0, _sourceCount = 0;
  DeviceCalendarProblem? _deviceProblem;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && stream != null) _loadDevice();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime get _from =>
      view == 'day' ? calendarAddDays(selected, 1 - selected.weekday) : start;
  DateTime get _to =>
      view == 'day'
          ? calendarAddDays(selected, 7 - selected.weekday)
          : calendarAddDays(start, days - 1);

  Future<void> _loadDevice() async {
    final request = ++_loadVersion;
    final from = _from, to = _to;
    var events = <DeviceCalendarEvent>[];
    var count = 0;
    DeviceCalendarProblem? problem;
    try {
      count = (await _device.selected).length;
      if (count > 0) events = await _device.load(from, to);
    } on DeviceCalendarProblem catch (error) {
      problem = error;
    } catch (_) {
      problem = const DeviceCalendarProblem('Gerätekalender nicht verfügbar.');
    }
    if (mounted && request == _loadVersion) {
      setState(() {
        _external = events;
        _sourceCount = count;
        _deviceProblem = problem;
      });
    }
  }

  Future<void> _devices() async {
    await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => DeviceCalendarPicker(_device),
    );
    if (mounted) await _loadDevice();
  }

  Future<void> _openDevice(DeviceCalendarEvent event) async {
    try {
      await _device.open(event);
    } on DeviceCalendarProblem catch (error) {
      _notify(error.message);
      if (mounted) await _loadDevice();
    }
  }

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
    'three' => 3,
    'month' => 42,
    'agenda' => 30,
    _ => 1,
  };
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
      view = saved.view == 'week' && await _threeDays() ? 'three' : saved.view;
      if (!mounted) return;
    }
    _reload();
  }

  void _reload() {
    setState(() {
      _external = [];
      stream = repository.watchRange(_from, _to, filter);
    });
    _loadDevice();
  }

  Future<void> _settings() async {
    _reload();
    try {
      final mode = view;
      await repository.saveSettings(filter, mode == 'three' ? 'week' : mode);
      if (mode == 'three' || mode == 'week') {
        try {
          await (await _zoomFile()).writeAsString(mode);
        } on MissingPluginException {
          /* No device storage in widget tests. */
        }
      }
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
    _focusId = null;
    selected =
        view == 'month'
            ? DateTime(selected.year, selected.month + direction, 1)
            : calendarAddDays(selected, direction * days);
    _reload();
  }

  String? _focusId;
  bool _saving = false;
  DateTime get today => calendarDay(repository.clock.now());
  void _go(DateTime d, {String? mode}) {
    selected = calendarDay(d);
    _focusId = null;
    if (mode != null && view != mode) {
      view = mode;
      _settings();
    } else {
      _reload();
    }
  }

  void _pick(CalendarOccurrence item) {
    if (item.visibleStart == null ||
        !item.canMove ||
        item.day!.isBefore(today) ||
        item.task.id == _focusId) {
      _details(item);
    } else {
      setState(() => _focusId = item.task.id);
    }
  }

  void _notify(String message, [Future<void> Function()? undo]) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
            12,
            0,
            12,
            MediaQuery.sizeOf(context).height > 600 ? 150 : 12,
          ),
          content: Text(message),
          action:
              undo == null
                  ? null
                  : SnackBarAction(
                    label: 'Rückgängig',
                    onPressed: () async {
                      if (!mounted) return;
                      try {
                        await undo();
                      } catch (e) {
                        _notify(_message(e));
                      }
                    },
                  ),
        ),
      );
  }

  Future<void> _change(
    CalendarOccurrence item,
    DateTime day,
    CalendarPlanning planning,
  ) async {
    if (_saving) return;
    _saving = true;
    try {
      Future<void> Function()? undo;
      final original = item.day;
      await widget.tasks.calendarCommands.change(
        expectedTask: item.currentTask,
        expectedEntry: item.entry,
        day: day,
        planning: planning,
        onSaved: (task, entry) {
          if (original == null ||
              original.isBefore(today) ||
              item.entry == null) {
            return;
          }
          undo = () async {
            await widget.tasks.calendarCommands.change(
              expectedTask: task,
              expectedEntry: entry,
              day: original,
              planning: item.planning,
            );
            if (mounted && !_inView(original)) _go(original);
          };
        },
      );
      if (!mounted) return;
      final conflict = hasConflict(
        _lastRange?.occurrences ?? [],
        day,
        planning,
        item.task.id,
      );
      _focusId = planning.startMinute == null ? null : item.task.id;
      if (!_inView(day)) {
        selected = day;
        _reload();
      } else {
        setState(() {});
      }
      _notify(
        [
          if (original != day) 'Fällig am ${calendarDate(day)}',
          timeSpan(planning),
          if (conflict) 'Überschneidung',
        ].join(' · '),
        undo,
      );
    } catch (e) {
      _notify(_message(e));
    } finally {
      _saving = false;
    }
  }

  bool _inView(DateTime d) =>
      view == 'month'
          ? d == selected
          : !d.isBefore(start) && d.isBefore(calendarAddDays(start, days));
  CalendarRange? _lastRange;
  Future<void> _editDate(CalendarOccurrence item) =>
      _plan(item.day ?? selected, item.planning, item: item);
  Future<void> _plan(
    DateTime date,
    CalendarPlanning planning, {
    CalendarOccurrence? item,
  }) async {
    if (item != null && !item.canMove) return;
    final result = await showModalBottomSheet<_PlanResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder:
          (_) => _PlanSheet(
            day: date.isBefore(today) ? today : date,
            initial: planning,
            item: item,
            repository: repository,
            projects: widget.projects,
          ),
    );
    if (!mounted || result == null) return;
    if (item != null) {
      await _change(item, result.day, result.plan);
      return;
    }
    try {
      late Future<void> Function() undo;
      late String id;
      final tasks = widget.tasks;
      await tasks.createTask(
        name: result.name,
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: result.projectId,
        taskType: 'task',
        recurrence: 'none',
        dueDate: result.day,
        plannedStartMinute: result.plan.startMinute,
        plannedDurationMinutes: result.plan.durationMinutes,
        onInitialEntry: (task, entry) {
          id = task.id;
          undo = () async {
            final preview = await tasks.previewTaskDeletion(task.id);
            if (preview.affectedBundleNames.isNotEmpty) {
              throw StateError('Die Aufgabe ist jetzt Teil eines Bündels.');
            }
            await tasks.moveCalendarSingleToTrash(
              expectedTask: task,
              expectedEntry: entry,
              preview: preview,
            );
          };
        },
      );
      if (!mounted) return;
      if (!_inView(result.day)) {
        selected = result.day;
        _reload();
      }
      setState(() => _focusId = id);
      _notify(
        filter.tasks
            ? 'Aufgabe erstellt'
            : 'Aufgabe erstellt · Aufgaben sind ausgeblendet',
        undo,
      );
    } catch (e) {
      _notify(_message(e));
    }
  }

  void _create(DateTime date, [int? minute, int? duration]) {
    final t = minute ?? 600;
    _plan(
      date,
      CalendarPlanning(
        startMinute: t,
        durationMinutes: math.min(duration ?? 60, 1440 - t),
      ),
    );
  }

  Future<void> _submitOccurrence(
    CalendarOccurrence item,
    BuildContext sheetContext,
    TaskForDate input, {
    bool? answer,
    TaskValueInput? value,
    VoidCallback? beforeClose,
  }) async {
    var day = item.day!;
    var entry = item.entry;
    DateTime? performedOn;
    if (day.isBefore(widget.tasks.today)) {
      final choice = await confirmTaskAnswer(
        sheetContext,
        widget.tasks,
        input,
        day,
        answer: value == null ? answer ?? true : null,
        value: value,
      );
      if (choice == null || !sheetContext.mounted) {
        if (value != null) {
          throw StateError(
            'Speichern abgebrochen. Die Eingabe bleibt erhalten.',
          );
        }
        return;
      }
      if (day != choice.day) {
        day = choice.day;
        entry = choice.target.entry;
      }
      performedOn = choice.performedOn;
    }
    NextOccurrence? next;
    if (input.task.recurrence == 'choose_next' &&
        answer != false &&
        entry?.status != 'success') {
      next = await chooseNextOccurrence(sheetContext, performedOn ?? day);
      if (next == null || !sheetContext.mounted) return;
    }
    await widget.tasks.writeCalendarOccurrence(
      next: next,
      expectedTask: item.currentTask,
      expectedEntry: entry,
      date: day,
      answer: answer,
      numberValue: value?.numberValue,
      durationSeconds: value?.durationSeconds,
      timeMinutes: value?.timeMinutes,
      dayOffset: value?.dayOffset ?? 0,
      performedOn: performedOn,
    );
    if (day != item.day) value?.savedOnAnotherDay();
    if (!mounted || !sheetContext.mounted) return;
    beforeClose?.call();
    Navigator.pop(sheetContext);
    if (_listOpen) Navigator.pop(context);
    _reload();
  }

  Future<void> _submitWithMessage(
    CalendarOccurrence item,
    BuildContext sheetContext,
    TaskForDate input, {
    bool? answer,
  }) async {
    try {
      await _submitOccurrence(item, sheetContext, input, answer: answer);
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
    if (item.deviceEvent case final event?) {
      _openDevice(event);
      return;
    }
    final dirty = ValueNotifier<bool>(false);
    final today = calendarDay(repository.clock.now());
    final past = item.day?.isBefore(today) == true;
    final canAnswer =
        item.day != null &&
        !item.day!.isAfter(today) &&
        (past
            ? item.entry != null ||
                item.task.valueCommitment == TaskValueCommitment.pureTracking
            : item.entry == null ||
                item.entry!.status == TaskEntryStatus.pending);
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
                    if (canAnswer)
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
                                    snapshot.data!,
                                    value: value,
                                    beforeClose: () => dirty.value = false,
                                  ),
                            );
                          }
                          if (item.task.erfassungsmodus ==
                                  TaskCaptureMode.threeState ||
                              past &&
                                  TaskCaptureMode.usesYesNo(
                                    item.task.erfassungsmodus,
                                    item.task.taskType,
                                  )) {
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
                                            snapshot.data!,
                                            answer: true,
                                          ),
                                      child: const Text('Ja'),
                                    ),
                                    TextButton(
                                      onPressed:
                                          () => _submitWithMessage(
                                            item,
                                            context,
                                            snapshot.data!,
                                            answer: false,
                                          ),
                                      child: const Text('Nein'),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }
                          if (past &&
                              item.entry?.status == TaskEntryStatus.success) {
                            return OutlinedButton.icon(
                              onPressed:
                                  () => _submitWithMessage(
                                    item,
                                    context,
                                    snapshot.data!,
                                    answer: false,
                                  ),
                              icon: const Icon(Icons.undo),
                              label: const Text('Als nicht erledigt markieren'),
                            );
                          }
                          return FilledButton.icon(
                            onPressed:
                                () => _submitWithMessage(
                                  item,
                                  context,
                                  snapshot.data!,
                                ),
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
                                  entryId: item.entry?.id,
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
    leading:
        item.deviceEvent != null
            ? Icon(Icons.calendar_today_outlined, color: eventColor(item))
            : Icon(item.canMove ? Icons.lock_open : Icons.lock_outline),
    title: Text(item.title),
    subtitle: Text(
      [
        if (item.day != null) calendarDate(item.day!),
        item.deviceEvent?.allDay == true
            ? 'Ganztägig'
            : item.visibleStart == null
            ? 'Ohne Uhrzeit'
            : calendarTime(item.visibleStart!),
        if (item.planning.durationMinutes != null)
          '${item.planning.durationMinutes} Min.',
        item.deviceEvent?.calendar ?? calendarStatusLabel(item.entry?.status),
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

  @override
  Widget build(BuildContext context) {
    final palette = MinimalChecklistColors.of(context);
    final content = Material(
      color: palette.open,
      child: StreamBuilder<CalendarRange>(
        stream: stream,
        builder: (context, snapshot) {
          final range =
              snapshot.connectionState == ConnectionState.waiting
                  ? null
                  : snapshot.data?.withDeviceEvents(_external, _from, _to);
          _lastRange = range;
          final focused =
              range?.occurrences
                  .where(
                    (e) =>
                        e.taskId == _focusId &&
                        _inView(e.day!) &&
                        e.visibleStart != null &&
                        e.canMove &&
                        !e.day!.isBefore(today),
                  )
                  .firstOrNull;
          return Column(
            children: [
              _header(range),
              if (range?.timeOff.label(selected) case final label?)
                TextButton.icon(
                  onPressed:
                      () => showTimeOff(
                        context,
                        repository.database,
                        day: selected,
                      ),
                  icon: const Icon(Icons.pause_circle_outline),
                  label: Text(
                    '$label · ${calendarDate(selected)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (_deviceProblem != null)
                TextButton.icon(
                  onPressed: _devices,
                  icon: const Icon(Icons.event_busy),
                  label: const Text('Gerätekalender prüfen'),
                ),
              if (range != null && filter.tasks && !selected.isBefore(today))
                DayBudgetNotice(
                  preferences: widget.tasks.preferences,
                  durations: range
                      .onDay(selected)
                      .where(
                        (e) =>
                            e.deviceEvent == null &&
                            e.task.taskType == 'task' &&
                            e.task.valueCommitment != 'pure_tracking',
                      )
                      .map((e) => e.planning.durationMinutes),
                ),
              Expanded(
                child:
                    snapshot.hasError
                        ? Center(
                          child: Text(
                            'Kalender konnte nicht geladen werden: ${snapshot.error}',
                          ),
                        )
                        : range == null
                        ? const Center(child: CircularProgressIndicator())
                        : !filter.tasks &&
                            !filter.habits &&
                            !filter.trackers &&
                            _sourceCount == 0
                        ? Center(
                          child: TextButton(
                            onPressed: () => _filterSheet(range),
                            child: const Text(
                              'Alle Filter sind ausgeschaltet.',
                            ),
                          ),
                        )
                        : switch (view) {
                          'month' || 'agenda' => _agenda(range, focused),
                          _ => CalendarTimeline(
                            key: ValueKey((view, start)),
                            start: start,
                            days: days,
                            range: range,
                            onDetails: _pick,
                            onChange: _change,
                            now: repository.clock.now,
                            focused: focused,
                            onCreate: _create,
                            onDay: (d) => _go(d, mode: 'day'),
                            onUntimed: (d, items) => _untimedList(d, items),
                          ),
                        },
              ),
              if (focused != null)
                CalendarTimeControls(
                  key: ValueKey(focused.task.id),
                  item: focused,
                  onEdit: () => _editDate(focused),
                  onClose: () => setState(() => _focusId = null),
                  onDetails: () => _details(focused),
                  onSave: (plan) => _change(focused, focused.day!, plan),
                  events: range!.occurrences,
                ),
            ],
          );
        },
      ),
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
