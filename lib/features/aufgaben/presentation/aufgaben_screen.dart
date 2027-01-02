import 'widgets/task_entry_dialogs.dart';
import '../../auszeiten/data/time_off.dart';
import '../../auszeiten/presentation/auszeiten.dart';
import 'package:flutter/material.dart';
import 'package:momentum/features/projekte/presentation/widgets/content_visibility_button.dart';
import 'package:momentum/core/settings/day_budget.dart';
import 'widgets/habit_insights.dart';
import 'dart:async';
import 'widgets/value_draft_scope.dart';
import '../data/task_value_draft.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/task_display_group_service.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';

import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_entry_correction_service.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_calculation.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/presentation/task_detail_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_edit_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_value_bundle_create_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_value_bundle_detail_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card_metric_selection_sheet.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_value_bundle_card.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

part 'widgets/task_display_groups.dart';

enum TaskView { today, habits, urgency, groups }

class AufgabenScreen extends StatefulWidget {
  const AufgabenScreen({
    required this.aufgabenRepository,
    required this.projectRepository,
    this.displaySession = 0,
    this.onViewChanged,
    this.onCalendar,
    super.key,
  });

  final AufgabenRepository aufgabenRepository;
  final ProjectRepository projectRepository;
  final int displaySession;
  final ValueChanged<TaskView>? onViewChanged;
  final VoidCallback? onCalendar;

  @override
  State<AufgabenScreen> createState() => _AufgabenScreenState();
}

class _AufgabenScreenState extends State<AufgabenScreen>
    with WidgetsBindingObserver {
  late DateTime _selectedDate;
  late DateTime _lastObservedToday;
  TaskView _selectedView = TaskView.today;
  Timer? _undoTimer;
  Timer? _dayChangeTimer;
  _UndoAction? _undoAction;
  late Stream<List<TaskDisplayGroupMember>> _membersStream;
  Stream<TaskListForDate>? _cachedTaskStream;
  TaskView? _cachedTaskView;
  DateTime? _cachedTaskDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastObservedToday = widget.aufgabenRepository.today;
    _selectedDate = _lastObservedToday;
    _membersStream =
        widget.aufgabenRepository.displayGroups.store.watchMembers();
    _dayChangeTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshForDayChange(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshForDayChange();
    }
  }

  void _refreshForDayChange() {
    if (!mounted) {
      return;
    }
    final today = widget.aufgabenRepository.today;
    if (today == _lastObservedToday) {
      return;
    }
    final followedToday = _selectedDate == _lastObservedToday;
    if (ValueDraftScope.maybeOf(context)?.drafts.isNotEmpty ?? false) return;
    setState(() {
      _lastObservedToday = today;
      if (followedToday || _selectedDate.isAfter(today)) {
        _selectedDate = today;
      }
    });
  }

  void _changeDate(int days) async {
    if (!await ValueDraftScope.confirm(context) || !mounted) return;
    final date = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day + days,
    );
    if (date.isAfter(widget.aufgabenRepository.today)) return;
    setState(() {
      _selectedDate = date;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _undoTimer?.cancel();
    _dayChangeTimer?.cancel();
    super.dispose();
  }

  void _showUndo(_UndoAction action) {
    if (!mounted) return;
    _undoTimer?.cancel();

    setState(() {
      _undoAction = action;
    });

    _undoTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) {
        return;
      }

      setState(() {
        _undoAction = null;
      });
    });
  }

  Future<void> _undoLastAction() async {
    final action = _undoAction;

    if (action == null) {
      return;
    }

    _undoTimer?.cancel();

    setState(() {
      _undoAction = null;
    });

    try {
      await action.undo();
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        TaskCorrectionException e => e.message,
        StateError e => e.message,
        _ =>
          'Die Änderung konnte nicht zurückgenommen werden. Bitte prüfe den Eintrag.',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Stream<TaskListForDate> get _taskStream {
    if (_cachedTaskStream != null &&
        _cachedTaskView == _selectedView &&
        _cachedTaskDate == _selectedDate) {
      return _cachedTaskStream!;
    }
    _cachedTaskView = _selectedView;
    _cachedTaskDate = _selectedDate;
    return _cachedTaskStream = switch (_selectedView) {
      TaskView.today => widget.aufgabenRepository.watchTaskListForDate(
        _selectedDate,
        taskType: TaskTypes.task,
      ),
      TaskView.habits => widget.aufgabenRepository.watchTaskListForDate(
        _selectedDate,
        taskType: TaskTypes.habit,
      ),
      TaskView.urgency => widget.aufgabenRepository
          .watchTasksByUrgency()
          .asyncMap(
            (tasks) async => TaskListForDate(
              tasks: tasks,
              valueBundles: const [],
              recentEntries: await widget.aufgabenRepository
                  .readRecentEntriesForTasks(
                    tasks.map((task) => task.task.id).toSet(),
                    _selectedDate,
                  ),
              recentInterruptions: await widget.aufgabenRepository
                  .readRecentInterruptionsForTasks(
                    tasks.map((task) => task.task.id).toSet(),
                    _selectedDate,
                  ),
            ),
          ),
      TaskView.groups => const Stream.empty(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_selectedView != TaskView.urgency) ...[
                    const SizedBox(height: 4),
                    _DateNavigation(
                      selectedDate: _selectedDate,
                      today: widget.aufgabenRepository.today,
                      onSelectDate: () async {
                        if (!await ValueDraftScope.confirm(context) ||
                            !context.mounted) {
                          return;
                        }
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(1),
                          lastDate: widget.aufgabenRepository.today,
                          helpText: 'Tag auswählen',
                          cancelText: 'Abbrechen',
                          confirmText: 'Auswählen',
                        );
                        if (selected != null && mounted) {
                          setState(() => _selectedDate = selected);
                        }
                      },
                      onPreviousDay: () => _changeDate(-1),
                      onNextDay:
                          _selectedDate.isBefore(
                                widget.aufgabenRepository.today,
                              )
                              ? () => _changeDate(1)
                              : null,
                    ),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (view, label) in const [
                          (TaskView.today, 'Heute'),
                          (TaskView.habits, 'Habits'),
                          (TaskView.groups, 'Gruppen'),
                          (TaskView.urgency, 'Priorität'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 20),
                            child: Material(
                              type: MaterialType.transparency,
                              clipBehavior: Clip.hardEdge,
                              child: InkWell(
                                splashFactory: NoSplash.splashFactory,
                                highlightColor: Colors.transparent,
                                onTap: () async {
                                  if (!await ValueDraftScope.confirm(context) ||
                                      !mounted) {
                                    return;
                                  }
                                  setState(() {
                                    if (_selectedView == TaskView.groups &&
                                        view != TaskView.groups) {
                                      // The tab removes both StreamBuilders. Their
                                      // single-subscription streams need fresh
                                      // instances when the list is mounted again.
                                      _membersStream =
                                          widget
                                              .aufgabenRepository
                                              .displayGroups
                                              .store
                                              .watchMembers();
                                      _cachedTaskStream = null;
                                    }
                                    _selectedView = view;
                                  });
                                  widget.onViewChanged?.call(view);
                                },
                                child: Container(
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color:
                                            _selectedView == view
                                                ? MinimalChecklistColors.of(
                                                  context,
                                                ).accent
                                                : Colors.transparent,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      color:
                                          _selectedView == view
                                              ? MinimalChecklistColors.of(
                                                context,
                                              ).text
                                              : MinimalChecklistColors.of(
                                                context,
                                              ).muted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child:
                  _selectedView == TaskView.groups
                      ? _DisplayGroups(
                        repository: widget.aufgabenRepository,
                        projectRepository: widget.projectRepository,
                        date: _selectedDate,
                        onUndo: _showUndo,
                      )
                      : StreamBuilder<List<TaskDisplayGroupMember>>(
                        stream: _membersStream,
                        builder:
                            (
                              context,
                              members,
                            ) => StreamBuilder<TaskListForDate>(
                              stream: _taskStream,
                              builder: (context, snapshot) {
                                if (snapshot.hasError) {
                                  return const _MessageState(
                                    message:
                                        'Die Aufgaben konnten nicht geladen werden.',
                                    isError: true,
                                  );
                                }

                                if (snapshot.connectionState ==
                                        ConnectionState.none ||
                                    snapshot.connectionState ==
                                        ConnectionState.waiting ||
                                    !snapshot.hasData) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }

                                final taskList = snapshot.data!;
                                if (!members.hasData) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                final groupedIds =
                                    members.data!.map((m) => m.taskId).toSet();
                                final tasks =
                                    taskList.tasks
                                        .where(
                                          (t) =>
                                              !groupedIds.contains(t.task.id),
                                        )
                                        .toList();

                                if (_selectedView == TaskView.urgency) {
                                  final visibleTasks =
                                      tasks
                                          .where((task) => !task.isAnswered)
                                          .toList();
                                  return CardDisplaySession(
                                    key: ValueKey(
                                      'urgency:$_selectedDate:${widget.displaySession}',
                                    ),
                                    cards: [
                                      for (final task in visibleTasks)
                                        DisplayCardIdentity.task(
                                          task.task.id,
                                          task.scheduledDate ??
                                              task.task.startDate,
                                        ),
                                    ],
                                    child: _UrgencyList(
                                      tasks: visibleTasks,
                                      recentEntries: taskList.recentEntries,
                                      recentInterruptions:
                                          taskList.recentInterruptions,
                                      repository: widget.aufgabenRepository,
                                      projectRepository:
                                          widget.projectRepository,
                                      onUndoAvailable: _showUndo,
                                    ),
                                  );
                                }

                                return _ProjectGroupedTaskList(
                                  key: ValueKey(
                                    '$_selectedView:$_selectedDate:${widget.displaySession}',
                                  ),
                                  tasks: tasks,
                                  budgetTasks: taskList.tasks,
                                  onCalendar: widget.onCalendar,
                                  recentEntries: taskList.recentEntries,
                                  recentInterruptions:
                                      taskList.recentInterruptions,
                                  valueBundles: taskList.valueBundles,
                                  selectedDate: _selectedDate,
                                  groupAnswered:
                                      _selectedView == TaskView.habits,
                                  repository: widget.aufgabenRepository,
                                  projectRepository: widget.projectRepository,
                                  onUndoAvailable: _showUndo,
                                  emptyMessage:
                                      _selectedView == TaskView.habits
                                          ? 'Für diesen Tag sind keine Habits vorhanden.'
                                          : 'Für diesen Tag sind keine Aufgaben vorhanden.',
                                  showTodayHint:
                                      _selectedView == TaskView.today &&
                                      _selectedDate ==
                                          widget.aufgabenRepository.today &&
                                      members.data!.isEmpty,
                                );
                              },
                            ),
                      ),
            ),
          ],
        ),
        Positioned(
          left: 24,
          bottom: 24,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child:
                _undoAction == null
                    ? const SizedBox.shrink()
                    : FilledButton.icon(
                      key: ValueKey(_undoAction),
                      onPressed: _undoLastAction,
                      icon: const Icon(Icons.undo),
                      label: const Text('Rückgängig'),
                    ),
          ),
        ),
      ],
    );
  }
}

