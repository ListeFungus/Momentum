import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/people_screen.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/features/account/presentation/sharing_directory.dart';
import 'package:momentum/features/account/presentation/sharing_rights.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:uuid/uuid.dart';

class ShareTarget {
  const ShareTarget({
    required this.kind,
    required this.id,
    required this.title,
    this.isCategory = false,
    this.summary,
    this.sources,
  });

  final String kind, id, title;
  final bool isCategory;
  final String? summary, sources;

  String get label => switch (kind) {
    'project' => isCategory ? 'Kategorie teilen' : 'Projekt teilen',
    'bundle' => 'Bündel teilen',
    _ => 'Inhalt teilen',
  };

  String? get description => switch (kind) {
    'project' =>
      isCategory
          ? 'Du teilst auch alle aktuellen und künftigen Projekte, Aufgaben, Habits, Bündel und Zielwerte dieser Kategorie. Inhalte mit Schloss bleiben privat.'
          : 'Du teilst auch alle aktuellen und künftigen Aufgaben, Habits, Bündel und Zielwerte dieses Projekts. Inhalte mit Schloss bleiben privat.',
    'bundle' =>
      'Für die Berechnung braucht die Person Zugriff auf beide Quelltage.',
    _ => summary,
  };

  bool direct(ShareRecord row) => row['kind'] == kind && row['objectId'] == id;

  Future<Set<String>> _parents(AppDatabase db) async {
    final parent = switch (kind) {
      'task' =>
        (await (db.select(db.aufgaben)
              ..where((t) => t.id.equals(id))).getSingleOrNull())
            ?.projectId,
      'bundle' =>
        (await (db.select(db.taskValueBundles)
              ..where((t) => t.id.equals(id))).getSingleOrNull())
            ?.projectId,
      _ => id,
    };
    if (parent == null) return {};
    final project =
        await (db.select(db.projects)
          ..where((t) => t.id.equals(parent))).getSingleOrNull();
    if (project?.isPrivate == true) return {};
    return {
      if (kind != 'project') parent,
      if (project?.categoryId case final category?) category,
    };
  }

  /// A parent or bundle grant must be managed at its origin. It does not
  /// replace a direct invitation or confer its rights on a different path.
  Future<List<ShareRecord>> existing(
    SharingScope scope,
    SharingDirectory directory,
  ) async {
    final parents = await _parents(scope.sync.database);
    return [
      for (final row in directory.records)
        if (row['incoming'] == false &&
            isCurrentShare(row) &&
            (direct(row) ||
                row['kind'] == 'project' && parents.contains(row['objectId']) ||
                kind == 'task' &&
                    row['kind'] == 'bundle' &&
                    (row['sources'] as List? ?? []).contains(id)))
          row,
    ];
  }
}

class ShareContentScreen extends StatefulWidget {
  const ShareContentScreen({
    super.key,
    required this.scope,
    required this.target,
  });

  final SharingScope scope;
  final ShareTarget target;

  @override
  State<ShareContentScreen> createState() => _ShareContentScreenState();
}

