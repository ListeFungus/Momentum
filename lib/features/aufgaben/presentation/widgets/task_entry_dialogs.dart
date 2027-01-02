import 'next_occurrence_sheet.dart';
import '../../data/flexible_series.dart';
import '../../data/habit_recurrence.dart';
import 'package:flutter/material.dart';
import '../../data/aufgaben_repository.dart';
import '../../data/task_capture_mode.dart';
import '../../data/task_entry_correction_service.dart';
import '../../data/task_for_date.dart';
import 'past_answer_dialog.dart';
import 'task_modes/value_task_input.dart';

enum _CompletionChange { reopen, failure }

String _previousAnswer(TaskForDate task, bool yesNo) {
  if (task.entryValue case final value?) {
    return formatAnswerMeasurement(
      value.numberValue,
      value.timeMinutes,
      value.dayOffset,
      value.unitLabel,
    );
  }
  return formatAnswerStatus(
    status: task.entry?.status,
    yesNo: yesNo,
    answer: task.booleanValue,
    origin: task.entry?.resolutionOrigin,
  );
}

/// One confirmation for the list, bundles and the calendar. Selecting a
/// different occurrence must also switch the definition and saved reading.
Future<({TaskForDate target, DateTime day, DateTime? performedOn})?>
confirmTaskAnswer(
  BuildContext context,
  AufgabenRepository repository,
  TaskForDate task,
  DateTime scheduledDate, {
  bool? answer,
  TaskValueInput? value,
}) {
  final yesNo = TaskCaptureMode.usesYesNo(
    task.task.erfassungsmodus,
    task.task.taskType,
  );
  AnswerDay<TaskForDate> describe(TaskForDate target) {
    final measured = value != null && target.entryValue != null;
    final positive =
        value != null || answer == (yesNo ? target.task.successValue : true);
    return AnswerDay(
      target,
      currentAnswer: _previousAnswer(target, yesNo),
      askPerformedOn: positive && !measured,
      performedOn:
          measured ? target.entry?.performedOn ?? target.scheduledDate : null,
    );
  }

  final label =
      value != null
          ? formatAnswerMeasurement(
            value.numberValue,
            value.timeMinutes,
            value.dayOffset,
            task.task.valueUnitLabel,
          )
          : answer == null
          ? 'Wieder öffnen'
          : yesNo
          ? (answer ? 'Ja' : 'Nein')
          : (answer ? 'Erledigt' : 'Nicht erledigt');
  return confirmPastAnswer<TaskForDate>(
    context,
    today: repository.today,
    initialDay: scheduledDate,
    taskName: task.task.name,
    answerLabel: label,
    initial: describe(task),
    loadDay: (day) async {
      final target = await repository.pastAnswerTarget(task.task, day);
      if (answer == null && value == null && target?.isAnswered != true) {
        return null;
      }
      return target == null ? null : describe(target);
    },
  );
}

