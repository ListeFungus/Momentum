import 'package:momentum/features/projekte/presentation/widgets/content_visibility_button.dart';
import '../../auszeiten/presentation/time_off_field.dart';
import 'package:flutter/material.dart';
import 'package:momentum/features/account/presentation/shared_project_target.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'package:momentum/features/calendar/presentation/calendar_planning_field.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/post_buffer_behavior.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_configuration.dart';
import 'package:momentum/features/aufgaben/data/task_configuration_validator.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import '../data/parallel_goals.dart';
import 'widgets/parallel_goal_field.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_work_widgets.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_value_unit.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/due_date_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/early_completion_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/habit_rhythm_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/missed_policy_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/project_dropdown_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_goal_field.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_value_configuration_field.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

class AufgabeHinzufuegenScreen extends StatefulWidget {
  const AufgabeHinzufuegenScreen({
    required this.aufgabenRepository,
    required this.projectRepository,
    this.creationMode = TaskCreationMode.task,
    this.initialHabit = false,
    this.template,
    this.initialProjectId,
    this.sharedProject,
    this.onSaved,
    this.lockProject = false,
    super.key,
  });

  final AufgabenRepository aufgabenRepository;
  final Future<void> Function()? onSaved;
  final bool lockProject;
  final ProjectRepository projectRepository;
  final TaskCreationMode creationMode;
  final bool initialHabit;
  final Aufgabe? template;
  final String? initialProjectId;
  final SharedProjectTarget? sharedProject;

  @override
  State<AufgabeHinzufuegenScreen> createState() =>
      _AufgabeHinzufuegenScreenState();
}

class _AufgabeHinzufuegenScreenState extends State<AufgabeHinzufuegenScreen> {
  static const _captureModes = {
    TaskCaptureMode.checkbox: 'Erledigt / Offen',
    TaskCaptureMode.threeState: 'Ja / Nein',
    TaskCaptureMode.value: 'Wert erfassen',
  };
  static const _dailyWeekdays = {1, 2, 3, 4, 5, 6, 7};

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _questionController = TextEditingController();
  late final Stream<List<Project>> _projectChoices;
  final _nameFocusNode = FocusNode();
  final _scheduleTileController = ExpansionTileController();
  final _detailsTileController = ExpansionTileController();
  final _rulesTileController = ExpansionTileController();

  String _selectedCaptureMode = _captureModes.keys.first;
  late String _selectedTaskType;
  String _selectedProjectId = '';
  final _timeOffChoices = <String, bool>{};
  bool _private = false;
  late SharedProjectTarget? _sharedProject = widget.sharedProject;
  String _selectedRecurrence = HabitRecurrence.daily;
  bool _allowEarlyCompletion = false;
  Set<int> _selectedDays = {..._dailyWeekdays};
  Set<int> _weeklyDraft = {};
  final bool _successValue = true;
  DateTime? _dueDate;
  int? _plannedStartMinute;
  int? _plannedDurationMinutes;
  late DateTime _startDate;
  String _selectedMissedPolicy = MissedPolicy.none;
  String _selectedMissedConsequence = MissedConsequence.markAsNotDone;
  int _missedBufferDays = 1;
  String _selectedPostBufferBehavior = PostBufferBehavior.markAsFailure;
  int _maxCarryoverCount = 3;
  String _selectedGoalType = TaskGoalType.none;
  int _goalValue = 1;
  int _goalWindowDays = 7;
  String _selectedGoalPeriod = GoalPeriod.week;
  String _selectedGoalPeriodAlignment = GoalPeriodAlignment.calendar;
  String _selectedValueType = TaskValueType.number;
  String _selectedValueCommitment = TaskValueCommitment.pureTracking;
  String _selectedValueUnitKey = TaskValueUnitKey.liter;
  String _selectedValueUnitLabel = '';
  bool _isSaving = false;
  bool _allowPop = false;
  bool _hasUnsavedChanges = false;
  TaskWorkDraft? _workDraft;
  GoalSet _goals = const GoalSet();
  bool _captureModeTouched = false;
  bool _rhythmTouched = false;
  late final int _initialDraftHash;

