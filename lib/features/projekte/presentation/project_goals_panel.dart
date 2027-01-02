import 'dart:async';
import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/theme/momentum_theme.dart';

import '../data/project_goals.dart';
import '../data/project_goal_repository.dart';
import '../data/project_repository.dart';
import 'project_goal_editor.dart';
import 'project_timeline_screen.dart';

class ProjectGoalsPanel extends StatefulWidget {
  const ProjectGoalsPanel({
    required this.project,
    required this.repository,
    super.key,
  });
  final Project project;
  final ProjectRepository repository;
  @override
  State<ProjectGoalsPanel> createState() => _ProjectGoalsPanelState();
}

class _ProjectGoalsPanelState extends State<ProjectGoalsPanel>
    with WidgetsBindingObserver {
  ProjectGoalRepository get repo => widget.repository.goals;
  String get id => widget.project.id;
  bool get writable =>
      widget.project.archivedAt == null && widget.project.trashedAt == null;
  late Stream<ProjectGoalState> _states = repo.watch(id);
  late DateTime _day = repo.today;
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _day = repo.today;
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  void _refresh() {
    if (mounted && repo.today != _day) {
      setState(() {
        _day = repo.today;
        _states = repo.watch(id);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _edit(ProjectGoalState state) async {
    await Navigator.push<ProjectGoalPlan>(
      context,
      MaterialPageRoute(
        builder:
            (_) => ProjectGoalEditor(
              repository: widget.repository,
              initial: state.plan,
              current: state,
            ),
      ),
    );
  }

  Future<void> _changeStatus(ProjectGoalState state) async {
    final close = !state.result.closed;
    final action = close ? 'Projekt abschließen' : 'Wieder öffnen';
    final ok = await confirmGoalChange(
      context,
      close ? 'Projekt abschließen?' : 'Projekt wieder öffnen?',
      close
          ? 'Momentum hält den heutigen Zielstand fest. Deine Aufgaben, Habits und Messwerte bleiben erhalten.'
          : 'Der Fortschritt wird wieder aus den aktuellen Aufgaben und Messwerten berechnet.',
      action,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await repo.setClosed(id, revision: state.revision, closed: close);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is GoalProblem
                  ? e.message
                  : 'Projektstatus konnte nicht gespeichert werden.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reading(
    ProjectGoalState state,
    ProjectGoal goal, [
    ProjectGoalReading? row,
  ]) async {
    await showDialog<void>(
      context: context,
      builder:
          (_) => _ReadingDialog(
            repo: repo,
            state: state,
            goal: goal,
            previous: row,
          ),
    );
  }

  Future<void> _runChange(ProjectGoalState state) async {
    final restart = state.result.closed;
    final ok = await confirmGoalChange(
      context,
      restart ? 'Neuen Durchlauf starten?' : 'Projekt abbrechen?',
      restart
          ? 'Deine Ziele starten heute neu. Bereits abgeschlossene einmalige Projektaufgaben werden neu angelegt. Laufende Routinen und Messreihen bleiben bestehen. Der bisherige Fortschritt bleibt im Verlauf sichtbar.'
          : 'Der aktuelle Fortschritt bleibt erhalten. Du kannst diesen Durchlauf später wieder öffnen. Aufgaben und Messreihen laufen weiter.',
      restart ? 'Neu starten' : 'Abbrechen und sichern',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      if (restart) {
        await repo.restart(id, revision: state.revision);
      } else {
        await repo.abort(id, revision: state.revision);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is GoalProblem
                  ? error.message
                  : 'Der Projektstand konnte nicht gespeichert werden. Prüfe deine Aufgaben und versuche es erneut.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget? _actions(ProjectGoalState state, int index) {
    final goal = state.plan.goals[index];
    if (goal.kind == ProjectGoalKind.period) return null;
    final rows = state.readingsFor(goal.id);
    final edit = writable && !state.result.closed;
    final today = repo.today;
    final canRecord =
        edit && (goal.start == null || !goal.start!.isAfter(today));
    final names =
        goal.sources
            .map((id) => state.data.sources[id]?.name)
            .whereType<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (names.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              names.join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (goal.start != null || goal.end != null)
          Text(
            '${goal.start == null ? "Beginn" : displayGoalDay(goal.start!)} – ${goal.end == null ? "offen" : displayGoalDay(goal.end!)}',
          ),
        if (goal.direct)
          Wrap(
            spacing: 8,
            children: [
              if (canRecord)
                TextButton.icon(
                  onPressed: () => _reading(state, goal),
                  icon: const Icon(Icons.add),
                  label: const Text('Messwert eintragen'),
                ),
              if (rows.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    final chosen = await showModalBottomSheet<
                      ProjectGoalReading
                    >(
                      context: context,
                      showDragHandle: true,
                      useSafeArea: true,
                      builder:
                          (ctx) => SafeArea(
                            child: ListView.builder(
                              shrinkWrap: true,
                              itemCount: rows.length + 1,
                              itemBuilder: (_, i) {
                                if (i == 0) {
                                  return ListTile(
                                    title: Text(
                                      goal.title,
                                      style: Theme.of(ctx).textTheme.titleLarge,
                                    ),
                                    subtitle: Text(
                                      edit
                                          ? 'Zum Korrigieren einen Wert auswählen.'
                                          : 'Gespeicherte Messwerte',
                                    ),
                                  );
                                }
                                final row = rows[rows.length - i];
                                final date = parseGoalDay(row.day);
                                return ListTile(
                                  title: Text(
                                    '${goalNumber(row.amount)} ${goal.unit}'
                                        .trim(),
                                  ),
                                  subtitle: Text(
                                    '${displayGoalDay(date)}${goal.includes(date) ? "" : " · Außerhalb des Zeitraums"}',
                                  ),
                                  trailing:
                                      edit
                                          ? const Icon(Icons.edit_outlined)
                                          : null,
                                  onTap:
                                      edit
                                          ? () => Navigator.pop(ctx, row)
                                          : null,
                                );
                              },
                            ),
                          ),
                    );
                    if (mounted && chosen != null) {
                      await _reading(state, goal, chosen);
                    }
                  },
                  child: Text('Verlauf (${rows.length})'),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<ProjectGoalState>(
    stream: _states,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() => _states = repo.watch(id)),
            child: const Text('Ziele erneut laden'),
          ),
        );
      }
      final state = snapshot.data;
      if (state == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final result = state.result;
      final empty = result.scores.isEmpty;
      return ListView(
        padding: MomentumSpacing.formInsets(context),
        children: [
          if (empty && !result.closed) ...[
            Text(
              'Was möchtest du erreichen?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Verfolge einen Messwert, erledige Aufgaben, bleib regelmäßig dran oder setze dir einen Zeitraum.',
            ),
            const SizedBox(height: 20),
          ] else ...[
            GoalProgressView(
              result: result,
              actions: (i) => _actions(state, i),
            ),
            const SizedBox(height: 20),
          ],
          if (writable) ...[
            if (result.canClose || result.closed) ...[
              FilledButton.icon(
                onPressed: _busy ? null : () => _changeStatus(state),
                icon: Icon(result.closed ? Icons.replay : Icons.flag_outlined),
                label: Text(
                  result.closed
                      ? 'Projekt wieder öffnen'
                      : 'Projekt abschließen',
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (!result.closed)
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _edit(state),
                icon: Icon(empty ? Icons.add : Icons.edit_outlined),
                label: Text(empty ? 'Ziele festlegen' : 'Ziele bearbeiten'),
              ),
          ] else
            const Text(
              'Stelle das Projekt wieder her, um seine Ziele zu bearbeiten.',
            ),
          const Divider(height: 32),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Verlauf und Phasen'),
            subtitle: Text(
              state.timeline.history.isEmpty
                  ? 'Zeiträume vergleichen'
                  : 'Durchlauf ${state.timeline.history.length + 1}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap:
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder:
                        (_) => ProjectTimelineScreen(
                          project: widget.project,
                          repository: widget.repository,
                        ),
                  ),
                ),
          ),
          if (writable) ...[
            if (!result.closed &&
                state.plan.goals.any(
                  (g) => g.kind == ProjectGoalKind.period && !g.fixedEnd,
                ))
              OutlinedButton.icon(
                onPressed:
                    _busy
                        ? null
                        : () =>
                            planProjectBreak(context, widget.repository, id),
                icon: const Icon(Icons.pause_circle_outline),
                label: const Text('Auszeit planen'),
              ),
            TextButton.icon(
              onPressed: _busy ? null : () => _runChange(state),
              icon: Icon(
                result.closed ? Icons.restart_alt : Icons.stop_circle_outlined,
              ),
              label: Text(
                result.closed ? 'Neuen Durchlauf starten' : 'Projekt abbrechen',
              ),
            ),
          ],
          const SizedBox(height: 64),
        ],
      );
    },
  );
}

/// Owners and recipients read exactly the same progress and completion snapshot.
class GoalProgressView extends StatelessWidget {
  const GoalProgressView({super.key, required this.result, this.actions});
  final ProjectGoalResult result;
  final Widget? Function(int index)? actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context),
        colors = theme.colorScheme,
        style = theme.textTheme;
    final r = result;
    final count = '${r.achieved} von ${r.total} Pflichtzielen erreicht';
    final partial = r.needed > 0 && r.needed < r.total;
    final heading =
        r.closed
            ? (r.aborted ? 'Abgebrochen' : 'Abgeschlossen')
            : r.ready
            ? (partial
                ? 'Erfolgsregel erfüllt'
                : r.total == 1
                ? 'Pflichtziel erreicht'
                : 'Pflichtziele erreicht')
            : r.needed == 0
            ? 'Manueller Abschluss'
            : r.total == 1
            ? 'Pflichtziel offen'
            : count;
    final subtitle =
        r.closed
            ? 'Stand vom ${displayGoalDay(r.closedOn!)}'
            : r.ready
            ? '${partial ? "$count. " : ""}Das Projekt bleibt bis zum manuellen Abschluss offen.'
            : r.needed == 0
            ? 'Der Fortschritt dient zur Orientierung.'
            : !partial
            ? 'Das Projekt schließt du selbst ab.'
            : r.needed == 1
            ? 'Ein Pflichtziel genügt.'
            : '${r.needed} Pflichtziele genügen.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          heading,
          style: style.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: style.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        for (final (i, score) in r.scores.indexed) ...[
          const Divider(height: 28),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  score.title,
                  style: style.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (score.reached)
                Icon(
                  Icons.check_circle,
                  semanticLabel: 'Erreicht',
                  color: colors.primary,
                )
              else if (score.blocked)
                Icon(
                  Icons.info_outline,
                  color: colors.error,
                  semanticLabel: 'Prüfen',
                )
              else if (score.fraction > 0)
                Text(
                  '${(score.fraction * 100).floor()} %',
                  style: style.labelLarge,
                ),
            ],
          ),
          if (score.optional)
            Text(
              'Optional',
              style: style.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 8),
          Text(
            score.value,
            style: style.titleLarge?.copyWith(
              color: score.blocked ? colors.error : colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            score.detail,
            style: style.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          if (!score.blocked) ...[
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween(end: score.fraction),
              curve: Curves.easeOutExpo,
              duration:
                  MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 380),
              builder:
                  (context, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 6,
                    semanticsLabel: score.title,
                    borderRadius: BorderRadius.circular(4),
                  ),
            ),
          ],
          if (actions?.call(i) case final Widget controls) controls,
        ],
      ],
    );
  }
}

class _ReadingDialog extends StatefulWidget {
  const _ReadingDialog({
    required this.repo,
    required this.state,
    required this.goal,
    required this.previous,
  });
  final ProjectGoalRepository repo;
  final ProjectGoalState state;
  final ProjectGoal goal;
  final ProjectGoalReading? previous;
  @override
  State<_ReadingDialog> createState() => _ReadingDialogState();
}

class _ReadingDialogState extends State<_ReadingDialog> {
  late final _controller = TextEditingController(
    text: widget.previous == null ? '' : goalNumber(widget.previous!.amount),
  );
  late DateTime _date =
      widget.previous != null ? parseGoalDay(widget.previous!.day) : _last;
  DateTime get _last =>
      widget.goal.end?.isBefore(widget.repo.today) == true
          ? widget.goal.end!
          : widget.repo.today;
  DateTime get _first => widget.goal.start ?? DateTime(1900);
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save({bool delete = false}) async {
    if (_busy) return;
    final amount = double.tryParse(
      _controller.text.trim().replaceAll(',', '.'),
    );
    if (!delete && (amount == null || !amount.isFinite)) {
      setState(() => _error = 'Gib eine Zahl ein, zum Beispiel 2,5.');
      return;
    }
    if (delete &&
        !await confirmGoalChange(
          context,
          'Messwert löschen?',
          'Dieser Wert wird aus dem Verlauf und dem Projektfortschritt entfernt.',
          'Löschen',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final id = widget.state.data.projectId;
      if (delete) {
        await widget.repo.removeReading(
          id,
          widget.goal.id,
          widget.previous!.id,
          revision: widget.state.revision,
        );
      } else {
        await widget.repo.record(
          id,
          widget.goal.id,
          revision: widget.state.revision,
          amount: amount!,
          date: _date,
          readingId: widget.previous?.id,
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is GoalProblem ? e.message : 'Speichern fehlgeschlagen.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.goal.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          onSubmitted: (_) => _save(),
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: InputDecoration(
            labelText: 'Messwert',
            suffixText: widget.goal.unit,
            errorText: _error,
            errorMaxLines: 5,
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed:
              _busy || _first.isAfter(_last)
                  ? null
                  : () async {
                    final date = await showDatePicker(
                      context: context,
                      firstDate: _first,
                      lastDate: _last,
                      initialDate:
                          widget.goal.includes(_date) && !_date.isAfter(_last)
                              ? _date
                              : _last,
                    );
                    if (mounted && date != null) setState(() => _date = date);
                  },
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(displayGoalDay(_date)),
        ),
      ],
    ),
    actions: [
      if (widget.previous != null)
        IconButton(
          tooltip: 'Messwert löschen',
          onPressed: _busy ? null : () => _save(delete: true),
          icon: const Icon(Icons.delete_outline),
        ),
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed: _busy ? null : () => _save(),
        child: const Text('Speichern'),
      ),
    ],
  );
}
