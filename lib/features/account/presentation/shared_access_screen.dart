import 'dart:convert';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/settings/personal_reminders.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/content_transfer_dialog.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_calculation.dart';
import 'package:momentum/features/aufgaben/presentation/aufgabe_hinzufuegen_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_entry_dialogs.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:uuid/uuid.dart';

class SharedAccessScreen extends StatelessWidget {
  const SharedAccessScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Gemeinsame Inhalte'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Einladungen'),
            Tab(text: 'Freigaben'),
            Tab(text: 'Übernahmen'),
          ],
        ),
      ),
      body: const TabBarView(
        children: [
          _SharingList(invites: true),
          _SharingList(invites: false),
          ContentTransferList(),
        ],
      ),
    ),
  );
}

class _SharingList extends StatefulWidget {
  const _SharingList({required this.invites});

  final bool invites;

  @override
  State<_SharingList> createState() => _SharingListState();
}

class _SharingListState extends State<_SharingList> {
  SharingScope? _scope;
  List<Map<String, dynamic>> _records = [];
  bool _busy = false;
  String? _next;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = SharingScope.maybeOf(context);
    if (scope == _scope) return;
    _scope = scope;
    if (scope != null) _run(_load);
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
    } catch (_) {
      _error = 'Der Abgleich ist gerade nicht erreichbar.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool next = false}) async {
    final result = await _scope!.call(
      widget.invites ? 'listInvitations' : 'listGrants',
      {if (next) 'after': _next},
    );
    final rows = (result['results'] as List).map(_map).toList();
    _records = next ? [..._records, ...rows] : rows;
    _next = result['after'] as String?;
  }

  Future<void> _apply(String action, Map<String, dynamic> record) =>
      _run(() async {
        if (widget.invites) {
          await _scope!.call(action, {
            'invitationId': record['invitationId'],
            'offerVersion': record['version'],
          });
        } else {
          await _scope!.call(action, {
            'grantId': record['grantId'],
            'grantVersion': record['version'],
          });
        }
        await _load();
      });

  Future<void> _end(Map<String, dynamic> record) async {
    final leaving = record['incoming'] == true;
    final result = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(leaving ? 'Freigabe verlassen?' : 'Zugriff entziehen?'),
            content: const Text(
              'Diese Freigabe endet. Bestehende Inhalte und Beiträge bleiben erhalten. '
              'Andere gültige Freigaben bleiben wirksam.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(leaving ? 'Verlassen' : 'Zugriff entziehen'),
              ),
            ],
          ),
    );
    if (result == true && mounted) {
      await _apply(leaving ? 'leave' : 'revoke', record);
    }
  }

  Future<void> _rights(Map<String, dynamic> record) async {
    final rights = Map<String, dynamic>.from(_map(record['rights']));
    final labels = {
      'record': 'Erfassen',
      'correct': 'Korrigieren',
      'edit': 'Bearbeiten',
      if (record['kind'] == 'project') ...{
        'create': 'Neue Inhalte erstellen',
        'removeOwn': 'Eigene Inhalte entfernen',
      },
    };
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, update) => AlertDialog(
                  title: const Text('Rechte anpassen'),
                  scrollable: true,
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final e in labels.entries)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(e.value),
                          value: rights[e.key] == true,
                          onChanged:
                              e.key == 'correct' && rights['record'] != true
                                  ? null
                                  : (v) => update(() {
                                    rights[e.key] = v;
                                    if (e.key == 'record' && !v) {
                                      rights['correct'] = false;
                                    }
                                  }),
                        ),
                    ],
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
    if (ok == true && mounted) {
      await _run(() async {
        await _scope!.call('access', {
          'grantId': record['grantId'],
          'grantVersion': record['version'],
          'history': record['history'],
          'rights': rights,
        });
        await _load();
      });
    }
  }

  Future<void> _history(Map<String, dynamic> record) async {
    final enabled = record['history'] != true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              enabled
                  ? 'Bisherigen Verlauf freigeben?'
                  : 'Historie einschränken?',
            ),
            content: Text(
              enabled
                  ? 'Die eingeladene Person erhält Zugriff auf den vorhandenen Verlauf dieses Inhalts.'
                  : 'Für diese Person gilt wieder der Zeitraum seit Freigabe.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Bestätigen'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await _scope!.call('access', {
        'grantId': record['grantId'],
        'grantVersion': record['version'],
        'rights': record['rights'],
        'history': enabled,
      });
      await _load();
    });
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => _run(_load),
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: MomentumSpacing.formInsets(context),
      children: [
        if (_busy) const LinearProgressIndicator(),
        if (_error case final error?)
          Semantics(liveRegion: true, child: Text(error)),
        if (_records.isEmpty && !_busy && _error == null)
          Text(
            widget.invites ? 'Keine Inhaltseinladungen.' : 'Keine Freigaben.',
          ),
        for (final record in _records) _tile(record),
        if (_next != null)
          TextButton(
            onPressed: _busy ? null : () => _run(() => _load(next: true)),
            child: const Text('Mehr laden'),
          ),
      ],
    ),
  );

  Widget _tile(Map<String, dynamic> record) {
    final rights = _map(record['rights']);
    final kind = record['kind'];
    final title = record['title'] as String? ?? 'Inhalt';
    final incoming = record['incoming'] == true;
    final status = switch (record['status']) {
      'pending' => 'Ausstehend',
      'accepted' => 'Angenommen',
      'declined' => 'Abgelehnt',
      'withdrawn' => 'Zurückgezogen',
      'expired' => 'Abgelaufen',
      _ => 'Beendet',
    };
    final access = [
      if (rights['record'] == true) 'Erfassen',
      if (rights['correct'] == true) 'Korrigieren',
      if (rights['edit'] == true) 'Bearbeiten',
      if (rights['create'] == true) 'Neue Inhalte',
      if (rights['removeOwn'] == true) 'Eigene Inhalte entfernen',
    ];
    final canOpen = !widget.invites && incoming && status == 'Angenommen';
    final options = <Widget>[
      if (widget.invites && record['status'] == 'pending')
        if (incoming) ...[
          _button('Annehmen', () => _apply('accept', record)),
          _button('Ablehnen', () => _apply('decline', record)),
        ] else
          _button('Zurückziehen', () => _apply('withdraw', record)),
      if (!widget.invites && record['status'] == 'accepted') ...[
        if (canOpen)
          _button(
            'Öffnen',
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder:
                    (_) =>
                        kind == 'bundle'
                            ? _SharedBundleScreen(
                              scope: _scope!,
                              grant: record,
                              bundleId: record['objectId'] as String,
                            )
                            : _SharedContentScreen(
                              scope: _scope!,
                              grant: record,
                              taskId:
                                  kind == 'task'
                                      ? record['objectId'] as String
                                      : null,
                            ),
              ),
            ),
          ),
        if (!incoming) _button('Rechte anpassen', () => _rights(record)),
        if (!incoming)
          _button(
            record['history'] == true
                ? 'Historie einschränken'
                : 'Historie freigeben',
            () => _history(record),
          ),
        _button(
          incoming ? 'Verlassen' : 'Zugriff entziehen',
          () => _end(record),
        ),
      ],
    ];
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(title),
            subtitle: Text(
              [
                kind == 'project'
                    ? 'Projekt'
                    : kind == 'bundle'
                    ? 'Bündel'
                    : 'Aufgabe oder Habit',
                if (incoming) 'Von ${record['senderName']}' else 'Ausgehend',
                status,
                access.isEmpty ? 'Nur ansehen' : access.join(', '),
                record['history'] == true
                    ? 'Mit bisherigem Verlauf'
                    : 'Seit Freigabe',
                if ((record['sourceTitles'] as List?) case final sources?
                    when sources.isNotEmpty)
                  'Quellen: ${sources.join(', ')}',
              ].join(' · '),
            ),
          ),
          if (options.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Wrap(spacing: 8, children: options),
            ),
        ],
      ),
    );
  }

  Widget _button(String text, VoidCallback action) =>
      TextButton(onPressed: _busy ? null : action, child: Text(text));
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
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic>? _task;
  String? _title;
  String? _error;
  String? _after;
  bool _busy = false;
  bool _canCreate = false;
  int? _grantVersion;
  Map<String, dynamic> _actions = {};
  int? _accessRevision;
  final _submitted = <String, String>{};

  String get _cacheKey =>
      'share:${widget.grant['grantId']}:${widget.taskId ?? 'project'}:${dayKey(_date)}';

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
      _canCreate = false;
    });
    if (!_busy) _run(_load);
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
        final journal = await widget.scope.sync.database.accountJournal();
        await journal.discardProjection(_cacheKey);
      }
    } catch (_) {
      _error = 'Der gemeinsame Stand konnte gerade nicht geladen werden.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load({bool next = false}) async {
    final taskId = widget.taskId;
    final revision = _accessRevision;
    final journal = await widget.scope.sync.database.accountJournal();
    final action = taskId == null ? 'readProject' : 'readTask';
    final fields = <String, Object?>{
      'grantId': widget.grant['grantId'],
      if (taskId != null) 'owner': widget.grant['owner'],
      if (taskId != null) 'taskId': taskId,
      if (taskId != null) 'day': dayKey(_date),
      if (next) 'after': _after,
    };
    Map<String, dynamic> result;
    try {
      result = await widget.scope.call(action, fields);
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
    _canCreate = result['canCreate'] == true;
    _grantVersion = (result['grantVersion'] as num?)?.toInt();
    _after = result['after'] as String?;
    final page = (result[taskId == null ? 'tasks' : 'entries'] as List).map(
      _map,
    );
    _rows = next ? [..._rows, ...page] : page.toList();
    if (taskId != null) {
      await PersonalReminders.cancel(
        widget.scope.sync.uid,
        _rows
            .map((entry) => _map(entry['record']))
            .where((entry) => entry['status'] != 'pending')
            .map((entry) => entry['id'] as String),
      );
    }
  }

  Future<void> _record(
    Map<String, dynamic> entry, {
    bool? completed,
    bool? answer,
    bool boolean = false,
    TaskValueInput? measured,
    DateTime? performedOn,
  }) async {
    final row = _map(entry['record']);
    final date = DateTime.parse(row['scheduled_date'] as String);
    final mode =
        measured != null
            ? 'recordValue'
            : boolean
            ? 'recordBoolean'
            : 'recordCheckbox';
    final answered =
        measured != null || (boolean ? answer != null : completed == true);
    final performed =
        performedOn ??
        (answered ? await selectPerformedOnForPastEntry(context, date) : date);
    if (performed == null || !mounted) return;
    final token =
        '${row['id']}:${row['revision']}:$mode:$completed:$answer:${measured?.numberValue}:'
        '${measured?.timeMinutes}:${measured?.dayOffset}:${dayKey(performed)}';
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
    await _run(() async {
      final path = row['status'] == 'pending' ? 'recording' : 'correction';
      final operation = _submitted.putIfAbsent(token, () => const Uuid().v4());
      await widget.scope.sync.queueSharingRequest(operation, {
        'action': mode,
        'owner': widget.grant['owner'],
        'taskId': widget.taskId,
        'entryId': row['id'],
        'grantId': entry['${path}Path'],
        'grantVersion': entry['${path}Version'],
        'baseRevision': row['revision'],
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
        'performedOn': dayKey(performed),
        if (entry['virtual'] == true) ...{
          'virtual': true,
          'scheduledDay': dayKey(date),
        },
      });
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
        await journal.discardProjection(_cacheKey);
        _rows = [];
        _error =
            'Diese Änderung konnte mit dem aktuellen Zugriff oder Eintrag nicht übernommen werden.';
      } else {
        _error = 'Auf diesem Gerät gespeichert · Abgleich ausstehend';
      }
    });
  }

  Future<void> _modify(String action) async {
    final remove = action == 'remove';
    var name = _title ?? '';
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
    if (!mounted || ok != true || name.trim().isEmpty) return;
    final id = const Uuid().v4();
    await widget.scope.sync.queueSharingRequest(id, {
      'action': action,
      'operation': id,
      'taskId': widget.taskId,
      'name': name.trim(),
      'grantId': _actions['${action}Path'],
      'grantVersion': _actions['${action}Version'],
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Änderung vorgemerkt. Sie erscheint nach dem Abgleich mit dem Eigentümer.',
          ),
        ),
      );
    }
  }

  Future<void> _newProjectContent() async {
    final projectId = widget.grant['objectId'] as String;
    final grantVersion = _grantVersion;
    if (grantVersion == null || _title == null) return;
    final scratch = AppDatabase.forTesting(
      NativeDatabase.memory(),
      account: true,
    );
    var queued = false;
    try {
      final journal = await scratch.accountJournal();
      await scratch.customStatement(
        'INSERT INTO projects (id, name) VALUES (?, ?)',
        [projectId, _title],
      );
      await journal.acknowledge(
        (await journal.nextOperation()).first.operationId,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => AufgabeHinzufuegenScreen(
                aufgabenRepository: AufgabenRepository(scratch),
                projectRepository: ProjectRepository(scratch),
                initialProjectId: projectId,
                lockProject: true,
                creationMode: TaskCreationMode.advanced,
                onSaved: () async {
                  final changes = await journal.nextOperation();
                  final operation = changes.first.operationId;
                  await widget.scope.sync.queueSharingRequest(operation, {
                    'action': 'createProjectContent',
                    'grantId': widget.grant['grantId'],
                    'grantVersion': grantVersion,
                    'operation': operation,
                    'changes': [
                      for (final change in changes)
                        {
                          'table': change.table,
                          'key': change.key,
                          'before': null,
                          'after': transferAccountRow(
                            change.table,
                            change.after,
                            upload: true,
                          ),
                        },
                    ],
                  });
                  queued = true;
                },
              ),
        ),
      );
    } finally {
      await scratch.close();
    }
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
          if (widget.taskId == null && _canCreate) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : _newProjectContent,
              icon: const Icon(Icons.add),
              label: const Text('Neuen Inhalt erstellen'),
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
              child: const Text('Vorhandenen Inhalt hinzufügen'),
            ),
          ],
          if (_rows.isEmpty && !_busy && _error == null)
            Text(
              widget.taskId == null
                  ? 'Hier sind noch keine Aufgaben freigegeben.'
                  : 'Für diesen Inhalt sind keine Einträge sichtbar.',
            ),
          for (final row in _rows)
            widget.taskId == null
                ? ListTile(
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
                )
                : _entry(row),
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
    final enabled =
        status == 'pending'
            ? entry['canRecord'] == true
            : entry['canCorrect'] == true;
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
            onSave: (input) => _record(entry, measured: input),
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
                              performedOn: performedOn,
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

