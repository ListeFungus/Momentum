import 'package:momentum/core/firebase/spark_store.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:uuid/uuid.dart';

class ContentTransferDialog extends StatefulWidget {
  const ContentTransferDialog({
    required this.scope,
    required this.owner,
    required this.project,
    required this.projectName,
    this.grant,
    this.initialTaskId,
    super.key,
  });

  final SharingScope scope;
  final String owner;
  final String project;
  final String projectName;
  final String? grant;
  final String? initialTaskId;

  @override
  State<ContentTransferDialog> createState() => _ContentTransferDialogState();
}

class _ContentTransferDialogState extends State<ContentTransferDialog> {
  late final Future<List<({String id, String label, String kind})>> _data =
      _load();
  ({String id, String label, String kind})? _choice;
  bool _withHistory = false;
  bool _copy = true;
  bool _busy = false;
  Map<String, dynamic>? _preview;
  String? _error;
  String? _operation;

  Future<List<({String id, String label, String kind})>> _load() async {
    final db = widget.scope.sync.database;
    final hidden =
        (await (db.select(db.projects)
              ..where((p) => p.isPrivate.equals(true))).get())
            .map((p) => p.id)
            .toSet();
    final values =
        await (db.select(db.aufgaben)
          ..where((task) => task.trashedAt.isNull())).get();
    final bundles =
        await (db.select(db.taskValueBundles)
          ..where((bundle) => bundle.trashedAt.isNull())).get();
    final versions =
        await (db.select(db.taskValueBundleVersions)..where(
          (version) => version.cancelledAt.isNull() & version.validTo.isNull(),
        )).get();
    final names = {
      for (final version in versions) version.bundleId: version.name,
    };
    final choices = [
      for (final task in values)
        if (!task.isPrivate &&
            !hidden.contains(task.projectId) &&
            task.projectId != widget.project &&
            (widget.initialTaskId == null || widget.initialTaskId == task.id))
          (id: task.id, label: task.name, kind: 'task'),
      for (final bundle in bundles)
        if (widget.initialTaskId == null &&
            !bundle.isPrivate &&
            !hidden.contains(bundle.projectId) &&
            bundle.projectId != widget.project &&
            names.containsKey(bundle.id))
          (
            id: bundle.id,
            label: '${names[bundle.id]} (Bündel)',
            kind: 'bundle',
          ),
    ]..sort(
      (first, second) =>
          first.label.toLowerCase().compareTo(second.label.toLowerCase()),
    );
    if (widget.initialTaskId != null && choices.isNotEmpty && mounted) {
      setState(() => _choice = choices.single);
    }
    return choices;
  }

  void _edit(VoidCallback action) => setState(() {
    action();
    _preview = null;
    _operation = null;
    _error = null;
  });

  Map<String, Object?> _selection(String id) => {
    'id': id,
    'task': _choice!.id,
    'kind': _choice!.kind,
    'project': widget.project,
    'targetOwner': widget.owner,
    'destinationGrant': widget.grant,
    'mode': _copy ? 'copy' : 'transfer',
    'history': _withHistory,
  };

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } on SparkException catch (error) {
      _error = switch (error.code) {
        'aborted' =>
          'Der Ausgangsstand hat sich geändert. Prüfe eine neue Vorschau.',
        'failed-precondition' when !_copy =>
          'Die Übertragung ist für diesen Inhalt zurzeit nicht möglich. '
              'Wenn ein Bündel darauf verweist, kannst du den Inhalt kopieren.',
        'resource-exhausted' =>
          'Der Verlauf ist für diese Übernahme zu groß. Der Ausgangsstand bleibt erhalten.',
        'permission-denied' =>
          'Der erforderliche Zugriff auf das Zielprojekt fehlt.',
        _ =>
          'Die Übernahme konnte nicht bestätigt werden. Bitte erneut versuchen.',
      };
      if (error.code == 'aborted') {
        _preview = null;
        _operation = null;
      }
    } catch (_) {
      _error = 'Der Abgleich ist gerade nicht erreichbar.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review() => _run(() async {
    if (!await widget.scope.sync.syncNow()) {
      _error = 'Gleiche deinen Bestand vor der Vorschau ab.';
      return;
    }
    _operation ??= const Uuid().v4();
    _preview = await widget.scope.transfer('preview', _selection(_operation!));
  });

  Future<void> _confirm() => _run(() async {
    final id = _operation!;
    await widget.scope.transfer('propose', {
      ..._selection(id),
      'fingerprint': _preview!['fingerprint'],
    });
    final otherOwner = widget.owner != widget.scope.sync.uid;
    if (!otherOwner) {
      await widget.scope.transfer('confirm', {'id': id});
      widget.scope.sync.request();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          otherOwner ? 'Übernahmeanfrage ausstehend' : 'Übernahme bestätigt',
        ),
      ),
    );
    Navigator.pop(context);
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vorhandenen Inhalt hinzufügen'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.projectName),
        const SizedBox(height: 8),
        FutureBuilder<List<({String id, String label, String kind})>>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Eigene Inhalte konnten nicht gelesen werden.');
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            if (snapshot.data!.isEmpty) {
              return const Text(
                'Keine eigenen Inhalte für dieses Projekt verfügbar.',
              );
            }
            return DropdownButtonFormField<String>(
              value: _choice?.id,
              decoration: const InputDecoration(labelText: 'Eigener Inhalt'),
              isExpanded: true,
              items: [
                for (final task in snapshot.data!)
                  DropdownMenuItem(
                    value: task.id,
                    child: Text(task.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged:
                  _busy
                      ? null
                      : (value) => _edit(() {
                        _choice = snapshot.data!.firstWhere(
                          (choice) => choice.id == value,
                        );
                      }),
            );
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Kopieren'),
              selected: _copy,
              onSelected: _busy ? null : (_) => _edit(() => _copy = true),
            ),
            ChoiceChip(
              label: const Text('Verschieben'),
              selected: !_copy,
              onSelected: _busy ? null : (_) => _edit(() => _copy = false),
            ),
          ],
        ),
        if (!_copy && widget.owner != widget.scope.sync.uid)
          const Text(
            'Nach Bestätigung gehört der Inhalt dem Projekteigentümer. Bis dahin bleibt dein Original erhalten.',
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Bisherigen Verlauf mitnehmen'),
          value: _withHistory,
          onChanged:
              _busy ? null : (value) => _edit(() => _withHistory = value),
        ),
        if (_preview case final info?) ...[
          Text(
            [
              '${info['title']} → ${info['projectTitle']}',
              '${info['openEntries']} offene Vorkommen · ${info['oldEntries']} frühere Einträge',
              if (_copy)
                'Das Original läuft weiter. Erinnerungen können in beiden Inhalten anfallen.',
              if (!_copy && !_withHistory)
                'Der frühere Verlauf bleibt im privaten Bereich.',
              if ((info['sources'] as List?) case final sources?
                  when sources.isNotEmpty)
                'Quell-Trackings: ${sources.join(', ')}',
              if (!_copy && (info['previousGrants'] as num) > 0)
                'Bisherige Einzelfreigaben enden bei Übernahme.',
              if (widget.owner != widget.scope.sync.uid)
                'Der Eigentümer des Zielprojekts bestätigt die Übernahme.',
            ].join('\n'),
          ),
        ],
        if (_busy) const LinearProgressIndicator(),
        if (_error case final error?)
          Semantics(liveRegion: true, child: Text(error)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed:
            _busy || _choice == null
                ? null
                : _preview == null
                ? _review
                : _confirm,
        child: Text(
          _preview == null
              ? 'Vorschau'
              : _copy
              ? 'Kopieren'
              : 'Übertragen',
        ),
      ),
    ],
  );
}

