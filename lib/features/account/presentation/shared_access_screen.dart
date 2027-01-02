import 'dart:convert';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/features/account/presentation/shared_project_target.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/settings/personal_reminders.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/content_transfer_dialog.dart';
import 'package:momentum/features/account/presentation/people_screen.dart';
import 'package:momentum/features/account/presentation/sharing_directory.dart';
import 'package:momentum/features/account/presentation/sharing_rights.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_calculation.dart';
import 'package:momentum/features/aufgaben/presentation/aufgabe_hinzufuegen_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/past_answer_dialog.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/presentation/project_goals_panel.dart';
import 'package:momentum/features/projekte/presentation/project_activity_screen.dart';
import 'package:uuid/uuid.dart';

import 'package:momentum/core/settings/checklist_density.dart';
import 'package:momentum/core/theme/hex_color.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/projekte/presentation/project_edit_screen.dart';
import 'package:momentum/features/projekte/presentation/widgets/project_card.dart';

part 'shared_day.dart';
part 'shared_task_row.dart';
part 'sharing_overview.dart';

typedef _SharedTarget = ({SharedRow entry, Map<String, Object?> fields});
typedef _SharedAnswer =
    ({_SharedTarget target, DateTime day, DateTime performedOn});

String _answerAccess(SharedRow entry) =>
    entry['record']['status'] == 'pending' ? 'recording' : 'correction';

bool _canAnswerShared(SharedRow entry, {bool feed = false}) {
  if (entry['record'] is! Map) return false;
  final access = _answerAccess(entry);
  final path = entry['${access}Path'];
  // Day projections express the permission through the grant path alone.
  // A readTask result additionally carries an explicit per-entry decision.
  final allowed = entry[access == 'recording' ? 'canRecord' : 'canCorrect'];
  return entry['canRecord'] != false &&
      (allowed == true || (feed && allowed == null)) &&
      path is String &&
      path.isNotEmpty &&
      entry['${access}Version'] is int;
}

Map<String, Object?> _sharedAnswerFields(SharedRow entry) {
  final row = _map(entry['record']);
  final access = _answerAccess(entry);
  return {
    'taskId': row['task_id'],
    'entryId': row['id'],
    'grantId': entry['${access}Path'],
    'grantVersion': entry['${access}Version'],
    'baseRevision': row['revision'],
    if (entry['virtual'] == true) ...{
      'virtual': true,
      'scheduledDay': row['scheduled_date'],
    },
  };
}