class _UndoAction {
  const _UndoAction({required this.undo});

  final Future<void> Function() undo;
}

class _DateNavigation extends StatelessWidget {
  const _DateNavigation({
    required this.selectedDate,
    required this.today,
    required this.onPreviousDay,
    required this.onNextDay,
    required this.onSelectDate,
  });

  final DateTime selectedDate;
  final DateTime today;
  final VoidCallback onPreviousDay;
  final VoidCallback? onNextDay;
  final VoidCallback onSelectDate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: onPreviousDay,
          tooltip: 'Vorheriger Tag',
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: TextButton.icon(
            onPressed: onSelectDate,
            icon: const Icon(Icons.calendar_month_outlined, size: 18),
            label: Text(
              _formatDate(selectedDate, today),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        IconButton.filledTonal(
          onPressed: onNextDay,
          tooltip: 'Nächster Tag',
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

class _ProjectGroupedTaskList extends StatefulWidget {
  const _ProjectGroupedTaskList({
    required this.budgetTasks,
    this.onCalendar,
    super.key,
    required this.tasks,
    required this.recentEntries,
    required this.recentInterruptions,
    required this.valueBundles,
    required this.selectedDate,
    required this.groupAnswered,
    required this.repository,
    required this.projectRepository,
    required this.onUndoAvailable,
    required this.emptyMessage,
    this.showTodayHint = false,
  });

  final List<TaskForDate> tasks;
  final List<TaskForDate> budgetTasks;
  final VoidCallback? onCalendar;
  final Map<String, List<TaskEntry>> recentEntries;
  final Map<String, List<TaskPlanningInterruption>> recentInterruptions;
  final List<TaskValueBundleForDate> valueBundles;
  final DateTime selectedDate;
  final bool groupAnswered;
  final AufgabenRepository repository;
  final ProjectRepository projectRepository;
  final ValueChanged<_UndoAction> onUndoAvailable;
  final String emptyMessage;
  final bool showTodayHint;

  @override
  State<_ProjectGroupedTaskList> createState() =>
      _ProjectGroupedTaskListState();
}

class _ProjectGroupedTaskListState extends State<_ProjectGroupedTaskList> {
  String? _projectId;
  bool _withoutProject = false;
  bool _recordedExpanded = true;
  bool _offExpanded = false;
  late final _off = TimeOffIndex.watch(widget.repository.database);
  String _sharingView = 'Alle';
  String? _person;
  bool _include(bool shared) => switch (_sharingView) {
    'Privat' => !shared,
    'Gemeinsam' => shared,
    _ => true,
  };

  late final _choices = widget.projectRepository.watchProjectChoices();
  @override
  Widget build(BuildContext context) => SharedDayBuilder(
    date: widget.selectedDate,
    builder: (context, day) {
      final parents = {
        for (final task in widget.tasks) task.project?.categoryId,
        for (final bundle in widget.valueBundles) ...[
          bundle.project?.categoryId,
          bundle.firstTask.project?.categoryId,
          bundle.secondTask.project?.categoryId,
        ],
      }..remove(null);
      if (parents.isEmpty) return _buildDay(context, day, const []);
      return StreamBuilder<List<Project>>(
        stream: _choices,
        builder:
            (context, snapshot) => _buildDay(
              context,
              day,
              (snapshot.data ?? const <Project>[]).where(
                (p) => parents.contains(p.id),
              ),
            ),
      );
    },
  );
  Widget _buildDay(
    BuildContext context,
    SharedDay day,
    Iterable<Project> categories,
  ) => StreamBuilder<TimeOffIndex>(
    stream: _off,
    builder:
        (context, snapshot) => _dayWithBreaks(
          context,
          day,
          categories,
          snapshot.data ?? const TimeOffIndex([]),
        ),
  );
  Widget _dayWithBreaks(
    BuildContext context,
    SharedDay day,
    Iterable<Project> categories,
    TimeOffIndex off,
  ) {
    final palette = MinimalChecklistColors.of(context);
    final sharing = day.scope;
    final incoming = day.items.where((item) {
      if (item['kind'] == 'bundle') return !widget.groupAnswered;
      final task = day.projectTask(item);
      final type = widget.groupAnswered ? TaskTypes.habit : TaskTypes.task;
      if (task.task.taskType != type) return false;
      // The owner's scheduler resolves missed occurrences. Until that sync,
      // the same open entry remains actionable in the project and the feed.
      final entry = task.entry!;
      return DateUtils.isSameDay(entry.scheduledDate, widget.selectedDate) ||
          (entry.status == TaskEntryStatus.pending &&
              entry.scheduledDate.isBefore(widget.selectedDate));
    });
    final people = {
      for (final item in incoming)
        item['owner'] as String: item['person'] as String,
      for (final g in day.outgoing)
        g['recipient'] as String: (g['person'] as String? ?? 'Mitglied'),
    };
    final showPerson = people.length > 1 && _sharingView != 'Privat';
    final person = !showPerson || !people.containsKey(_person) ? null : _person;
    bool includeOwn(String subject, String? project, bool hidden) {
      if (hidden) return _include(false) && person == null;
      final recipients = day.recipients(subject, project);
      return _include(recipients.isNotEmpty) &&
          (person == null || recipients.any((g) => g['recipient'] == person));
    }

    final parentKeys = {
      for (final p in day.projects)
        if (p['categoryId'] != null)
          'shared:${p['owner']}:${p['objectId']}':
              'shared:${p['owner']}:${p['categoryId']}',
    };
    final sharedProjects = {
      for (final item in incoming)
        if (item['project'] != null)
          SharedDay.projectKey(item): item['projectName'] as String,
    };
    final relevantCategories =
        sharedProjects.keys
            .map((key) => parentKeys[key])
            .whereType<String>()
            .toSet();
    for (final p in day.projects) {
      final key = 'shared:${p['owner']}:${p['objectId']}';
      if (relevantCategories.contains(key)) {
        sharedProjects[key] = p['title'] as String;
      }
    }
    final projects =
        <String, Project>{
            for (final p in categories) p.id: p,
            for (final bundle in widget.valueBundles)
              if (bundle.project != null) bundle.project!.id: bundle.project!,
            for (final task in widget.tasks)
              if (task.project != null) task.project!.id: task.project!,
            for (final bundle in widget.valueBundles)
              if (bundle.firstTask.project != null)
                bundle.firstTask.project!.id: bundle.firstTask.project!,
            for (final bundle in widget.valueBundles)
              if (bundle.secondTask.project != null)
                bundle.secondTask.project!.id: bundle.secondTask.project!,
          }.values.toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    final selectedProjectId =
        projects.any((project) => project.id == _projectId) ||
                _sharingView != 'Privat' &&
                    sharedProjects.containsKey(_projectId)
            ? _projectId
            : null;
    final received =
        incoming
            .where(
              (item) =>
                  _include(true) &&
                  (person == null || item['owner'] == person) &&
                  (_withoutProject
                      ? item['project'] == null
                      : selectedProjectId == null ||
                          SharedDay.projectKey(item) == selectedProjectId ||
                          parentKeys[SharedDay.projectKey(item)] ==
                              selectedProjectId),
            )
            .toList();
    // Keep ownership outside the model so no received task is ever sent to
    // local repository actions, even if both accounts use the same task ID.
    final sources = {
      for (final item in received)
        if (item['kind'] != 'bundle') day.projectTask(item): item,
    };
    final sharedBundles =
        received.where((item) => item['kind'] == 'bundle').toList();
    String cardId(TaskForDate task) {
      final source = sources[task];
      return source == null
          ? task.task.id
          : 'shared:${source['owner']}:${task.task.id}';
    }

    bool paused(TaskForDate task) =>
        sources[task]?['isExcused'] == true ||
        off.excludes(
          cardId(task),
          task.entry?.scheduledDate ?? widget.selectedDate,
        );
    String? timing(TaskForDate task) {
      if (paused(task)) {
        final reason =
            sources[task]?['isExcused'] == true
                ? 'Gemeinsam ausgesetzt'
                : off.reason(cardId(task), widget.selectedDate) ?? 'Auszeit';
        final date = MaterialLocalizations.of(
          context,
        ).formatShortDate(widget.selectedDate);
        return task.isAnswered
            ? '$date gespeichert · ohne Wertung'
            : '$reason · ohne Wertung';
      }
      final label = _entryTimingLabel(task, widget.selectedDate);
      return label == 'Heute' ? null : label;
    }

    final filtered =
        widget.tasks
            .where(
              (task) => includeOwn(
                'task:${task.task.id}',
                task.project?.id,
                task.task.isPrivate || task.project?.isPrivate == true,
              ),
            )
            .where(
              (task) =>
                  _withoutProject
                      ? task.project == null
                      : selectedProjectId == null ||
                          task.project?.id == selectedProjectId ||
                          task.project?.categoryId == selectedProjectId,
            )
            .toList();
    if (sources.isNotEmpty) {
      filtered.addAll(sources.keys);
      filtered.sort(AufgabenRepository.compareDayTasks);
    }
    if (!widget.groupAnswered) TaskForDate.orderByStartTime(filtered);
    final excused =
        filtered
            .where(
              (t) =>
                  paused(t) &&
                  DateUtils.isSameDay(
                    t.entry?.scheduledDate ?? widget.selectedDate,
                    widget.selectedDate,
                  ),
            )
            .toList();
    filtered.removeWhere(paused);
    final filteredBundles =
        widget.valueBundles.where((bundle) {
          if (!includeOwn(
            'bundle:${bundle.bundle.id}',
            bundle.bundle.projectId,
            bundle.isPrivate,
          )) {
            return false;
          }
          final bundleProjects = [
            bundle.project,
            bundle.firstTask.project,
            bundle.secondTask.project,
          ];
          if (_withoutProject) {
            return bundleProjects.every((project) => project == null);
          }
          return selectedProjectId == null ||
              bundleProjects.any(
                (project) =>
                    project?.id == selectedProjectId ||
                    project?.categoryId == selectedProjectId,
              );
        }).toList();
    final openItems = filtered.where((task) => !task.isAnswered).toList();
    final open =
        widget.groupAnswered
            ? [
              ...openItems.where((task) => !_isPureTrackingTask(task)),
              ...openItems.where(_isPureTrackingTask),
            ]
            : openItems;
    final past = widget.selectedDate.isBefore(widget.repository.today);
    final missing = <TaskForDate>[];
    final recorded = <TaskForDate>[];
    for (final task in filtered.where((item) => item.isAnswered)) {
      final source = sources[task];
      final canCorrect = source == null || SharedDay.canAnswer(source);
      if (past && canCorrect && !_isActuallyCaptured(task)) {
        missing.add(task);
      } else {
        recorded.add(task);
      }
    }
    final openBundles =
        filteredBundles
            .where(
              (bundle) =>
                  bundle.status != TaskValueBundleDisplayStatus.complete,
            )
            .toList();
    final recordedBundles =
        filteredBundles
            .where(
              (bundle) =>
                  bundle.status == TaskValueBundleDisplayStatus.complete,
            )
            .toList();
    final captured =
        recorded
            .where(
              (task) =>
                  sources[task]?['captured'] as bool? ??
                  _isActuallyCaptured(task),
            )
            .length +
        recordedBundles.length;
    final total = filtered.length + filteredBundles.length;
    final hasOpen =
        open.isNotEmpty || openBundles.isNotEmpty || sharedBundles.isNotEmpty;
    final hasRecorded = recorded.isNotEmpty || recordedBundles.isNotEmpty;
    final showEmpty =
        !hasOpen && !hasRecorded && missing.isEmpty && excused.isEmpty;
    final showHistoryLegend =
        filtered.any((task) => task.task.recurrence != 'none') ||
        filteredBundles.isNotEmpty;

    List<Widget> section(
      String title,
      List<TaskForDate> items,
      Color background, {
      required List<Map<String, dynamic>> shared,
      bool collapsible = false,
      List<TaskValueBundleForDate> bundles = const [],
    }) {
      final onBreak = identical(items, excused);
      final isExpanded =
          !collapsible || (onBreak ? _offExpanded : _recordedExpanded);
      return [
        Container(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(12),
              bottom: isExpanded ? Radius.zero : const Radius.circular(12),
            ),
          ),
          child: InkWell(
            onTap:
                collapsible
                    ? () => setState(() {
                      if (onBreak) {
                        _offExpanded = !_offExpanded;
                      } else {
                        _recordedExpanded = !_recordedExpanded;
                      }
                    })
                    : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '$title · ${items.length + bundles.length + shared.length}',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  if (collapsible)
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: palette.muted,
                      size: 20,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (isExpanded)
          for (var index = 0; index < items.length; index++)
            Container(
              key: ValueKey(
                'row:${cardId(items[index])}:${items[index].entry?.scheduledDate ?? widget.selectedDate}',
              ),
              decoration: BoxDecoration(
                color: background,
                borderRadius:
                    index == items.length - 1 &&
                            bundles.isEmpty &&
                            shared.isEmpty
                        ? const BorderRadius.vertical(
                          bottom: Radius.circular(12),
                        )
                        : BorderRadius.zero,
              ),
              child: Column(
                children: [
                  if (index > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Divider(height: 1, color: palette.line),
                    ),
                  if (onBreak &&
                      off.excludes(cardId(items[index]), widget.selectedDate) &&
                      sources[items[index]]?['isExcused'] != true)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        icon: const Icon(Icons.play_circle_outline, size: 18),
                        label: const Text('Diesen Termin wieder werten'),
                        onPressed: () async {
                          await restoreTimeOffDay(
                            context,
                            widget.repository.database,
                            off,
                            cardId(items[index]),
                            widget.selectedDate,
                          );
                        },
                      ),
                    ),
                  if (sources[items[index]] case final source?)
                    day.task(
                      source,
                      projected: items[index],
                      metaLabel: timing(items[index]),
                    )
                  else
                    _TaskGroup(
                      title: '',
                      color: palette.outline,
                      completedTitle: '',
                      openTasks: [items[index]],
                      completedTasks: const [],
                      scheduledDateFor:
                          (task) =>
                              task.entry?.scheduledDate ?? widget.selectedDate,
                      metaLabelFor: timing,
                      avatar: day.avatar(
                        day.recipients(
                          'task:${items[index].task.id}',
                          items[index].project?.id,
                        ),
                        entry: items[index].entry?.id,
                      ),
                      repository: widget.repository,
                      projectRepository: widget.projectRepository,
                      onUndoAvailable: widget.onUndoAvailable,
                      compactList: true,
                      recentEntries: widget.recentEntries,
                      recentInterruptions: widget.recentInterruptions,
                      historyDate: widget.selectedDate,
                    ),
                ],
              ),
            ),
        if (isExpanded)
          for (var index = 0; index < bundles.length; index++)
            Container(
              key: ValueKey(
                'bundle-row:${bundles[index].bundle.id}:${widget.selectedDate}',
              ),
              decoration: BoxDecoration(
                color: background,
                borderRadius:
                    index == bundles.length - 1 && shared.isEmpty
                        ? const BorderRadius.vertical(
                          bottom: Radius.circular(12),
                        )
                        : BorderRadius.zero,
              ),
              child: Column(
                children: [
                  if (items.isNotEmpty || index > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Divider(height: 1, color: palette.line),
                    ),
                  _ValueBundleSection(
                    bundles: [bundles[index]],
                    avatar: day.avatar(
                      day.recipients(
                        'bundle:${bundles[index].bundle.id}',
                        bundles[index].bundle.projectId,
                      ),
                    ),
                    selectedDate: widget.selectedDate,
                    repository: widget.repository,
                  ),
                ],
              ),
            ),
        if (isExpanded)
          for (final (index, item) in shared.indexed)
            Container(
              key: ValueKey(SharedDay.entryKey(item)),
              decoration: BoxDecoration(
                color: background,
                borderRadius:
                    index == shared.length - 1
                        ? const BorderRadius.vertical(
                          bottom: Radius.circular(12),
                        )
                        : null,
              ),
              child: Column(
                children: [
                  if (index > 0 || items.isNotEmpty || bundles.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Divider(height: 1, color: palette.line),
                    ),
                  day.task(item),
                ],
              ),
            ),
      ];
    }

    final rows = <Widget>[
      if (off.label(widget.selectedDate) case final name?)
        ListTile(
          leading: const Icon(Icons.pause_circle_outline),
          title: Text(name),
          subtitle: Text(
            '${excused.length} ohne Wertung · ${open.length} offen',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap:
              () => showTimeOff(
                context,
                widget.repository.database,
                day: widget.selectedDate,
              ),
        ),
      if (sharing != null) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            spacing: 8,
            children: [
              for (final mode in const ['Alle', 'Privat', 'Gemeinsam'])
                ChoiceChip(
                  label: Text(mode),
                  selected: _sharingView == mode,
                  onSelected: (_) async {
                    if (!await ValueDraftScope.confirm(context) || !mounted) {
                      return;
                    }
                    setState(() {
                      _sharingView = mode;
                      if (mode == 'Privat' &&
                          sharedProjects.containsKey(_projectId)) {
                        _projectId = null;
                      }
                    });
                  },
                ),
            ],
          ),
        ),
        if (day.notice != null) day.notice!,
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '$captured/$total erfasst',
                style: TextStyle(
                  color: palette.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: total == 0 ? 0 : captured / total,
              minHeight: 4,
              borderRadius: BorderRadius.circular(4),
              backgroundColor: palette.line,
              color: palette.accent,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                SizedBox(
                  width: 155,
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value:
                        _withoutProject
                            ? '__none__'
                            : (selectedProjectId ?? '__all__'),
                    underline: const SizedBox.shrink(),
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 12,
                      fontFamily: 'Roboto',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '__all__',
                        child: Text('Alle Bereiche'),
                      ),
                      for (final project in projects)
                        DropdownMenuItem(
                          value: project.id,
                          child: Row(
                            children: [
                              Icon(
                                project.isCategory
                                    ? Icons.folder_outlined
                                    : Icons.flag_outlined,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  project.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_sharingView != 'Privat')
                        for (final e in sharedProjects.entries)
                          DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      const DropdownMenuItem(
                        value: '__none__',
                        child: Text('Ohne Zuordnung'),
                      ),
                    ],
                    onChanged: (value) async {
                      if (!await ValueDraftScope.confirm(context) || !mounted) {
                        return;
                      }
                      setState(() {
                        _withoutProject = value == '__none__';
                        _projectId =
                            _withoutProject || value == '__all__'
                                ? null
                                : value;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 4),
                if (showPerson)
                  Expanded(
                    child: DropdownButton<String>(
                      value: person ?? '',
                      underline: const SizedBox.shrink(),
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        fontFamily: 'Roboto',
                      ),
                      hint: const Text('Alle Personen'),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text(
                            'Alle Personen',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        for (final p in people.entries)
                          DropdownMenuItem(
                            value: p.key,
                            child: Text(
                              p.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) async {
                        if (await ValueDraftScope.confirm(context) && mounted) {
                          setState(() => _person = value == '' ? null : value);
                        }
                      },
                    ),
                  ),
                if (off.label(widget.selectedDate) == null)
                  IconButton(
                    icon: const Icon(Icons.pause_circle_outline, size: 20),
                    tooltip: 'Auszeit planen',
                    onPressed: () async {
                      if (await ValueDraftScope.confirm(context) &&
                          context.mounted) {
                        await showTimeOff(
                          context,
                          widget.repository.database,
                          day: widget.selectedDate,
                        );
                      }
                    },
                  ),
                if (showHistoryLegend && !showPerson)
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '7 Tage · älter',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 11,
                            ),
                          ),
                          Icon(
                            Icons.arrow_right_alt,
                            size: 14,
                            color: palette.muted,
                          ),
                          Text(
                            past
                                ? '${widget.selectedDate.day}.${widget.selectedDate.month}.'
                                : 'heute',
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      if (widget.groupAnswered &&
          DateUtils.isSameDay(widget.selectedDate, widget.repository.today))
        MeasurementNotice(widget.repository, widget.selectedDate),
      if (!widget.groupAnswered &&
          DateUtils.isSameDay(widget.selectedDate, widget.repository.today))
        DayBudgetNotice(
          preferences: widget.repository.preferences,
          onCalendar: widget.onCalendar,
          durations: widget.budgetTasks
              .where(
                (t) =>
                    t.task.taskType == 'task' &&
                    !off.excludes(
                      t.task.id,
                      t.entry?.scheduledDate ?? widget.selectedDate,
                    ) &&
                    t.task.valueCommitment != 'pure_tracking' &&
                    (t.task.recurrence != 'none' || t.task.dueDate != null) &&
                    DateUtils.isSameDay(
                      t.entry?.scheduledDate,
                      widget.selectedDate,
                    ),
              )
              .map((t) => t.entry!.plannedDurationMinutes),
        ),
      if (showEmpty)
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            _sharingView != 'Alle' ||
                    person != null ||
                    selectedProjectId != null ||
                    _withoutProject
                ? 'Keine Einträge für diese Auswahl.'
                : widget.showTodayHint
                ? '${widget.emptyMessage}\n\nMit dem Plus-Knopf legst du eine Aufgabe oder ein Habit an.'
                : widget.emptyMessage,
          ),
        )
      else ...[
        if (missing.isNotEmpty)
          ...section('ZUM NACHTRAGEN', missing, palette.open, shared: const []),
        if (missing.isNotEmpty && (hasOpen || hasRecorded))
          const SizedBox(height: 8),
        if (hasOpen)
          ...section(
            'OFFEN',
            open,
            palette.open,
            bundles: openBundles,
            shared: sharedBundles,
          ),
        if (hasOpen && hasRecorded) const SizedBox(height: 8),
        if (hasRecorded)
          ...section(
            captured < recorded.length + recordedBundles.length
                ? 'ABGESCHLOSSEN · $captured erfasst'
                : 'ERFASST',
            recorded,
            palette.recorded,
            collapsible: true,
            bundles: recordedBundles,
            shared: const [],
          ),
      ],
      if (excused.isNotEmpty) ...[
        const SizedBox(height: 8),
        ...section(
          past ? 'OHNE WERTUNG' : 'HEUTE OHNE WERTUNG',
          excused,
          palette.recorded,
          collapsible: true,
          shared: const [],
        ),
      ],
      if (showHistoryLegend) ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (!off.isEmpty) _legend(Icons.pause, 'Auszeit', palette),
            _legend(Icons.check, 'Erfolg', palette),
            _legend(Icons.close, 'Misserfolg', palette),
            _legend(Icons.circle, 'kein Eintrag', palette),
            _legend(Icons.remove, 'nicht vorgesehen', palette),
            if (sources.keys.any((t) => t.task.recurrence != 'none'))
              _legend(Icons.more_horiz, 'keine Angabe', palette),
            _legend(Icons.square, 'Messwert ohne Bewertung', palette),
          ],
        ),
      ],
    ];
    return CardDisplaySession(
      cards: [
        for (final task in [...filtered, ...excused])
          DisplayCardIdentity.task(
            cardId(task),
            task.entry?.scheduledDate ?? widget.selectedDate,
          ),
        for (final bundle in filteredBundles)
          DisplayCardIdentity.bundle(bundle.bundle.id, widget.selectedDate),
      ],
      child: ColoredBox(
        color: palette.background,
        child: ListView.builder(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 350 ? 8 : 14,
            0,
            MediaQuery.sizeOf(context).width < 350 ? 8 : 14,
            120,
          ),
          itemCount: rows.length,
          itemBuilder: (context, index) => rows[index],
        ),
      ),
    );
  }

