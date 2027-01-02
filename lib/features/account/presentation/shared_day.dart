part of 'shared_access_screen.dart';

typedef SharedRow = Map<String, dynamic>;

/// Read-only projection. Received items never go into the owner's local tables.
class SharedDay {
  SharedDay._(this.scope, this.date, SharedRow data, this.notice)
    : ready = data.containsKey('outgoing'),
      items = _rows(data['results']),
      projects = _rows(data['projects']),
      outgoing = _rows(data['outgoing']),
      avatars = {
        for (final e in (data['avatars'] as Map? ?? {}).entries)
          e.key as String: MemoryImage(base64Decode(e.value)),
      } {
    // Decode at the load boundary, so an invalid snapshot can never break
    // the recipient's local list or fall through to local actions.
    for (final item in items) {
      if (item['kind'] != 'bundle') {
        _projected[item] = _projectTask(item);
      }
    }
  }

  final _projected = <SharedRow, TaskForDate>{};
  TaskForDate projectTask(SharedRow item) => _projected[item]!;

  static List<SharedRow> _rows(dynamic value) =>
      (value as List? ?? const []).map(_map).toList();
  final bool ready;
  final SharingScope? scope;
  final DateTime date;
  final Widget? notice;
  final List<SharedRow> items, projects, outgoing;
  final Map<String, MemoryImage> avatars;

  static bool canAnswer(SharedRow row) =>
      row['waiting'] != true &&
      row['pendingSync'] != true &&
      _canAnswerShared(row, feed: true);

  static String projectKey(SharedRow item) =>
      'shared:${item['owner']}:${item['project']}';
  static String entryKey(SharedRow item) =>
      'shared:${item['owner']}:${item['entry']}';

  List<SharedRow> recipients(String subject, [String? project]) => [
    for (final g in outgoing)
      if ('${g['kind']}:${g['objectId']}' == subject ||
          project != null && g['kind'] == 'project' && g['objectId'] == project)
        g,
  ];

  Widget? avatar(List<SharedRow> grants, {String? entry}) {
    if (grants.isEmpty) return null;
    final names = <String, String>{};
    final access = <String, Set<String>>{};
    for (final g in grants) {
      final incoming = g['recipient'] == null || g['incoming'] == true;
      final id = (incoming ? g['owner'] : g['recipient']) as String;
      final name = (g['person'] ?? g['senderName'] ?? 'Mitglied') as String;
      names[id] = name.trim().isEmpty ? 'Mitglied' : name;
      final rights = g['rights'] as Map?;
      final labels = access.putIfAbsent(id, () => {});
      if (rights == null) {
        if (g['recordingPath'] != null) labels.add('Erfassen');
        if (g['correctionPath'] != null) labels.add('Korrigieren');
        if (g['canEdit'] == true) labels.add('Bearbeiten');
      } else {
        if (rights['record'] == true) labels.add('Erfassen');
        if (rights['correct'] == true) labels.add('Korrigieren');
        if (rights['edit'] == true) labels.add('Bearbeiten');
        if (g['kind'] == 'project' && rights['create'] == true) {
          labels.add('Neue Inhalte');
        }
        if (g['kind'] == 'project' && rights['removeOwn'] == true) {
          labels.add('Eigene Inhalte entfernen');
        }
      }
    }
    final person = names.values.first;
    final image = avatars[names.keys.first];
    const colors = [
      Color(0xffddd3ff),
      Color(0xffffdfb8),
      Color(0xffbde7f5),
      Color(0xffb6ead1),
    ];
    final color =
        colors[names.keys.first.codeUnits.fold<int>(0, (sum, c) => sum + c) %
            colors.length];
    final label = 'Geteilt mit ${names.values.join(', ')}';
    final both = grants.any(
      (g) =>
          g['both'] == true || (g['both'] is List && g['both'].contains(entry)),
    );
    final actor =
        grants
            .where(
              (g) =>
                  entry != null &&
                  (g['completed'] as List? ?? []).contains(entry),
            )
            .firstOrNull?['person'] ??
        grants.first['completionLabel'];
    return Builder(
      builder:
          (context) => IconButton(
            tooltip: label,
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            onPressed:
                () => showDialog<void>(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        title: Text(
                          grants.first['incoming'] == true ||
                                  grants.first['recipient'] == null
                              ? 'Deine Rechte'
                              : 'Freigegebene Rechte',
                        ),
                        scrollable: true,
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final e in names.entries) ...[
                              Text(
                                e.value,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                access[e.key]!.isEmpty
                                    ? 'Nur ansehen'
                                    : access[e.key]!.join(' · '),
                              ),
                            ],
                            if (both)
                              const Text('Beide bestätigt')
                            else if (actor != null)
                              Text(
                                actor == 'Du'
                                    ? 'Von dir erfasst'
                                    : 'Erfasst von $actor',
                              ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Schließen'),
                          ),
                        ],
                      ),
                ),
            icon: CircleAvatar(
              radius: 12,
              foregroundImage: image,
              onForegroundImageError: image == null ? null : (_, __) {},
              backgroundColor: color,
              foregroundColor: const Color(0xff432c70),
              child: Text(
                person.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
    );
  }

