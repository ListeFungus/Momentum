import 'package:flutter/material.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import '../data/project_repository.dart';
import '../data/project_contributions.dart';
import '../data/project_goals.dart';

class ProjectActivityScreen extends StatefulWidget {
  const ProjectActivityScreen({
    required this.repo,
    required this.title,
    this.projectId,
    this.owner,
    this.scope,
    super.key,
  });
  final ProjectRepository repo;
  final String title;
  final String? projectId, owner;
  final SharingScope? scope;
  @override
  State<ProjectActivityScreen> createState() => _ProjectActivityScreenState();
}

class _ProjectActivityScreenState extends State<ProjectActivityScreen> {
  late final _today = widget.repo.goals.today;
  late DateTime _from = calendarAddDays(_today, -29), _through = _today;
  late Future<ProjectActivity> _query = _load();
  int? _revision;
  int? _preset = 30;
  bool _percent = false;
  @override
  void initState() {
    super.initState();
    _revision = widget.scope?.sync.sharingRevision;
    widget.scope?.sync.addListener(_changed);
  }

  @override
  void dispose() {
    widget.scope?.sync.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final revision = widget.scope?.sync.sharingRevision;
    if (mounted && revision != _revision) {
      _revision = revision;
      _refresh();
    }
  }

  Future<ProjectActivity> _load() {
    final scope = widget.scope;
    return widget.repo.contributions.load(
      from: _from,
      through: _through,
      projectId: widget.projectId,
      owner: widget.owner,
      shared:
          scope == null
              ? null
              : (data) => scope.call('projectContributions', data),
    );
  }

  void _refresh() => setState(() {
    _query = _load();
  });
  Future<void> _range(int? days) async {
    if (days == null) {
      final dates = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1900),
        lastDate: _today,
        initialDateRange: DateTimeRange(start: _from, end: _through),
        helpText: 'Zeitraum wählen',
        saveText: 'Anwenden',
      );
      if (dates == null || !mounted) return;
      _from = dates.start;
      _through = dates.end;
    } else {
      _through = _today;
      _from = calendarAddDays(_today, 1 - days);
    }
    _preset = days;
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Erledigungen'),
      actions: [
        IconButton(
          tooltip: 'Aktualisieren',
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
        children: [
          Text(widget.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final days in [7, 30, null])
                ChoiceChip(
                  label: Text(days == null ? 'Zeitraum' : '$days Tage'),
                  selected: _preset == days,
                  avatar:
                      days == null
                          ? const Icon(Icons.date_range_outlined, size: 18)
                          : null,
                  onSelected: (_) => _range(days),
                ),
            ],
          ),
          Text('${displayGoalDay(_from)} – ${displayGoalDay(_through)}'),
          const SizedBox(height: 24),
          FutureBuilder<ProjectActivity>(
            future: _query,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      snapshot.error is GoalProblem
                          ? (snapshot.error as GoalProblem).message
                          : 'Die Erledigungen konnten nicht geladen werden.',
                    ),
                    TextButton(
                      onPressed: _refresh,
                      child: const Text('Erneut versuchen'),
                    ),
                  ],
                );
              }
              return _summary(snapshot.requireData);
            },
          ),
        ],
      ),
    ),
  );

  String _number(num value) => goalNumber((value * 100).round() / 100);
  String _timing(int count, int days, String label) {
    final span = days == 1 ? '1 Tag' : '$days Tage';
    return '$count $label (${count > 1 ? "bis zu " : ""}$span)';
  }

  Widget _summary(ProjectActivity activity) {
    final s = activity.summary, styles = Theme.of(context).textTheme;
    final ordered =
        s.contributions.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activity.partial) ...[
          Text(
            'Abgleich unvollständig. Nur verfügbare Daten werden angezeigt.',
            style: styles.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text('Im Zeitraum fällig', style: styles.titleMedium),
        const SizedBox(height: 4),
        if (s.due == 0)
          const Text('Keine Fälligkeiten')
        else ...[
          Text(
            '${s.doneByDue} von ${s.due} erledigt · ${_number(100 * s.quota!)} %',
            style: styles.titleLarge,
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: s.quota,
            borderRadius: BorderRadius.circular(4),
            minHeight: 6,
          ),
          if (s.late > 0 || s.early > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                [
                  if (s.early > 0)
                    _timing(s.early, s.maxEarlyDays, 'vorzeitig'),
                  if (s.late > 0) _timing(s.late, s.maxLateDays, 'verspätet'),
                ].join(' · '),
              ),
            ),
        ],
        const Divider(height: 36),
        Text('Im Zeitraum erledigt', style: styles.titleMedium),
        const SizedBox(height: 4),
        Text(
          '${s.completed} ${s.completed == 1 ? "Aufgabe" : "Aufgaben"} · ${_number(s.average)} pro Tag',
          style: styles.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          'Alle ${s.days} Kalendertage zählen, auch Tage ohne Erledigungen.',
          style: styles.bodySmall,
        ),
        if (s.completed > 0) ...[
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text('Beiträge', style: styles.titleMedium),
              FilterChip(
                label: const Text('Anteile in %'),
                selected: _percent,
                onSelected: (v) => setState(() => _percent = v),
              ),
            ],
          ),
          for (final e in ordered) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    activity.names[e.key] ?? 'Unbekannt',
                    style: styles.bodyLarge,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _percent
                      ? '${_number(100 * e.value / s.completed)} %'
                      : '${e.value}',
                  style: styles.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: e.value / s.completed,
              minHeight: 5,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
          if (s.contributions.containsKey(null))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Bei einzelnen Erledigungen ist die Person nicht eindeutig zuordenbar.',
                style: styles.bodySmall,
              ),
            ),
        ],
        const SizedBox(height: 20),
        Text(
          'Eine später erledigte Aufgabe zählt für die Quote am Fälligkeitstag und als Beitrag am Tag der Erledigung.',
          style: styles.bodySmall,
        ),
      ],
    );
  }
}
