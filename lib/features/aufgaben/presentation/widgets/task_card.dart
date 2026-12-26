import 'dart:async';

import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/core/settings/checklist_density.dart';
import 'package:momentum/core/settings/personal_reminders.dart';
import 'package:momentum/core/theme/hex_color.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/card_metric_chip.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_description_text.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';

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
    this.avatar,
    this.recentEntries = const [],
    this.recentInterruptions = const [],
    this.historyDate,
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
  final Widget? avatar;
  final List<TaskEntry> recentEntries;
  final List<TaskPlanningInterruption> recentInterruptions;
  final DateTime? historyDate;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: ChecklistDensity.instance,
    builder:
        (context, veryCompact, _) => ExpandableCardContent(
          key: ValueKey('${task.task.id}:${scheduledDate.toIso8601String()}'),
          identity: DisplayCardIdentity.task(task.task.id, scheduledDate),
          builder:
              (context, expanded, toggle) =>
                  _buildRow(context, expanded, toggle, veryCompact),
        ),
  );

  Widget _buildRow(
    BuildContext context,
    bool expanded,
    Widget toggle,
    bool veryCompact,
  ) {
    final palette = MinimalChecklistColors.of(context);
    final projectColor =
        task.project == null
            ? palette.outline
            : colorFromHex(task.project!.colorHex);
    final toggleAction = (toggle as IconButton).onPressed;
    final isValue = task.task.erfassungsmodus == TaskCaptureMode.value;
    final isBoolean =
        task.task.erfassungsmodus == 'three_state' ||
        (task.task.taskType == TaskTypes.habit &&
            task.task.erfassungsmodus == TaskCaptureMode.checkbox);
    final showHistory = task.task.recurrence != 'none';
    final resolvedWithoutInput =
        task.isAnswered &&
        (isValue
            ? task.entryValue == null
            : isBoolean
            ? task.booleanValue == null
            : !task.isCompleted);
    final question = task.task.questionText.trim();

    Widget title = Tooltip(
      message: expanded ? 'Karte einklappen' : 'Karte aufklappen',
      child: InkWell(
        onTap: toggleAction,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    task.task.name,
                    style: TextStyle(
                      color: palette.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 17,
                    color: palette.muted,
                  ),
                  if (task.note.trim().isNotEmpty)
                    Icon(Icons.notes, size: 14, color: palette.muted),
                ],
              ),
              if (question.isNotEmpty && question != task.task.name.trim())
                Text(
                  question,
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              if (metaLabel != null)
                Text(
                  metaLabel!,
                  style: TextStyle(fontSize: 11, color: palette.muted),
                ),
              if (showHistory && (!veryCompact || expanded)) ...[
                const SizedBox(height: 4),
                _HistoryMarkers(
                  selectedDate: historyDate ?? scheduledDate,
                  entries: recentEntries,
                  interruptions: recentInterruptions,
                  task: task,
                  palette: palette,
                ),
              ],
            ],
          ),
        ),
      ),
    );

    Widget control;
    if (resolvedWithoutInput) {
      control = Text(
        task.entry?.status == TaskEntryStatus.noEntry
            ? 'Kein Eintrag'
            : 'Abgeschlossen',
        style: TextStyle(color: palette.muted, fontSize: 11),
      );
    } else if (isValue) {
      control = ValueTaskInput(
        key: ValueKey('input:${task.task.id}:$scheduledDate'),
        task: task,
        scheduledDate: scheduledDate,
        onSave: onValueSaved,
        compact: true,
        showDayOffset: expanded,
      );
    } else if (isBoolean) {
      control = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TaskAnswerButton(
            yes: false,
            selected: task.booleanValue == false,
            successful: task.task.successValue == false,
            palette: palette,
            onPressed:
                () => onBooleanValueChanged(
                  task.booleanValue == false ? null : false,
                ),
          ),
          const SizedBox(width: 8),
          TaskAnswerButton(
            yes: true,
            selected: task.booleanValue == true,
            successful: task.task.successValue == true,
            palette: palette,
            onPressed:
                () => onBooleanValueChanged(
                  task.booleanValue == true ? null : true,
                ),
          ),
        ],
      );
    } else {
      control = SizedBox(
        width: 48,
        height: 48,
        child: Checkbox(
          value: task.isCompleted,
          semanticLabel: '${task.task.name} erledigt',
          onChanged: (value) {
            if (value != null) onCompletedChanged(value);
          },
        ),
      );
    }

    return TaskChecklistRow(
      title: title,
      avatar: avatar,
      control: control,
      veryCompact: veryCompact,
      projectColor: projectColor,
      minInlineWidth:
          isValue && avatar != null
              ? 395
              : isValue || isBoolean || resolvedWithoutInput
              ? 345
              : 0,
      details:
          expanded
              ? [
                Divider(color: palette.line, height: 16),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 0, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            task.project?.name ?? 'Ohne Projekt',
                            style: TextStyle(color: palette.text, fontSize: 12),
                          ),
                          Text(
                            task.task.recurrence == 'daily'
                                ? 'Täglich'
                                : task.task.recurrence == 'none'
                                ? 'Einmalig'
                                : task.task.recurrence,
                            style: TextStyle(
                              color: palette.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (task.task.beschreibung.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        TaskDescriptionText(
                          task.task.beschreibung,
                          style: TextStyle(color: palette.text, fontSize: 13),
                        ),
                      ],
                      if (isBoolean) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Erfolgreiche Antwort: ${task.task.successValue ? 'Ja' : 'Nein'}',
                          style: TextStyle(color: palette.muted, fontSize: 12),
                        ),
                      ],
                      if (task.entry?.status == TaskEntryStatus.noEntry)
                        Text(
                          'Kein Eintrag',
                          style: TextStyle(color: palette.muted),
                        ),
                      if (task.cardMetrics.isNotEmpty ||
                          task.cardMetric != null) ...[
                        const SizedBox(height: 10),
                        for (final metric
                            in task.cardMetrics.isNotEmpty
                                ? task.cardMetrics
                                : [task.cardMetric!])
                          CardMetricChip(metric: metric),
                      ],
                      if (task.linkedValueBundle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Teil von ${task.linkedValueBundle!.version.name}',
                          ),
                        ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: onEditNote,
                        icon: const Icon(Icons.notes_outlined, size: 18),
                        label: Text(
                          task.note.isEmpty
                              ? 'Notiz hinzufügen'
                              : 'Notiz bearbeiten',
                        ),
                      ),
                      if (task.note.isNotEmpty)
                        Text(task.note, style: TextStyle(color: palette.muted)),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        runSpacing: 4,
                        children: [
                          TextButton(
                            onPressed: onOpenDetails,
                            child: const Text('Details & Auswertung ›'),
                          ),
                          _optionsMenu(context),
                        ],
                      ),
                    ],
                  ),
                ),
              ]
              : const [],
    );
  }

  Widget _optionsMenu(BuildContext context) => PopupMenuButton<_TaskAction>(
    tooltip: 'Aufgabenoptionen',
    onSelected: (action) async {
      if (!await ValueDraftScope.confirm(context) || !context.mounted) return;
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
        case _TaskAction.share:
          await SharingScope.share(
            context,
            kind: 'task',
            id: task.task.id,
            title: task.task.name,
            summary: switch (task.task.recurrence) {
              HabitRecurrence.none => 'Ohne Wiederholung',
              HabitRecurrence.daily => 'Täglich',
              HabitRecurrence.weeklyFixedDays => 'An ausgewählten Wochentagen',
              HabitRecurrence.monthlyFixedDays => 'An ausgewählten Monatstagen',
              HabitRecurrence.weeklyAfterCompletion =>
                'Sieben Tage nach Erledigung',
              final recurrence
                  when HabitRecurrence.isCustomAfterCompletion(recurrence) =>
                '${HabitRecurrence.customAfterCompletionDays(recurrence)} Tage nach Erledigung',
              _ => 'Wiederkehrender Inhalt',
            },
          );
        case _TaskAction.reminder:
          await PersonalReminders.edit(
            context,
            uid: SharingScope.maybeOf(context)?.sync.uid,
            entry: task.entry!.id,
            day: scheduledDate,
          );
        case _TaskAction.delete:
          onDelete();
      }
    },
    itemBuilder:
        (_) => [
          const PopupMenuItem(
            value: _TaskAction.note,
            child: Text('Notiz bearbeiten'),
          ),
          const PopupMenuItem(
            value: _TaskAction.details,
            child: Text('Details & Auswertung'),
          ),
          if (onCreateBundle != null)
            const PopupMenuItem(
              value: _TaskAction.bundle,
              child: Text('Bündeln'),
            ),
          if (onOpenLinkedBundleDetails != null)
            const PopupMenuItem(
              value: _TaskAction.bundleDetails,
              child: Text('Bündel-Auswertung'),
            ),
          const PopupMenuItem(
            value: _TaskAction.cardMetric,
            child: Text('Kartenanzeige'),
          ),
          if (onPause != null)
            const PopupMenuItem(
              value: _TaskAction.pause,
              child: Text('Planung pausieren'),
            ),
          const PopupMenuItem(
            value: _TaskAction.edit,
            child: Text('Bearbeiten'),
          ),
          if (SharingScope.maybeOf(context) != null)
            const PopupMenuItem(
              value: _TaskAction.share,
              child: Text('Teilen'),
            ),
          if (PersonalReminders.available &&
              task.entry != null &&
              !task.isAnswered)
            const PopupMenuItem(
              value: _TaskAction.reminder,
              child: Text('Persönliche Erinnerung'),
            ),
          const PopupMenuItem(
            value: _TaskAction.delete,
            child: Text('In Papierkorb'),
          ),
        ],
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Optionen',
            style: TextStyle(
              color: MinimalChecklistColors.of(context).accent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.more_horiz,
            color: MinimalChecklistColors.of(context).accent,
          ),
        ],
      ),
    ),
  );
}