class ContentTransferList extends StatefulWidget {
  const ContentTransferList({super.key});

  @override
  State<ContentTransferList> createState() => _ContentTransferListState();
}

class _ContentTransferListState extends State<ContentTransferList> {
  SharingScope? _scope;
  Future<Map<String, dynamic>>? _page;
  bool _busy = false;
  String? _message;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope ??= SharingScope.maybeOf(context);
    _page ??= _scope?.transfer('list');
  }

  Future<void> _decide(String action, Map<String, dynamic> item) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await _scope!.transfer(action, {'id': item['id']});
      _scope!.sync.request();
      _page = _scope!.transfer('list');
    } on SparkException catch (error) {
      _message =
          error.code == 'aborted'
              ? 'Das Original hat sich geändert. Dafür ist eine neue Anfrage nötig.'
              : 'Die Übernahme konnte nicht bestätigt werden.';
    } catch (_) {
      _message = 'Der Abgleich ist gerade nicht erreichbar.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _page,
    builder: (context, snapshot) {
      final items = (snapshot.data?['requests'] as List? ?? const []).map(
        (item) => (item as Map).cast<String, dynamic>(),
      );
      return RefreshIndicator(
        onRefresh: () async {
          setState(() => _page = _scope!.transfer('list'));
          await _page;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: MomentumSpacing.formInsets(context),
          children: [
            if (_busy || snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator(),
            if (snapshot.hasError)
              const Text('Übernahmeanfragen sind gerade nicht erreichbar.'),
            if (_message case final message?)
              Semantics(liveRegion: true, child: Text(message)),
            if (items.isEmpty && snapshot.hasData)
              const Text('Keine Übernahmeanfragen.'),
            for (final item in items)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      title: Text('${item['title']} → ${item['projectTitle']}'),
                      subtitle: Text(
                        [
                          item['mode'] == 'copy' ? 'Kopieren' : 'Übertragen',
                          item['history'] == true
                              ? 'Mit Verlauf'
                              : 'Ohne Verlauf',
                          switch (item['state']) {
                            'complete' => 'Übernommen',
                            'declined' => 'Abgelehnt',
                            'withdrawn' => 'Zurückgezogen',
                            _ => 'Ausstehend',
                          },
                        ].join(' · '),
                      ),
                    ),
                    if (item['state'] == 'pending')
                      Wrap(
                        alignment: WrapAlignment.end,
                        children: [
                          if (item['targetOwner'] == _scope?.sync.uid) ...[
                            TextButton(
                              onPressed:
                                  _busy ? null : () => _decide('decline', item),
                              child: const Text('Ablehnen'),
                            ),
                            FilledButton(
                              onPressed:
                                  _busy ? null : () => _decide('confirm', item),
                              child: const Text('Übernahme bestätigen'),
                            ),
                          ] else
                            TextButton(
                              onPressed:
                                  _busy
                                      ? null
                                      : () => _decide('withdraw', item),
                              child: const Text('Zurückziehen'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}
