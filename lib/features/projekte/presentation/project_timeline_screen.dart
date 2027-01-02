import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/auszeiten/presentation/auszeiten.dart';
import '../data/project_repository.dart';
import '../data/project_goal_repository.dart';
import '../data/project_goals.dart';
import '../data/project_goal_evaluation.dart';
import '../data/project_timeline.dart';
import 'project_goal_editor.dart' show confirmGoalChange;

Future<void> planProjectBreak(
  BuildContext context,
  ProjectRepository repo,
  String projectId,
) => showTimeOff(context, repo.database, projectId: projectId);

class ProjectTimelineScreen extends StatefulWidget {
  const ProjectTimelineScreen({
    required this.project,
    required this.repository,
    super.key,
  });
  final Project project;
  final ProjectRepository repository;
  @override
  State<ProjectTimelineScreen> createState() => _ProjectTimelineScreenState();
}

class _ProjectTimelineScreenState extends State<ProjectTimelineScreen> {
  String get id => widget.project.id;
  ProjectGoalRepository get repo => widget.repository.goals;
  late final _watch = repo.watch(id);
  bool get writable =>
      widget.project.archivedAt == null && widget.project.trashedAt == null;
  bool _busy = false;

  Future<void> _save(Future<void> Function() change) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await change();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is GoalProblem
                  ? error.message
                  : 'Die Phase konnte nicht geändert werden. Bitte versuche es erneut.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(ProjectGoalState state, [ProjectPhase? original]) async {
    final first = state.timeline.start ?? DateTime(1900);
    final last = state.result.closedOn ?? DateTime(2200);
    DateTime inRun(DateTime day) =>
        day.isAfter(last)
            ? last
            : day.isBefore(first)
            ? first
            : day;
    final dates = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange:
          original == null
              ? null
              : DateTimeRange(
                start: inRun(original.from),
                end: inRun(original.through),
              ),
      helpText: 'Erster und letzter Tag der Phase',
      saveText: 'Weiter',
    );
    if (dates == null || !mounted) return;
    var name = original?.title ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, update) => AlertDialog(
                  title: Text(
                    original == null ? 'Neue Phase' : 'Phase bearbeiten',
                  ),
                  scrollable: true,
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${displayGoalDay(dates.start)} – ${displayGoalDay(dates.end)}',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: name,
                        onChanged: (value) => update(() => name = value),
                        autofocus: true,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          hintText: 'z. B. Keto',
                        ),
                      ),
                      const Text(
                        'Der Zeitraum dient dem Vergleich. Deine Trackings laufen weiter.',
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Abbrechen'),
                    ),
                    FilledButton(
                      onPressed:
                          name.trim().isEmpty
                              ? null
                              : () => Navigator.pop(ctx, true),
                      child: const Text('Speichern'),
                    ),
                  ],
                ),
          ),
    );
    if (ok == true) {
      await _save(
        () => repo.savePhase(
          id,
          revision: state.revision,
          phaseId: original?.id,
          title: name,
          from: dates.start,
          through: dates.end,
        ),
      );
    }
  }

  Future<void> _delete(ProjectGoalState state, ProjectPhase phase) async {
    if (await confirmGoalChange(
      context,
      'Phase entfernen?',
      '„${phase.title}“ wird entfernt. Messwerte und Ziele bleiben erhalten.',
      'Entfernen',
    )) {
      await _save(
        () => repo.removePhase(id, phase.id, revision: state.revision),
      );
    }
  }

  Widget _phase(
    ProjectPhase p,
    ProjectGoalPlan plan,
    Map<String, List<GoalSample>> samples, {
    ProjectGoalState? state,
  }) {
    final goals =
        plan.goals
            .where(
              (g) =>
                  g.kind == ProjectGoalKind.measure &&
                  samples.containsKey(g.id),
            )
            .toList();
    String number(double? v, String unit) =>
        v == null ? '–' : '${goalNumber((v * 100).round() / 100)} $unit'.trim();
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(p.title, style: Theme.of(context).textTheme.titleMedium),
          Text('${displayGoalDay(p.from)} – ${displayGoalDay(p.through)}'),
          if (goals.isEmpty)
            const Text('Hinterlege ein Messziel, um Werte zu vergleichen.'),
          for (final g in goals)
            Builder(
              builder: (_) {
                final average = p.compare(samples[g.id]!);
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${g.title} · Mittelwert',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      for (final item in [
                        ('Davor', average.before),
                        ('Während', average.during),
                        ('Danach', average.after),
                      ])
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 10,
                          children: [
                            Text(item.$1),
                            Text(number(item.$2, g.unit)),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          if (state != null && writable)
            Wrap(
              spacing: 6,
              children: [
                if (!state.result.closed &&
                    p.through.isAfter(repo.today) &&
                    !p.from.isAfter(repo.today))
                  TextButton(
                    onPressed:
                        _busy
                            ? null
                            : () => _save(
                              () => repo.savePhase(
                                id,
                                revision: state.revision,
                                phaseId: p.id,
                                title: p.title,
                                from: p.from,
                                through: repo.today,
                              ),
                            ),
                    child: const Text('Heute beenden'),
                  ),
                TextButton(
                  onPressed: _busy ? null : () => _edit(state, p),
                  child: const Text('Bearbeiten'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _delete(state, p),
                  child: const Text('Entfernen'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _archive(ProjectRun run, int number) {
    final end = displayGoalDay(run.result.closedOn!);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('Durchlauf $number'),
      subtitle: Text(
        '${run.result.aborted ? "Abgebrochen" : "Abgeschlossen"} am $end',
      ),
      children: [
        for (final pause in run.pauses)
          Text(
            'Laufzeit pausiert · ${displayGoalDay(pause.from)} – ${displayGoalDay(pause.through)}',
          ),
        for (final goal in run.plan.goals.indexed) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(goal.$2.title),
            subtitle: Text(run.result.scores[goal.$1].value),
          ),
          if ((run.samples[goal.$2.id] ?? []).isNotEmpty)
            ExpansionTile(
              title: const Text('Messwerte'),
              children: [
                for (final s in run.samples[goal.$2.id]!)
                  Text(
                    '${displayGoalDay(s.date)} · ${goalNumber(s.amount)} ${goal.$2.unit}',
                  ),
              ],
            ),
        ],
        for (final p in run.phases) _phase(p, run.plan, run.samples),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verlauf und Phasen')),
    body: SafeArea(
      child: StreamBuilder<ProjectGoalState>(
        stream: _watch,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Der Verlauf konnte nicht geladen werden.'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final s = snapshot.requireData, t = s.timeline;
          final samples = {
            for (final g in s.plan.goals)
              if (g.kind == ProjectGoalKind.measure &&
                  s.data.sourceProblem(g) == null)
                g.id:
                    s.data
                        .samples(g, fullHistory: true)
                        .where(
                          (v) =>
                              !v.date.isAfter(s.result.closedOn ?? repo.today),
                        )
                        .toList(),
          };
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 48),
            children: [
              Text(
                widget.project.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'Durchlauf ${t.history.length + 1}${t.start == null ? "" : " · seit ${displayGoalDay(t.start!)}"}',
              ),
              for (final score in s.result.scores)
                Text('${score.title} · ${score.value}'),
              for (final pause in t.pauses.values)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Laufzeit pausiert · ${displayGoalDay(pause.from)} – ${displayGoalDay(pause.through)}',
                  ),
                ),
              const Divider(height: 34),
              Text('Phasen', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (t.phases.isEmpty)
                const Text(
                  'Vergleiche deine Messwerte vor, während und nach einem Zeitraum.',
                ),
              for (final p in t.phases) _phase(p, s.plan, samples, state: s),
              if (writable)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _edit(s),
                  icon: const Icon(Icons.add),
                  label: const Text('Phase anlegen'),
                ),
              if (t.history.isNotEmpty) ...[
                const Divider(height: 34),
                Text(
                  'Frühere Durchläufe',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final (i, run) in t.history.indexed)
                  _archive(run, t.history.length - i),
              ],
            ],
          );
        },
      ),
    ),
  );
}
