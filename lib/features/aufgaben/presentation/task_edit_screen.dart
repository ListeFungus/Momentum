import 'widgets/next_occurrence_sheet.dart';
import 'dart:convert';
import '../../auszeiten/presentation/time_off_field.dart';
import 'package:flutter/material.dart';
import 'package:momentum/features/projekte/data/project_goals.dart'
    show GoalProblem;
import 'package:momentum/features/account/presentation/shared_project_target.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import '../data/task_type_change_service.dart';
import 'widgets/task_type_change_dialog.dart';
import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'package:momentum/features/calendar/presentation/calendar_planning_field.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_configuration.dart';
import 'package:momentum/features/aufgaben/data/task_configuration_validator.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import '../data/parallel_goals.dart';
import 'widgets/parallel_goal_field.dart';
import 'package:momentum/features/aufgaben/data/task_goal_evaluation_summary.dart';
import 'package:momentum/features/aufgaben/data/task_pending_definition_changes_table.dart';
import 'package:momentum/features/aufgaben/data/task_project_assignment_changes_table.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_work_widgets.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_value_unit.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/due_date_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/early_completion_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/habit_rhythm_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/missed_policy_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/project_dropdown_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_goal_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_type_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_value_configuration_field.dart';
import 'package:momentum/features/aufgaben/presentation/aufgabe_hinzufuegen_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

class TaskEditScreen extends StatefulWidget {
  const TaskEditScreen({
    required this.task,
    this.entryId,
    required this.repository,
    required this.projectRepository,
    super.key,
  });

  final Aufgabe task;
  final String? entryId;
  final AufgabenRepository repository;
  final ProjectRepository projectRepository;

  @override
  State<TaskEditScreen> createState() => _TaskEditLoaderState();
}