/// Feed and detail rows share the authorized record and access paths. A
/// different date needs its own record, permission, and revision from Spark.
Future<_SharedAnswer?> _sharedAnswerDay(
  BuildContext context, {
  required AccountSync sync,
  required String owner,
  required String? grantId,
  required SharedRow task,
  required SharedRow initial,
  required bool boolean,
  required bool? answer,
  required TaskValueInput? measured,
  DateTime? alternativePerformedOn,
}) async {
  final date = DateTime.parse(initial['record']['scheduled_date']);
  final today = DateUtils.dateOnly(DateTime.now());
  final accessRevision = sync.sharingRevision;
  final dayRevision = sync.dayRevision;
  final taskId = task['id'];
  final success =
      boolean ? answer == (task['success_value'] == 1) : answer == true;

  bool writable(SharedRow entry, DateTime day) {
    final row = _map(entry['record']);
    final feed = identical(entry, initial) && entry['entry'] == row['id'];
    return row['task_id'] == taskId &&
        row['scheduled_date'] == dayKey(day) &&
        row['revision'] is int &&
        row['id'] is String &&
        entry['waiting'] != true &&
        entry['pendingSync'] != true &&
        _canAnswerShared(entry, feed: feed);
  }

  Future<bool> pending(SharedRow entry) async {
    final journal = await sync.database.accountJournal();
    return (await journal.pendingSharedEntries()).any(
      (change) =>
          change['owner'] == owner &&
          change['entryId'] == entry['record']['id'],
    );
  }

  AnswerDay<_SharedTarget> describe(SharedRow entry) {
    final row = _map(entry['record']);
    final value = entry['value'];
    final existing =
        value == null ? null : sync.database.taskEntryValues.map(_map(value));
    final previous =
        existing != null
            ? formatAnswerMeasurement(
              existing.numberValue ?? existing.durationSeconds?.toDouble(),
              existing.timeMinutes,
              existing.dayOffset,
              existing.unitLabel,
            )
            : formatAnswerStatus(
              status: row['status'],
              yesNo: boolean,
              answer: switch (row['checkbox_value'] ?? entry['answer']) {
                1 || true => true,
                0 || false => false,
                _ => null,
              },
              origin: row['resolution_origin'],
            );
    return AnswerDay(
      (entry: entry, fields: _sharedAnswerFields(entry)),
      currentAnswer: previous,
      askPerformedOn:
          success ||
          measured != null &&
              existing == null &&
              alternativePerformedOn == null,
      performedOn:
          alternativePerformedOn ??
          (measured != null && existing != null
              ? DateTime.tryParse(row['performed_on'] ?? '') ??
                  DateTime.parse(row['scheduled_date'])
              : null),
    );
  }

  if (!writable(initial, date)) return null;
  final first = describe(initial);
  if (!date.isBefore(today)) {
    return (
      target: first.target,
      day: date,
      performedOn: first.performedOn ?? today,
    );
  }
  final choice = await confirmPastAnswer<_SharedTarget>(
    context,
    initialDay: date,
    today: today,
    taskName: task['name'],
    answerLabel:
        measured != null
            ? formatAnswerMeasurement(
              measured.numberValue ?? measured.durationSeconds?.toDouble(),
              measured.timeMinutes,
              measured.dayOffset,
              task['value_unit_label'] ?? '',
            )
            : answer == null
            ? 'Wieder öffnen'
            : !boolean
            ? 'Erledigt'
            : answer
            ? 'Ja'
            : 'Nein',
    initial: first,
    loadDay: (day) async {
      if (alternativePerformedOn != null ||
          sync.sharingRevision != accessRevision) {
        return null;
      }
      final result = await sync.readSharedContent('readTask', {
        'owner': owner,
        'grantId': grantId,
        'taskId': taskId,
        'day': dayKey(day),
      });
      final other = _map(result['task']);
      for (final field in [
        'id',
        'task_type',
        'erfassungsmodus',
        'success_value',
        'value_type',
        'value_unit_key',
        'value_unit_label',
      ]) {
        if (other[field] != task[field]) return null;
      }
      // Older pending rows can accompany the requested day. Never fall back
      // to one of them when the selected occurrence is absent or not shared.
      final rows =
          (result['entries'] as List)
              .map(_map)
              .where((e) => e['record']['scheduled_date'] == dayKey(day))
              .toList();
      if (rows.length != 1 ||
          !writable(rows.single, day) ||
          await pending(rows.single) ||
          !context.mounted ||
          sync.sharingRevision != accessRevision) {
        return null;
      }
      return describe(rows.single);
    },
  );
  if (choice == null || !context.mounted) return null;
  final entry = choice.target.entry;
  if (await pending(entry) ||
      !writable(entry, choice.day) ||
      !mapEquals(choice.target.fields, _sharedAnswerFields(entry)) ||
      sync.sharingRevision != accessRevision ||
      sync.dayRevision != dayRevision) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Der Eintrag hat sich geändert. Bitte nach dem Abgleich erneut öffnen.',
          ),
        ),
      );
    }
    return null;
  }
  return (
    target: choice.target,
    day: choice.day,
    performedOn: choice.performedOn ?? choice.day,
  );
}

class _SharedContentScreen extends StatefulWidget {
  const _SharedContentScreen({
    required this.scope,
    required this.grant,
    this.taskId,
    this.date,
  });

  final SharingScope scope;
  final Map<String, dynamic> grant;
  final String? taskId;
  final DateTime? date;

  @override
  State<_SharedContentScreen> createState() => _SharedContentScreenState();
}

class _SharedContentScreenState extends State<_SharedContentScreen> {
  TimeOffIndex _breaks = const TimeOffIndex([]);
  bool _onBreak(Map<String, dynamic> entry) =>
      entry['isExcused'] == true ||
      (!_breaks.isEmpty &&
          _breaks.excludes(
            'shared:${widget.grant['owner']}:${widget.taskId}',
            DateTime.parse(_map(entry['record'])['scheduled_date'] as String),
          ));

  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic>? _task;
  ProjectGoalResult? _goals;
  Map<String, dynamic> _goalReadings = {};
  String? _title;
  String? _error;
  String? _after;
  bool _busy = false;
  bool _canCreate = false;
  bool _category = false;
  int? _grantVersion;
  Map<String, dynamic> _actions = {};
  int? _accessRevision;
  bool _reload = false;
  final _submitted = <String, String>{};