  Widget _legend(IconData icon, String label, MinimalChecklistColors palette) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: palette.muted),
          const SizedBox(width: 2),
          Text(label, style: TextStyle(color: palette.muted, fontSize: 11)),
        ],
      );
}

class _ValueBundleSection extends StatelessWidget {
  const _ValueBundleSection({
    required this.bundles,
    this.avatar,
    required this.selectedDate,
    required this.repository,
  });

  final Widget? avatar;
  final List<TaskValueBundleForDate> bundles;
  final DateTime selectedDate;
  final AufgabenRepository repository;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...bundles.map(
          (bundle) => Padding(
            key: ValueKey('bundle:${bundle.bundle.id}:$selectedDate'),
            padding: EdgeInsets.zero,
            child: TaskValueBundleCard(
              avatar: avatar,
              bundle: bundle,
              onPrivacy:
                  bundle.project?.isPrivate == true ||
                          (!bundle.isPrivate && bundle.bundle.projectId == null)
                      ? null
                      : () => changeContentVisibility(
                        context,
                        name: bundle.version.name,
                        hidden: bundle.bundle.isPrivate,
                        onChanged:
                            (value) => repository.visibility.setPrivate(
                              projectId: bundle.bundle.projectId,
                              id: bundle.bundle.id,
                              bundle: true,
                              value: value,
                            ),
                      ),
              scheduledDate: selectedDate,
              onValueSaved:
                  (task, value) => saveTaskDayValue(
                    context,
                    repository,
                    task,
                    bundle.sourceDateFor(task),
                    value,
                  ),
              onOpenDetails: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder:
                        (context) => TaskValueBundleDetailScreen(
                          bundle: bundle,
                          repository: repository,
                        ),
                  ),
                );
              },
              onConfigureCardMetric: () {
                showBundleCardMetricSelectionSheet(
                  context: context,
                  repository: repository,
                  bundle: bundle.bundle,
                  version: bundle.version,
                );
              },
              onDissolve: () {
                repository.dissolveValueBundle(bundleId: bundle.bundle.id);
              },
              onDelete: () async {
                final preview = await repository.previewBundleDeletion(
                  bundle.bundle.id,
                );
                if (!context.mounted) return;
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: const Text('Bündel in Papierkorb?'),
                        content: Text(
                          '„${preview.name}“ und seine Bündelauswertung werden '
                          'ausgeblendet. Beide Teil-Trackings und ihre Rohwerte '
                          'bleiben erhalten. Wiederherstellung ist bis '
                          '${_formatDateTime(preview.purgeAt)} möglich.',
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
                if (confirmed == true) {
                  await repository.moveBundleToTrash(preview);
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _UrgencyList extends StatelessWidget {
  const _UrgencyList({
    required this.tasks,
    required this.recentEntries,
    required this.recentInterruptions,
    required this.repository,
    required this.projectRepository,
    required this.onUndoAvailable,
  });

  final List<TaskForDate> tasks;
  final Map<String, List<TaskEntry>> recentEntries;
  final Map<String, List<TaskPlanningInterruption>> recentInterruptions;
  final AufgabenRepository repository;
  final ProjectRepository projectRepository;
  final ValueChanged<_UndoAction> onUndoAvailable;

  @override
  Widget build(BuildContext context) {
    final today = repository.today;
    final overdue = <TaskForDate>[];
    final dueToday = <TaskForDate>[];
    final future = <TaskForDate>[];
    final withoutDueDate = <TaskForDate>[];

    for (final task in tasks) {
      final dueDate = _urgencyDateFor(task);

      if (dueDate == null) {
        withoutDueDate.add(task);
      } else if (_dateOnly(dueDate).isBefore(today)) {
        overdue.add(task);
      } else if (_dateOnly(dueDate) == today) {
        dueToday.add(task);
      } else {
        future.add(task);
      }
    }

    overdue.sort(_compareDueDates);
    dueToday.sort(_compareDueDates);
    TaskForDate.orderByStartTime(dueToday);
    future.sort(_compareDueDates);

    final sections =
        [
          _UrgencySectionData(
            title: 'Überfällig',
            color: const Color(0xFFE57373),
            tasks: overdue,
          ),
          _UrgencySectionData(
            title: 'Heute zu erledigen',
            color: const Color(0xFFF2B66D),
            tasks: dueToday,
          ),
          _UrgencySectionData(
            title: 'Vorarbeiten',
            color: const Color(0xFFE1C95A),
            tasks: future,
          ),
          _UrgencySectionData(
            title: 'Ohne Fälligkeitsdatum',
            color: const Color(0xFF72C9A5),
            tasks: withoutDueDate,
          ),
        ].where((section) => section.tasks.isNotEmpty).toList();

    if (sections.isEmpty) {
      return const _MessageState(
        message: 'Keine offenen Aufgaben für die Dringlichkeitsansicht.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
      itemCount: sections.length,
      separatorBuilder: (context, index) => const SizedBox(height: 22),
      itemBuilder: (context, index) {
        final section = sections[index];

        return _TaskGroup(
          title: section.title,
          color: section.color,
          completedTitle: 'Bereits erledigt',
          openTasks: section.tasks,
          completedTasks: const [],
          scheduledDateFor: (task) => task.scheduledDate ?? task.task.startDate,
          metaLabelFor: (task) => _entryTimingLabel(task, today),
          repository: repository,
          projectRepository: projectRepository,
          onUndoAvailable: onUndoAvailable,
          recentEntries: recentEntries,
          recentInterruptions: recentInterruptions,
          historyDate: today,
        );
      },
    );
  }
}

class _TaskGroup extends StatelessWidget {
  const _TaskGroup({
    required this.title,
    required this.color,
    required this.completedTitle,
    required this.openTasks,
    required this.completedTasks,
    required this.scheduledDateFor,
    required this.repository,
    required this.projectRepository,
    required this.onUndoAvailable,
    this.metaLabelFor,
    this.avatar,
    this.compactList = false,
    this.recentEntries = const {},
    this.recentInterruptions = const {},
    this.historyDate,
  });

  final String title;
  final Color color;
  final String completedTitle;
  final List<TaskForDate> openTasks;
  final List<TaskForDate> completedTasks;
  final DateTime Function(TaskForDate task) scheduledDateFor;
  final String? Function(TaskForDate task)? metaLabelFor;
  final Widget? avatar;
  final bool compactList;
  final Map<String, List<TaskEntry>> recentEntries;
  final Map<String, List<TaskPlanningInterruption>> recentInterruptions;
  final DateTime? historyDate;
  final AufgabenRepository repository;
  final ProjectRepository projectRepository;
  final ValueChanged<_UndoAction> onUndoAvailable;

  @override
  Widget build(BuildContext context) {
    if (compactList) {
      final cards = _taskCards(context, openTasks);
      return Column(
        children: [
          for (var index = 0; index < cards.length; index++) ...[
            if (index > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Divider(
                  height: 1,
                  color: MinimalChecklistColors.of(context).line,
                ),
              ),
            cards[index],
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Color.alphaBlend(
                Colors.black.withValues(alpha: 0.28),
                color,
              ),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (openTasks.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Alles erledigt.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          ..._taskCards(context, openTasks),
        if (completedTasks.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            completedTitle,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          ..._taskCards(context, completedTasks),
        ],
      ],
    );
  }

  List<Widget> _taskCards(BuildContext context, List<TaskForDate> tasks) {
    return tasks.map((task) {
      final scheduledDate = scheduledDateFor(task);
      Future<void> answer(bool? value) => saveTaskDayAnswer(
        context,
        repository,
        task,
        scheduledDate,
        value,
        onUndoAvailable: (undo) => onUndoAvailable(_UndoAction(undo: undo)),
      );
      return Padding(
        key: ValueKey('task:${task.task.id}:$scheduledDate'),
        padding: EdgeInsets.only(top: compactList ? 0 : 12),
        child: TaskCard(
          work: repository.work,
          task: task,
          scheduledDate: scheduledDate,
          referenceDate: repository.today,
          earlyCompletion: scheduledDate.isAfter(repository.today),
          recentEntries: recentEntries[task.task.id] ?? const [],
          recentInterruptions: recentInterruptions[task.task.id] ?? const [],
          historyDate: historyDate,
          metaLabel: metaLabelFor?.call(task),
          avatar: avatar,
          onPrivacy:
              task.project?.isPrivate == true ||
                      (!task.task.isPrivate && task.task.projectId == null)
                  ? null
                  : () => changeContentVisibility(
                    context,
                    name: task.task.name,
                    hidden: task.task.isPrivate,
                    onChanged:
                        (value) => repository.visibility.setPrivate(
                          projectId: task.task.projectId,
                          id: task.task.id,
                          bundle: false,
                          value: value,
                        ),
                  ),
          onCompletedChanged: answer,
          onBooleanValueChanged: answer,
          onValueSaved:
              (value) => saveTaskDayValue(
                context,
                repository,
                task,
                scheduledDate,
                value,
              ),
          onEditNote: () {
            editTaskEntryNote(
              context: context,
              repository: repository,
              task: task,
              scheduledDate: scheduledDate,
            );
          },
          onOpenDetails: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (context) => TaskDetailScreen(
                      task: task.task,
                      repository: repository,
                      project: task.project,
                    ),
              ),
            );
          },
          onConfigureCardMetric: () {
            showTaskCardMetricSelectionSheet(
              context: context,
              repository: repository,
              task: task.task,
            );
          },
          onCreateBundle:
              _canCreateBundleFrom(task)
                  ? () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder:
                            (context) => TaskValueBundleCreateScreen(
                              baseTask: task.task,
                              repository: repository,
                              projectRepository: projectRepository,
                            ),
                      ),
                    );
                  }
                  : null,
          onOpenLinkedBundleDetails:
              task.linkedValueBundle == null
                  ? null
                  : () {
                    _openLinkedBundleDetails(
                      context: context,
                      task: task,
                      repository: repository,
                    );
                  },
          onPause: () async {
            await repository.pauseTask(task.task.id);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Planung ab morgen pausiert. Vorhandene Einträge bleiben bestehen.',
                  ),
                ),
              );
            }
          },
          onEdit: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (context) => TaskEditScreen(
                      task: task.task,
                      entryId: task.entry?.id,
                      repository: repository,
                      projectRepository: projectRepository,
                    ),
              ),
            );
          },
          onDelete: () {
            _confirmDeleteTask(
              context: context,
              repository: repository,
              task: task,
            );
          },
        ),
      );
    }).toList();
  }
}

