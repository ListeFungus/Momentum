part of 'shared_access_screen.dart';

class SharedAccessScreen extends StatelessWidget {
  const SharedAccessScreen({
    super.key,
    this.person,
    this.showInvitations = false,
  });

  final SharePerson? person;
  final bool showInvitations;

  @override
  Widget build(BuildContext context) {
    final scope = SharingScope.maybeOf(context);
    if (scope == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gemeinsame Inhalte')),
        body: const Center(child: Text('Melde dich für Freigaben an.')),
      );
    }
    return _SharingOverview(
      key: ObjectKey(scope.sync),
      scope: scope,
      person: person,
      showInvitations: showInvitations,
    );
  }
}

class _SharingOverview extends StatefulWidget {
  const _SharingOverview({
    required super.key,
    required this.scope,
    required this.person,
    required this.showInvitations,
  });

  final SharingScope scope;
  final SharePerson? person;
  final bool showInvitations;

  @override
  State<_SharingOverview> createState() => _SharingOverviewState();
}

class _SharingOverviewState extends State<_SharingOverview>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  SharingDirectory? _directory;
  bool _busy = false;
  bool _reload = false;
  int? _revision;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.showInvitations ? 2 : 0,
    );
    _revision = widget.scope.sync.sharingRevision;
    widget.scope.sync.addListener(_refreshOnChange);
    _refresh();
  }

  @override
  void dispose() {
    widget.scope.sync.removeListener(_refreshOnChange);
    _tabs.dispose();
    super.dispose();
  }

  void _refreshOnChange() {
    final revision = widget.scope.sync.sharingRevision;
    if (revision == _revision || !mounted) return;
    _revision = revision;
    if (_busy) {
      _reload = true;
    } else {
      _refresh();
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _refresh({Future<void> Function()? change}) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (change != null) {
        await change();
        if (!mounted) return;
        _directory = null;
      }
      do {
        _reload = false;
        _directory = await SharingDirectory.load(widget.scope);
      } while (mounted && _reload);
    } on SparkException catch (error) {
      _error = _sharingError(error);
      if (error.code == 'permission-denied' ||
          error.code == 'unauthenticated') {
        _directory = null;
      }
    } catch (_) {
      _error = 'Der Abgleich ist gerade nicht erreichbar.';
    } finally {
      if (mounted) {
        if (_error != null && change != null) _notice(_error!);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _apply(
    String action,
    ShareRecord record, [
    ShareRecord? access,
  ]) => _refresh(
    change: () async {
      await widget.scope.call(action, {
        if (record['status'] == 'pending') ...{
          'invitationId': record['invitationId'],
          'offerVersion': record['version'],
        } else ...{
          'grantId': record['grantId'],
          'grantVersion': record['version'],
        },
        ...?access,
      });
      if (!mounted) return;
      if (action == 'accept' && widget.person == null) _tabs.animateTo(0);
      _notice(switch (action) {
        'accept' => '„${record['title']}“ wurde mit dir geteilt.',
        'decline' => 'Einladung abgelehnt.',
        'withdraw' => 'Einladung zurückgezogen.',
        'access' => 'Rechte für „${record['title']}“ gespeichert.',
        'leave' => 'Freigabe verlassen.',
        _ => 'Zugriff entzogen.',
      });
    },
  );

  Future<void> _end(ShareRecord record, SharePerson person) async {
    final leaving = record['incoming'] == true;
    final result = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            scrollable: true,
            title: Text(leaving ? 'Freigabe verlassen?' : 'Zugriff entziehen?'),
            content: Text(
              '„${record['title']}“ · ${person.label}\n\n'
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

  Future<void> _rights(ShareRecord record, SharePerson person) async {
    final rights = SharingRights.fromRecord(record);
    var history = record['history'] == true;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder:
            (context) => StatefulBuilder(
              builder:
                  (context, update) => Scaffold(
                    appBar: AppBar(title: const Text('Rechte anpassen')),
                    body: SafeArea(
                      child: ListView(
                        padding: MomentumSpacing.formInsets(context),
                        children: [
                          Text(
                            record['title'] ?? 'Inhalt',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text('Für ${person.label}'),
                          const Divider(height: 32),
                          SharingRightsEditor(
                            rights: rights,
                            onChanged: () => update(() {}),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Bisherigen Verlauf freigeben'),
                            subtitle: Text(
                              history
                                  ? 'Auch frühere Einträge, Werte und Notizen werden sichtbar.'
                                  : 'Nur bei der Freigabe offene und spätere Einträge.',
                            ),
                            value: history,
                            onChanged: (value) => update(() => history = value),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Speichern'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Abbrechen'),
                          ),
                        ],
                      ),
                    ),
                  ),
            ),
      ),
    );
    if (saved != true || !mounted) return;
    if (history != (record['history'] == true)) {
      final confirm = await showDialog<bool>(
        context: context,
        builder:
            (context) => AlertDialog(
              scrollable: true,
              title: Text(
                history
                    ? 'Bisherigen Verlauf freigeben?'
                    : 'Verlauf einschränken?',
              ),
              content: Text(
                history
                    ? '${person.label} erhält auch Zugriff auf frühere Einträge von „${record['title']}“.'
                    : 'Für ${person.label} gilt wieder der Zeitraum seit Freigabe von „${record['title']}“. Bereits gesehene Informationen lassen sich nicht zurückholen.',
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
      if (confirm != true || !mounted) return;
    }
    await _apply('access', record, {
      'rights': rights.values,
      'history': history,
    });
  }

  Future<void> _visit(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final single = widget.person != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(single ? 'Freigaben' : 'Gemeinsame Inhalte'),
        bottom:
            single
                ? null
                : TabBar(
                  controller: _tabs,
                  tabAlignment: TabAlignment.start,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 11),
                  isScrollable: true,
                  tabs: const [
                    Tab(text: 'Freigaben'),
                    Tab(text: 'Personen'),
                    Tab(text: 'Einladungen'),
                    Tab(text: 'Übernahmen'),
                  ],
                ),
      ),
      body: SafeArea(
        child:
            single
                ? _list('person')
                : TabBarView(
                  controller: _tabs,
                  children: [
                    _list('shares'),
                    _list('people'),
                    _list('invitations'),
                    const ContentTransferList(),
                  ],
                ),
      ),
    );
  }

  Widget _list(String view) {
    final data = _directory;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        key: PageStorageKey(view),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: MomentumSpacing.formInsets(context),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?) ...[
            Semantics(liveRegion: true, child: Text(error)),
            TextButton(
              onPressed: _busy ? null : _refresh,
              child: const Text('Erneut versuchen'),
            ),
          ],
          if (data != null) ...[
            if (!data.contactsAvailable) ...[
              const Text(
                'Connections konnten nicht geladen werden. Einzelne Namen können fehlen.',
              ),
              TextButton(
                onPressed: _busy ? null : _refresh,
                child: const Text('Erneut versuchen'),
              ),
            ],
            if (view == 'people')
              ..._people(data)
            else
              ..._shares(data, invites: view == 'invitations'),
          ],
        ],
      ),
    );
  }

  Widget _heading(String label) => Semantics(
    header: true,
    child: Text(
      label,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  List<Widget> _people(SharingDirectory data) {
    final contactIds = data.connections.map((p) => p.uid).toSet();
    final others = data.records
        .where(isCurrentShare)
        .map(otherParty)
        .toSet()
        .difference(contactIds);
    Widget personRow(SharePerson person) {
      final records = data.forPerson(person.uid);
      final count = records.where((r) => r['status'] == 'accepted').length;
      final open = records.where((r) => r['status'] == 'pending').length;
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(person.name),
        subtitle: Text(
          [
            if (person.handle != null) '@${person.handle}',
            count == 0
                ? 'Keine Freigaben'
                : count == 1
                ? '1 Freigabe'
                : '$count Freigaben',
            if (open > 0) '$open ausstehend',
          ].join(' · '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : () => _visit(SharedAccessScreen(person: person)),
      );
    }

    return [
      _heading('Deine Connections'),
      if (data.connections.isEmpty && data.contactsAvailable)
        const Text(
          'Du kannst eine Person über ihren vollständigen @Namen hinzufügen.',
        ),
      for (final person in data.connections) personRow(person),
      OutlinedButton.icon(
        onPressed:
            _busy
                ? null
                : () => _visit(
                  PeopleScreen(
                    view: PeopleView.connections,
                    accountUid: widget.scope.sync.uid,
                  ),
                ),
        icon: const Icon(Icons.people_outline),
        label: const Text('Connections verwalten'),
      ),
      if (others.isNotEmpty) ...[
        const SizedBox(height: 24),
        _heading('Weitere Beteiligte'),
        for (final uid in others) personRow(data.person(uid)),
      ],
    ];
  }

  List<Widget> _shares(SharingDirectory data, {required bool invites}) {
    final person = widget.person;
    final records = person == null ? data.records : data.forPerson(person.uid);
    final current = records.where(
      (r) => r['status'] == (invites ? 'pending' : 'accepted'),
    );
    final pending = records.where((r) => r['status'] == 'pending');
    final closed = records.where((record) => !isCurrentShare(record));
    return [
      if (person != null) ...[
        Text(person.label, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
      ],
      if (current.isEmpty && (person == null || pending.isEmpty))
        Text(
          person != null
              ? 'Ihr habt noch keine gemeinsamen Inhalte oder offenen Einladungen.'
              : invites
              ? 'Keine offenen Einladungen zu Inhalten.'
              : 'Noch keine Freigaben. Über „Teilen“ an einer Aufgabe oder einem Projekt kannst du jemanden einladen.',
        ),
      for (final incoming in [true, false])
        if (current.any((r) => r['incoming'] == incoming)) ...[
          _heading(
            invites
                ? incoming
                    ? 'Erhalten'
                    : 'Gesendet'
                : incoming
                ? 'Mit mir geteilt'
                : 'Von mir geteilt',
          ),
          for (final record in current.where((r) => r['incoming'] == incoming))
            _tile(record, person ?? data.person(otherParty(record))),
          const SizedBox(height: 24),
        ],
      if (person != null && pending.isNotEmpty) ...[
        _heading('Offene Einladungen'),
        for (final record in pending) _tile(record, person),
      ],
      if (invites && closed.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Frühere Einladungen'),
          children: [
            for (final record in closed)
              _tile(record, data.person(otherParty(record))),
          ],
        ),
    ];
  }

  Widget _tile(ShareRecord record, SharePerson person) {
    final title = record['title'] as String? ?? 'Inhalt';
    final active = record['status'] == 'accepted';
    final pending = record['status'] == 'pending';
    final incoming = record['incoming'] == true;
    final kind = record['kind'];
    final theme = Theme.of(context);
    final status = switch (record['status']) {
      'pending' => 'Einladung ausstehend',
      'declined' => 'Abgelehnt',
      'withdrawn' => 'Zurückgezogen',
      'expired' => 'Abgelaufen',
      _ => 'Beendet',
    };
    final type = switch (kind) {
      'project' => 'Projekt oder Kategorie',
      'bundle' => 'Bündel',
      _ => 'Aufgabe oder Habit',
    };
    final sourceTitles = record['sourceTitles'] as List? ?? [];
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final blocked = _busy || _error != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.titleMedium),
        Text(
          [
            if (widget.person == null)
              '${incoming ? 'Von' : 'An'} ${person.label}'
            else if (pending)
              incoming ? 'Erhalten' : 'Gesendet',
            type,
          ].join(' · '),
          style: secondary,
        ),
        if (!active) Text(status, style: theme.textTheme.labelLarge),
        if (pending || active) ...[
          const SizedBox(height: 4),
          Text(SharingRights.fromRecord(record).summary),
          Text(
            record['history'] == true
                ? 'Mit bisherigem Verlauf'
                : 'Ab Freigabe',
            style: secondary,
          ),
          if (sourceTitles.isNotEmpty)
            Text('Mit Quellen · ${sourceTitles.join(', ')}'),
          if (pending && kind == 'project')
            const Text(
              'Gilt auch für neue Inhalte und aktuelle Zielwerte. Private Ausnahmen bleiben verborgen.',
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (pending && incoming) ...[
                FilledButton(
                  onPressed: blocked ? null : () => _apply('accept', record),
                  child: const Text('Annehmen'),
                ),
                TextButton(
                  onPressed: blocked ? null : () => _apply('decline', record),
                  child: const Text('Ablehnen'),
                ),
              ] else if (pending)
                TextButton(
                  onPressed: blocked ? null : () => _apply('withdraw', record),
                  child: const Text('Zurückziehen'),
                )
              else ...[
                if (incoming)
                  FilledButton.tonal(
                    onPressed:
                        blocked
                            ? null
                            : () => _visit(
                              kind == 'bundle'
                                  ? _SharedBundleScreen(
                                    scope: widget.scope,
                                    grant: record,
                                    bundleId: record['objectId'],
                                  )
                                  : _SharedContentScreen(
                                    scope: widget.scope,
                                    grant: record,
                                    taskId:
                                        kind == 'task'
                                            ? record['objectId']
                                            : null,
                                  ),
                            ),
                    child: const Text('Öffnen'),
                  )
                else
                  FilledButton.tonal(
                    onPressed: blocked ? null : () => _rights(record, person),
                    child: const Text('Rechte anpassen'),
                  ),
                TextButton(
                  onPressed: blocked ? null : () => _end(record, person),
                  child: Text(incoming ? 'Verlassen' : 'Zugriff entziehen'),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 12),
        const Divider(height: 1),
      ],
    );
  }
}