  String get _cacheKey =>
      'share:${widget.grant['grantId']}:${widget.taskId ?? widget.grant['objectId'] ?? 'project'}:${dayKey(_date)}';

  late final _date = widget.date ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _accessRevision = widget.scope.sync.sharingRevision;
    widget.scope.sync.addListener(_accessChanged);
    _run(_load);
  }

  void _accessChanged() {
    final revision = widget.scope.sync.sharingRevision;
    if (revision == _accessRevision || !mounted) return;
    _accessRevision = revision;
    setState(() {
      _rows = [];
      _goals = null;
      _goalReadings = {};
      _actions = {};
      _canCreate = false;
    });
    if (!_busy) {
      _run(_load);
    } else {
      _reload = true;
    }
  }

  @override
  void dispose() {
    widget.scope.sync.removeListener(_accessChanged);
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } on SparkException catch (error) {
      _error = _sharingError(error);
      if (error.code == 'permission-denied' || error.code == 'not-found') {
        _rows = [];
        _goals = null;
        _goalReadings = {};
        _actions = {};
        _canCreate = false;
        final journal = await widget.scope.sync.database.accountJournal();
        await journal.discardProjection(_cacheKey);
      }
    } catch (_) {
      _error = 'Der gemeinsame Stand konnte gerade nicht geladen werden.';
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_reload) {
          _reload = false;
          _run(_load);
        }
      }
    }
  }

  Future<void> _load({bool next = false}) async {
    final taskId = widget.taskId;
    final revision = _accessRevision;
    final journal = await widget.scope.sync.database.accountJournal();
    final action = taskId == null ? 'readProject' : 'readTask';
    final fields = <String, Object?>{
      'grantId': widget.grant['grantId'],
      if (taskId == null) 'projectId': widget.grant['objectId'],
      if (taskId != null) 'owner': widget.grant['owner'],
      if (taskId != null) 'taskId': taskId,
      if (taskId != null) 'day': dayKey(_date),
      if (next) 'after': _after,
    };
    Map<String, dynamic> result;
    try {
      result = await widget.scope.sync.readSharedContent(action, fields);
      if (!mounted || revision != _accessRevision) return;
      if (!next) await journal.cacheProjection(_cacheKey, result);
    } on SparkException catch (error) {
      if (next ||
          !const {
            'unavailable',
            'deadline-exceeded',
            'internal',
          }.contains(error.code)) {
        rethrow;
      }
      final cached = await journal.cachedProjection(_cacheKey);
      if (cached == null) rethrow;
      result = cached;
      _error = 'Zuletzt abgeglichener Stand';
    }
    if (!mounted || revision != _accessRevision) return;
    _task = taskId == null ? null : _map(result['task']);
    if (taskId == null) {
      _category = result['isCategory'] == true;
      _goals = null;
      _goalReadings = {};
      if (result['goalHistoryTooLarge'] == true) {
        _error =
            'Der Messverlauf ist für die Freigabe zu groß. Die aktuellen Zielwerte bleiben sichtbar.';
      }
      try {
        if (result['goals'] case final String text) {
          _goals = ProjectGoalResult.fromJson(jsonDecode(text));
        }
        if (result['goalReadings'] case final String text) {
          final history = jsonDecode(text) as Map<String, dynamic>;
          for (final rows in history.values) {
            for (final r in rows as List) {
              parseGoalDay(r['day'] as String);
              if (r['value'] is! String) throw const FormatException();
            }
          }
          _goalReadings = history;
        }
      } catch (_) {
        _error = 'Ein Teil der Projektziele konnte nicht geladen werden.';
      }
    }
    _actions = {
      for (final key in [
        'editPath',
        'editVersion',
        'removePath',
        'removeVersion',
      ])
        key: result[key],
    };
    _title = (_task?['name'] ?? result['name']) as String?;
    _canCreate =
        (result['canCreate'] ?? widget.grant['rights']?['create']) == true;
    _grantVersion =
        ((result['grantVersion'] ?? widget.grant['version']) as num?)?.toInt();
    _after = result['after'] as String?;
    final page = (result[taskId == null ? 'tasks' : 'entries'] as List).map(
      _map,
    );
    _rows = next ? [..._rows, ...page] : page.toList();
    if (taskId != null) {
      _breaks = await TimeOffIndex.load(widget.scope.sync.database);
      if (!mounted || revision != _accessRevision) return;
      await PersonalReminders.cancel(
        widget.scope.sync.uid,
        _rows
            .where(
              (entry) =>
                  _onBreak(entry) ||
                  _map(entry['record'])['status'] != 'pending',
            )
            .map((entry) => _map(entry['record']))
            .map((entry) => entry['id'] as String),
      );
    }
  }

  Future<bool> _record(
    Map<String, dynamic> entry, {
    bool? completed,
    bool? answer,
    bool boolean = false,
    TaskValueInput? measured,
    DateTime? performedOn,
  }) async {
    if (_busy || _task == null || !_rows.contains(entry)) return false;
    final choice = await _sharedAnswerDay(
      context,
      sync: widget.scope.sync,
      owner: widget.grant['owner'],
      grantId: widget.grant['grantId'],
      task: _task!,
      initial: entry,
      boolean: boolean,
      answer:
          boolean
              ? answer
              : completed == true
              ? true
              : null,
      measured: measured,
      alternativePerformedOn: performedOn,
    );
    if (!mounted || choice == null || !_rows.contains(entry)) return false;
    final redirected = dayKey(choice.day) != entry['record']['scheduled_date'];
    entry = choice.target.entry;
    final row = _map(entry['record']);
    final mode =
        measured != null
            ? 'recordValue'
            : boolean
            ? 'recordBoolean'
            : 'recordCheckbox';
    final answered =
        measured != null || (boolean ? answer != null : completed == true);
    final token =
        '${row['id']}:${row['revision']}:$mode:$completed:$answer:${measured?.numberValue}:'
        '${measured?.timeMinutes}:${measured?.dayOffset}:${dayKey(choice.performedOn)}';
    final captureTime =
        measured == null ? null : widget.scope.sync.calibratedCaptureTime();
    final pendingValue =
        measured == null
            ? null
            : _measurementInputLabel(
              context,
              measured,
              _task?['value_unit_label'] as String? ?? '',
            );
    var queued = false;
    await _run(() async {
      final operation = _submitted.putIfAbsent(token, () => const Uuid().v4());
      await widget.scope.sync.queueSharingRequest(operation, {
        'action': mode,
        'owner': widget.grant['owner'],
        ...choice.target.fields,
        'performedOn': dayKey(choice.performedOn),
        'operation': operation,
        if (mode == 'recordCheckbox') 'completed': completed,
        if (boolean) 'answer': answer,
        if (measured != null)
          'value': {
            'numberValue': measured.numberValue,
            'durationSeconds': measured.durationSeconds,
            'timeMinutes': measured.timeMinutes,
            'dayOffset': measured.dayOffset,
          },
        if (captureTime != null) 'captureAt': captureTime,
      });
      queued = true;
      _submitted.remove(token);
      final success =
          boolean
              ? answer == (_task?['success_value'] == 1)
              : completed == true;
      row['status'] =
          !answered
              ? 'pending'
              : measured != null
              ? 'recorded'
              : success
              ? 'success'
              : 'failure';
      row['checkbox_value'] =
          boolean && answer != null
              ? (answer ? 1 : 0)
              : completed == true
              ? 1
              : null;
      entry['waiting'] = true;
      entry['pendingValue'] = pendingValue;
      final journal = await widget.scope.sync.database.accountJournal();
      await journal.cacheProjection(_cacheKey, {
        'task': _task,
        'entries': _rows,
        'after': _after,
      });
      if (await widget.scope.sync.syncNow()) {
        await _load();
      } else if (await journal.requestWasRejected(operation)) {
        queued = false;
        await journal.discardProjection(_cacheKey);
        _rows = [];
        _error =
            'Diese Änderung konnte mit dem aktuellen Zugriff oder Eintrag nicht übernommen werden.';
      } else {
        _error = 'Auf diesem Gerät gespeichert · Abgleich ausstehend';
      }
    });
    if (queued && redirected) measured?.savedOnAnotherDay();
    return queued;
  }

  Future<void> _modify(String action) => _modifyShared(
    context,
    widget.scope,
    widget.taskId!,
    _title ?? '',
    _actions,
    action,
  );

  Future<void> _newProjectContent() async {
    final version = _grantVersion;
    if (!_canCreate || version == null || _title == null) return;
    final sync = widget.scope.sync;
    var queued = false;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => AufgabeHinzufuegenScreen(
              aufgabenRepository: AufgabenRepository(sync.database),
              projectRepository: ProjectRepository(sync.database),
              sharedProject: SharedProjectTarget(
                widget.scope,
                widget.grant['objectId'],
                widget.grant['grantId'],
                widget.grant['owner'],
                _title!,
                version,
              ),
              lockProject: true,
              creationMode: TaskCreationMode.advanced,
              onSaved: () async {
                queued = true;
              },
            ),
      ),
    );
    if (!queued || !mounted) return;
    await _run(() async {
      if (await widget.scope.sync.syncNow()) {
        await _load();
      } else {
        _error = 'Auf diesem Gerät gespeichert · Abgleich ausstehend';
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_title ?? widget.grant['title'] as String)),
    body: RefreshIndicator(
      onRefresh: () => _run(_load),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: MomentumSpacing.formInsets(context),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?)
            Semantics(liveRegion: true, child: Text(error)),
          if (_actions['editPath'] != null || _actions['removePath'] != null)
            Wrap(
              children: [
                if (_actions['editPath'] != null)
                  TextButton(
                    onPressed: _busy ? null : () => _modify('edit'),
                    child: const Text('Name bearbeiten'),
                  ),
                if (_actions['removePath'] != null)
                  TextButton(
                    onPressed: _busy ? null : () => _modify('remove'),
                    child: const Text('In den Papierkorb'),
                  ),
              ],
            ),
          if (widget.taskId == null &&
              widget.grant['objectId'] != null &&
              widget.grant['owner'] != null)
            OutlinedButton.icon(
              icon: const Icon(Icons.bar_chart_outlined),
              label: const Text('Erledigungen und Beiträge'),
              onPressed:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder:
                          (_) => ProjectActivityScreen(
                            repo: ProjectRepository(widget.scope.sync.database),
                            scope: widget.scope,
                            owner: widget.grant['owner'],
                            title: _title ?? 'Geteiltes Projekt',
                            projectId: widget.grant['objectId'],
                          ),
                    ),
                  ),
            ),
          if (_goals case final goals?) ...[
            const SizedBox(height: 12),
            GoalProgressView(
              result: goals,
              actions: (i) {
                final rows = _goalReadings['$i'] as List?;
                if (rows == null || rows.isEmpty) return null;
                return ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('Verlauf (${rows.length})'),
                  children: [
                    for (final reading in rows.reversed)
                      ListTile(
                        title: Text(reading['value']),
                        subtitle: Text(
                          displayGoalDay(parseGoalDay(reading['day'])),
                        ),
                      ),
                  ],
                );
              },
            ),
            const Divider(height: 36),
            Text(
              'Projektinhalte',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
          ],
          if (widget.taskId == null && _canCreate) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : _newProjectContent,
              icon: const Icon(Icons.add),
              label: const Text('Aufgabe oder Habit erstellen'),
            ),
            OutlinedButton(
              onPressed:
                  _busy
                      ? null
                      : () => showDialog<void>(
                        context: context,
                        builder:
                            (_) => ContentTransferDialog(
                              scope: widget.scope,
                              owner: widget.grant['owner'] as String,
                              grant: widget.grant['grantId'] as String,
                              project: widget.grant['objectId'] as String,
                              projectName: _title ?? 'Projekt',
                            ),
                      ),
              child: const Text('Eigene Inhalte kopieren oder verschieben'),
            ),
          ],
          if (!_category && _rows.isEmpty && !_busy && _error == null)
            Text(
              widget.taskId == null
                  ? 'Hier sind noch keine Aufgaben freigegeben.'
                  : 'Für diesen Inhalt sind keine Einträge sichtbar.',
            ),
          if (widget.taskId == null)
            SharedDayBuilder(
              date: _date,
              builder: (context, day) {
                final children = day.projects.where(
                  (p) =>
                      p['owner'] == widget.grant['owner'] &&
                      p['categoryId'] == widget.grant['objectId'],
                );
                final entries = day.items.where(
                  (item) =>
                      item['owner'] == widget.grant['owner'] &&
                      item['project'] == widget.grant['objectId'],
                );
                final activeIds =
                    entries
                        .map((item) => item['taskId'] ?? item['bundleId'])
                        .toSet();
                return Column(
                  children: [
                    if (day.notice != null) day.notice!,
                    for (final child in children)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: day.projectCard(
                          context,
                          child,
                          ProjectRepository(widget.scope.sync.database),
                        ),
                      ),
                    if (_category &&
                        children.isEmpty &&
                        entries.isEmpty &&
                        _rows.isEmpty &&
                        !_busy &&
                        _error == null)
                      const Text('Noch keine Inhalte in dieser Kategorie.'),
                    for (final item in entries) day.task(item),
                    for (final row in _rows)
                      if (!activeIds.contains(row['id']))
                        ListTile(
                          title: Text(row['name'] as String),
                          trailing: const Icon(Icons.chevron_right),
                          onTap:
                              () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder:
                                      (_) =>
                                          row['type'] == 'bundle'
                                              ? _SharedBundleScreen(
                                                scope: widget.scope,
                                                grant: widget.grant,
                                                bundleId: row['id'] as String,
                                              )
                                              : _SharedContentScreen(
                                                scope: widget.scope,
                                                grant: widget.grant,
                                                taskId: row['id'] as String,
                                              ),
                                ),
                              ),
                        ),
                  ],
                );
              },
            )
          else
            for (final row in _rows) _entry(row),
          if (_after != null)
            TextButton(
              onPressed: _busy ? null : () => _run(() => _load(next: true)),
              child: const Text('Mehr laden'),
            ),
        ],
      ),
    ),
  );

  Widget _entry(Map<String, dynamic> entry) {
    final row = _map(entry['record']);
    final status = row['status'];
    final completed = status == 'success' && row['checkbox_value'] == 1;
    final mode = _task?['erfassungsmodus'];
    final boolean =
        mode == 'three_state' ||
        (mode == 'checkbox' && _task?['task_type'] == 'habit');
    final enabled = _canAnswerShared(entry);
    final day = DateTime.parse(row['scheduled_date'] as String);
    final date = MaterialLocalizations.of(context).formatMediumDate(day);
    final note = row['note'] as String? ?? '';
    final description = switch (status) {
      'success' => 'Erledigt',
      'failure' => 'Nein',
      'recorded' => 'Erfasst',
      'no_entry' => 'Kein Eintrag',
      _ => entry['virtual'] == true ? 'Freiwilliger Eintrag' : 'Offen',
    };
    final waiting = entry['waiting'] == true;
    final children = <Widget>[
      ListTile(
        title: Text(date),
        subtitle: Text(
          [
            description,
            if (entry['ownerOnly'] case final String reason) reason,
            if (entry['isExcused'] == true)
              'Gemeinsam ausgesetzt · ohne Wertung'
            else if (_onBreak(entry))
              'Nur für mich ausgesetzt · ohne Wertung',
            if (note.isNotEmpty) note,
            if (entry['both'] == true)
              'Beide bestätigt'
            else if (entry['completionLabel'] case final String actor)
              actor,
            if (entry['correctionLabel'] case final String actor)
              actor == 'Du' ? 'Von dir korrigiert' : 'Korrigiert von $actor',
            if (waiting) 'Abgleich ausstehend',
            if (entry['pendingValue'] case final String label when waiting)
              label,
          ].join('\n'),
        ),
        trailing:
            mode == 'checkbox' && !boolean
                ? Checkbox(
                  value: completed,
                  semanticLabel: '$date · $description',
                  onChanged:
                      !enabled || _busy || waiting
                          ? null
                          : (value) => _record(entry, completed: value!),
                )
                : null,
      ),
    ];
    if (status == 'pending' &&
        !_onBreak(entry) &&
        entry['virtual'] != true &&
        PersonalReminders.available) {
      children.add(
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed:
                () => PersonalReminders.edit(
                  context,
                  uid: widget.scope.sync.uid,
                  entry: row['id'] as String,
                  day: day,
                ),
            icon: const Icon(Icons.notifications_none),
            label: const Text('Persönliche Erinnerung'),
          ),
        ),
      );
    }
    if (boolean) {
      children.add(
        Wrap(
          spacing: 8,
          children: [
            for (final (label, answer) in const [('Ja', true), ('Nein', false)])
              ChoiceChip(
                label: Text(label),
                selected: row['checkbox_value'] == (answer ? 1 : 0),
                onSelected:
                    !enabled || _busy || waiting
                        ? null
                        : (selected) => _record(
                          entry,
                          answer: selected ? answer : null,
                          boolean: true,
                        ),
              ),
          ],
        ),
      );
    }
    if (mode == 'value' && _task != null) {
      final db = widget.scope.sync.database;
      final task = db.aufgaben.map(
        transferAccountRow('aufgaben', _task!, upload: false)!,
      );
      final valueData = entry['value'];
      final value =
          valueData == null ? null : db.taskEntryValues.map(_map(valueData));
      if (enabled && !waiting) {
        children.add(
          ValueTaskInput(
            key: ValueKey(row['id']),
            task: TaskForDate(
              task: task,
              project: null,
              entryValue: value,
              entry: db.taskEntries.map(
                transferAccountRow('task_entries', row, upload: false)!,
              ),
            ),
            scheduledDate: day,
            onSave: (input) async {
              if (!await _record(entry, measured: input)) {
                throw StateError('Der Wert wurde nicht gespeichert.');
              }
            },
          ),
        );
      } else if (!waiting && value != null) {
        children.add(Text(_measurementLabel(context, value)));
      }
      final alternatives = (entry['alternatives'] as List? ?? const []).map(
        _map,
      );
      if (alternatives.isNotEmpty) {
        children.add(const Text('Abweichende Eingaben'));
        for (final alternative in alternatives) {
          final candidate = db.taskEntryValues.map(_map(alternative['value']));
          final performedOn = DateTime.tryParse(
            alternative['performedOn'] as String? ?? '',
          );
          children.add(
            ListTile(
              key: ValueKey(alternative['id']),
              title: Text(_measurementLabel(context, candidate)),
              subtitle:
                  performedOn == null
                      ? null
                      : Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(performedOn),
                      ),
              trailing:
                  !enabled || _busy || waiting
                      ? null
                      : IconButton(
                        icon: const Icon(Icons.swap_horiz),
                        tooltip: 'Diese Eingabe verwenden',
                        onPressed:
                            () => _record(
                              entry,
                              measured: _measurementInput(candidate),
                              performedOn: performedOn ?? day,
                            ),
                      ),
            ),
          );
        }
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

TaskValueInput _measurementInput(TaskEntryValue value) {
  if (value.timeMinutes case final minutes?) {
    return TaskValueInput.time(minutes: minutes, dayOffset: value.dayOffset);
  }
  if (value.durationSeconds case final seconds?) {
    return TaskValueInput.duration(
      numberValue: value.numberValue!,
      durationSeconds: seconds,
    );
  }
  return TaskValueInput.number(value.numberValue!);
}

String _measurementLabel(BuildContext context, TaskEntryValue value) {
  if (value.timeMinutes case final minutes?) {
    return _measurementTimeLabel(context, minutes, value.dayOffset);
  }
  return '${value.numberValue ?? value.durationSeconds ?? ''} ${value.unitLabel}'
      .trim();
}

String _measurementInputLabel(
  BuildContext context,
  TaskValueInput value,
  String unitLabel,
) {
  if (value.timeMinutes case final minutes?) {
    return _measurementTimeLabel(context, minutes, value.dayOffset);
  }
  return '${value.numberValue ?? value.durationSeconds ?? ''} $unitLabel'
      .trim();
}

String _measurementTimeLabel(BuildContext context, int minutes, int dayOffset) {
  final time = TimeOfDay(
    hour: minutes ~/ 60,
    minute: minutes % 60,
  ).format(context);
  return dayOffset == 1 ? '$time (+1 Tag)' : time;
}

class _SharedBundleScreen extends StatefulWidget {
  const _SharedBundleScreen({
    required this.scope,
    required this.grant,
    required this.bundleId,
    this.initialDate,
  });

  final SharingScope scope;
  final Map<String, dynamic> grant;
  final String bundleId;
  final DateTime? initialDate;

  @override
  State<_SharedBundleScreen> createState() => _SharedBundleScreenState();
}

class _SharedBundleScreenState extends State<_SharedBundleScreen> {
  late DateTime _day = widget.initialDate ?? DateTime.now();
  late Future<String> _result = _load();
  int? _revision;

  @override
  void initState() {
    super.initState();
    _revision = widget.scope.sync.sharingRevision;
    widget.scope.sync.addListener(_checkAccess);
  }

  void _checkAccess() {
    final revision = widget.scope.sync.sharingRevision;
    if (mounted && revision != _revision) {
      setState(() {
        _revision = revision;
        _result = _load();
      });
    }
  }

  @override
  void dispose() {
    widget.scope.sync.removeListener(_checkAccess);
    super.dispose();
  }

  Future<String> _load() async {
    try {
      final result = await widget.scope.call('readBundle', {
        'bundleId': widget.bundleId,
        'grantId': widget.grant['grantId'],
        'day': dayKey(_day),
      });
      if (result['status'] == 'missingAccess') {
        return 'Für diesen Tag fehlen freigegebene Daten.';
      }
      if (result['status'] != 'available') return 'Kein Wert für diesen Tag.';
      final db = widget.scope.sync.database;
      final version = db.taskValueBundleVersions.map(
        transferAccountRow(
          'task_value_bundle_versions',
          _map(result['version']),
          upload: false,
        )!,
      );
      TaskForDate source(Object? raw) {
        final row = _map(raw);
        return TaskForDate(
          task: db.aufgaben.map(
            transferAccountRow('aufgaben', _map(row['task']), upload: false)!,
          ),
          entry: db.taskEntries.map(
            transferAccountRow(
              'task_entries',
              _map(row['entry']),
              upload: false,
            )!,
          ),
          entryValue: db.taskEntryValues.map(_map(row['value'])),
          project: null,
        );
      }

      final value = calculateTaskValueBundle(
        version: version,
        firstTask: source(result['first']),
        secondTask: source(result['second']),
      );
      if (value == null) return 'Für diesen Tag ist kein Ergebnis berechenbar.';
      if (value.durationSeconds case final seconds?) {
        final absolute = Duration(seconds: seconds.abs());
        final sign = seconds < 0 ? '−' : '';
        return '$sign${absolute.inHours} h ${absolute.inMinutes.remainder(60)} min';
      }
      final number = value.numberValue?.toStringAsFixed(2).replaceAll('.', ',');
      return number == null
          ? 'Kein Wert für diesen Tag.'
          : '$number ${value.unitLabel}'.trim();
    } on SparkException catch (error) {
      return _sharingError(error);
    } catch (_) {
      return 'Der gemeinsame Stand konnte gerade nicht geladen werden.';
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gemeinsames Bündel')),
    body: ListView(
      padding: MomentumSpacing.formInsets(context),
      children: [
        OutlinedButton(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _day,
              firstDate: DateTime(1900),
              lastDate: DateTime(2200),
            );
            if (picked == null || !mounted) return;
            setState(() {
              _day = picked;
              _result = _load();
            });
          },
          child: Text(MaterialLocalizations.of(context).formatFullDate(_day)),
        ),
        FutureBuilder<String>(
          future: _result,
          builder:
              (context, snapshot) =>
                  snapshot.connectionState == ConnectionState.done
                      ? Semantics(
                        liveRegion: true,
                        child: Text(snapshot.data ?? 'Kein Eintrag.'),
                      )
                      : const LinearProgressIndicator(),
        ),
      ],
    ),
  );
}