class _UrgencySectionData {
  const _UrgencySectionData({
    required this.title,
    required this.color,
    required this.tasks,
  });

  final String title;
  final Color color;
  final List<TaskForDate> tasks;
}

int _compareDueDates(TaskForDate first, TaskForDate second) {
  final firstDate = _urgencyDateFor(first);
  final secondDate = _urgencyDateFor(second);
  if (firstDate == null && secondDate == null) {
    return 0;
  }
  if (firstDate == null) {
    return 1;
  }
  if (secondDate == null) {
    return -1;
  }

  final dueDateComparison = firstDate.compareTo(secondDate);

  if (dueDateComparison != 0) {
    return dueDateComparison;
  }

  final firstProjectOrder = first.project?.sortOrder ?? 1 << 30;
  final secondProjectOrder = second.project?.sortOrder ?? 1 << 30;
  return firstProjectOrder.compareTo(secondProjectOrder);
}

DateTime? _urgencyDateFor(TaskForDate task) {
  if (task.task.recurrence != 'none') {
    return task.scheduledDate;
  }
  return task.task.dueDate;
}

bool _isPureTrackingTask(TaskForDate task) {
  return task.task.erfassungsmodus == TaskCaptureMode.value &&
      task.task.valueCommitment == TaskValueCommitment.pureTracking;
}

