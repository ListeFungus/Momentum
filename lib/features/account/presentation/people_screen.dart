import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:momentum/core/firebase/spark_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:uuid/uuid.dart';

enum PeopleView {
  profile('Profil', Icons.person_outline),
  connections('Connections', Icons.people_outline),
  invitations('Einladungen', Icons.mail_outline);

  const PeopleView(this.label, this.icon);
  final String label;
  final IconData icon;
}

class PeopleScreen extends StatefulWidget {
  const PeopleScreen({required this.view, required this.accountUid, super.key});

  final PeopleView view;
  final String accountUid;

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  final _name = TextEditingController();
  final _handle = TextEditingController();
  final _search = TextEditingController();
  final _changes = <String, String>{};
  List<Map<String, dynamic>> _connections = [];
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _match;
  String? _nextPage;
  String? _message;
  String? _searchedHandle;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await task();
    } on SparkException catch (error) {
      _message = switch (error.code) {
        'invalid-argument' => 'Prüfe deine Eingaben und versuche es erneut.',
        'already-exists' => 'Dieser Benutzername ist bereits vergeben.',
        'not-found' => 'Diese Person ist zurzeit nicht verfügbar.',
        'resource-exhausted' =>
          'Zu viele Anfragen. Warte kurz und versuche es erneut.',
        'unauthenticated' => 'Melde dich erneut an.',
        'permission-denied' =>
          'Diese Aktion ist für dein Konto nicht verfügbar.',
        'failed-precondition' =>
          'Die Einladung ist nicht mehr offen oder das Profil fehlt.',
        _ =>
          'Der Abgleich ist gerade fehlgeschlagen. Bitte versuche es erneut.',
      };
    } catch (_) {
      _message = 'Der Vorgang ist fehlgeschlagen. Bitte versuche es erneut.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load() async {
    final result = await _request('profile');
    if (!mounted) return;
    _profile = _map(result['profile']);
    _name.text = _profile?['name'] as String? ?? '';
    _handle.text = _profile?['handle'] as String? ?? '';
    if (widget.view != PeopleView.profile) await _loadConnections();
  }

  Future<void> _loadConnections({bool next = false}) async {
    final result = await _request('list', {if (next) 'after': _nextPage});
    final page =
        (result['connections'] as List).map((item) => _map(item)!).toList();
    _connections = next ? [..._connections, ...page] : page;
    _nextPage = result['after'] as String?;
  }

  Future<void> _find() => _run(() async {
    final handle = _search.text.trim();
    _match = null;
    _searchedHandle = handle;
    final result = await _request('find', {'handle': handle});
    _match = _map(result['profile']);
    if (_match == null) {
      _message = 'Keine Person mit diesem Benutzernamen gefunden.';
    }
  });

  Future<void> _save() => _run(() async {
    final result = await _request('saveProfile', {
      'name': _name.text,
      'handle': _handle.text,
    });
    _profile = _map(result['profile']);
    _message = 'Profil gespeichert.';
  });

  Future<void> _image({required bool remove}) => _run(() async {
    String? encoded;
    if (!remove) {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );
      if (selection == null) return;
      final file = selection.files.single;
      if (file.size > 12 * 1024 * 1024) {
        _message = 'Wähle ein Bild unter 12 MB.';
        return;
      }
      final bytes = await file.xFile.readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (descriptor.width * descriptor.height > 32000000) {
            _message = 'Wähle ein Bild mit höchstens 32 Megapixeln.';
            return;
          }
          final codec = await descriptor.instantiateCodec(
            targetWidth: descriptor.width >= descriptor.height ? 128 : null,
            targetHeight: descriptor.height > descriptor.width ? 128 : null,
          );
          try {
            final image = (await codec.getNextFrame()).image;
            try {
              final png =
                  (await image.toByteData(format: ui.ImageByteFormat.png))!;
              encoded = base64Encode(
                png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
              );
            } finally {
              image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    }
    final result = await _request('setAvatar', {'png': encoded});
    _profile = _map(result['profile']);
    _message = remove ? 'Profilbild entfernt.' : 'Profilbild gespeichert.';
  });

  Future<void> _connectionAction(
    String action,
    String target, {
    String? invitationId,
  }) => _run(() async {
    await _request(action, {
      'target': target,
      if (invitationId != null) 'invitationId': invitationId,
    });
    _match = null;
    await _loadConnections();
  });

  Future<void> _confirm(String action, String uid) async {
    final block = action == 'block';
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(block ? 'Person blockieren?' : 'Verbindung entfernen?'),
            content: Text(
              block
                  ? 'Alle gegenseitigen Freigaben enden. Neue Einladungen und Kontaktanfragen werden gesperrt.'
                  : 'Die Person wird aus deinen Connections entfernt. Bestehende Freigaben bleiben erhalten.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(block ? 'Blockieren' : 'Entfernen'),
              ),
            ],
          ),
    );
    if (confirmed == true && mounted) await _connectionAction(action, uid);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.view.label),
      actions: [
        if (widget.view != PeopleView.profile)
          IconButton(
            tooltip: 'Aktualisieren',
            onPressed: _busy ? null : () => _run(_load),
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: ListView(
      padding: MomentumSpacing.formInsets(context),
      children: [
        if (widget.view == PeopleView.profile) ..._profileFields(),
        if (widget.view == PeopleView.connections) ..._searchFields(),
        if (widget.view == PeopleView.invitations)
          OutlinedButton(
            onPressed:
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SharedAccessScreen(),
                  ),
                ),
            child: const Text('Einladungen zu gemeinsamen Inhalten'),
          ),
        if (widget.view != PeopleView.profile) ..._connectionRows(),
        if (_busy) const LinearProgressIndicator(),
        if (_message case final message?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(liveRegion: true, child: Text(message)),
          ),
      ],
    ),
  );

  List<Widget> _profileFields() => [
    if (_profile case final profile?)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _ProfileAvatar(
          profile: profile,
          accountUid: widget.accountUid,
        ),
        title: Text(profile['name'] as String),
        subtitle: Text('@${profile['handle']}'),
      ),
    TextField(
      controller: _name,
      enabled: !_busy,
      maxLength: 80,
      decoration: const InputDecoration(labelText: 'Anzeigename'),
    ),
    TextField(
      controller: _handle,
      enabled: !_busy,
      autocorrect: false,
      decoration: const InputDecoration(
        labelText: 'Benutzername',
        prefixText: '@',
        helperText: '3–24 Buchstaben, Ziffern, Punkte oder Unterstriche',
        helperMaxLines: 2,
      ),
    ),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: _busy ? null : _save,
      child: const Text('Profil speichern'),
    ),
    if (_profile != null)
      OutlinedButton(
        onPressed: _busy ? null : () => _image(remove: false),
        child: const Text('Profilbild auswählen'),
      ),
    if (_profile?['avatarVersion'] != null)
      TextButton(
        onPressed: _busy ? null : () => _image(remove: true),
        child: const Text('Profilbild entfernen'),
      ),
  ];

  List<Widget> _searchFields() => [
    TextField(
      controller: _search,
      enabled: !_busy,
      autocorrect: false,
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(labelText: 'Vollständiger @Name'),
      onSubmitted: (_) => _find(),
    ),
    const SizedBox(height: 8),
    OutlinedButton(
      onPressed: _busy ? null : _find,
      child: const Text('Person suchen'),
    ),
    if (_match case final profile?)
      ListTile(
        leading: _ProfileAvatar(
          profile: profile,
          lookupHandle: _searchedHandle,
          accountUid: widget.accountUid,
        ),
        title: Text(profile['name'] as String),
        subtitle: Text('@${profile['handle']}'),
      ),
    if (_match case final profile?)
      FilledButton(
        onPressed:
            _busy || _profile == null
                ? null
                : () {
                  final uid = profile['uid'] as String;
                  _connectionAction(
                    'invite',
                    uid,
                    invitationId: _changes.putIfAbsent(
                      uid,
                      () => const Uuid().v4(),
                    ),
                  ).then((_) {
                    if (_message == null) _changes.remove(uid);
                  });
                },
        child: const Text('Kontaktanfrage senden'),
      ),
    if (_profile == null && !_busy)
      const Text('Lege dein Profil an, um Kontaktanfragen zu senden.'),
  ];

  List<Widget> _connectionRows() {
    const names = {
      'pending': 'Ausstehend',
      'accepted': 'Angenommen',
      'declined': 'Abgelehnt',
      'withdrawn': 'Zurückgezogen',
      'expired': 'Abgelaufen',
      'blocked': 'Blockiert',
    };
    final records =
        _connections.where((connection) {
          final state = connection['state'];
          return widget.view == PeopleView.connections
              ? state == 'accepted' || state == 'blocked'
              : const {
                'pending',
                'accepted',
                'declined',
                'withdrawn',
                'expired',
              }.contains(state);
        }).toList();
    return [
      if (records.isEmpty && !_busy)
        Text(
          widget.view == PeopleView.connections
              ? 'Du hast hier noch keine Verbindungen.'
              : 'Hier erscheinen deine Einladungen.',
        ),
      for (final record in records)
        _connectionTile(record, names[record['state']]!),
      if (_nextPage != null)
        TextButton(
          onPressed:
              _busy ? null : () => _run(() => _loadConnections(next: true)),
          child: const Text('Mehr laden'),
        ),
    ];
  }

  Widget _connectionTile(Map<String, dynamic> record, String status) {
    final profile = _map(record['profile']);
    final uid = record['uid'] as String;
    final outgoing = record['incoming'] != true;
    final invitation = record['invitationId'] as String?;
    final state = record['state'];
    final actions = switch (state) {
      'pending' when outgoing => const {'withdraw': 'Zurückziehen'},
      'pending' => const {'accept': 'Annehmen', 'decline': 'Ablehnen'},
      'accepted' when widget.view == PeopleView.connections => const {
        'remove': 'Verbindung entfernen',
        'block': 'Blockieren',
      },
      'blocked' => const {'unblock': 'Blockierung aufheben'},
      _ => const <String, String>{},
    };
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading:
                profile == null
                    ? null
                    : _ProfileAvatar(
                      profile: profile,
                      accountUid: widget.accountUid,
                    ),
            title: Text(profile?['name'] as String? ?? 'Person'),
            subtitle: Text(
              widget.view == PeopleView.invitations
                  ? '${outgoing ? 'Ausgehend' : 'Eingehend'} · $status'
                  : status,
            ),
          ),
          if (actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final action in actions.entries)
                    TextButton(
                      onPressed:
                          _busy
                              ? null
                              : () {
                                if (action.key == 'remove' ||
                                    action.key == 'block') {
                                  _confirm(action.key, uid);
                                } else {
                                  _connectionAction(
                                    action.key,
                                    uid,
                                    invitationId: invitation,
                                  );
                                }
                              },
                      child: Text(action.value),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<Map<String, dynamic>> _request(
    String action, [
    Map<String, dynamic> fields = const {},
  ]) => _call(widget.accountUid, action, fields);
}

