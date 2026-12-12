import 'package:flutter/material.dart';
import 'task_description_text.dart';
import 'dart:async';
import 'value_draft_scope.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/core/theme/hex_color.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/card_metric_chip.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/boolean_habit_input.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/checkbox_task_input.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    required this.task,
    required this.scheduledDate,
    required this.onCompletedChanged,
    required this.onBooleanValueChanged,
    required this.onValueSaved,
    required this.onEditNote,
    required this.onOpenDetails,
    required this.onEdit,
    required this.onDelete,
    required this.onConfigureCardMetric,
    this.onCreateBundle,
    this.onOpenLinkedBundleDetails,
    this.onPause,
    this.metaLabel,
    super.key,
  });

  final TaskForDate task;
  final DateTime scheduledDate;
  final ValueChanged<bool> onCompletedChanged;
  final ValueChanged<bool?> onBooleanValueChanged;
  final FutureOr<void> Function(TaskValueInput) onValueSaved;
  final VoidCallback onEditNote;
  final VoidCallback onOpenDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onConfigureCardMetric;
  final VoidCallback? onCreateBundle;
  final VoidCallback? onOpenLinkedBundleDetails;
  final VoidCallback? onPause;
  final String? metaLabel;

  @override
  Widget build(BuildContext context) => ExpandableCardContent(
    key: ValueKey('${task.task.id}:$scheduledDate'),
    identity: DisplayCardIdentity.task(task.task.id, scheduledDate),
    builder: _buildCard,
  );

  Widget _buildCard(BuildContext context, bool expanded, Widget toggle) {
    final compactNumber =
        !expanded &&
        task.task.erfassungsmodus == 'value' &&
        task.task.valueType == 'number';
    final compactHeader =
        MediaQuery.sizeOf(context).width < 400 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.25;
    final inlineNumber =
        compactNumber &&
        MediaQuery.sizeOf(context).width > 600 &&
        MediaQuery.textScalerOf(context).scale(14) < 22;
    final colorScheme = Theme.of(context).colorScheme;
    final hasDescription = task.task.beschreibung.trim().isNotEmpty;
    final hasQuestion = task.task.questionText.trim().isNotEmpty;
    final projectColor =
        task.project == null ? null : colorFromHex(task.project!.colorHex);
    final cardColor =
        projectColor == null
            ? colorScheme.surface
            : Color.alphaBlend(
              projectColor.withValues(alpha: 0.09),
              colorScheme.surface,
            );

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                projectColor?.withValues(alpha: 0.38) ??
                colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
          boxShadow: [
            BoxShadow(
              color: (projectColor ?? colorScheme.shadow).withValues(
                alpha: projectColor == null ? 0.06 : 0.12,
              ),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (projectColor != null)
                SizedBox(width: 6, child: ColoredBox(color: projectColor)),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    expanded ? 12 : 4,
                    10,
                    expanded ? 12 : 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!compactHeader &&
                              !expanded &&
                              task.task.erfassungsmodus ==
                                  TaskCaptureMode.checkbox &&
                              task.task.taskType != TaskTypes.habit)
                            Checkbox(
                              value: task.isCompleted,
                              onChanged: (value) {
                                if (value != null) onCompletedChanged(value);
                              },
                            ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.task.name,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium?.copyWith(
                                    color: colorScheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (compactHeader)
                                  Row(
                                    children: [
                                      if (!expanded &&
                                          task.task.erfassungsmodus ==
                                              TaskCaptureMode.checkbox &&
                                          task.task.taskType != TaskTypes.habit)
                                        Checkbox(
                                          value: task.isCompleted,
                                          onChanged: (value) {
                                            if (value != null) {
                                              onCompletedChanged(value);
                                            }
                                          },
                                        ),
                                      if (metaLabel != null)
                                        Expanded(
                                          child: Text(
                                            metaLabel!,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelMedium?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      else
                                        const Spacer(),
                                      toggle,
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          if (inlineNumber)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: ValueTaskInput(
                                  task: task,
                                  scheduledDate: scheduledDate,
                                  onSave: onValueSaved,
                                ),
                              ),
                            ),
                          if (!compactHeader && metaLabel != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              metaLabel!,
                              style: Theme.of(
                                context,
                              ).textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (!compactHeader) ...[
                            const SizedBox(width: 8),
                            toggle,
                          ],
                          PopupMenuButton<_TaskAction>(
                            tooltip: 'Aufgabenoptionen',
                            onSelected: (action) async {
                              if (!await ValueDraftScope.confirm(context) ||
                                  !context.mounted) {
                                return;
                              }
                              switch (action) {
                                case _TaskAction.details:
                                  onOpenDetails();
                                case _TaskAction.note:
                                  onEditNote();
                                case _TaskAction.edit:
                                  onEdit();
                                case _TaskAction.cardMetric:
                                  onConfigureCardMetric();
                                case _TaskAction.bundle:
                                  onCreateBundle?.call();
                                case _TaskAction.bundleDetails:
                                  onOpenLinkedBundleDetails?.call();
                                case _TaskAction.pause:
                                  onPause?.call();
                                case _TaskAction.delete:
                                  onDelete();
                              }
                            },
                            itemBuilder:
                                (context) => [
                                  const PopupMenuItem(
                                    value: _TaskAction.note,
                                    child: Text('Notiz bearbeiten'),
                                  ),
                                  const PopupMenuItem(
                                    value: _TaskAction.details,
                                    child: Row(
                                      children: [
                                        Icon(Icons.insights_outlined),
                                        SizedBox(width: 12),
                                        Text('Details & Auswertung'),
                                      ],
                                    ),
                                  ),
                                  if (onCreateBundle != null)
                                    const PopupMenuItem(
                                      value: _TaskAction.bundle,
                                      child: Row(
                                        children: [
                                          Icon(Icons.add_link_outlined),
                                          SizedBox(width: 12),
                                          Text('Bündeln'),
                                        ],
                                      ),
                                    ),
                                  if (onOpenLinkedBundleDetails != null)
                                    const PopupMenuItem(
                                      value: _TaskAction.bundleDetails,
                                      child: Row(
                                        children: [
                                          Icon(Icons.insights_outlined),
                                          SizedBox(width: 12),
                                          Text('Bündel-Auswertung'),
                                        ],
                                      ),
                                    ),
                                  const PopupMenuItem(
                                    value: _TaskAction.cardMetric,
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.dashboard_customize_outlined,
                                        ),
                                        SizedBox(width: 12),
                                        Text('Kartenanzeige'),
                                      ],
                                    ),
                                  ),
                                  if (onPause != null)
                                    const PopupMenuItem(
                                      value: _TaskAction.pause,
                                      child: Row(
                                        children: [
                                          Icon(Icons.pause_circle_outline),
                                          SizedBox(width: 12),
                                          Text('Planung pausieren'),
                                        ],
                                      ),
                                    ),
                                  const PopupMenuItem(
                                    value: _TaskAction.edit,
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined),
                                        SizedBox(width: 12),
                                        Text('Aufgabe bearbeiten'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: _TaskAction.delete,
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline),
                                        SizedBox(width: 12),
                                        Text('Aufgabe in Papierkorb'),
                                      ],
                                    ),
                                  ),
                                ],
                            icon: const Icon(Icons.more_vert),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                          ),
                        ],
                      ),
                      if (expanded && hasDescription) ...[
                        const SizedBox(height: 8),
                        TaskDescriptionText(
                          task.task.beschreibung,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (hasQuestion && !compactNumber) ...[
                        const SizedBox(height: 8),
                        Text(
                          task.task.questionText,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (expanded && task.linkedValueBundle != null) ...[
                        const SizedBox(height: 10),
                        _LinkedBundleHint(
                          label:
                              'Teil von ${task.linkedValueBundle!.version.name}',
                        ),
                      ],
                      if (expanded &&
                          (task.cardMetrics.isNotEmpty ||
                              task.cardMetric != null)) ...[
                        const SizedBox(height: 10),
                        ...(task.cardMetrics.isNotEmpty
                                ? task.cardMetrics
                                : [task.cardMetric!])
                            .map(
                              (metric) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: CardMetricChip(metric: metric),
                              ),
                            ),
                      ],
                      if (task.task.erfassungsmodus == TaskCaptureMode.value &&
                          !inlineNumber) ...[
                        SizedBox(height: expanded ? 14 : 4),
                        ValueTaskInput(
                          key: ValueKey('input:${task.task.id}:$scheduledDate'),
                          task: task,
                          scheduledDate: scheduledDate,
                          onSave: onValueSaved,
                        ),
                      ] else if (task.task.erfassungsmodus == 'three_state' ||
                          task.task.taskType == TaskTypes.habit &&
                              task.task.erfassungsmodus == 'checkbox') ...[
                        SizedBox(height: expanded ? 14 : 4),
                        BooleanHabitInput(
                          value: task.booleanValue,
                          successValue: task.task.successValue,
                          accentColor: projectColor,
                          hasNote: task.note.isNotEmpty,
                          onChanged: onBooleanValueChanged,
                          onEditNote: onEditNote,
                        ),
                      ] else if (expanded &&
                          task.task.erfassungsmodus == 'checkbox') ...[
                        SizedBox(height: expanded ? 14 : 0),
                        CheckboxTaskInput(
                          isCompleted: task.isCompleted,
                          accentColor: projectColor,
                          onChanged: onCompletedChanged,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkedBundleHint extends StatelessWidget {
  const _LinkedBundleHint({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.link_outlined,
              size: 16,
              color: colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TaskAction {
  note,
  details,
  cardMetric,
  bundle,
  bundleDetails,
  edit,
  pause,
  delete,
}