bool _isActuallyCaptured(TaskForDate task) {
  if (!task.isAnswered || task.entry?.status == TaskEntryStatus.noEntry) {
    return false;
  }
  if (task.task.erfassungsmodus == TaskCaptureMode.value) {
    return task.entryValue != null;
  }
  if (TaskCaptureMode.usesYesNo(
    task.task.erfassungsmodus,
    task.task.taskType,
  )) {
    return task.booleanValue != null;
  }
  return task.isCompleted ||
      task.entry?.resolutionOrigin == TaskEntryResolutionOrigin.manual &&
          task.booleanValue == false;
}

bool _canCreateBundleFrom(TaskForDate task) {
  return task.task.erfassungsmodus == TaskCaptureMode.value;
}

String? _entryTimingLabel(TaskForDate task, DateTime selectedDate) {
  final scheduledDate = task.scheduledDate;
  if (scheduledDate == null) {
    return null;
  }

  final normalizedSelectedDate = _dateOnly(selectedDate);
  final normalizedScheduledDate = _dateOnly(scheduledDate);
  final daysSinceScheduled = calendarDaysBetween(
    normalizedScheduledDate,
    normalizedSelectedDate,
  );

  if (task.task.missedPolicy == MissedPolicy.buffer &&
      daysSinceScheduled > 0 &&
      daysSinceScheduled <= task.task.missedBufferDays) {
    return 'Puffer Tag $daysSinceScheduled/${task.task.missedBufferDays}';
  }

  return _urgencyLabel(normalizedScheduledDate, normalizedSelectedDate);
}