class TaskAnswerButton extends StatelessWidget {
  const TaskAnswerButton({
    super.key,
    required this.yes,
    required this.selected,
    required this.successful,
    required this.palette,
    required this.onPressed,
  });

  final bool yes;
  final bool selected;
  final bool successful;
  final MinimalChecklistColors palette;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label:
        '${yes ? 'Ja' : 'Nein'}${selected ? (successful ? ', Erfolg' : ', Misserfolg') : ''}',
    child: SizedBox(
      width: 48,
      height: 48,
      child: IconButton(
        tooltip: yes ? 'Ja' : 'Nein',
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor:
              selected
                  ? (successful ? palette.success : palette.failure)
                  : palette.control,
          side: BorderSide(
            color:
                selected
                    ? (successful
                        ? palette.successOutline
                        : palette.failureOutline)
                    : palette.line,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        icon: Icon(
          yes ? Icons.check : Icons.close,
          color: selected ? palette.text : palette.muted,
        ),
      ),
    ),
  );
}

class _HistoryMarkers extends StatelessWidget {
  const _HistoryMarkers({
    required this.selectedDate,
    required this.entries,
    required this.interruptions,
    required this.task,
    required this.palette,
  });

  final DateTime selectedDate;
  final List<TaskEntry> entries;
  final List<TaskPlanningInterruption> interruptions;
  final TaskForDate task;
  final MinimalChecklistColors palette;