Map<String, dynamic> _map(Object? value) =>
    (value as Map).cast<String, dynamic>();

String _sharingError(SparkException error) => switch (error.code) {
  'permission-denied' ||
  'not-found' => 'Diese Freigabe ist nicht mehr verfügbar.',
  'failed-precondition' =>
    'Der Stand hat sich geändert. Aktualisiere die Ansicht.',
  _ => 'Der Abgleich ist gerade nicht erreichbar.',
};
Future<void> _modifyShared(
  BuildContext context,
  SharingScope scope,
  String taskId,
  String title,
  SharedRow actions,
  String action,
) async {
  final remove = action == 'remove';
  var name = title;
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (context) => AlertDialog(
          title: Text(
            remove ? 'In den Papierkorb verschieben?' : 'Name bearbeiten',
          ),
          scrollable: true,
          content:
              remove
                  ? Text(
                    '„$name“ wird für alle in den Papierkorb des Projekteigentümers verschoben.',
                  )
                  : TextFormField(
                    initialValue: name,
                    onChanged: (value) => name = value,
                    autofocus: true,
                    maxLength: 200,
                    decoration: const InputDecoration(labelText: 'Name'),
                  ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(remove ? 'Verschieben' : 'Speichern'),
            ),
          ],
        ),
  );
  if (!context.mounted || ok != true || name.trim().isEmpty) return;
  if (actions['${action}Path'] == null || actions['${action}Version'] == null) {
    return;
  }
  final id = const Uuid().v4();
  await scope.sync.queueSharingRequest(id, {
    'action': action,
    'operation': id,
    'taskId': taskId,
    'name': name.trim(),
    'grantId': actions['${action}Path'],
    'grantVersion': actions['${action}Version'],
  });
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Änderung vorgemerkt. Sie erscheint nach dem Abgleich mit dem Eigentümer.',
        ),
      ),
    );
  }
}
