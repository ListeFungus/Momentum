import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:uuid/uuid.dart';

import '../data/project_goal_evaluation.dart';
import '../data/project_goal_repository.dart';
import '../data/project_goals.dart';
import '../data/project_repository.dart';

part 'project_goal_form.dart';

const _kinds = {
  ProjectGoalKind.measure: (
    Icons.straighten_outlined,
    'Messwert',
    '100 km laufen oder 5 kg abnehmen',
  ),
  ProjectGoalKind.tasks: (
    Icons.checklist_rounded,
    'Aufgaben',
    'Alle oder ausgewählte Aufgaben erledigen',
  ),
  ProjectGoalKind.regularity: (
    Icons.repeat_rounded,
    'Regelmäßigkeit',
    'Anzahl, Erfolgsquote oder Serie erreichen',
  ),
  ProjectGoalKind.period: (
    Icons.date_range_outlined,
    'Zeitraum',
    'Zum Beispiel sechs Wochen durchhalten',
  ),
};

Future<bool> confirmGoalChange(
  BuildContext context,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(action),
              ),
            ],
          ),
    ) ??
    false;

class ProjectGoalEditor extends StatefulWidget {
  const ProjectGoalEditor({
    super.key,
    required this.repository,
    required this.initial,
    this.current,
    this.assigned = const {},
  });
  final ProjectRepository repository;
  final ProjectGoalPlan initial;
  final ProjectGoalState? current;
  final Set<String> assigned;

  @override
  State<ProjectGoalEditor> createState() => _ProjectGoalEditorState();
}

class _ProjectGoalEditorState extends State<ProjectGoalEditor> {
  late final _goals = [...widget.initial.goals];
  late GoalRule _rule = widget.initial.rule;
  late int _minimum = widget.initial.minimum;
  final _discard = <String>{};
  bool _saving = false;
  String? _error;
  int get _required => _goals.where((g) => !g.optional).length;
  ProjectGoalPlan get _plan => ProjectGoalPlan(
    goals: List.unmodifiable(_goals),
    rule: _rule,
    minimum: _minimum,
  );

  void _update(VoidCallback change) {
    setState(() {
      change();
      if (_required == 0 || (_required == 1 && _rule != GoalRule.manual)) {
        _rule = GoalRule.all;
      }
      _minimum = _minimum.clamp(1, _required == 0 ? 1 : _required);
      _error = null;
    });
  }