String? _urgencyLabel(DateTime? dueDate, DateTime today) {
  if (dueDate == null) {
    return null;
  }

  final difference = calendarDaysBetween(today, dueDate);

  if (difference == 0) {
    return 'Heute';
  }

  if (difference > 0) {
    return difference == 1 ? 'Morgen' : 'In $difference Tagen';
  }
  final overdueDays = -difference;
  return overdueDays == 1
      ? 'Seit gestern überfällig'
      : 'Seit $overdueDays Tagen überfällig';
}

Future<void> _confirmDeleteTask({
  required BuildContext context,
  required AufgabenRepository repository,
  required TaskForDate task,
}) async {
  final preview = await repository.previewTaskDeletion(task.task.id);
  if (!context.mounted) return;
  final bundleNote =
      preview.affectedBundleNames.isEmpty
          ? ''
          : '\n\nBetroffene Bündel: ${preview.affectedBundleNames.join(', ')}. '
              'Sie bleiben bestehen, können diese Quelle aber vorübergehend '
              'nicht berechnen.';
  final shouldDelete = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Aufgabe in Papierkorb?'),
        content: Text(
          '„${task.task.name}“ verschwindet einschließlich ihrer Historie aus '
          'regulären Ansichten und Auswertungen. Die Daten bleiben bis '
          '${_formatDateTime(preview.purgeAt)} wiederherstellbar.$bundleNote',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('In Papierkorb verschieben'),
          ),
        ],
      );
    },
  );

  if (shouldDelete == true) {
    await repository.moveTaskToTrash(preview);
  }
}

Future<void> _openLinkedBundleDetails({
  required BuildContext context,
  required TaskForDate task,
  required AufgabenRepository repository,
}) async {
  final bundles = task.linkedValueBundles;
  final selected =
      bundles.length == 1
          ? bundles.single
          : await showModalBottomSheet<TaskValueBundleForDate>(
            context: context,
            builder:
                (context) => SafeArea(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      const ListTile(title: Text('Bündel auswählen')),
                      ...bundles.map(
                        (bundle) => ListTile(
                          leading: const Icon(Icons.link_outlined),
                          title: Text(bundle.version.name),
                          onTap: () => Navigator.pop(context, bundle),
                        ),
                      ),
                    ],
                  ),
                ),
          );
  if (selected == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder:
          (context) => TaskValueBundleDetailScreen(
            bundle: selected,
            repository: repository,
          ),
    ),
  );
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}.'
      '${local.month.toString().padLeft(2, '0')}.${local.year}, '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')} Uhr';
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color:
                isError
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String _formatDate(DateTime date, DateTime today) {
  const months = [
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
  final prefix = date == today ? 'Heute, ' : '';

  return '$prefix${date.day}. ${months[date.month - 1]} ${date.year}';
}