  // Map the authorized snapshot to the same model as a local occurrence.
  // Never insert it into the recipient's private Drift tables.
  TaskForDate _projectTask(SharedRow item) {
    final db = scope!.sync.database;
    final task = db.aufgaben.map(
      transferAccountRow('aufgaben', _map(item['task']), upload: false)!,
    );
    final entry = db.taskEntries.map(
      transferAccountRow('task_entries', {
        ..._map(item['record']),
        // The offline queue can already contain a newer answer.
        'status': item['status'],
        'checkbox_value': item['answer'],
      }, upload: false)!,
    );
    if (task.id != item['taskId'] ||
        entry.taskId != task.id ||
        entry.id != item['entry'] ||
        dayKey(entry.scheduledDate) != item['day'] ||
        task.taskType != item['taskType'] ||
        task.erfassungsmodus != item['mode']) {
      throw const FormatException('Ungültiger gemeinsamer Eintrag');
    }
    final project =
        item['project'] == null
            ? null
            : Project(
              id: projectKey(item),
              isCategory: item['isCategory'] == true,
              isPrivate: false,
              name: item['projectName'],
              description: '',
              colorHex: item['projectColor'] ?? '#667085',
              sortOrder: 0,
              revision: 0,
              updatedAt: task.createdAt,
            );
    return TaskForDate(
      task: task,
      entry: entry,
      project: project,
      entryValue:
          item['value'] == null
              ? null
              : db.taskEntryValues.map(_map(item['value'])),
    );
  }

  Widget task(SharedRow item, {TaskForDate? projected, String? metaLabel}) =>
      _SharedTaskBinding(
        key: ValueKey(entryKey(item)),
        day: this,
        item: item,
        task: item['kind'] == 'bundle' ? null : projected ?? projectTask(item),
        metaLabel: metaLabel,
      );

  Widget projectCard(
    BuildContext context,
    SharedRow grant,
    ProjectRepository repository,
  ) {
    final project = Project(
      id: grant['objectId'],
      isCategory: grant['isCategory'] == true,
      isPrivate: false,
      name: grant['title'],
      description: grant['description'] ?? '',
      colorHex: grant['color'] ?? '#667085',
      sortOrder: 0,
      revision: grant['version'],
      updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
    return ProjectCard(
      project: project,
      categoryName:
          projects
              .where(
                (p) =>
                    p['owner'] == grant['owner'] &&
                    p['objectId'] == grant['categoryId'],
              )
              .firstOrNull?['title'],
      closed: grant['goalClosed'] == true,
      aborted: grant['goalAborted'] == true,
      avatar: avatar([grant]),
      onOpen:
          () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => _SharedContentScreen(scope: scope!, grant: grant),
            ),
          ),
      onEdit:
          grant['rights']['edit'] != true
              ? null
              : () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder:
                      (_) => ProjectEditScreen(
                        project: project,
                        repository: repository,
                        onSave: (changes) async {
                          final sync = scope!.sync;
                          final id = const Uuid().v4();
                          await sync.queueSharingRequest(id, {
                            'operation': id,
                            'action': 'editProject',
                            'projectId': project.id,
                            'grantId': grant['grantId'],
                            'grantVersion': grant['version'],
                            'changes': changes,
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
                        },
                      ),
                ),
              ),
    );
  }
}

class SharedDayBuilder extends StatefulWidget {
  const SharedDayBuilder({
    super.key,
    required this.date,
    required this.builder,
  });
  final DateTime date;
  final Widget Function(BuildContext, SharedDay) builder;
  @override
  State<SharedDayBuilder> createState() => _SharedDayBuilderState();
}

class _SharedDayBuilderState extends State<SharedDayBuilder> {
  SharingScope? _scope;
  int? _revision;
  int? _dayRevision;
  int _version = 0;
  SharedDay? _day;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = SharingScope.maybeOf(context);
    if (_scope?.sync == scope?.sync) return;
    _scope?.sync.removeListener(_changed);
    _scope = scope;
    _revision = scope?.sync.sharingRevision;
    _dayRevision = scope?.sync.dayRevision;
    scope?.sync.addListener(_changed);
    _day = null;
    _load();
  }

  @override
  void didUpdateWidget(SharedDayBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(widget.date, oldWidget.date)) {
      _day = null;
      _load();
    }
  }

  @override
  void dispose() {
    _scope?.sync.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final sync = _scope!.sync;
    if (_revision == sync.sharingRevision && _dayRevision == sync.dayRevision) {
      return;
    }
    if (_revision != sync.sharingRevision) setState(() => _day = null);
    _dayRevision = sync.dayRevision;
    _revision = sync.sharingRevision;
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    final version = ++_version;
    final sync = _scope?.sync;
    if (sync == null) return;
    try {
      final data = await sync.sharedDay(dayKey(widget.date), refresh: refresh);
      if (!mounted || version != _version) return;
      final day = SharedDay._(_scope, widget.date, data, null);
      setState(() => _day = day);
    } catch (_) {
      if (!mounted || version != _version) return;
      setState(
        () =>
            _day = SharedDay._(
              _scope,
              widget.date,
              {},
              ListTile(
                title: const Text(
                  'Gemeinsame Inhalte sind gerade nicht erreichbar.',
                ),
                trailing: IconButton(
                  tooltip: 'Gemeinsame Inhalte aktualisieren',
                  onPressed: () => _load(refresh: true),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _day ?? SharedDay._(_scope, widget.date, {}, null),
  );
}