  Future<void> _edit([ProjectGoal? goal]) async {
    final kind =
        goal?.kind ??
        await showModalBottomSheet<ProjectGoalKind>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder:
              (ctx) => SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Text(
                        'Was möchtest du erreichen?',
                        style: Theme.of(ctx).textTheme.titleLarge,
                      ),
                    ),
                    for (final item in _kinds.entries)
                      ListTile(
                        leading: Icon(item.value.$1),
                        title: Text(item.value.$2),
                        subtitle: Text(item.value.$3),
                        onTap: () => Navigator.pop(ctx, item.key),
                      ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
        );
    if (kind == null || !mounted) return;
    final next = await Navigator.push<ProjectGoal>(
      context,
      MaterialPageRoute(
        builder:
            (_) => _GoalForm(
              kind: kind,
              initial: goal,
              repository: widget.repository,
              projectId: widget.current?.data.projectId,
              assigned: widget.assigned,
              lockSource:
                  goal != null &&
                  (widget.current?.readingsFor(goal.id).isNotEmpty ?? false),
            ),
      ),
    );
    if (next == null || !mounted) return;
    _update(() {
      if (goal == null) {
        _goals.add(next);
      } else {
        _goals[_goals.indexOf(goal)] = next;
      }
    });
  }

  Future<void> _remove(ProjectGoal g) async {
    final count = widget.current?.readingsFor(g.id).length ?? 0;
    final ok = await confirmGoalChange(
      context,
      'Ziel entfernen?',
      count > 0
          ? 'Beim Speichern werden auch die $count direkt erfassten Messwerte von „${g.title}“ gelöscht.'
          : '„${g.title}“ wird beim Speichern entfernt. Verknüpfte Inhalte bleiben erhalten.',
      'Ziel entfernen',
    );
    if (ok && mounted) {
      _update(() {
        _goals.remove(g);
        if (count > 0) _discard.add(g.id);
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final plan = _plan..validate();
      final state = widget.current;
      if (state != null) {
        await widget.repository.goals.save(
          state.data.projectId,
          plan,
          revision: state.revision,
          discardReadings: _discard,
        );
      }
      if (mounted) Navigator.pop(context, plan);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error =
              e is GoalProblem
                  ? e.message
                  : 'Speichern fehlgeschlagen. Versuche es erneut.';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return PopScope<ProjectGoalPlan>(
      canPop: !_saving && _plan.encode() == widget.initial.encode(),
      onPopInvokedWithResult: (popped, result) async {
        if (popped || _saving) return;
        if (await confirmGoalChange(
              context,
              'Änderungen verwerfen?',
              'Die Änderungen an deinen Projektzielen sind noch nicht gespeichert.',
              'Verwerfen',
            ) &&
            context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Projektziele')),
        body: SafeArea(
          child: ListView(
            padding: MomentumSpacing.formInsets(context),
            children: [
              if (_goals.isEmpty) ...[
                Text('Was soll sich verändern?', style: style.titleLarge),
                const SizedBox(height: 8),
                const Text(
                  'Kombiniere Messwerte, Aufgaben, Regelmäßigkeit und Zeiträume.',
                ),
              ],
              for (final g in _goals)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(g.title),
                  leading: Icon(_kinds[g.kind]!.$1),
                  subtitle: Text(
                    '${_kinds[g.kind]!.$2} · ${g.optional ? "Optional" : "Pflichtziel"}',
                  ),
                  onTap: _saving ? null : () => _edit(g),
                  trailing: IconButton(
                    tooltip: '${g.title} entfernen',
                    onPressed: _saving ? null : () => _remove(g),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _saving ? null : () => _edit(),
                icon: const Icon(Icons.add),
                label: const Text('Ziel hinzufügen'),
              ),
              if (_goals.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Wann ist das Projektziel erreicht?',
                  style: style.titleMedium,
                ),
                const SizedBox(height: 12),
                if (_required == 0)
                  const Text(
                    'Alle Ziele sind optional. Du entscheidest selbst über den Erfolg.',
                  )
                else
                  _Choice<GoalRule>(
                    label: 'Erfolgsregel',
                    value: _rule,
                    choices: {
                      GoalRule.all:
                          _required == 1
                              ? 'Pflichtziel erreicht'
                              : 'Alle Pflichtziele erreicht',
                      if (_required > 1) GoalRule.any: 'Ein Pflichtziel reicht',
                      if (_required > 1)
                        GoalRule.minimum: 'Mindestanzahl erreicht',
                      GoalRule.manual: 'Ich entscheide selbst',
                    },
                    onChanged: (v) => _update(() => _rule = v),
                  ),
                if (_rule == GoalRule.minimum) ...[
                  const SizedBox(height: 12),
                  _Choice<int>(
                    label: 'Benötigte Pflichtziele',
                    value: _minimum,
                    choices: {
                      for (var i = 1; i <= _required; i++)
                        i: '$i von $_required',
                    },
                    onChanged: (v) => _update(() => _minimum = v),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Du schließt das Projekt immer selbst ab. Bis dahin wird der Fortschritt laufend aktualisiert.',
                ),
                const SizedBox(height: 16),
                const Text(
                  'Wenn du das Projekt teilst, sehen die Mitglieder auch die Ziele und ihre Messwerte.',
                ),
              ],
              const SizedBox(height: 28),
              if (_error != null) _GoalError(_error!),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  widget.current == null
                      ? 'Ziele übernehmen'
                      : 'Ziele speichern',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalError extends StatelessWidget {
  const _GoalError(this.error);
  final String error;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        error,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.value,
    required this.choices,
    required this.onChanged,
  });
  final String label;
  final T value;
  final Map<T, String> choices;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
    key: ValueKey((label, value)),
    value: value,
    isExpanded: true,
    itemHeight: null,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final option in choices.entries)
        DropdownMenuItem(value: option.key, child: Text(option.value)),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}
