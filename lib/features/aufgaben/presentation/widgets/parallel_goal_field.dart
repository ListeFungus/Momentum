import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../data/task_goal.dart';
import '../../data/task_configuration.dart';
import '../../data/task_capture_mode.dart';
import '../../data/task_value_type.dart';
import '../../data/parallel_goals.dart';
import 'task_goal_field.dart';

/// All actions edit a draft. Leaving the task form without saving therefore
/// also discards changes made in the goal sheet.
class ParallelGoalField extends StatelessWidget {
  const ParallelGoalField({
    super.key,
    required this.config,
    required this.goals,
    required this.enabled,
    required this.onChanged,
  });
  final TaskConfiguration config;
  final GoalSet goals;
  final bool enabled;
  final void Function(GoalSet value, {bool clearOriginal}) onChanged;

  GoalRule get original => GoalRule(
    id: GoalRule.original,
    type: config.goalType,
    value: config.goalValue,
    period: config.goalPeriod,
    days: config.goalWindowDays ?? 7,
    alignment: config.goalPeriodAlignment,
  );

  void _update(GoalRule rule) {
    final clear = rule.id == GoalRule.original;
    final next = clear ? rule.copy(id: const Uuid().v4()) : rule;
    final list = [
      for (final entry in goals.additional)
        if (entry.id != next.id) entry,
      next,
    ];
    final updated = goals.copy(additional: list);
    final main = updated.displayId(
      clear ? original.copy(type: TaskGoalType.none) : original,
    );
    onChanged(
      updated.copy(main: main ?? GoalRule.original),
      clearOriginal: clear,
    );
  }

  Future<void> _edit(BuildContext context, [GoalRule? goal]) async {
    final result = await showModalBottomSheet<GoalRule>(
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      context: context,
      builder: (_) => _GoalSheet(config, goal),
    );
    if (result != null && context.mounted) _update(result);
  }