class _ShareContentScreenState extends State<ShareContentScreen> {
  final _handle = TextEditingController();
  final _scroll = ScrollController();
  SharingDirectory? _directory;
  List<ShareRecord> _existing = [];
  SharePerson? _match;
  String? _error, _confirmation;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _handle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _match = null;
      _directory = null;
    });
    try {
      final result = await SharingDirectory.load(widget.scope);
      if (!mounted) return;
      _existing = await widget.target.existing(widget.scope, result);
      _directory = result;
    } catch (_) {
      _error =
          'Freigaben konnten nicht geladen werden. Prüfe deine Verbindung.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _find() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _match = null;
    });
    try {
      final result = await widget.scope.people('find', {
        'handle': _handle.text.trim(),
      });
      final profile = result['profile'];
      if (profile is! Map) {
        _error = 'Keine Person mit diesem Benutzernamen gefunden.';
      } else if (profile['uid'] == widget.scope.sync.uid) {
        _error = 'Wähle eine andere Person.';
      } else {
        _match = SharePerson.fromProfile(profile);
        _directory!.remember(widget.scope.sync, _match!);
      }
    } on SparkException catch (error) {
      _error =
          error.code == 'invalid-argument'
              ? 'Gib den vollständigen @Namen ein.'
              : 'Suche fehlgeschlagen. Bitte erneut versuchen.';
    } catch (_) {
      _error = 'Suche fehlgeschlagen. Bitte erneut versuchen.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(
    SharePerson person,
    List<ShareRecord> existing, {
    bool manage = false,
  }) async {
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    if (manage) {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => SharedAccessScreen(person: person),
        ),
      );
      if (!mounted) return;
      _confirmation = null;
    } else {
      final sent = await navigator.push<bool>(
        MaterialPageRoute(
          builder:
              (_) => _InvitePreview(
                target: widget.target,
                person: person,
                scope: widget.scope,
                inherited: existing,
              ),
        ),
      );
      if (!mounted || sent == null) return;
      if (sent) {
        _directory!.remember(widget.scope.sync, person);
        _confirmation =
            'Einladung an ${person.label} gesendet. Zugriff über diese Einladung entsteht erst nach Annahme.';
      }
    }
    _handle.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await _load();
  }

  Widget _person(SharePerson person, {bool canInvite = true}) {
    final rows = _existing.where((r) => otherParty(r) == person.uid).toList();
    final direct = rows.any(widget.target.direct);
    final manage = rows.isNotEmpty;
    final details = [
      if (person.handle != null) '@${person.handle}',
      for (final row in rows)
        [
          if (!widget.target.direct(row)) 'Über „${row['title']}“',
          row['status'] == 'pending' ? 'Einladung ausstehend' : 'Geteilt',
          SharingRights.fromRecord(row).summary,
          row['history'] == true ? 'Mit bisherigem Verlauf' : 'Ab Freigabe',
        ].join(' · '),
      if (manage) 'Freigaben verwalten',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: person.avatar(widget.scope.sync.uid),
          title: Text(person.name),
          subtitle: details.isEmpty ? null : Text(details.join('\n')),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : () => _open(person, rows, manage: manage),
        ),
        if (canInvite && manage && !direct)
          OutlinedButton(
            onPressed: _busy ? null : () => _open(person, rows),
            child: const Text('Zusätzlich direkt einladen'),
          ),
      ],
    );
  }

  List<Widget> _people(SharingDirectory directory) {
    final query = _handle.text.trim().toLowerCase();
    final ids = _existing.map(otherParty).toSet();
    final contacts = directory.connections.map((p) => p.uid).toSet();
    final candidates =
        directory.connections
            .where(
              (p) =>
                  !ids.contains(p.uid) && p.label.toLowerCase().contains(query),
            )
            .toList();
    final existing =
        ids
            .map(directory.person)
            .where((p) => p.label.toLowerCase().contains(query))
            .toList();
    final theme = Theme.of(context);
    return [
      Text('Person auswählen', style: theme.textTheme.titleMedium),
      const SizedBox(height: 12),
      TextField(
        controller: _handle,
        enabled: !_busy,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _find(),
        onChanged:
            (_) => setState(() {
              _match = null;
              _error = null;
              _confirmation = null;
            }),
        decoration: InputDecoration(
          labelText: 'Name oder @Name',
          helperText:
              'Andere Personen findest du mit dem vollständigen @Namen.',
          helperMaxLines: 4,
          suffixIcon: IconButton(
            tooltip: 'Person suchen',
            onPressed: _busy ? null : _find,
            icon: const Icon(Icons.search),
          ),
        ),
      ),
      if (_error case final message?)
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ),
      if (_match case final person?)
        _person(person)
      else ...[
        if (existing.isNotEmpty) ...[
          _heading('Bestehende Freigaben'),
          for (final person in existing)
            _person(person, canInvite: contacts.contains(person.uid)),
        ],
        if (!directory.contactsAvailable) ...[
          const Text(
            'Connections sind gerade nicht erreichbar. Die Suche per @Name bleibt verfügbar.',
          ),
          TextButton(
            onPressed: _busy ? null : _load,
            child: const Text('Erneut versuchen'),
          ),
        ] else if (candidates.isNotEmpty) ...[
          _heading('Deine Connections'),
          for (final person in candidates) _person(person),
        ] else if (existing.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              query.isEmpty
                  ? 'Noch keine Connections. Du kannst direkt per @Name einladen.'
                  : 'Keine passende Connection. Tippe auf die Lupe, um den @Namen zu suchen.',
            ),
          ),
      ],
    ];
  }

  Widget _heading(String label) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.target.label)),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: MomentumSpacing.formInsets(context),
          children: [
            Text(
              widget.target.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.target.description case final description?) ...[
              const SizedBox(height: 8),
              Text(description),
            ],
            if (_confirmation case final confirmation?)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    confirmation,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            if (_busy) const LinearProgressIndicator(),
            if (_directory case final directory?)
              ..._people(directory)
            else if (_error case final message?) ...[
              Semantics(liveRegion: true, child: Text(message)),
              TextButton(
                onPressed: _load,
                child: const Text('Erneut versuchen'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

extension on SharePerson {
  Widget avatar(String accountUid) => ProfileAvatar(
    profile: {
      'uid': uid,
      'name': name,
      'handle': handle,
      'avatarVersion': avatarVersion,
    },
    lookupHandle: handle,
    accountUid: accountUid,
  );
}

class _InvitePreview extends StatefulWidget {
  const _InvitePreview({
    required this.scope,
    required this.target,
    required this.person,
    required this.inherited,
  });
  final SharingScope scope;
  final ShareTarget target;
  final SharePerson person;
  final List<ShareRecord> inherited;

  @override
  State<_InvitePreview> createState() => _InvitePreviewState();
}

class _InvitePreviewState extends State<_InvitePreview> {
  String _invitation = const Uuid().v4();
  late final _rights = SharingRights(widget.target.kind);
  bool _history = false;
  bool _sending = false;
  bool _outdated = false;
  String? _error;

  // Retrying the same payload is idempotent. A changed offer needs a new
  // key so a delayed confirmation cannot acknowledge different rights.
  void _edit([VoidCallback? change]) => setState(() {
    change?.call();
    if (_error != null && !_outdated) {
      _invitation = const Uuid().v4();
      _error = null;
    }
  });

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (!await widget.scope.sync.syncNow()) {
        _error =
            'Gleiche zuerst den Kontobestand ab. Die Einladung wurde noch nicht gesendet.';
        return;
      }
      if (!mounted) return;
      final result = await widget.scope.call('invite', {
        'kind': widget.target.kind,
        'objectId': widget.target.id,
        'recipient': widget.person.uid,
        'invitationId': _invitation,
        'newOnly': true,
        'history': _history,
        'includeSources': _rights.withSources,
        'rights': _rights.values,
      });
      if (!mounted) return;
      final invitation = result['invitation'];
      if (invitation == null ||
          invitation is Map && invitation['status'] != 'pending') {
        _outdated = true;
        _error = 'Der Einladungsstatus hat sich geändert. Prüfe die Freigaben.';
        return;
      }
      Navigator.pop(context, true);
    } on SparkException catch (error) {
      _outdated = error.code == 'already-exists';
      _error = switch (error.code) {
        'already-exists' =>
          'Für diese Person besteht bereits eine Freigabe oder Einladung.',
        'permission-denied' =>
          'Die Freigabe ist nicht möglich. Prüfe dein Profil und die Sichtbarkeit dieses Inhalts.',
        'not-found' =>
          'Inhalt oder Profil nicht gefunden. Prüfe dein Profil und den Kontostand.',
        _ =>
          'Keine Bestätigung erhalten. Prüfe die Verbindung und versuche es erneut.',
      };
    } catch (_) {
      _error =
          'Keine Bestätigung erhalten. Prüfe die Verbindung und versuche es erneut.';
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Einladung prüfen')),
      body: SafeArea(
        child: ListView(
          padding: MomentumSpacing.formInsets(context),
          children: [
            Text(target.title, style: theme.textTheme.titleLarge),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: widget.person.avatar(widget.scope.sync.uid),
              title: Text(widget.person.name),
              subtitle:
                  widget.person.handle == null
                      ? null
                      : Text('@${widget.person.handle}'),
              trailing: IconButton(
                tooltip: 'Person ändern',
                onPressed: _sending ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
            if (target.description case final description?) Text(description),
            if (widget.inherited.isNotEmpty)
              Text(
                'Zusätzlich zu ${widget.inherited.map((r) => '„${r['title']}“').join(', ')}. Andere Freigaben und deren Rechte bleiben bestehen.',
              ),
            if (target.sources case final sources?)
              SwitchListTile(
                title: const Text('Quell-Trackings mitfreigeben'),
                subtitle: Text(sources),
                contentPadding: EdgeInsets.zero,
                value: _rights.withSources,
                onChanged:
                    _sending
                        ? null
                        : (value) => _edit(() => _rights.includeSources(value)),
              ),
            const Divider(height: 32),
            SharingRightsEditor(
              rights: _rights,
              onChanged: _sending ? null : _edit,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bisherigen Verlauf freigeben'),
              subtitle: Text(
                _history
                    ? 'Auch frühere Einträge, Werte und Notizen werden sichtbar.'
                    : 'Nur offene und neue Einträge. Frühere Abschlüsse bleiben privat.',
              ),
              value: _history,
              onChanged:
                  _sending ? null : (value) => _edit(() => _history = value),
            ),
            const SizedBox(height: 16),
            if (_sending) const LinearProgressIndicator(),
            if (_error case final message?)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ),
            FilledButton(
              onPressed:
                  _sending
                      ? null
                      : _outdated
                      ? () => Navigator.pop(context, false)
                      : _send,
              child: Text(_outdated ? 'Freigaben prüfen' : 'Einladen'),
            ),
            TextButton(
              onPressed: _sending ? null : () => Navigator.pop(context),
              child: const Text('Abbrechen'),
            ),
          ],
        ),
      ),
    );
  }
}
