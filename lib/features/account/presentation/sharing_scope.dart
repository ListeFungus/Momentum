import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:uuid/uuid.dart';

class SharingScope extends InheritedWidget {
  const SharingScope({required this.sync, required super.child, super.key});

  final AccountSync sync;

  static SharingScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SharingScope>();

  Future<Map<String, dynamic>> call(
    String action, [
    Map<String, Object?> data = const {},
  ]) => _call('sharing', action, data);

  Future<Map<String, dynamic>> transfer(
    String action, [
    Map<String, Object?> data = const {},
  ]) => _call('transfers', action, data);

  Future<Map<String, dynamic>> _call(
    String method,
    String action,
    Map<String, Object?> data,
  ) async {
    final clients = await MomentumFirebase.instance.ready();
    if (clients.auth.currentUser?.uid != sync.uid) {
      throw StateError('Account changed.');
    }
    return clients.call(method, {
      'account': sync.uid,
      'action': action,
      ...data,
    }, timeout: const Duration(seconds: 15));
  }

  static Future<void> share(
    BuildContext context, {
    required String kind,
    required String id,
    required String title,
    String? summary,
    String? sources,
  }) async {
    final scope = maybeOf(context);
    if (scope == null) return;
    await showDialog<void>(
      context: context,
      builder:
          (context) => _SharingDialog(
            scope: scope,
            kind: kind,
            id: id,
            title: title,
            summary: summary,
            sources: sources,
          ),
    );
  }

  @override
  bool updateShouldNotify(SharingScope oldWidget) => oldWidget.sync != sync;
}

class _SharingDialog extends StatefulWidget {
  const _SharingDialog({
    required this.scope,
    required this.kind,
    required this.id,
    required this.title,
    this.summary,
    this.sources,
  });

  final SharingScope scope;
  final String kind;
  final String id;
  final String title;
  final String? summary;
  final String? sources;

  @override
  State<_SharingDialog> createState() => _SharingDialogState();
}

class _SharingDialogState extends State<_SharingDialog> {
  final _handle = TextEditingController();
  final _invitation = const Uuid().v4();
  Map<String, dynamic>? _profile;
  bool _sending = false;
  bool _withHistory = false;
  bool _includeSources = false;
  bool _canRecord = true;
  bool _canCorrect = true;
  bool _canEdit = true;
  bool _canCreate = true;
  bool _canRemove = false;
  String? _message;

  bool get _isProject => widget.kind == 'project';

  @override
  void dispose() {
    _handle.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _message = null;
    });
    try {
      await action();
    } on FirebaseFunctionsException catch (error) {
      _message = switch (error.code) {
        'invalid-argument' => 'Prüfe den vollständigen Benutzernamen.',
        'permission-denied' =>
          'Für diese Person steht die Freigabe nicht zur Verfügung.',
        'not-found' => 'Der Inhalt oder die Person ist gerade nicht verfügbar.',
        _ => 'Die Änderung wartet auf eine Verbindung. Bitte erneut versuchen.',
      };
    } catch (_) {
      _message = 'Die Verbindung ist gerade nicht verfügbar.';
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _find() => _run(() async {
    final result = await widget.scope._call('profilesAndConnections', 'find', {
      'handle': _handle.text,
    });
    final value = result['profile'];
    _profile = value is Map ? Map<String, dynamic>.from(value) : null;
    if (_profile == null) {
      _message = 'Keine Person mit diesem Benutzernamen gefunden.';
    }
    if (_profile?['uid'] == widget.scope.sync.uid) {
      _profile = null;
      _message = 'Wähle eine andere Person.';
    }
  });

  Future<void> _send() => _run(() async {
    final profile = _profile!;
    if (!await widget.scope.sync.syncNow()) {
      _message =
          'Gleiche zuerst den Kontobestand ab. Die Einladung wurde noch nicht gesendet.';
      return;
    }
    final result = await widget.scope.call('invite', {
      'kind': widget.kind,
      'objectId': widget.id,
      'recipient': profile['uid'],
      'invitationId': _invitation,
      'history': _withHistory,
      'includeSources': _includeSources,
      'rights': {
        'record': _canRecord,
        'correct': _canCorrect,
        'edit': _canEdit,
        'create': _canCreate,
        'removeOwn': _canRemove,
      },
    });
    if (!mounted) return;
    if (result['invitation'] == null) {
      _message = 'Die Einladung steht nicht mehr zur Verfügung.';
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Einladung ausstehend')));
    Navigator.pop(context);
  });

  void _preset(bool editable) => setState(() {
    _canRecord = editable;
    _canCorrect = editable;
    _canEdit = editable;
    _canCreate = editable;
    _canRemove = false;
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_isProject ? 'Projekt teilen' : 'Inhalt teilen'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
        if (widget.summary case final summary?) Text(summary),
        if (widget.sources case final sources?) ...[
          Text(sources),
          _option(
            'Quell-Trackings mitfreigeben',
            _includeSources,
            (value) => _includeSources = value,
          ),
          const Text(
            'Eine Berechnung erscheint erst, wenn beide Quelltage freigegeben sind.',
          ),
        ],
        if (_isProject) const Text('Neue Inhalte werden automatisch geteilt.'),
        const SizedBox(height: 12),
        TextField(
          controller: _handle,
          enabled: !_sending,
          autocorrect: false,
          onChanged: (_) {
            if (_profile != null) setState(() => _profile = null);
          },
          onSubmitted: (_) => _find(),
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(labelText: 'Vollständiger @Name'),
        ),
        OutlinedButton(
          onPressed: _sending ? null : _find,
          child: const Text('Person suchen'),
        ),
        if (_profile case final person?)
          Text('${person['name']} · @${person['handle']}'),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: _sending ? null : () => _preset(true),
              child: const Text('Gemeinsam bearbeiten'),
            ),
            TextButton(
              onPressed: _sending ? null : () => _preset(false),
              child: const Text('Nur ansehen'),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Rechte anpassen'),
          tilePadding: EdgeInsets.zero,
          children: [
            if (widget.kind != 'bundle') ...[
              _option('Erledigen und Werte erfassen', _canRecord, (value) {
                _canRecord = value;
                if (!value) _canCorrect = false;
              }),
              _option(
                'Einträge korrigieren',
                _canCorrect,
                _canRecord ? (value) => _canCorrect = value : null,
              ),
            ],
            _option('Bearbeiten', _canEdit, (value) => _canEdit = value),
            if (_isProject) ...[
              _option(
                'Neue Inhalte erstellen',
                _canCreate,
                (value) => _canCreate = value,
              ),
              _option(
                'Eigene Inhalte entfernen',
                _canRemove,
                (value) => _canRemove = value,
              ),
            ],
          ],
        ),
        _option(
          'Bisherigen Verlauf freigeben',
          _withHistory,
          (value) => _withHistory = value,
        ),
        if (_sending) const LinearProgressIndicator(),
        if (_message case final message?)
          Semantics(liveRegion: true, child: Text(message)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _sending ? null : () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed: _sending || _profile == null ? null : _send,
        child: const Text('Einladen'),
      ),
    ],
  );

  Widget _option(String label, bool value, ValueChanged<bool>? change) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged:
            _sending || change == null
                ? null
                : (value) => setState(() => change(value)),
      );
}