  bool get _isAdvancedMode => widget.creationMode == TaskCreationMode.advanced;

  bool get _isHabit => _selectedTaskType == TaskTypes.habit;

  bool get _showHabitFields => _isHabit;

  bool get _showTaskTypeField => _isAdvancedMode;

  bool get _showRhythmField => _isAdvancedMode || !_isHabit;

  bool get _showDueDateField => _isAdvancedMode || !_isHabit;

  bool get _showStartDateField =>
      _isAdvancedMode ||
      _isHabit ||
      _selectedRecurrence != HabitRecurrence.none;

  bool get _usesThreeStateCapture =>
      _selectedCaptureMode == TaskCaptureMode.threeState;

  bool get _usesValueCapture => _selectedCaptureMode == TaskCaptureMode.value;

  bool get _selectedGoalUsesWindow =>
      TaskGoalType.usesWindowDays(_selectedGoalType, _selectedGoalPeriod);

  String get _scheduleSummary {
    final rhythm = switch (_selectedRecurrence) {
      HabitRecurrence.none => 'Einmalig',
      HabitRecurrence.daily => 'Täglich',
      HabitRecurrence.weeklyFixedDays ||
      HabitRecurrence.weeklyAfterCompletion => 'Wöchentlich',
      HabitRecurrence.monthlyFixedDays => 'Monatlich',
      _ => 'Eigener Rhythmus',
    };
    final today = _dateOnly(DateTime.now());
    final dateHint =
        _dueDate != null
            ? 'fällig ${_dueDate!.day}.${_dueDate!.month}.${_dueDate!.year}'
            : _startDate.isAfter(today)
            ? 'ab ${_startDate.day}.${_startDate.month}.${_startDate.year}'
            : _isHabit || _selectedRecurrence != HabitRecurrence.none
            ? 'ab heute'
            : 'ohne Fälligkeit';
    final timeHint = _plannedDurationMinutes == null ? '' : ' · Zeit geplant';
    return '$rhythm · $dateHint$timeHint';
  }

  TaskConfiguration get _currentConfiguration => TaskConfiguration(
    taskType: _selectedTaskType,
    captureMode: _selectedCaptureMode,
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
    _projectChoices = widget.projectRepository.watchProjectChoices();
    final template = widget.template;
    if (template != null) {
      _plannedStartMinute = template.plannedStartMinute;
      _plannedDurationMinutes = template.plannedDurationMinutes;
      _nameController.text = '${template.name} – Kopie';
      _descriptionController.text = template.beschreibung;
      _questionController.text = template.questionText;
      _selectedTaskType = template.taskType;
      _selectedProjectId = template.projectId ?? '';
      _selectedRecurrence = template.recurrence;
      _allowEarlyCompletion = template.allowEarlyCompletion;
      _selectedDays =
          template.activeWeekdays
              .split(',')
              .map(int.tryParse)
              .whereType<int>()
              .toSet();
      _selectedCaptureMode = template.erfassungsmodus;
      _selectedMissedPolicy = template.missedPolicy;
      _selectedMissedConsequence = template.missedConsequence;
      _missedBufferDays = template.missedBufferDays;
      _selectedPostBufferBehavior = template.postBufferBehavior;
      _maxCarryoverCount = template.maxCarryoverCount;
      _selectedValueType =
          template.valueType == TaskValueType.none
              ? TaskValueType.number
              : template.valueType;
      _selectedValueCommitment =
          template.valueCommitment == TaskValueCommitment.none
              ? TaskValueCommitment.pureTracking
              : template.valueCommitment;
      _selectedValueUnitKey =
          template.valueUnitKey == TaskValueUnitKey.none
              ? _defaultUnitKeyForValueType(_selectedValueType)
              : template.valueUnitKey;
      _selectedValueUnitLabel = template.valueUnitLabel;
      _selectedGoalType = TaskGoalType.none;
      _goalValue = 1;
      _goalWindowDays = 7;
      _dueDate = null;
      _startDate = _dateOnly(DateTime.now());
      _sanitizeSelections();
      _captureModeTouched = true;
      _rhythmTouched = true;
      _initializeDraftGuard();
      return;
    }
    _selectedTaskType =
        widget.creationMode == TaskCreationMode.habit || widget.initialHabit
            ? TaskTypes.habit
            : TaskTypes.task;
    _selectedProjectId = widget.initialProjectId ?? '';
    _selectedRecurrence =
        _selectedTaskType == TaskTypes.habit
            ? HabitRecurrence.daily
            : HabitRecurrence.none;
    _selectedCaptureMode =
        _selectedTaskType == TaskTypes.habit
            ? TaskCaptureMode.threeState
            : TaskCaptureMode.checkbox;
    _selectedMissedConsequence = MissedConsequence.markAsNotDone;
    _startDate = _dateOnly(DateTime.now());
    _initializeDraftGuard();
  }