class SharedDayList extends StatefulWidget {
  const SharedDayList({
    required this.date,
    required this.habitsOnly,
    required this.visible,
    required this.onOutgoing,
    this.onSummary,
    super.key,
  });

  final DateTime date;
  final bool habitsOnly;
  final bool visible;
  final ValueChanged<List<Map<String, dynamic>>> onOutgoing;
  final ValueChanged<({bool hasItems, int captured, int total})>? onSummary;

  @override
  State<SharedDayList> createState() => _SharedDayListState();
}

class _SharedDayListState extends State<SharedDayList> {
  Map<String, MemoryImage> _avatars = {};
  SharingScope? _scope;
  List<Map<String, dynamic>> _items = [];
  int? _revision;
  int _loadVersion = 0;
  String? _person;
  String? _project;
  String? _message;
  final _pending = <String>{};
  ({bool hasItems, int captured, int total})? _lastSummary;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = SharingScope.maybeOf(context);
    if (scope == _scope) return;
    _scope?.sync.removeListener(_signalChanged);
    _scope = scope;
    _revision = scope?.sync.sharingRevision;
    scope?.sync.addListener(_signalChanged);
    _load();
  }

  @override
  void didUpdateWidget(covariant SharedDayList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.date != oldWidget.date) _load();
  }

  void _signalChanged() {
    final sync = _scope?.sync;
    if (sync == null || !mounted) return;
    final revision = sync.sharingRevision;
    final accessChanged = revision != _revision;
    final queueFinished =
        !sync.sending &&
        sync.pending == 0 &&
        (_pending.isNotEmpty ||
            _items.any((item) => item['pendingSync'] == true));
    if (!accessChanged && !queueFinished) return;
    _revision = revision;
    setState(() {
      if (accessChanged) {
        _avatars = {};
        _items = [];
      } else {
        for (final item in _items) {
          item.remove('pendingSync');
        }
      }
      _pending.clear();
    });
    _load(refresh: queueFinished);
  }

  Future<void> _load({bool refresh = false}) async {
    final scope = _scope;
    if (scope == null) return;
    final version = ++_loadVersion;
    try {
      final result = await scope.sync.sharedDay(
        dayKey(widget.date),
        refresh: refresh,
      );
      if (!mounted || version != _loadVersion) return;
      final outgoing = (result['outgoing'] as List).map(_map).toList();
      widget.onOutgoing(outgoing);
      setState(() {
        _avatars = {
          for (final e in (result['avatars'] as Map? ?? {}).entries)
            e.key as String: MemoryImage(base64Decode(e.value)),
        };
        _items =
            (result['results'] as List)
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList();
        _message = null;
      });
    } catch (_) {
      if (!mounted || version != _loadVersion) return;
      setState(
        () => _message = 'Gemeinsame Inhalte sind gerade nicht erreichbar.',
      );
    }
  }

  @override
  void dispose() {
    _scope?.sync.removeListener(_signalChanged);
    super.dispose();
  }

  Future<void> _check(Map<String, dynamic> item, bool completed) async {
    final scope = _scope;
    if (scope == null) return;
    final calendarDay = DateTime.parse(item['day'] as String);
    final date =
        completed
            ? await selectPerformedOnForPastEntry(context, calendarDay)
            : calendarDay;
    if (!mounted || date == null) return;
    final action = completed ? 'recording' : 'correction';
    final id = item['entry'] as String;
    final pendingKey = '${item['owner']}:$id';
    final operation = const Uuid().v4();
    await scope.sync.queueSharingRequest(operation, {
      'action': 'recordCheckbox',
      'owner': item['owner'],
      'taskId': item['taskId'],
      'entryId': id,
      'grantId': item['${action}Path'],
      'grantVersion': item['${action}Version'],
      'baseRevision': item['revision'],
      'operation': operation,
      'completed': completed,
      'performedOn': dayKey(date),
    });
    if (!mounted) return;
    setState(() {
      item['status'] = completed ? 'success' : 'pending';
      item['captured'] = completed;
      _pending.add(pendingKey);
    });
    if (await scope.sync.syncNow()) {
      await _load(refresh: true);
      if (mounted) setState(() => _pending.remove(pendingKey));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible || _scope == null) {
      _reportSummary(const []);
      return const SizedBox.shrink();
    }
    final items =
        _items
            .where((item) => !widget.habitsOnly || item['taskType'] == 'habit')
            .toList();
    final people = {
      for (final item in items)
        item['owner'] as String: item['person'] as String,
    };
    final projects = {
      for (final item in items)
        if (item['project'] != null)
          _projectKey(item): item['projectName'] as String,
    };
    final selectedPerson = people.containsKey(_person) ? _person : null;
    final selectedProject = projects.containsKey(_project) ? _project : null;
    final visible =
        items
            .where(
              (item) =>
                  (selectedPerson == null || item['owner'] == selectedPerson) &&
                  (selectedProject == null ||
                      _projectKey(item) == selectedProject),
            )
            .toList();
    _reportSummary(visible);
    if (items.isEmpty && _message == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_message case final message?)
          ListTile(
            title: Text(message),
            trailing: IconButton(
              tooltip: 'Gemeinsame Inhalte aktualisieren',
              onPressed: () => _load(refresh: true),
              icon: const Icon(Icons.refresh),
            ),
          ),
        if (items.isNotEmpty) ...[
          Text('Gemeinsam', style: Theme.of(context).textTheme.titleSmall),
          if (people.length > 1)
            _filter(
              'Person',
              selectedPerson,
              people,
              (value) => setState(() => _person = value),
            ),
          if (projects.isNotEmpty)
            _filter(
              'Gemeinsames Projekt',
              selectedProject,
              projects,
              (value) => setState(() => _project = value),
            ),
        ],
        if (items.isNotEmpty && visible.isEmpty)
          TextButton(
            onPressed:
                () => setState(() {
                  _person = null;
                  _project = null;
                }),
            child: const Text('Filter zurücksetzen'),
          ),
        for (final item in visible) _row(item),
      ],
    );
  }

  String _projectKey(Map<String, dynamic> item) =>
      '${item['owner']}:${item['project']}';

  void _reportSummary(List<Map<String, dynamic>> rows) {
    final notify = widget.onSummary;
    if (notify == null) return;
    final occurrences = rows.where((row) => row['kind'] != 'bundle');
    final summary = (
      hasItems: rows.isNotEmpty,
      captured: occurrences.where((row) => row['captured'] == true).length,
      total: occurrences.length,
    );
    if (summary == _lastSummary) return;
    _lastSummary = summary;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _lastSummary == summary) notify(summary);
    });
  }

  Widget _filter(
    String label,
    String? selected,
    Map<String, String> values,
    ValueChanged<String?> edit,
  ) => DropdownButton<String>(
    key: ValueKey(label),
    value: selected,
    hint: Text(label),
    isExpanded: true,
    items: [
      const DropdownMenuItem(value: null, child: Text('Alle')),
      for (final item in values.entries)
        DropdownMenuItem(
          value: item.key,
          child: Text(item.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: edit,
  );

  Widget _row(Map<String, dynamic> item) {
    final person = item['person'] as String;
    final status = item['status'];
    final completed = status == 'success';
    final waiting =
        item['pendingSync'] == true ||
        _pending.contains('${item['owner']}:${item['entry']}');
    final grant = {
      'grantId': item['grantId'],
      'owner': item['owner'],
      'title': item['title'],
    };
    return ListTile(
      key: ValueKey('${item['owner']}:${item['entry']}'),
      leading: CircleAvatar(
        foregroundImage: _avatars[item['owner']],
        onForegroundImageError:
            _avatars.containsKey(item['owner']) ? (_, __) {} : null,
        child: Text(person.characters.first.toUpperCase()),
      ),
      title: Text(item['title'] as String),
      subtitle: Text(
        [
          'Geteilt mit $person',
          if (completed && item['both'] == true)
            'Beide bestätigt'
          else if (item['completionLabel'] case final String label
              when item['captured'] == true)
            label == 'Du' ? 'Von dir erfasst' : 'Erfasst von $label',
          if (item['projectName'] case final String project) project,
          if (waiting) 'Abgleich ausstehend',
        ].join(' · '),
      ),
      onTap:
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder:
                  (_) =>
                      item['kind'] == 'bundle'
                          ? _SharedBundleScreen(
                            scope: _scope!,
                            grant: grant,
                            bundleId: item['bundleId'] as String,
                            initialDate: widget.date,
                          )
                          : _SharedContentScreen(
                            scope: _scope!,
                            grant: grant,
                            taskId: item['taskId'] as String,
                            date: widget.date,
                          ),
            ),
          ),
      trailing:
          item['mode'] == 'checkbox'
              ? Checkbox(
                value: completed,
                semanticLabel: '${item['title']} · Erledigt',
                onChanged:
                    waiting ||
                            (completed
                                    ? item['correctionPath']
                                    : item['recordingPath']) ==
                                null
                        ? null
                        : (value) => _check(item, value!),
              )
              : null,
    );
  }
}