class _TaskEditLoaderState extends State<TaskEditScreen> {
  late final Future<Aufgabe> current = widget.repository.currentTask(
    widget.task.id,
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<Aufgabe>(
    future: current,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(
            child: Text(
              'Aufgabe konnte nicht geladen werden. Bitte erneut öffnen.',
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return _TaskEditForm(
        task: snapshot.data!,
        entryId: widget.entryId,
        repository: widget.repository,
        projectRepository: widget.projectRepository,
      );
    },
  );
}

class _TaskEditForm extends StatefulWidget {
  const _TaskEditForm({
    required this.task,
    required this.entryId,
    required this.repository,
    required this.projectRepository,
  });
  final Aufgabe task;
  final String? entryId;
  final AufgabenRepository repository;
  final ProjectRepository projectRepository;
  @override
  State<_TaskEditForm> createState() => _TaskEditScreenState();
}

class _TaskEditScreenState extends State<_TaskEditForm> {
  static const _captureModeLabels = {
    TaskCaptureMode.checkbox: 'Erledigt / Offen',
    TaskCaptureMode.threeState: 'Ja / Nein',
    TaskCaptureMode.value: 'Wert erfassen',
  };
  static const _dailyWeekdays = {1, 2, 3, 4, 5, 6, 7};

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _questionController;

  late String _selectedProjectId;
  final _timeOffChoices = <String, bool>{};
  late String _selectedTaskType;
  late String _mode;
  late bool _success;
  late String _selectedRecurrence;
  late bool _allowEarlyCompletion;
  late Set<int> _selectedDays;
  Set<int> _weeklyDraft = {};
  late DateTime _startDate;
  DateTime? _dueDate;
  late CalendarPlanning _calendarPlanning;
  bool _calendarEdited = false;
  TaskWorkDraft? _workDraft;
  GoalSet? _goals;
  bool _goalsChanged = false;
  late String _selectedMissedPolicy;
  late String _selectedMissedConsequence;
  late int _missedBufferDays;
  late String _selectedPostBufferBehavior;
  late int _maxCarryoverCount;
  late String _selectedGoalType;
  late int _goalValue;
  late int _goalWindowDays;
  late String _selectedGoalPeriod;
  late String _selectedGoalPeriodAlignment;
  late String _selectedValueType;
  late String _selectedValueCommitment;
  late String _selectedValueUnitKey;
  late String _selectedValueUnitLabel;
  bool _isSaving = false;

  bool get _isHabit => _selectedTaskType == TaskTypes.habit;

  bool get _usesThreeStateCapture => _mode == TaskCaptureMode.threeState;

  bool get _usesValueCapture => _mode == TaskCaptureMode.value;

  bool get _selectedGoalUsesWindow =>
      TaskGoalType.usesWindowDays(_selectedGoalType, _selectedGoalPeriod);

  bool get _usesSelectedDays =>
      _selectedRecurrence == HabitRecurrence.weeklyFixedDays ||
      _selectedRecurrence == HabitRecurrence.monthlyFixedDays;

  TaskConfiguration get _currentConfiguration => TaskConfiguration(
    taskType: _selectedTaskType,
    captureMode: _mode,
    recurrence: _selectedRecurrence,
    startDate: _startDate,
    dueDate: _dueDate,
    activeDays: _selectedDays,
    missedPolicy: _selectedMissedPolicy,
    missedConsequence: _selectedMissedConsequence,
    bufferDays: _missedBufferDays,
    postBufferBehavior: _selectedPostBufferBehavior,
    maxCarryoverCount: _maxCarryoverCount,
    goalType: _selectedGoalType,
    goalValue: _goalValue,
    goalWindowDays: _selectedGoalUsesWindow ? _goalWindowDays : null,
    goalPeriod: _selectedGoalPeriod,
    goalPeriodAlignment: _selectedGoalPeriodAlignment,
    valueType: _usesValueCapture ? _selectedValueType : TaskValueType.none,
    valueCommitment:
        _usesValueCapture ? _selectedValueCommitment : TaskValueCommitment.none,
    valueUnitKey:
        _usesValueCapture ? _selectedValueUnitKey : TaskValueUnitKey.none,
    valueUnitLabel: _usesValueCapture ? _selectedValueUnitLabel : '',
  );

  TaskConfigurationValidation get _configurationValidation =>
      TaskConfigurationValidator.validate(_currentConfiguration);

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.task.name);
    _descriptionController = TextEditingController(
      text: widget.task.beschreibung,
    );
    _questionController = TextEditingController(text: widget.task.questionText);
    _selectedProjectId = widget.task.projectId ?? '';
    _selectedTaskType = widget.task.taskType;
    _mode = widget.task.erfassungsmodus;
    _success = widget.task.successValue;
    _selectedRecurrence = widget.task.recurrence;
    _allowEarlyCompletion = widget.task.allowEarlyCompletion;
    _selectedDays =
        widget.task.activeWeekdays
            .split(',')
            .map(int.tryParse)
            .whereType<int>()
            .toSet();
    _startDate = widget.task.startDate;
    _dueDate = widget.task.dueDate;
    _calendarPlanning = CalendarPlanning(
      startMinute: widget.task.plannedStartMinute,
      durationMinutes: widget.task.plannedDurationMinutes,
    );
    _selectedMissedPolicy = widget.task.missedPolicy;
    _selectedMissedConsequence = widget.task.missedConsequence;
    _missedBufferDays = widget.task.missedBufferDays;
    _selectedPostBufferBehavior = widget.task.postBufferBehavior;
    _maxCarryoverCount = widget.task.maxCarryoverCount;
    _selectedGoalType = widget.task.goalType;
    _goalValue = widget.task.goalValue;
    _goalWindowDays = widget.task.goalWindowDays ?? 7;
    _selectedGoalPeriod = widget.task.goalPeriod;
    _selectedGoalPeriodAlignment = widget.task.goalPeriodAlignment;
    _selectedValueType =
        widget.task.valueType == TaskValueType.none
            ? TaskValueType.number
            : widget.task.valueType;
    _selectedValueCommitment =
        widget.task.valueCommitment == TaskValueCommitment.none
            ? TaskValueCommitment.pureTracking
            : widget.task.valueCommitment;
    _selectedValueUnitKey =
        widget.task.valueUnitKey == TaskValueUnitKey.none
            ? _defaultUnitKeyForValueType(_selectedValueType)
            : widget.task.valueUnitKey;
    _selectedValueUnitLabel = widget.task.valueUnitLabel;
    _sanitizeSelections();
    _initialTypeChangeForm = _typeChangeFormSignature;
    GoalSet.load(widget.repository.database, widget.task.id).then((value) {
      if (mounted) setState(() => _goals = value);
    });
    widget.repository.editStartBlockedReason(widget.task.id).then((reason) {
      if (mounted) setState(() => _startDateBlockedReason = reason);
    });
    widget.repository.watchPendingDefinitionChanges(widget.task.id).first.then((
      changes,
    ) {
      final change =
          changes
              .where(
                (c) => c.groupKey == TaskPendingDefinitionChangeGroup.calendar,
              )
              .firstOrNull;
      if (mounted && !_calendarEdited && change != null) {
        setState(
          () => _calendarPlanning = CalendarPlanning.decode(change.payloadJson),
        );
      }
    });
  }