  void _initializeDraftGuard() {
    _initialDraftHash = _draftHash;
    _nameController.addListener(_refreshDraftGuard);
    _descriptionController.addListener(_refreshDraftGuard);
    _questionController.addListener(_refreshDraftGuard);
  }

  int get _draftHash => Object.hashAll([
    _nameController.text,
    _descriptionController.text,
    _questionController.text,
    _selectedTaskType,
    _selectedCaptureMode,
    _selectedProjectId,
    _private,
    _sharedProject?.grant,
    _workDraft,
    _goals,
    _selectedRecurrence,
    Object.hashAll(_selectedDays.toList()..sort()),
    _dueDate,
    _plannedStartMinute,
    _plannedDurationMinutes,
    _startDate,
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
  ]);

  void _refreshDraftGuard() {
    final changed = _draftHash != _initialDraftHash;
    if (changed != _hasUnsavedChanges && mounted) {
      setState(() => _hasUnsavedChanges = changed);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Eingaben verwerfen?'),
            content: const Text(
              'Deine Änderungen sind noch nicht gespeichert.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Weiter bearbeiten'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Verwerfen'),
              ),
            ],
          ),
    );
    if (discard != true || !mounted) return;
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _nameFocusNode.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) {
      if (_nameController.text.trim().isEmpty) {
        _nameFocusNode.requestFocus();
      } else {
        _scheduleTileController.expand();
        _detailsTileController.expand();
        _rulesTileController.expand();
      }
      return;
    }

    final configurationValidation = _configurationValidation;
    if (_sharedProject != null && _goals.additional.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Weitere Ziele kann nur der Eigentümer des gemeinsamen Projekts einrichten. Entferne die Zuordnung oder lege die Aufgabe in deinem Projekt an.',
          ),
        ),
      );
      return;
    }
    for (final goal in _goals.additional.where((g) => g.active)) {
      final problem = goal.problem(_currentConfiguration);
      if (problem != null) {
        _detailsTileController.expand();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Weiteres Ziel · $problem')));
        return;
      }
    }
    if (!configurationValidation.canSave) {
      final field = configurationValidation.issues.first.field;
      if (field == TaskConfigurationField.dueDate ||
          field == TaskConfigurationField.activeDays) {
        _scheduleTileController.expand();
      } else if (field == TaskConfigurationField.goalType ||
          field == TaskConfigurationField.goalValue ||
          field == TaskConfigurationField.goalWindowDays ||
          field == TaskConfigurationField.goalPeriod ||
          field == TaskConfigurationField.goalPeriodAlignment) {
        _detailsTileController.expand();
      } else {
        _rulesTileController.expand();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(configurationValidation.issues.first.message)),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      Future<void> save(
        AufgabenRepository repository,
        String? projectId,
      ) => repository.createTask(
        goals: _goals.additional.isEmpty ? null : _goals,
        timeOffChoices: _sharedProject == null ? _timeOffChoices : const {},
        workDraft:
            _isHabit || _sharedProject != null
                ? null
                : _workDraft?.forCapture(_selectedCaptureMode),
        name: _nameController.text,
        beschreibung: _descriptionController.text,
        erfassungsmodus: _selectedCaptureMode,
        projectId: projectId,
        isPrivate: _sharedProject == null && projectId != null && _private,
        taskType: _selectedTaskType,
        startDate: _startDate,
        dueDate: configurationValidation.configuration.dueDate,
        plannedStartMinute: _plannedStartMinute,
        plannedDurationMinutes: _plannedDurationMinutes,
        questionText: _showHabitFields ? _questionController.text : '',
        successValue: _successValue,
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
        goalWindowDays: configurationValidation.configuration.goalWindowDays,
        goalPeriod: configurationValidation.configuration.goalPeriod,
        goalPeriodAlignment:
            configurationValidation.configuration.goalPeriodAlignment,
        valueType: _usesValueCapture ? _selectedValueType : TaskValueType.none,
        valueCommitment:
            _usesValueCapture
                ? _selectedValueCommitment
                : TaskValueCommitment.none,
        valueUnitKey:
            _usesValueCapture ? _selectedValueUnitKey : TaskValueUnitKey.none,
        valueUnitLabel: _usesValueCapture ? _selectedValueUnitLabel : '',
      );

      if (_sharedProject case final target?) {
        await target.create(save);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Für das gemeinsame Projekt vorgemerkt. Sichtbar nach dem Abgleich mit dem Eigentümer.',
              ),
            ),
          );
        }
      } else {
        await save(
          widget.aufgabenRepository,
          _selectedProjectId.isEmpty ? null : _selectedProjectId,
        );
      }
      await widget.onSaved?.call();
      if (mounted) {
        setState(() => _allowPop = true);
        await WidgetsBinding.instance.endOfFrame;
        if (mounted) Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message
                  : 'Die Aufgabe konnte nicht gespeichert werden.',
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

  void _selectTaskType(String taskType) {
    setState(() {
      _selectedTaskType = taskType;

      if (!_captureModeTouched) {
        _selectedCaptureMode =
            taskType == TaskTypes.habit
                ? TaskCaptureMode.threeState
                : TaskCaptureMode.checkbox;
      }
      if (!_rhythmTouched) {
        _selectedRecurrence =
            taskType == TaskTypes.habit
                ? HabitRecurrence.daily
                : HabitRecurrence.none;
      }

      if (taskType == TaskTypes.habit) {
        _dueDate = null;
        if (_selectedRecurrence == HabitRecurrence.none) {
          _selectedRecurrence = HabitRecurrence.daily;
        }
      }

      _sanitizeSelections();
    });
    _refreshDraftGuard();
  }

  bool get _usesSelectedDays =>
      _selectedRecurrence == HabitRecurrence.weeklyFixedDays ||
      _selectedRecurrence == HabitRecurrence.monthlyFixedDays;

  void _sanitizeSelections() {
    final normalized = TaskConfigurationValidator.normalize(
      _currentConfiguration,
    );
    _dueDate = normalized.dueDate;
    _selectedDays = {...normalized.activeDays};
    _selectedMissedPolicy = normalized.missedPolicy;
    _selectedMissedConsequence = normalized.missedConsequence;
    _missedBufferDays = normalized.bufferDays;
    _maxCarryoverCount = normalized.maxCarryoverCount;
    _selectedGoalType = normalized.goalType;
    _goalValue = normalized.goalValue;
    _goalWindowDays = normalized.goalWindowDays ?? 7;
    _selectedGoalPeriod = normalized.goalPeriod;
    _selectedGoalPeriodAlignment = normalized.goalPeriodAlignment;
    if (_usesValueCapture) {
      _selectedValueType =
          normalized.valueType == TaskValueType.none
              ? _selectedValueType
              : normalized.valueType;
      _selectedValueCommitment =
          normalized.valueCommitment == TaskValueCommitment.none
              ? _selectedValueCommitment
              : normalized.valueCommitment;
      _selectedValueUnitKey =
          normalized.valueUnitKey == TaskValueUnitKey.none
              ? _selectedValueUnitKey
              : normalized.valueUnitKey;
      _selectedValueUnitLabel = normalized.valueUnitLabel;
    }
  }

  void _selectCaptureMode(String mode) {
    setState(() {
      _captureModeTouched = true;
      _selectedCaptureMode = mode;
      _selectedMissedConsequence = MissedConsequence.markAsNotDone;
      _sanitizeSelections();
    });
    _refreshDraftGuard();
  }

  void _selectValueType(String valueType) {
    setState(() {
      _selectedValueType = valueType;
      _selectedValueUnitKey = _defaultUnitKeyForValueType(valueType);
      _selectedValueUnitLabel = '';
    });
  }

  List<Widget> _buildCaptureModeFields(BuildContext context) {
    return [
      DropdownButtonFormField<String>(
        isExpanded: true,
        value: _selectedCaptureMode,
        decoration: InputDecoration(
          labelText: 'Wie möchtest du den Eintrag erfassen?',
          helperText: switch (_selectedCaptureMode) {
            TaskCaptureMode.checkbox => 'Zum Erledigen einmal abhaken.',
            TaskCaptureMode.threeState =>
              'Für die Statistik zählt „Ja“ als Erfolg. Was für dein Ziel zählt, wählst du unter „Weitere Angaben“.',
            _ => 'Zahl, Dauer oder Uhrzeit selbst eintragen.',
          },
          helperMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        items:
            _captureModes.entries
                .map(
                  (mode) => DropdownMenuItem(
                    value: mode.key,
                    child: Text(mode.value),
                  ),
                )
                .toList(),
        onChanged:
            _isSaving
                ? null
                : (mode) {
                  if (mode != null) {
                    _selectCaptureMode(mode);
                  }
                },
      ),
      if (_usesValueCapture) ...[
        const SizedBox(height: 20),
        TaskValueConfigurationField(
          repository: widget.aufgabenRepository,
          valueType: _selectedValueType,
          valueCommitment: _selectedValueCommitment,
          unitKey: _selectedValueUnitKey,
          unitLabel: _selectedValueUnitLabel,
          enabled: !_isSaving,
          onValueTypeChanged: _selectValueType,
          onValueCommitmentChanged: (commitment) {
            setState(() {
              _selectedValueCommitment = commitment;
              _sanitizeSelections();
            });
          },
          onUnitKeyChanged: (unitKey) {
            setState(() {
              _selectedValueUnitKey = unitKey;
              if (unitKey != TaskValueUnitKey.custom) {
                _selectedValueUnitLabel = '';
              }
            });
          },
          onUnitLabelChanged: (label) {
            setState(() {
              _selectedValueUnitLabel = label;
            });
          },
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final configurationValidation = _configurationValidation;
    final rules = configurationValidation.rules;
    final dueDateRule = rules[TaskConfigurationField.dueDate]!;

    return PopScope(
      key: const ValueKey('create-task-pop'),
      canPop: _allowPop || _draftHash == _initialDraftHash,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving) _confirmDiscard();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          title: Text(
            widget.template == null
                ? widget.creationMode.title
                : 'Als neue Aufgabe kopieren',
          ),
        ),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton.icon(
                key: const ValueKey('create-task-save'),
                onPressed: _isSaving ? null : _saveTask,
                icon: const Icon(Icons.check),
                label: Text(
                  _isSaving
                      ? 'Wird gespeichert...'
                      : _isAdvancedMode
                      ? '${_isHabit ? 'Habit' : 'Aufgabe'} speichern'
                      : widget.creationMode.saveLabel,
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: StreamBuilder<List<Project>>(
            stream: _projectChoices,
            builder: (context, snapshot) {
              return SingleChildScrollView(
                padding: MomentumSpacing.formInsets(context),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_showTaskTypeField) ...[
                        Text(
                          'Was möchtest du erstellen?',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: TaskTypes.task,
                              label: Text('Aufgabe'),
                            ),
                            ButtonSegment(
                              value: TaskTypes.habit,
                              label: Text('Habit'),
                            ),
                          ],
                          selected: {_selectedTaskType},
                          onSelectionChanged:
                              _isSaving
                                  ? null
                                  : (selection) =>
                                      _selectTaskType(selection.first),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isHabit
                              ? 'Für regelmäßige Einträge in der Habit-Ansicht.'
                              : 'Für einmalige oder wiederkehrende Aufgaben.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ] else
                        _CreationModeIntro(text: widget.creationMode.introText),
                      const SizedBox(height: 20),
                      TextFormField(
                        key: const ValueKey('create-task-name'),
                        controller: _nameController,
                        focusNode: _nameFocusNode,
                        decoration: InputDecoration(
                          labelText:
                              _isHabit ? 'Name des Habits' : 'Name der Aufgabe',
                          hintText:
                              _isHabit
                                  ? 'Zum Beispiel: Bewegung'
                                  : 'Zum Beispiel: Einkauf erledigen',
                          border: const OutlineInputBorder(),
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
                      ..._buildCaptureModeFields(context),
                      if (_showHabitFields) ...[
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _questionController,
                          decoration: const InputDecoration(
                            labelText: 'Frage / Anzeigetext',
                            hintText: 'Zum Beispiel: Heute trainiert?',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ExpansionTile(
                          // A PageStorageKey here would also be used by new
                          // text fields to restore a numeric scroll offset
                          // from the tile's boolean expansion state.
                          key: const ValueKey('create-schedule'),
                          controller: _scheduleTileController,
                          maintainState: true,
                          title: const Text('Zeit & Wiederholung'),
                          subtitle: Text(_scheduleSummary),
                          childrenPadding: const EdgeInsets.all(16),
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_showDueDateField) ...[
                                  const SizedBox(height: 20),
                                  DueDateField(
                                    dueDate: _dueDate,
                                    enabled:
                                        !_isSaving && dueDateRule.isEnabled,
                                    helperText: dueDateRule.reason,
                                    onChanged: (dueDate) {
                                      setState(() {
                                        _dueDate = dueDate;
                                        _sanitizeSelections();
                                      });
                                    },
                                  ),
                                ],
                                if (_showStartDateField) ...[
                                  const SizedBox(height: 20),
                                  StartDateField(
                                    startDate: _startDate,
                                    enabled: !_isSaving,
                                    onChanged: (startDate) {
                                      setState(() {
                                        _startDate = startDate;
                                        _sanitizeSelections();
                                      });
                                    },
                                  ),
                                ],
                                if (_showRhythmField) ...[
                                  const SizedBox(height: 20),
                                  HabitRhythmField(
                                    recurrence: _selectedRecurrence,
                                    selectedDays: _selectedDays,
                                    enabled: !_isSaving,
                                    includeNone: !_isHabit,
                                    flexible:
                                        !_isHabit &&
                                        _selectedCaptureMode ==
                                            TaskCaptureMode.checkbox,
                                    onRecurrenceChanged: (recurrence) {
                                      setState(() {
                                        _rhythmTouched = true;
                                        if (_selectedRecurrence ==
                                            HabitRecurrence.weeklyFixedDays) {
                                          _weeklyDraft = _selectedDays;
                                        }
                                        _selectedRecurrence = recurrence;
                                        if (recurrence ==
                                            HabitRecurrence.monthlyFixedDays) {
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
                                        _rhythmTouched = true;
                                        _selectedDays = days;
                                      });
                                    },
                                  ),
                                ] else ...[
                                  const SizedBox(height: 20),
                                  const _DailyHabitInfo(),
                                ],
                                if (_currentConfiguration
                                    .supportsEarlyCompletion)
                                  EarlyCompletionField(
                                    value: _allowEarlyCompletion,
                                    onChanged:
                                        _isSaving
                                            ? null
                                            : (value) => setState(
                                              () =>
                                                  _allowEarlyCompletion = value,
                                            ),
                                  ),
                                const SizedBox(height: 20),
                                CalendarPlanningField(
                                  value: CalendarPlanning(
                                    startMinute: _plannedStartMinute,
                                    durationMinutes: _plannedDurationMinutes,
                                  ),
                                  enabled: !_isSaving,
                                  onChanged:
                                      (value) => setState(() {
                                        _plannedStartMinute = value.startMinute;
                                        _plannedDurationMinutes =
                                            value.durationMinutes;
                                      }),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ExpansionTile(
                          key: const ValueKey('create-details'),
                          controller: _detailsTileController,
                          maintainState: true,
                          title: const Text('Weitere Angaben'),
                          subtitle: Text(
                            _sharedProject != null
                                ? 'Gemeinsam · ${_sharedProject!.name}'
                                : _selectedProjectId.isEmpty
                                ? 'Beschreibung, Ziel & Zuordnung'
                                : _private
                                ? 'Privat · Nur für dich'
                                : snapshot.data?.any(
                                      (p) =>
                                          p.id == _selectedProjectId &&
                                          p.isCategory,
                                    ) ==
                                    true
                                ? 'Kategorie vorausgewählt · Beschreibung & Ziel'
                                : 'Projekt vorausgewählt · Beschreibung & Ziel',
                          ),
                          childrenPadding: const EdgeInsets.all(16),
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  key: const ValueKey(
                                    'create-task-description',
                                  ),
                                  controller: _descriptionController,
                                  decoration: const InputDecoration(
                                    labelText: 'Beschreibung (optional)',
                                    hintText: 'Was ist wichtig?',
                                    alignLabelWithHint: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  minLines: 3,
                                  maxLines: 6,
                                ),
                                const SizedBox(height: 20),
                                if (!_isHabit && _sharedProject == null) ...[
                                  WorkField(
                                    service: widget.aufgabenRepository.work,
                                    allowSteps:
                                        _selectedCaptureMode ==
                                        TaskCaptureMode.checkbox,
                                    enabled: !_isSaving,
                                    draft: _workDraft,
                                    onChanged: (value) {
                                      setState(() => _workDraft = value);
                                      _refreshDraftGuard();
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                TaskGoalField(
                                  startDate: _startDate,
                                  canAnswerNo: TaskGoalType.canAnswerNo(
                                    _selectedTaskType,
                                    _selectedCaptureMode,
                                  ),
                                  selectedGoalType: _selectedGoalType,
                                  goalValue: _goalValue,
                                  goalWindowDays: _goalWindowDays,
                                  selectedPeriod: _selectedGoalPeriod,
                                  selectedPeriodAlignment:
                                      _selectedGoalPeriodAlignment,
                                  supportsPeriodGoals:
                                      rules[TaskConfigurationField.goalType]!
                                          .isEnabled,
                                  valueType:
                                      _usesValueCapture
                                          ? _selectedValueType
                                          : TaskValueType.none,
                                  enabled: !_isSaving,
                                  onGoalTypeChanged: (type) {
                                    setState(() {
                                      final previous = TaskGoalType.base(
                                        _selectedGoalType,
                                      );
                                      _selectedGoalType = type;
                                      final goalType = TaskGoalType.base(type);
                                      if (previous == goalType) return;
                                      if (_selectedGoalPeriod ==
                                          GoalPeriod.days) {
                                        _selectedGoalPeriod = GoalPeriod.week;
                                      }

                                      if (goalType == TaskGoalType.percentage) {
                                        _goalValue = 80;
                                      } else if (goalType ==
                                          TaskGoalType.maxFailures) {
                                        _goalValue = 0;
                                      } else if (goalType ==
                                          TaskGoalType.countPerPeriod) {
                                        _goalValue = 1;
                                      } else if (goalType ==
                                          TaskGoalType.rollingSuccessCount) {
                                        _goalValue = 3;
                                        _goalWindowDays = 10;
                                      } else if (goalType ==
                                              TaskGoalType.valueSumMin ||
                                          goalType ==
                                              TaskGoalType.valueAverageMin ||
                                          goalType ==
                                              TaskGoalType.valueAverageMax) {
                                        _goalValue = 1;
                                        _goalWindowDays = 7;
                                      }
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
                                if (_sharedProject == null)
                                  ParallelGoalField(
                                    config: _currentConfiguration,
                                    goals: _goals,
                                    enabled: !_isSaving,
                                    onChanged: (
                                      next, {
                                      bool clearOriginal = false,
                                    }) {
                                      setState(() {
                                        _goals = next;
                                        if (clearOriginal) {
                                          _selectedGoalType = TaskGoalType.none;
                                        }
                                      });
                                      _refreshDraftGuard();
                                    },
                                  ),
                                const SizedBox(height: 20),
                                if (_sharedProject case final target?)
                                  ListTile(
                                    leading: const Icon(Icons.group_outlined),
                                    title: Text(target.name),
                                    subtitle: const Text(
                                      'Neuer Inhalt gehört dem Projekteigentümer.',
                                    ),
                                    trailing:
                                        widget.lockProject
                                            ? null
                                            : IconButton(
                                              tooltip: 'Zuordnung entfernen',
                                              icon: const Icon(Icons.close),
                                              onPressed:
                                                  _isSaving
                                                      ? null
                                                      : () => setState(
                                                        () =>
                                                            _sharedProject =
                                                                null,
                                                      ),
                                            ),
                                  )
                                else if (snapshot.hasError)
                                  const Text(
                                    'Zuordnungen konnten nicht geladen werden.',
                                  )
                                else if (!snapshot.hasData)
                                  const LinearProgressIndicator()
                                else
                                  ProjectDropdownField(
                                    projects: snapshot.data!,
                                    selectedProjectId: _selectedProjectId,
                                    enabled: !_isSaving && !widget.lockProject,
                                    onChanged: (projectId) {
                                      setState(() {
                                        _selectedProjectId = projectId ?? '';
                                      });
                                    },
                                  ),
                                if (_sharedProject == null &&
                                    _selectedRecurrence !=
                                        HabitRecurrence.none &&
                                    _selectedRecurrence !=
                                        HabitRecurrence.chooseNext)
                                  TimeOffField(
                                    db: widget.aufgabenRepository.database,
                                    projectId: _selectedProjectId,
                                    changes: _timeOffChoices,
                                  ),
                                if (_selectedProjectId.isNotEmpty)
                                  PrivateContentSwitch(
                                    value: _private,
                                    onChanged:
                                        _isSaving
                                            ? null
                                            : (v) =>
                                                setState(() => _private = v),
                                  ),
                                if (!widget.lockProject &&
                                    SharingScope.maybeOf(context) != null)
                                  TextButton.icon(
                                    icon: const Icon(Icons.group_add_outlined),
                                    label: const Text(
                                      'Geteilte Kategorie oder Projekt wählen',
                                    ),
                                    onPressed:
                                        _isSaving
                                            ? null
                                            : () async {
                                              final target =
                                                  await chooseSharedProject(
                                                    context,
                                                  );
                                              if (target != null && mounted) {
                                                setState(() {
                                                  _selectedProjectId = '';
                                                  _private = false;
                                                  _sharedProject = target;
                                                });
                                              }
                                            },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Card(
                        margin: EdgeInsets.zero,
                        child: ExpansionTile(
                          key: const ValueKey('create-rules'),
                          controller: _rulesTileController,
                          maintainState: true,
                          title: const Text('Regeln bei ausbleibender Antwort'),
                          subtitle: const Text(
                            'Optional · was soll automatisch passieren?',
                          ),
                          childrenPadding: const EdgeInsets.all(16),
                          children: [
                            MissedPolicyField(
                              selectedPolicy: _selectedMissedPolicy,
                              selectedConsequence: _selectedMissedConsequence,
                              selectedPostBufferBehavior:
                                  _selectedPostBufferBehavior,
                              bufferDays: _missedBufferDays,
                              maxCarryoverCount: _maxCarryoverCount,
                              usesThreeStateCapture: _usesThreeStateCapture,
                              policyRule:
                                  rules[TaskConfigurationField.missedPolicy]!,
                              consequenceRule:
                                  rules[TaskConfigurationField
                                      .missedConsequence]!,
                              bufferDaysRule:
                                  rules[TaskConfigurationField.bufferDays]!,
                              postBufferBehaviorRule:
                                  rules[TaskConfigurationField
                                      .postBufferBehavior]!,
                              maxCarryoverCountRule:
                                  rules[TaskConfigurationField
                                      .maxCarryoverCount]!,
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CreationModeIntro extends StatelessWidget {
  const _CreationModeIntro({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _DailyHabitInfo extends StatelessWidget {
  const _DailyHabitInfo();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Rhythmus: Täglich\nTageswechsel aktuell um 00:00 Uhr. Später in den allgemeinen Einstellungen änderbar.',
          style: Theme.of(context).textTheme.bodyMedium,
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

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