Map<String, dynamic>? _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

Future<Map<String, dynamic>> _call(
  String accountUid,
  String action, [
  Map<String, dynamic> fields = const {},
]) async {
  final clients = await MomentumFirebase.instance.ready();
  return clients.call('profilesAndConnections', {
    'account': accountUid,
    'action': action,
    ...fields,
  }, timeout: const Duration(seconds: 12));
}

class _ProfileAvatar extends StatefulWidget {
  const _ProfileAvatar({
    required this.profile,
    required this.accountUid,
    this.lookupHandle,
  });

  final Map<String, dynamic> profile;
  final String? lookupHandle;
  final String accountUid;

  @override
  State<_ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<_ProfileAvatar> {
  late Future<Uint8List?> _image = _loadAvatar();

  @override
  void didUpdateWidget(covariant _ProfileAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.profile['uid'] != oldWidget.profile['uid'] ||
        widget.profile['avatarVersion'] != oldWidget.profile['avatarVersion']) {
      _image = _loadAvatar();
    }
  }

  Future<Uint8List?> _loadAvatar() async {
    final version = widget.profile['avatarVersion'];
    if (version == null) return null;
    try {
      final result = await _call(widget.accountUid, 'getAvatar', {
        'target': widget.profile['uid'],
        'version': version,
        if (widget.lookupHandle != null) 'handle': widget.lookupHandle,
      });
      final png = result['png'] as String?;
      return png == null ? null : base64Decode(png);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.profile['name'] as String;
    final initials =
        name
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((word) => word.characters.first.toUpperCase())
            .join();
    return FutureBuilder<Uint8List?>(
      future: _image,
      builder: (context, snapshot) {
        final bytes =
            snapshot.connectionState == ConnectionState.done
                ? snapshot.data
                : null;
        return CircleAvatar(
          foregroundImage: bytes == null ? null : MemoryImage(bytes),
          onForegroundImageError: bytes == null ? null : (_, __) {},
          child: Text(initials),
        );
      },
    );
  }
}
