import 'package:flutter/material.dart';
import 'dart:async';
import 'value_draft_scope.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_calculation.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_value_unit.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/card_metric_chip.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';

class TaskValueBundleCard extends StatefulWidget {
  const TaskValueBundleCard({
    required this.bundle,
    required this.scheduledDate,
    required this.onValueSaved,
    required this.onOpenDetails,
    required this.onConfigureCardMetric,
    required this.onDissolve,
    required this.onDelete,
    this.avatar,
    this.onPrivacy,
    super.key,
  });

  final Widget? avatar;
  final VoidCallback? onPrivacy;
  final TaskValueBundleForDate bundle;
  final DateTime scheduledDate;
  final FutureOr<void> Function(TaskForDate task, TaskValueInput value)
  onValueSaved;
  final VoidCallback onOpenDetails;
  final VoidCallback onConfigureCardMetric;
  final VoidCallback onDissolve;
  final VoidCallback onDelete;

  @override
  State<TaskValueBundleCard> createState() => _TaskValueBundleCardState();
}

class _TaskValueBundleCardState extends State<TaskValueBundleCard> {
  int? _editingPart;
  final _firstEditorKey = GlobalKey();
  final _secondEditorKey = GlobalKey();

  @override
  void didUpdateWidget(covariant TaskValueBundleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bundle.bundle.id != widget.bundle.bundle.id ||
        !DateUtils.isSameDay(oldWidget.scheduledDate, widget.scheduledDate)) {
      _editingPart = null;
    }
  }

  @override
  Widget build(BuildContext context) => ExpandableCardContent(
    key: ValueKey('${widget.bundle.bundle.id}:${widget.scheduledDate}'),
    identity: DisplayCardIdentity.bundle(
      widget.bundle.bundle.id,
      widget.scheduledDate,
    ),
    builder: _buildCard,
  );

  void _editPart(int index) {
    FocusScope.of(context).unfocus();
    final next = _editingPart == index ? null : index;
    setState(() => _editingPart = next);
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final editorContext =
          (index == 0 ? _firstEditorKey : _secondEditorKey).currentContext;
      if (!mounted || editorContext == null) return;
      Scrollable.ensureVisible(
        editorContext,
        alignment: 0.16,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _savePart(
    int index,
    TaskForDate task,
    TaskValueInput value,
  ) async {
    await widget.onValueSaved(task, value);
    if (!mounted) return;
    if (index == 0 && widget.bundle.secondTask.entryValue == null) {
      _editPart(1);
    } else {
      setState(() => _editingPart = null);
    }
  }

  Future<void> _openDetails(BuildContext context) async {
    if (!await ValueDraftScope.confirm(context) || !context.mounted) return;
    widget.onOpenDetails();
  }

  Widget _buildCard(BuildContext context, bool expanded, Widget toggle) {
    final palette = MinimalChecklistColors.of(context);
    final bundle = widget.bundle;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color:
              bundle.status == TaskValueBundleDisplayStatus.complete
                  ? palette.recorded
                  : palette.open,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      bundle.version.name,
                      style: TextStyle(
                        color: palette.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (bundle.isPrivate)
                    const Icon(
                      Icons.lock_outline,
                      size: 17,
                      semanticLabel: 'Privat',
                    )
                  else if (widget.avatar != null)
                    widget.avatar!,
                  toggle,
                  PopupMenuButton<_BundleAction>(
                    tooltip: 'Bündeloptionen',
                    onSelected: (action) async {
                      if (!await ValueDraftScope.confirm(context) ||
                          !context.mounted) {
                        return;
                      }
                      switch (action) {
                        case _BundleAction.details:
                          widget.onOpenDetails();
                        case _BundleAction.cardMetric:
                          widget.onConfigureCardMetric();
                        case _BundleAction.dissolve:
                          widget.onDissolve();
                        case _BundleAction.delete:
                          widget.onDelete();
                        case _BundleAction.privacy:
                          widget.onPrivacy?.call();
                        case _BundleAction.share:
                          await SharingScope.share(
                            context,
                            kind: 'bundle',
                            id: bundle.bundle.id,
                            title: bundle.version.name,
                            sources:
                                '${bundle.firstTask.task.name}'
                                '${bundle.version.firstTaskDayOffset == -1 ? ' (Vortag)' : ''}'
                                ' · ${bundle.secondTask.task.name}',
                          );
                      }
                    },
                    itemBuilder:
                        (context) => [
                          const PopupMenuItem(
                            value: _BundleAction.details,
                            child: Row(
                              children: [
                                Icon(Icons.insights_outlined),
                                SizedBox(width: 12),
                                Text('Auswertung öffnen'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: _BundleAction.cardMetric,
                            child: Row(
                              children: [
                                Icon(Icons.dashboard_customize_outlined),
                                SizedBox(width: 12),
                                Text('Kartenanzeige'),
                              ],
                            ),
                          ),
                          if (widget.onPrivacy != null)
                            PopupMenuItem(
                              value: _BundleAction.privacy,
                              child: Text(
                                bundle.isPrivate
                                    ? 'Privat aufheben'
                                    : 'Privat machen',
                              ),
                            ),
                          if (!widget.bundle.isPrivate &&
                              SharingScope.maybeOf(context) != null)
                            const PopupMenuItem(
                              value: _BundleAction.share,
                              child: Text('Teilen'),
                            ),
                          const PopupMenuItem(
                            value: _BundleAction.delete,
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline),
                                SizedBox(width: 12),
                                Text('In Papierkorb'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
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
              Text(
                _progressLabel(bundle),
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              _DerivedValueBox(bundle: bundle, compact: !expanded),
              Visibility(
                visible: expanded,
                maintainState: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    Divider(color: palette.line, height: 1),
                    _BundlePartInput(
                      key: ValueKey(
                        'first:${bundle.bundle.id}:${widget.scheduledDate}',
                      ),
                      editorKey: _firstEditorKey,
                      label: bundle.version.firstRoleLabel,
                      task: bundle.firstTask,
                      scheduledDate: bundle.sourceDateFor(bundle.firstTask),
                      editing: _editingPart == 0,
                      onToggle: () => _editPart(0),
                      onValueSaved: (task, value) => _savePart(0, task, value),
                    ),
                    Divider(color: palette.line, height: 1),
                    _BundlePartInput(
                      key: ValueKey(
                        'second:${bundle.bundle.id}:${widget.scheduledDate}',
                      ),
                      editorKey: _secondEditorKey,
                      label: bundle.version.secondRoleLabel,
                      task: bundle.secondTask,
                      scheduledDate: bundle.sourceDateFor(bundle.secondTask),
                      editing: _editingPart == 1,
                      onToggle: () => _editPart(1),
                      onValueSaved: (task, value) => _savePart(1, task, value),
                    ),
                    if (bundle.version.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        bundle.version.description,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: palette.muted),
                      ),
                    ],
                    if (bundle.cardMetrics.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ...bundle.cardMetrics.map(
                        (metric) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: CardMetricChip(metric: metric),
                        ),
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _openDetails(context),
                        icon: const Icon(Icons.insights_outlined),
                        label: const Text('Auswertung öffnen'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BundlePartInput extends StatelessWidget {
  const _BundlePartInput({
    required this.editorKey,
    required this.label,
    required this.task,
    required this.scheduledDate,
    required this.editing,
    required this.onToggle,
    required this.onValueSaved,
    super.key,
  });

  final GlobalKey editorKey;
  final String label;
  final TaskForDate task;
  final DateTime scheduledDate;
  final bool editing;
  final VoidCallback onToggle;
  final FutureOr<void> Function(TaskForDate task, TaskValueInput value)
  onValueSaved;

  @override
  Widget build(BuildContext context) {
    final displayLabel = label.isEmpty ? task.task.name : label;
    final actionLabel =
        editing
            ? 'Eingabe schließen'
            : task.entryValue == null
            ? 'Wert erfassen'
            : 'Wert ändern';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayLabel,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _partValue(task),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: MinimalChecklistColors.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Semantics(
                button: true,
                label: '$actionLabel: $displayLabel',
                onTap: onToggle,
                child: ExcludeSemantics(
                  child: TextButton(
                    onPressed: onToggle,
                    child: Text(
                      editing
                          ? 'Schließen'
                          : task.entryValue == null
                          ? 'Erfassen'
                          : 'Ändern',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        ExcludeFocus(
          excluding: !editing,
          child: Visibility(
            visible: editing,
            maintainState: true,
            child: Padding(
              key: editorKey,
              padding: const EdgeInsets.only(bottom: 12),
              child: ValueTaskInput(
                task: task,
                scheduledDate: scheduledDate,
                onSave: (value) => onValueSaved(task, value),
              ),
            ),
          ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: MinimalChecklistColors.of(context).muted,
          ),
        ),
        Text(
          _formatCalculation(bundle),
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

String _progressLabel(TaskValueBundleForDate bundle) {
  final recorded =
      (bundle.firstTask.entryValue == null ? 0 : 1) +
      (bundle.secondTask.entryValue == null ? 0 : 1);
  final progress = '$recorded von 2 Werten erfasst';
  return bundle.status == TaskValueBundleDisplayStatus.notCalculable
      ? '$progress · Ergebnis nicht berechenbar'
      : progress;
}

String _partValue(TaskForDate task) {
  final value = task.entryValue;
  if (value == null) return 'Noch nicht erfasst';

  if (task.task.valueType == TaskValueType.timeOfDay) {
    final minutes = value.timeMinutes;
    if (minutes == null) return 'Noch nicht erfasst';
    final time =
        '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
        '${(minutes % 60).toString().padLeft(2, '0')}';
    final day = switch (value.dayOffset) {
      -1 => 'Gestern',
      0 => 'Heute',
      1 => 'Morgen',
      _ => '${value.dayOffset > 0 ? '+' : ''}${value.dayOffset} Tage',
    };
    return '$time Uhr · $day';
  }

  if (task.task.valueType == TaskValueType.duration) {
    final seconds = value.durationSeconds;
    if (seconds == null) return 'Noch nicht erfasst';
    final hours = seconds.abs() ~/ 3600;
    final minutes = (seconds.abs() % 3600) ~/ 60;
    final sign = seconds < 0 ? '−' : '';
    return hours == 0
        ? '$sign$minutes min'
        : '$sign$hours h ${minutes.toString().padLeft(2, '0')} min';
  }

  final number = value.numberValue;
  if (number == null) return 'Noch nicht erfasst';
  final formatted = (number % 1 == 0
          ? number.toStringAsFixed(0)
          : number.toStringAsFixed(1))
      .replaceAll('.', ',');
  final unit =
      task.task.valueUnitKey == TaskValueUnitKey.custom
          ? task.task.valueUnitLabel.trim()
          : TaskValueUnits.byKey(task.task.valueUnitKey)?.label ?? '';
  return unit.isEmpty ? formatted : '$formatted $unit';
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

enum _BundleAction { privacy, details, cardMetric, dissolve, delete, share }