Future<void> saveTaskDayAnswer(
  BuildContext context,
  AufgabenRepository repository,
  TaskForDate task,
  DateTime scheduledDate,
  bool? answer, {
  ValueChanged<Future<void> Function()>? onUndoAvailable,
}) async {
  final past = scheduledDate.isBefore(repository.today) ? task.entry : null;
  final yesNo = TaskCaptureMode.usesYesNo(
    task.task.erfassungsmodus,
    task.task.taskType,
  );
  if (past != null && !yesNo && answer == false) {
    final correction = await showDialog<_CompletionChange>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Erledigung korrigieren'),
            content: Text(
              '„${task.task.name}“ am ${MaterialLocalizations.of(context).formatMediumDate(scheduledDate)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Abbrechen'),
              ),
              TextButton(
                onPressed:
                    () => Navigator.pop(context, _CompletionChange.reopen),
                child: const Text('Wieder öffnen'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(context, _CompletionChange.failure),
                child: const Text('Nicht erledigt'),
              ),
            ],
          ),
    );
    if (correction == null || !context.mounted) return;
    answer = correction == _CompletionChange.reopen ? null : false;
  }
  try {
    if (past != null) {
      final choice = await confirmTaskAnswer(
        context,
        repository,
        task,
        scheduledDate,
        answer: answer,
      );
      if (!context.mounted || choice == null) return;
      final target = choice.target.entry!;
      NextOccurrence? next;
      if (choice.target.task.recurrence == HabitRecurrence.chooseNext &&
          answer == true &&
          !choice.target.isCompleted) {
        next = await chooseNextOccurrence(
          context,
          choice.performedOn ?? choice.day,
        );
        if (next == null || !context.mounted) return;
      }
      final operation = await repository.writePastAnswer(
        next: next,
        expectedEntry: target,
        answer: answer,
        performedOn: choice.performedOn,
      );
      if (operation != null) {
        onUndoAvailable?.call(() async {
          await repository.undoLatestTaskCorrection(
            target.taskId,
            expectedOperationId: operation,
          );
        });
      }
      return;
    }
    NextOccurrence? next;
    if (task.task.recurrence == HabitRecurrence.chooseNext && answer == true) {
      next = await chooseNextOccurrence(context, repository.today);
      if (next == null || !context.mounted) return;
    }
    Future<void> write(bool? value, DateTime? performed) =>
        yesNo
            ? repository.setBooleanHabitValue(
              task: task.task,
              scheduledDate: scheduledDate,
              value: value,
              performedOn: performed,
            )
            : repository.setTaskCompleted(
              taskId: task.task.id,
              scheduledDate: scheduledDate,
              isCompleted: value == true,
              next: value == true ? next : null,
              performedOn: performed,
            );
    final isSuccess = answer == (yesNo ? task.task.successValue : true);
    await write(answer, isSuccess ? repository.today : null);
    onUndoAvailable?.call(
      () => write(
        yesNo ? task.booleanValue : task.isCompleted,
        task.entry?.performedOn,
      ),
    );
  } catch (error) {
    if (context.mounted) {
      final message =
          error is StateError
              ? error.message
              : error is TaskCorrectionException
              ? error.message
              : 'Antwort konnte nicht gespeichert werden. Bitte erneut versuchen.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }
}

Future<void> saveTaskDayValue(
  BuildContext context,
  AufgabenRepository repository,
  TaskForDate task,
  DateTime scheduledDate,
  TaskValueInput value,
) async {
  final past = scheduledDate.isBefore(repository.today);
  final original = scheduledDate;
  DateTime? performedOn =
      task.entryValue == null
          ? repository.today
          : task.entry?.performedOn ?? scheduledDate;
  if (past) {
    final choice = await confirmTaskAnswer(
      context,
      repository,
      task,
      scheduledDate,
      value: value,
    );
    if (choice == null || !context.mounted) {
      throw const TaskCorrectionException(
        'Speichern abgebrochen. Die Eingabe bleibt erhalten.',
      );
    }
    task = choice.target;
    scheduledDate = choice.day;
    performedOn = choice.performedOn;
  }
  final entry = task.entry;
  if (entry != null && past) {
    await repository.writePastAnswer(
      expectedEntry: entry,
      numberValue: value.numberValue,
      durationSeconds: value.durationSeconds,
      timeMinutes: value.timeMinutes,
      dayOffset: value.dayOffset,
      performedOn: performedOn,
    );
  } else {
    await repository.setTaskEntryValue(
      task: task.task,
      scheduledDate: scheduledDate,
      expectEmptyPastDay: past,
      valueType: task.task.valueType,
      numberValue: value.numberValue,
      durationSeconds: value.durationSeconds,
      timeMinutes: value.timeMinutes,
      dayOffset: value.dayOffset,
      performedOn: performedOn,
    );
  }
  if (original != scheduledDate) value.savedOnAnotherDay();
}

Future<void> editTaskEntryNote({
  required BuildContext context,
  required AufgabenRepository repository,
  required TaskForDate task,
  required DateTime scheduledDate,
}) async {
  final note = await showDialog<String>(
    context: context,
    builder: (context) => _TaskEntryNoteDialog(initialNote: task.note),
  );

  if (note == null || !context.mounted) {
    return;
  }

  await repository.setTaskEntryNote(
    taskId: task.task.id,
    scheduledDate: scheduledDate,
    note: note,
  );
}

class _TaskEntryNoteDialog extends StatefulWidget {
  const _TaskEntryNoteDialog({required this.initialNote});

  final String initialNote;

  @override
  State<_TaskEntryNoteDialog> createState() => _TaskEntryNoteDialogState();
}

class _TaskEntryNoteDialogState extends State<_TaskEntryNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tagesnotiz'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 6,
        decoration: const InputDecoration(
          hintText: 'Optionale Notiz zu diesem Tag',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