  String? _startDateBlockedReason = 'Startfreigabe wird geprüft …';

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final validation = _configurationValidation;
    for (final goal in (_goals?.additional ?? const <GoalRule>[]).where(
      (g) => g.active,
    )) {
      final problem = goal.problem(_currentConfiguration);
      if (problem != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Weiteres Ziel · $problem')));
        return;
      }
    }
    if (!validation.canSave) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validation.issues.first.message)));
      return;
    }

    if (!await _confirmScheduledChanges()) {
      return;
    }
    if (!await _confirmDueDateChange()) {
      return;
    }

    final goalChangeTiming = await _resolveGoalChangeTiming(
      validation.configuration,
    );
    if (goalChangeTiming == null) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final projectPlan = await _resolveProjectChange();
      if (!mounted || (_hasProjectChanged && projectPlan == null)) {
        return;
      }
      await widget.repository.database.transaction(() async {
        if (goalChangeTiming == _GoalChangeTiming.nextBlock) {
          await widget.repository.scheduleTaskGoalChangeForNextBlock(
            taskId: widget.task.id,
            goalType: validation.configuration.goalType,
            goalValue: validation.configuration.goalValue,
            goalWindowDays: validation.configuration.goalWindowDays,
            goalPeriod: validation.configuration.goalPeriod,
            goalPeriodAlignment: validation.configuration.goalPeriodAlignment,
          );
        } else {
          await widget.repository.updateTask(
            goals: _goalsChanged ? _goals : null,
            timeOffChoices: _timeOffChoices,
            workDraft: _isHabit ? null : _workDraft,
            taskId: widget.task.id,
            name: _nameController.text,
            description: _descriptionController.text,
            projectId: widget.task.projectId,
            taskType: _selectedTaskType,
            startDate: _startDate,
            dueDate: validation.configuration.dueDate,
            calendarPlanning: _calendarEdited ? _calendarPlanning : null,
            questionText: _questionController.text,
            successValue: _success,
            captureMode: _mode,
            activeWeekdays: _usesSelectedDays ? _selectedDays : _dailyWeekdays,
            recurrence: _selectedRecurrence,
            allowEarlyCompletion:
                _currentConfiguration.supportsEarlyCompletion &&
                _allowEarlyCompletion,
            missedPolicy: _selectedMissedPolicy,
            missedConsequence: _selectedMissedConsequence,
            missedBufferDays: _missedBufferDays,
            postBufferBehavior: _selectedPostBufferBehavior,
            maxCarryoverCount: _maxCarryoverCount,
            goalType: _selectedGoalType,
            goalValue: _goalValue,
            goalWindowDays: validation.configuration.goalWindowDays,
            goalPeriod: validation.configuration.goalPeriod,
            goalPeriodAlignment: validation.configuration.goalPeriodAlignment,
            valueType:
                _usesValueCapture ? _selectedValueType : TaskValueType.none,
            valueCommitment:
                _usesValueCapture
                    ? _selectedValueCommitment
                    : TaskValueCommitment.none,
            valueUnitKey:
                _usesValueCapture
                    ? _selectedValueUnitKey
                    : TaskValueUnitKey.none,
            valueUnitLabel: _usesValueCapture ? _selectedValueUnitLabel : '',
          );
        }

        if (projectPlan != null) {
          final targetProjectId =
              _selectedProjectId.isEmpty ? null : _selectedProjectId;
          if (projectPlan.scope == _ProjectChangeScope.allHistory) {
            await widget.repository.moveTaskProjectHistory(
              taskId: widget.task.id,
              projectId: targetProjectId,
            );
          } else {
            await widget.repository.assignTaskProjectFromDate(
              taskId: widget.task.id,
              projectId: targetProjectId,
              effectiveDate: projectPlan.effectiveDate!,
            );
          }
        }
      });

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message
                  : error is GoalProblem
                  ? error.message
                  : error is StateError
                  ? error.message
                  : 'Die Aufgabe konnte nicht aktualisiert werden.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  late final String _initialTypeChangeForm;
  String get _typeChangeFormSignature => jsonEncode([
    _goalsChanged,
    _nameController.text,
    _descriptionController.text,
    _questionController.text,
    _selectedProjectId,
    _selectedTaskType,
    _mode,
    _success,
    _startDate.toIso8601String(),
    _dueDate?.toIso8601String(),
    _selectedRecurrence,
    (_selectedDays.toList()..sort()),
    _selectedMissedPolicy,
    _selectedMissedConsequence,
    _missedBufferDays,
    _selectedPostBufferBehavior,
    _maxCarryoverCount,
    _selectedGoalType,
    _goalValue,
    _goalWindowDays,
    _selectedGoalPeriod,
    _selectedGoalPeriodAlignment,
    _selectedValueType,
    _selectedValueCommitment,
    _selectedValueUnitKey,
    _selectedValueUnitLabel,
    _calendarEdited,
  ]);

  Future<void> _changeType() async {
    if (_typeChangeFormSignature != _initialTypeChangeForm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bitte die ungespeicherten Formularänderungen zuerst speichern oder durch Schließen verwerfen.',
          ),
        ),
      );
      return;
    }
    try {
      final preview = await widget.repository.taskTypeChanges.preview(
        widget.task.id,
      );
      if (!mounted) return;
      // The editor itself may already have become stale before opening the dialog.
      if (preview.task.toJson().toString() != widget.task.toJson().toString()) {
        throw StateError(
          'Die Aufgabe wurde inzwischen geändert. Bitte Bearbeiten neu öffnen.',
        );
      }
      final scope = await showDialog<TaskTypeChangeScope>(
        context: context,
        builder: (_) => TaskTypeChangeDialog(preview: preview),
      );
      if (scope == null || !mounted) return;
      setState(() => _isSaving = true);
      await widget.repository.taskTypeChanges.change(
        taskId: widget.task.id,
        targetType: preview.targetType,
        scope: scope,
        expectedRevision: preview.token,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder:
              (_) => TaskEditScreen(
                task: widget.task,
                repository: widget.repository,
                projectRepository: widget.projectRepository,
              ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : 'Art konnte nicht geändert werden. Bitte neu laden.',
            ),
          ),
        );
      }
    }
  }

  bool get _hasProjectChanged =>
      widget.task.projectId !=
      (_selectedProjectId.isEmpty ? null : _selectedProjectId);

  bool get _hasScheduleChanged =>
      widget.task.recurrence != _selectedRecurrence ||
      widget.task.activeWeekdays !=
          _encodeWeekdays(_usesSelectedDays ? _selectedDays : _dailyWeekdays) ||
      widget.task.missedPolicy != _selectedMissedPolicy ||
      widget.task.missedConsequence != _selectedMissedConsequence ||
      widget.task.missedBufferDays != _missedBufferDays ||
      widget.task.postBufferBehavior != _selectedPostBufferBehavior ||
      widget.task.maxCarryoverCount != _maxCarryoverCount;

  bool get _hasDueDateChanged =>
      widget.task.taskType == TaskTypes.task &&
      widget.task.recurrence == HabitRecurrence.none &&
      widget.task.dueDate != _dueDate;

  Future<bool> _confirmDueDateChange() async {
    if (!_hasDueDateChanged) {
      return true;
    }
    final explanation =
        _dueDate == null
            ? 'Die Aufgabe bleibt erhalten, hat danach aber keine automatische '
                'Fristkonsequenz.'
            : 'Der offene Eintrag wird auf ${_formatDate(_dueDate!)} '
                'verschoben. Notizen und vorhandene Eingaben bleiben erhalten.';
    return await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Fälligkeit ändern?'),
                content: Text(explanation),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Abbrechen'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Änderung speichern'),
                  ),
                ],
              ),
        ) ??
        false;
  }

  Future<bool> _confirmScheduledChanges() async {
    if (!_hasScheduleChanged &&
        widget.task.erfassungsmodus == _mode &&
        widget.task.successValue == _success &&
        widget.task.valueType == _currentConfiguration.valueType &&
        widget.task.valueUnitKey == _currentConfiguration.valueUnitKey &&
        widget.task.valueCommitment == _currentConfiguration.valueCommitment &&
        _workDraft == null) {
      return true;
    }
    return await showDialog<bool>(
          context: context,
          builder:
              (context) => AlertDialog(
                title: const Text('Änderung ab jetzt übernehmen?'),
                content: Text(
                  _selectedRecurrence == HabitRecurrence.none
                      ? 'Offene Aufgaben werden angepasst. Häkchen und Notizen bleiben erhalten. Erledigte Einträge bleiben unverändert.'
                      : 'Unbegonnene Termine ändern sich sofort. Angefangene behalten ihre bisherige Fassung bis zur nächsten Wiederholung. Frühere Antworten bleiben erhalten.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Abbrechen'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Ab jetzt speichern'),
                  ),
                ],
              ),
        ) ??
        false;
  }

  Future<_ProjectChangePlan?> _resolveProjectChange() async {
    if (!_hasProjectChanged) {
      return null;
    }
    final scope = await showDialog<_ProjectChangeScope>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Zuordnung ändern'),
            scrollable: true,
            content: Text(
              '„Ab Datum“ erhält die frühere Zuordnung. „Gesamte Historie“ verschiebt auch ältere Auswertungen.\n\n${widget.task.isPrivate ? 'Dieser Inhalt bleibt privat.' : 'Ab dem Wechsel gelten die Freigaben der neuen Kategorie oder des Projekts.'}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Abbrechen'),
              ),
              TextButton(
                onPressed:
                    () =>
                        Navigator.of(context).pop(_ProjectChangeScope.fromDate),
                child: const Text('Ab Datum'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.of(
                      context,
                    ).pop(_ProjectChangeScope.allHistory),
                child: const Text('Gesamte Historie'),
              ),
            ],
          ),
    );
    if (scope == null) {
      return null;
    }
    if (scope == _ProjectChangeScope.allHistory) {
      return const _ProjectChangePlan(scope: _ProjectChangeScope.allHistory);
    }
    if (!mounted) {
      return null;
    }
    final today = _dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: DateTime(today.year + 10, 12, 31),
      helpText: 'Projektzuordnung gilt ab',
    );
    return date == null
        ? null
        : _ProjectChangePlan(
          scope: _ProjectChangeScope.fromDate,
          effectiveDate: _dateOnly(date),
        );
  }

  Future<void> _copyAsNewTask() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (context) => AufgabeHinzufuegenScreen(
              aufgabenRepository: widget.repository,
              projectRepository: widget.projectRepository,
              creationMode: TaskCreationMode.advanced,
              template: widget.task,
            ),
      ),
    );
  }

  Future<_GoalChangeTiming?> _resolveGoalChangeTiming(
    TaskConfiguration configuration,
  ) async {
    if (!_shouldOfferGoalChangeTiming(configuration)) {
      return _GoalChangeTiming.immediate;
    }

    final nextBlockStart = nextGoalBlockStartForTask(
      widget.task,
      DateTime.now(),
    );

    return showDialog<_GoalChangeTiming>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Zieländerung übernehmen?'),
            content: Text(
              'Du änderst nur das Ziel mitten im aktuellen Zielblock. '
              'Sauberer ist, die neue Zielregel ab dem nächsten Zielblock '
              'gelten zu lassen.\n\n'
              'Nächster Zielblock: ${_formatDate(nextBlockStart)}',
            ),
            actions: [
              TextButton(
                onPressed:
                    () =>
                        Navigator.of(context).pop(_GoalChangeTiming.immediate),
                child: const Text('Sofort anwenden'),
              ),
              FilledButton(
                onPressed:
                    () =>
                        Navigator.of(context).pop(_GoalChangeTiming.nextBlock),
                child: const Text('Ab nächstem Zielblock'),
              ),
            ],
          ),
    );
  }

  bool _shouldOfferGoalChangeTiming(TaskConfiguration configuration) {
    if (_goalsChanged) return false;
    if (!_hasGoalChanged(configuration) ||
        !_hasOnlyGoalChanged(configuration)) {
      return false;
    }

    final today = _dateOnly(DateTime.now());
    return today.isAfter(currentGoalBlockStartForTask(widget.task, today));
  }

  bool _hasGoalChanged(TaskConfiguration configuration) {
    return widget.task.goalType != configuration.goalType ||
        widget.task.goalValue != configuration.goalValue ||
        widget.task.goalWindowDays != configuration.goalWindowDays ||
        widget.task.goalPeriod != configuration.goalPeriod ||
        widget.task.goalPeriodAlignment != configuration.goalPeriodAlignment;
  }

  bool _hasOnlyGoalChanged(TaskConfiguration configuration) {
    final projectId = _selectedProjectId.isEmpty ? null : _selectedProjectId;
    final activeDays = _usesSelectedDays ? _selectedDays : _dailyWeekdays;

    return !_goalsChanged &&
        _timeOffChoices.isEmpty &&
        _workDraft == null &&
        widget.task.erfassungsmodus == _mode &&
        widget.task.successValue == _success &&
        !_calendarEdited &&
        widget.task.allowEarlyCompletion == _allowEarlyCompletion &&
        widget.task.name == _nameController.text.trim() &&
        widget.task.beschreibung == _descriptionController.text.trim() &&
        widget.task.projectId == projectId &&
        widget.task.taskType == _selectedTaskType &&
        _dateOnly(widget.task.startDate) == _dateOnly(_startDate) &&
        widget.task.dueDate == configuration.dueDate &&
        widget.task.questionText == _questionController.text &&
        widget.task.activeWeekdays == _encodeWeekdays(activeDays) &&
        widget.task.recurrence == _selectedRecurrence &&
        widget.task.missedPolicy == _selectedMissedPolicy &&
        widget.task.missedConsequence == _selectedMissedConsequence &&
        widget.task.missedBufferDays == _missedBufferDays &&
        widget.task.postBufferBehavior == _selectedPostBufferBehavior &&
        widget.task.maxCarryoverCount == _maxCarryoverCount &&
        widget.task.valueType == configuration.valueType &&
        widget.task.valueCommitment == configuration.valueCommitment &&
        widget.task.valueUnitKey == configuration.valueUnitKey &&
        widget.task.valueUnitLabel == configuration.valueUnitLabel;
  }

  void _sanitizeSelections() {
    final normalized = TaskConfigurationValidator.normalize(
      _currentConfiguration,
    );
    _dueDate = normalized.dueDate;
    _selectedDays = {...normalized.activeDays};
    _selectedMissedPolicy = normalized.missedPolicy;
    _selectedMissedConsequence = normalized.missedConsequence;
    _missedBufferDays = normalized.bufferDays;
    _selectedPostBufferBehavior =
        normalized.postBufferBehavior ?? _selectedPostBufferBehavior;
    _maxCarryoverCount = normalized.maxCarryoverCount;
    _selectedGoalType = normalized.goalType;
    _goalValue = normalized.goalValue;
    _goalWindowDays = normalized.goalWindowDays ?? _goalWindowDays;
    _selectedGoalPeriod = normalized.goalPeriod;
    _selectedGoalPeriodAlignment = normalized.goalPeriodAlignment;
  }

  Future<void> _showPlannedChanges() async {
    final definitionChanges =
        await widget.repository
            .watchPendingDefinitionChanges(widget.task.id)
            .first;
    final projectChanges =
        (await widget.repository
                .watchProjectAssignmentChanges(widget.task.id)
                .first)
            .where(
              (change) => change.state == TaskProjectAssignmentState.pending,
            )
            .toList();
    if (!mounted) {
      return;
    }
    final descriptions = <String>[
      for (final change in definitionChanges)
        '${change.groupKey == TaskPendingDefinitionChangeGroup.goal ? 'Ziel' : 'Planung'} '
            'ab ${_formatDate(change.effectiveDate)}',
      for (final change in projectChanges)
        'Projekt ab ${_formatDate(change.effectiveDate)}',
    ];
    await showDialog<void>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Geplante Änderungen'),
            content: Text(
              descriptions.isEmpty
                  ? 'Für diese Aufgabe ist nichts vorgemerkt.'
                  : descriptions.map((text) => '• $text').join('\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Schließen'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final validation = _configurationValidation;
    final rules = validation.rules;
    final dueDateRule = rules[TaskConfigurationField.dueDate]!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aufgabe bearbeiten'),
        actions: [
          IconButton(
            onPressed: _isSaving ? null : _showPlannedChanges,
            tooltip: 'Geplante Änderungen',
            icon: const Icon(Icons.schedule_outlined),
          ),
          IconButton(
            onPressed: _isSaving ? null : _copyAsNewTask,
            tooltip: 'Als neue Aufgabe kopieren',
            icon: const Icon(Icons.copy_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<List<Project>>(
          stream: widget.projectRepository.watchProjectChoices(),
          builder: (context, snapshot) {
            return SingleChildScrollView(
              padding: MomentumSpacing.formInsets(context),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Name der Aufgabe',
                        border: OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Bitte gib einen Namen ein.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Beschreibung',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                      minLines: 4,
                      maxLines: 8,
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      value: _mode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Erfassungsmodus',
                        helperText:
                            'Bisherige Antworten behalten ihre bisherige Erfassungsart.',
                        helperMaxLines: 2,
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final mode in _captureModeLabels.entries)
                          DropdownMenuItem(
                            value: mode.key,
                            child: Text(mode.value),
                          ),
                      ],
                      onChanged:
                          _isSaving
                              ? null
                              : (mode) {
                                if (mode == null) return;
                                setState(() {
                                  _mode = mode;
                                  _sanitizeSelections();
                                });
                              },
                    ),
                    if (_usesThreeStateCapture) ...[
                      const SizedBox(height: 20),
                      const _ThreeStateInfoBox(),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _success
                              ? 'Ja zählt als Erfolg'
                              : 'Nein zählt als Erfolg',
                        ),
                        value: _success,
                        onChanged:
                            _isSaving
                                ? null
                                : (v) => setState(() => _success = v),
                      ),
                    ],
                    if (_usesValueCapture) ...[
                      const SizedBox(height: 20),
                      TaskValueConfigurationField(
                        valueType: _selectedValueType,
                        valueCommitment: _selectedValueCommitment,
                        unitKey: _selectedValueUnitKey,
                        unitLabel: _selectedValueUnitLabel,
                        enabled: !_isSaving,
                        repository: widget.repository,
                        onValueTypeChanged:
                            (v) => setState(() {
                              _selectedValueType = v;
                              _selectedValueUnitKey =
                                  _defaultUnitKeyForValueType(v);
                              _selectedValueUnitLabel = '';
                              _sanitizeSelections();
                            }),
                        onValueCommitmentChanged:
                            (v) => setState(() {
                              _selectedValueCommitment = v;
                              _sanitizeSelections();
                            }),
                        onUnitKeyChanged:
                            (v) => setState(() {
                              _selectedValueUnitKey = v;
                              _selectedValueUnitLabel = '';
                              _sanitizeSelections();
                            }),
                        onUnitLabelChanged:
                            (v) => setState(() => _selectedValueUnitLabel = v),
                      ),
                    ],
                    const SizedBox(height: 20),
                    TaskTypeField(
                      selectedTaskType: _selectedTaskType,
                      enabled: false,
                      onChanged: (_) {},
                    ),
                    TextButton.icon(
                      onPressed: _isSaving ? null : _changeType,
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Art ändern'),
                    ),
                    if (_isHabit) ...[
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _questionController,
                        decoration: const InputDecoration(
                          labelText: 'Frage / Anzeigetext',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    DueDateField(
                      dueDate: _dueDate,
                      enabled: !_isSaving && dueDateRule.isEnabled,
                      helperText: dueDateRule.reason,
                      onChanged: (dueDate) {
                        setState(() {
                          _dueDate = dueDate;
                          _sanitizeSelections();
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    StartDateField(
                      startDate: _startDate,
                      helperText:
                          _startDateBlockedReason == null
                              ? 'Beginn der Planung.'
                              : 'Startdatum bleibt unverändert.',
                      enabled: !_isSaving && _startDateBlockedReason == null,
                      onChanged: (value) => setState(() => _startDate = value),
                    ),
                    Text(
                      _startDateBlockedReason ??
                          (_usesValueCapture
                              ? 'Vorhandene Messwerte bleiben erhalten. Das Startdatum bestimmt, ab wann Messungen erwartet werden.'
                              : 'Der erste Termin folgt dem gewählten Rhythmus.'),
                    ),
                    CalendarPlanningField(
                      value: _calendarPlanning,
                      enabled: !_isSaving,
                      recurring: _selectedRecurrence != HabitRecurrence.none,
                      onChanged:
                          (value) => setState(() {
                            _calendarPlanning = value;
                            _calendarEdited = true;
                          }),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Die Aufgabenart wird separat über „Art ändern“ gewechselt. '
                      'Eine eigenständige Kopie beginnt standardmäßig heute.',
                    ),
                    const SizedBox(height: 20),
                    if (widget.task.recurrence == HabitRecurrence.chooseNext)
                      MoveFlexibleDate(
                        repo: widget.repository,
                        taskId: widget.task.id,
                      ),
                    HabitRhythmField(
                      recurrence: _selectedRecurrence,
                      selectedDays: _selectedDays,
                      enabled: !_isSaving,
                      includeNone: !_isHabit,
                      flexible:
                          !_isHabit &&
                          !_usesValueCapture &&
                          !_usesThreeStateCapture,
                      onRecurrenceChanged: (recurrence) {
                        setState(() {
                          if (_selectedRecurrence ==
                              HabitRecurrence.weeklyFixedDays) {
                            _weeklyDraft = _selectedDays;
                          }
                          _selectedRecurrence = recurrence;
                          if (recurrence == HabitRecurrence.monthlyFixedDays) {
                            _selectedDays = {1};
                          } else if (recurrence ==
                              HabitRecurrence.weeklyFixedDays) {
                            _selectedDays = _weeklyDraft;
                          }
                          _sanitizeSelections();
                        });
                      },
                      onDaysChanged: (days) {
                        setState(() {
                          _selectedDays = days;
                        });
                      },
                    ),
                    if (_currentConfiguration.supportsEarlyCompletion)
                      EarlyCompletionField(
                        value: _allowEarlyCompletion,
                        onChanged:
                            _isSaving
                                ? null
                                : (value) => setState(
                                  () => _allowEarlyCompletion = value,
                                ),
                      ),
                    const SizedBox(height: 20),
                    MissedPolicyField(
                      selectedPolicy: _selectedMissedPolicy,
                      selectedConsequence: _selectedMissedConsequence,
                      selectedPostBufferBehavior: _selectedPostBufferBehavior,
                      bufferDays: _missedBufferDays,
                      maxCarryoverCount: _maxCarryoverCount,
                      usesThreeStateCapture: _usesThreeStateCapture,
                      policyRule: rules[TaskConfigurationField.missedPolicy]!,
                      consequenceRule:
                          rules[TaskConfigurationField.missedConsequence]!,
                      bufferDaysRule: rules[TaskConfigurationField.bufferDays]!,
                      postBufferBehaviorRule:
                          rules[TaskConfigurationField.postBufferBehavior]!,
                      maxCarryoverCountRule:
                          rules[TaskConfigurationField.maxCarryoverCount]!,
                      enabled: !_isSaving,
                      onPolicyChanged: (policy) {
                        setState(() {
                          _selectedMissedPolicy = policy;
                          _sanitizeSelections();
                        });
                      },
                      onConsequenceChanged: (consequence) {
                        setState(() {
                          _selectedMissedConsequence = consequence;
                        });
                      },
                      onPostBufferBehaviorChanged: (behavior) {
                        setState(() {
                          _selectedPostBufferBehavior = behavior;
                        });
                      },
                      onBufferDaysChanged: (days) {
                        setState(() {
                          _missedBufferDays = days;
                        });
                      },
                      onMaxCarryoverCountChanged: (count) {
                        setState(() {
                          _maxCarryoverCount = count;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    if (!_isHabit) ...[
                      WorkField(
                        service: widget.repository.work,
                        taskId: widget.task.id,
                        entryId: widget.entryId,
                        allowSteps:
                            _currentConfiguration.captureMode ==
                            TaskCaptureMode.checkbox,
                        enabled: !_isSaving,
                        draft: _workDraft,
                        onChanged:
                            (value) => setState(() => _workDraft = value),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TaskGoalField(
                      startDate: _startDate,
                      canAnswerNo: TaskGoalType.canAnswerNo(
                        _selectedTaskType,
                        _mode,
                      ),
                      selectedGoalType: _selectedGoalType,
                      goalValue: _goalValue,
                      goalWindowDays: _goalWindowDays,
                      selectedPeriod: _selectedGoalPeriod,
                      selectedPeriodAlignment: _selectedGoalPeriodAlignment,
                      supportsPeriodGoals:
                          rules[TaskConfigurationField.goalType]!.isEnabled,
                      valueType:
                          _usesValueCapture
                              ? _selectedValueType
                              : TaskValueType.none,
                      enabled: !_isSaving,
                      onGoalTypeChanged: (type) {
                        setState(() {
                          final previous = TaskGoalType.base(_selectedGoalType);
                          _selectedGoalType = type;
                          final goalType = TaskGoalType.base(type);
                          if (previous == goalType) return;
                          if (goalType == TaskGoalType.percentage) {
                            _goalValue = 80;
                          } else if (goalType == TaskGoalType.maxFailures) {
                            _goalValue = 0;
                          } else if (goalType == TaskGoalType.countPerPeriod) {
                            _goalValue = 1;
                          } else if (goalType ==
                              TaskGoalType.rollingSuccessCount) {
                            _goalValue = 3;
                            _goalWindowDays = 10;
                          } else if (goalType == TaskGoalType.valueSumMin ||
                              goalType == TaskGoalType.valueAverageMin ||
                              goalType == TaskGoalType.valueAverageMax) {
                            _goalValue = 1;
                            _goalWindowDays = 7;
                          }
                          _sanitizeSelections();
                        });
                      },
                      onGoalValueChanged: (value) {
                        setState(() {
                          _goalValue = value;
                        });
                      },
                      onGoalWindowDaysChanged: (value) {
                        setState(() {
                          _goalWindowDays = value;
                        });
                      },
                      onPeriodChanged: (period) {
                        setState(() {
                          _selectedGoalPeriod = period;
                        });
                      },
                      onPeriodAlignmentChanged: (alignment) {
                        setState(() {
                          _selectedGoalPeriodAlignment = alignment;
                        });
                      },
                    ),
                    if (_goals case final goals?)
                      ParallelGoalField(
                        config: _currentConfiguration,
                        goals: goals,
                        enabled: !_isSaving,
                        onChanged:
                            (next, {bool clearOriginal = false}) =>
                                setState(() {
                                  _goalsChanged = true;
                                  _goals = next;
                                  if (clearOriginal) {
                                    _selectedGoalType = TaskGoalType.none;
                                  }
                                }),
                      ),
                    const SizedBox(height: 20),
                    if (_selectedRecurrence != HabitRecurrence.none &&
                        _selectedRecurrence != HabitRecurrence.chooseNext)
                      TimeOffField(
                        db: widget.repository.database,
                        projectId: _selectedProjectId,
                        taskId: widget.task.id,
                        changes: _timeOffChoices,
                      ),
                    ProjectDropdownField(
                      projects: snapshot.data ?? const [],
                      selectedProjectId: _selectedProjectId,
                      enabled: !_isSaving,
                      onChanged: (projectId) {
                        setState(() {
                          _selectedProjectId = projectId ?? '';
                        });
                      },
                    ),
                    if (!widget.task.isPrivate &&
                        SharingScope.maybeOf(context) != null)
                      TextButton.icon(
                        icon: const Icon(Icons.group_add_outlined),
                        label: const Text(
                          'In eine Freigabe kopieren oder verschieben',
                        ),
                        onPressed:
                            _isSaving
                                ? null
                                : () async {
                                  if (!_hasOnlyGoalChanged(
                                        _currentConfiguration,
                                      ) ||
                                      _hasGoalChanged(_currentConfiguration)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Speichere zuerst deine Änderungen. Danach kannst du den gespeicherten Stand übertragen.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  final target = await chooseSharedProject(
                                    context,
                                  );
                                  if (target != null && context.mounted) {
                                    await target.transfer(
                                      context,
                                      taskId: widget.task.id,
                                    );
                                  }
                                },
                      ),
                    const SizedBox(height: 32),
                    FilledButton.icon(
                      onPressed:
                          _isSaving || !validation.canSave ? null : _saveTask,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        _isSaving
                            ? 'Wird gespeichert...'
                            : 'Änderungen speichern',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ThreeStateInfoBox extends StatelessWidget {
  const _ThreeStateInfoBox();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          'Für die Statistik zählt „Ja“ als Erfolg. Beim Ziel kannst du auch „Nein“ oder alle aktiven Eingaben zählen. Ohne Antwort bleibt der Eintrag offen.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

String _defaultUnitKeyForValueType(String valueType) {
  if (valueType == TaskValueType.duration) {
    return TaskValueUnitKey.minute;
  }
  if (valueType == TaskValueType.timeOfDay) {
    return TaskValueUnitKey.timeOfDay;
  }
  return TaskValueUnitKey.liter;
}

enum _GoalChangeTiming { immediate, nextBlock }

enum _ProjectChangeScope { fromDate, allHistory }

class _ProjectChangePlan {
  const _ProjectChangePlan({required this.scope, this.effectiveDate});

  final _ProjectChangeScope scope;
  final DateTime? effectiveDate;
}

String _encodeWeekdays(Set<int> weekdays) {
  final sorted = weekdays.toList()..sort();
  return sorted.join(',');
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

String _formatDate(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.'
      '${date.year.toString().padLeft(4, '0')}';
}