  @override
  Widget build(BuildContext context) {
    final list = goals.withOriginal(original);
    final main = goals.displayId(original);
    final archived = list.where((g) => g.state == GoalState.archived);
    final unit =
        config.valueType == TaskValueType.duration
            ? 'Min.'
            : config.valueUnitLabel;
    Widget tile(GoalRule g) {
      final current = g.id == main;
      final problem = g.active ? g.problem(config) : null;
      final status = switch (g.state) {
        GoalState.paused => 'Pausiert',
        GoalState.archived => 'Archiviert',
        _ => current ? 'Hauptziel auf der Karte' : 'Weiteres Ziel',
      };
      return ListTile(
        contentPadding: EdgeInsets.zero,
        minLeadingWidth: 36,
        horizontalTitleGap: 6,
        leading: IconButton(
          tooltip:
              !g.active
                  ? status
                  : current
                  ? 'Hauptziel'
                  : 'Als Hauptziel anzeigen',
          icon: Icon(
            !g.active
                ? Icons.pause_circle_outline
                : current
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
          ),
          color: current ? Theme.of(context).colorScheme.primary : null,
          onPressed:
              !g.active || !enabled
                  ? null
                  : () => onChanged(goals.copy(main: g.id)),
        ),
        title: Text(g.title(unit: unit)),
        subtitle: Text(
          problem ?? status,
          style:
              problem == null
                  ? null
                  : TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        trailing: PopupMenuButton<String>(
          enabled: enabled,
          tooltip: 'Ziel bearbeiten',
          onSelected: (action) {
            if (action == 'edit') {
              _edit(context, g);
            } else {
              _update(g.copy(state: GoalState.values.byName(action)));
            }
          },
          itemBuilder:
              (_) => [
                if (g.id != GoalRule.original && g.state != GoalState.archived)
                  const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                if (g.active)
                  const PopupMenuItem(value: 'paused', child: Text('Pausieren'))
                else
                  const PopupMenuItem(
                    value: 'active',
                    child: Text('Aktivieren'),
                  ),
                if (g.state != GoalState.archived)
                  const PopupMenuItem(
                    value: 'archived',
                    child: Text('Archivieren'),
                  ),
              ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (list.isNotEmpty) const SizedBox(height: 8),
        for (final g in list.where((g) => g.state != GoalState.archived))
          tile(g),
        if (archived.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Archivierte Ziele · ${archived.length}'),
            children: archived.map(tile).toList(),
          ),
        if (config.isRecurring && list.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Weiteres Ziel'),
              onPressed: enabled ? () => _edit(context) : null,
            ),
          ),
      ],
    );
  }
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet(this.config, this.goal);
  final TaskConfiguration config;
  final GoalRule? goal;
  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  final form = GlobalKey<FormState>();
  late final config = widget.config;
  late GoalRule draft =
      widget.goal ??
      GoalRule(
        id: const Uuid().v4(),
        type:
            config.captureMode == TaskCaptureMode.value &&
                    config.valueType != TaskValueType.timeOfDay
                ? TaskGoalType.valueAverageMin
                : config.captureMode == TaskCaptureMode.value
                ? TaskGoalType.activePercentage
                : TaskGoalType.percentage,
        value:
            config.captureMode == TaskCaptureMode.value &&
                    config.valueType != TaskValueType.timeOfDay
                ? 1
                : 80,
        days: 30,
        rollingPercentage: true,
        period:
            config.captureMode == TaskCaptureMode.value &&
                    config.valueType != TaskValueType.timeOfDay
                ? GoalPeriod.week
                : GoalPeriod.days,
      );
  @override
  Widget build(BuildContext context) {
    final error = draft.problem(config);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          18,
          0,
          18,
          MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.goal == null ? 'Weiteres Ziel' : 'Ziel bearbeiten',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Eine Eingabe zählt für alle passenden Ziele. Jedes Ziel hat seinen eigenen Zeitraum.',
              ),
              const SizedBox(height: 20),
              TaskGoalField(
                selectedGoalType: draft.type,
                goalValue: draft.value,
                goalWindowDays: draft.days,
                selectedPeriod: draft.period,
                selectedPeriodAlignment: draft.alignment,
                rollingPercentage: draft.rollingPercentage,
                supportsPeriodGoals: config.isRecurring,
                valueType: config.valueType,
                startDate: config.startDate,
                canAnswerNo: TaskGoalType.canAnswerNo(
                  config.taskType,
                  config.captureMode,
                ),
                onGoalTypeChanged:
                    (type) => setState(() {
                      final base = TaskGoalType.base(type);
                      final same = TaskGoalType.base(draft.type) == base;
                      draft = draft.copy(
                        type: type,
                        value:
                            same
                                ? draft.value
                                : base == TaskGoalType.percentage
                                ? 80
                                : 1,
                        period: same ? draft.period : GoalPeriod.week,
                      );
                    }),
                onGoalValueChanged:
                    (v) => setState(() => draft = draft.copy(value: v)),
                onGoalWindowDaysChanged:
                    (v) => setState(() => draft = draft.copy(days: v)),
                onPeriodChanged:
                    (v) => setState(() => draft = draft.copy(period: v)),
                onPeriodAlignmentChanged:
                    (v) => setState(() => draft = draft.copy(alignment: v)),
              ),
              if (TaskGoalType.base(draft.type) == TaskGoalType.percentage &&
                  draft.period == GoalPeriod.days)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Täglich zurückblicken'),
                  value: draft.rollingPercentage,
                  onChanged:
                      (v) => setState(
                        () => draft = draft.copy(rollingPercentage: v),
                      ),
                ),
              if (error != null)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed:
                    error != null
                        ? null
                        : () {
                          if (form.currentState!.validate()) {
                            Navigator.pop(context, draft);
                          }
                        },
                child: const Text('Ziel übernehmen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GoalProgressLine extends StatelessWidget {
  const GoalProgressLine({
    super.key,
    required this.progress,
    required this.unit,
    this.compact = false,
  });
  final GoalProgress progress;
  final String unit;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final paused = !progress.rule.active;
    final icon =
        paused
            ? Icons.pause_circle_outline
            : progress.achieved
            ? Icons.check_circle_outline
            : Icons.flag_outlined;
    final tone = progress.achieved ? colors.primary : colors.onSurfaceVariant;
    final text = '${progress.rule.title(unit: unit)} · ${progress.result}';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 1 : 3),
      child: Row(
        children: [
          Icon(
            icon,
            size: compact ? 14 : 18,
            color: tone,
            semanticLabel: progress.achieved ? 'Erreicht' : 'Ziel',
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: tone,
                fontSize: compact ? 12 : 14,
                fontWeight: progress.isMain ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (progress.isMain && !compact)
            Icon(
              Icons.star_rounded,
              size: 17,
              color: colors.primary,
              semanticLabel: 'Hauptziel',
            ),
        ],
      ),
    );
  }
}
