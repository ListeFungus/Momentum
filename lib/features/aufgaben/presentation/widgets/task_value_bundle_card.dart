import 'package:flutter/material.dart';
import 'dart:async';
import 'value_draft_scope.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_calculation.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/card_metric_chip.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';

class TaskValueBundleCard extends StatelessWidget {
  const TaskValueBundleCard({
    required this.bundle,
    required this.scheduledDate,
    required this.onValueSaved,
    required this.onOpenDetails,
    required this.onConfigureCardMetric,
    required this.onDissolve,
    required this.onDelete,
    super.key,
  });

  final TaskValueBundleForDate bundle;
  final DateTime scheduledDate;
  final FutureOr<void> Function(TaskForDate task, TaskValueInput value)
  onValueSaved;
  final VoidCallback onOpenDetails;
  final VoidCallback onConfigureCardMetric;
  final VoidCallback onDissolve;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => ExpandableCardContent(
    key: ValueKey('${bundle.bundle.id}:$scheduledDate'),
    identity: DisplayCardIdentity.bundle(bundle.bundle.id, scheduledDate),
    builder: _buildCard,
  );

  Widget _buildCard(BuildContext context, bool expanded, Widget toggle) {
    final colorScheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.34),
          ),
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            expanded ? 12 : 8,
            10,
            expanded ? 12 : 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bundle.version.name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _statusLabel(bundle.status),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        if (expanded &&
                            (bundle.cardMetrics.isNotEmpty ||
                                bundle.cardMetric != null)) ...[
                          const SizedBox(height: 8),
                          ...(bundle.cardMetrics.isNotEmpty
                                  ? bundle.cardMetrics
                                  : [bundle.cardMetric!])
                              .map(
                                (metric) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: CardMetricChip(metric: metric),
                                ),
                              ),
                        ],
                      ],
                    ),
                  ),
                  toggle,
                  IconButton(
                    tooltip: 'Bündel-Auswertung öffnen',
                    icon: const Icon(Icons.insights_outlined),
                    onPressed: onOpenDetails,
                  ),
                  PopupMenuButton<_BundleAction>(
                    tooltip: 'Bündeloptionen',
                    onSelected: (action) async {
                      if (!await ValueDraftScope.confirm(context) ||
                          !context.mounted) {
                        return;
                      }
                      switch (action) {
                        case _BundleAction.cardMetric:
                          onConfigureCardMetric();
                        case _BundleAction.dissolve:
                          onDissolve();
                        case _BundleAction.delete:
                          onDelete();
                      }
                    },
                    itemBuilder:
                        (context) => const [
                          PopupMenuItem(
                            value: _BundleAction.cardMetric,
                            child: Row(
                              children: [
                                Icon(Icons.dashboard_customize_outlined),
                                SizedBox(width: 12),
                                Text('Kartenanzeige'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: _BundleAction.delete,
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline),
                                SizedBox(width: 12),
                                Text('In Papierkorb'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: _BundleAction.dissolve,
                            child: Row(
                              children: [
                                Icon(Icons.link_off_outlined),
                                SizedBox(width: 12),
                                Text('Bündel auflösen'),
                              ],
                            ),
                          ),
                        ],
                  ),
                ],
              ),
              if (expanded && bundle.version.description.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  bundle.version.description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              ExcludeFocus(
                excluding: !expanded,
                child: Visibility(
                  visible: expanded,
                  maintainState: true,
                  child: Column(
                    children: [
                      const SizedBox(height: 14),
                      _BundlePartInput(
                        key: ValueKey(
                          'first:${bundle.bundle.id}:$scheduledDate',
                        ),
                        label: bundle.version.firstRoleLabel,
                        task: bundle.firstTask,
                        scheduledDate: scheduledDate,
                        onValueSaved: onValueSaved,
                      ),
                      const SizedBox(height: 14),
                      _BundlePartInput(
                        key: ValueKey(
                          'second:${bundle.bundle.id}:$scheduledDate',
                        ),
                        label: bundle.version.secondRoleLabel,
                        task: bundle.secondTask,
                        scheduledDate: scheduledDate,
                        onValueSaved: onValueSaved,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: expanded ? 14 : 6),
              _DerivedValueBox(bundle: bundle, compact: !expanded),
            ],
          ),
        ),
      ),
    );
  }
}

class _BundlePartInput extends StatelessWidget {
  const _BundlePartInput({
    required this.label,
    required this.task,
    required this.scheduledDate,
    required this.onValueSaved,
    super.key,
  });

  final String label;
  final TaskForDate task;
  final DateTime scheduledDate;
  final FutureOr<void> Function(TaskForDate task, TaskValueInput value)
  onValueSaved;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.isEmpty ? task.task.name : label,
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ValueTaskInput(
          task: task,
          scheduledDate: scheduledDate,
          onSave: (value) => onValueSaved(task, value),
        ),
      ],
    );
  }
}

class _DerivedValueBox extends StatelessWidget {
  const _DerivedValueBox({required this.bundle, this.compact = false});

  final TaskValueBundleForDate bundle;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label =
        bundle.version.resultLabel.trim().isEmpty
            ? 'Ergebnis'
            : bundle.version.resultLabel.trim();

    if (compact) {
      return Text(
        '$label: ${_formatCalculation(bundle)}',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            _formatCalculation(bundle),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

String _statusLabel(String status) {
  return switch (status) {
    TaskValueBundleDisplayStatus.empty => 'Noch keine Werte erfasst',
    TaskValueBundleDisplayStatus.partial => 'Teilweise erfasst',
    TaskValueBundleDisplayStatus.complete => 'Vollständig erfasst',
    TaskValueBundleDisplayStatus.notCalculable => 'Nicht berechenbar',
    _ => 'Bündel',
  };
}

String _formatCalculation(TaskValueBundleForDate bundle) {
  final calculation = bundle.calculation;

  if (calculation == null) {
    if (bundle.isPartial) {
      return bundle.firstTask.entryValue == null
          ? 'Erster Wert fehlt noch'
          : 'Zweiter Wert fehlt noch';
    }
    return 'Noch kein Ergebnis';
  }

  if (calculation.valueType == TaskValueType.duration) {
    final seconds = calculation.durationSeconds;

    if (seconds == null) {
      return 'Noch kein Ergebnis';
    }

    final absoluteSeconds = seconds.abs();
    final hours = absoluteSeconds ~/ 3600;
    final minutes = (absoluteSeconds % 3600) ~/ 60;
    final prefix = seconds < 0 ? '−' : '';

    if (hours == 0) {
      return '$prefix$minutes min';
    }

    return '$prefix$hours h ${minutes.toString().padLeft(2, '0')} min';
  }

  final value = calculation.numberValue;

  if (value == null) {
    return 'Noch kein Ergebnis';
  }

  final formatted =
      value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
  final unit = calculation.unitLabel.trim();

  return unit.isEmpty ? formatted : '$formatted $unit';
}

enum _BundleAction { cardMetric, dissolve, delete }