  @override
  Widget build(BuildContext context) {
    final byDay = {
      for (final entry in entries)
        DateUtils.dateOnly(entry.scheduledDate): entry,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var offset = -6; offset <= 0; offset++) ...[
          if (offset > -6) const SizedBox(width: 4),
          _marker(
            DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day + offset,
            ),
            byDay,
            offset == 0,
          ),
        ],
      ],
    );
  }

  Widget _marker(DateTime day, Map<DateTime, TaskEntry> byDay, bool last) {
    final key = dayKey(day);
    final interrupted = interruptions.any(
      (item) =>
          item.fromDay.compareTo(key) <= 0 &&
          (item.untilDayExclusive == null ||
              key.compareTo(item.untilDayExclusive!) < 0),
    );
    final visibleUnrecorded =
        !interrupted &&
        !day.isBefore(DateUtils.dateOnly(task.task.startDate)) &&
        ((last &&
                (task.entry == null ||
                    DateUtils.isSameDay(task.entry!.scheduledDate, day))) ||
            (task.task.erfassungsmodus == TaskCaptureMode.value &&
                task.task.valueCommitment == TaskValueCommitment.pureTracking));
    final status =
        byDay[day]?.status ??
        (visibleUnrecorded ? TaskEntryStatus.pending : null);
    final planned = status != null;
    final (icon, background, label) = switch (status) {
      TaskEntryStatus.success => (Icons.check, palette.success, 'Erfolg'),
      TaskEntryStatus.failure => (Icons.close, palette.failure, 'Misserfolg'),
      TaskEntryStatus.recorded => (
        Icons.square,
        palette.measured,
        'Wert erfasst',
      ),
      TaskEntryStatus.noEntry => (
        Icons.circle,
        palette.missing,
        'Kein Eintrag',
      ),
      TaskEntryStatus.pending => (Icons.circle, palette.missing, 'Offen'),
      _ => (Icons.remove, Colors.transparent, 'Nicht vorgesehen'),
    };
    final dateLabel = '${day.day}.${day.month}.${day.year}';
    return Tooltip(
      message: '$dateLabel: $label',
      child: Semantics(
        label: '$dateLabel: $label',
        child: CustomPaint(
          painter: planned ? null : _DashedMarkerBorder(palette.outline),
          child: Container(
            width: 12,
            height: 12,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(3),
              border: last && planned ? Border.all(color: palette.muted) : null,
            ),
            child: Icon(
              icon,
              size:
                  status == TaskEntryStatus.pending ||
                          status == TaskEntryStatus.noEntry
                      ? 3
                      : 9,
              color:
                  status == TaskEntryStatus.recorded
                      ? Colors.white
                      : palette.text,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedMarkerBorder extends CustomPainter {
  const _DashedMarkerBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1;
    for (var position = 1.0; position < size.width - 1; position += 4) {
      canvas.drawLine(Offset(position, 0), Offset(position + 2, 0), paint);
      canvas.drawLine(
        Offset(position, size.height),
        Offset(position + 2, size.height),
        paint,
      );
      canvas.drawLine(Offset(0, position), Offset(0, position + 2), paint);
      canvas.drawLine(
        Offset(size.width, position),
        Offset(size.width, position + 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedMarkerBorder oldDelegate) =>
      oldDelegate.color != color;
}

enum _TaskAction {
  details,
  note,
  edit,
  cardMetric,
  bundle,
  bundleDetails,
  pause,
  share,
  reminder,
  delete,
}

/// Shared layout keeps controls and avatar targets aligned across ownership.
class TaskChecklistRow extends StatelessWidget {
  const TaskChecklistRow({
    required this.title,
    required this.projectColor,
    required this.control,
    required this.veryCompact,
    required this.minInlineWidth,
    required this.details,
    this.avatar,
    super.key,
  });
  final Widget title, control;
  final Widget? avatar;
  final Color projectColor;
  final bool veryCompact;
  final double minInlineWidth;
  final List<Widget> details;
  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            textScale > 1.3 || constraints.maxWidth < minInlineWidth;
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: veryCompact ? 48 : 56),
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 34,
                      decoration: BoxDecoration(
                        color: projectColor,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(child: title),
                    if (avatar != null) avatar!,
                    if (!stacked) ...[const SizedBox(width: 9), control],
                  ],
                ),
              ),
              if (stacked)
                Align(alignment: Alignment.centerRight, child: control),
              ...details,
            ],
          ),
        );
      },
    );
  }
}
