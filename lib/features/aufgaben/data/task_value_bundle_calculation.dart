import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/calendar/data/calendar_clock.dart';

abstract final class TaskValueBundleDisplayStatus {
  static const empty = 'empty';
  static const partial = 'partial';
  static const complete = 'complete';
  static const notCalculable = 'not_calculable';
}

class TaskValueBundleCalculation {
  const TaskValueBundleCalculation({
    required this.valueType,
    this.numberValue,
    this.durationSeconds,
    this.unitLabel = '',
  });

  final String valueType;
  final double? numberValue;
  final int? durationSeconds;
  final String unitLabel;
}

TaskValueBundleCalculation? calculateTaskValueBundle({
  required TaskValueBundleVersion version,
  required TaskForDate firstTask,
  required TaskForDate secondTask,
}) {
  final firstValue = firstTask.entryValue;
  final secondValue = secondTask.entryValue;

  if (firstValue == null || secondValue == null) {
    return null;
  }

  return switch (version.bundleType) {
    TaskValueBundleType.timeInterval => _calculateTimeInterval(
      version,
      firstTask,
      secondTask,
    ),
    TaskValueBundleType.difference => _calculateDifference(
      version,
      firstTask,
      secondTask,
    ),
    TaskValueBundleType.sum => _calculateSum(firstTask, secondTask),
    _ => null,
  };
}

TaskValueBundleCalculation? _calculateTimeInterval(
  TaskValueBundleVersion version,
  TaskForDate firstTask,
  TaskForDate secondTask,
) {
  final start = _recordedLocalTime(firstTask);
  var end = _recordedLocalTime(secondTask);
  if (start == null || end == null) return null;
  if (version.firstTaskDayOffset == 0 && end.isBefore(start) ||
      version.firstTaskDayOffset == 0 && end == start) {
    final secondDay = secondTask.entry!.scheduledDate;
    final minute = secondTask.timeMinutes!;
    end = _uniqueLocalTime(
      DateTime(
        secondDay.year,
        secondDay.month,
        secondDay.day + secondTask.timeDayOffset + 1,
      ),
      minute,
    );
    if (end == null) return null;
  }
  if (!end.isAfter(start)) return null;

  return TaskValueBundleCalculation(
    valueType: TaskValueType.duration,
    durationSeconds: end.difference(start).inSeconds,
    unitLabel: 'Dauer',
  );
}

DateTime? _recordedLocalTime(TaskForDate task) {
  final entry = task.entry;
  final minute = task.timeMinutes;
  if (entry == null || minute == null) return null;
  final sourceDay = entry.scheduledDate;
  final actualDay = DateTime(
    sourceDay.year,
    sourceDay.month,
    sourceDay.day + task.timeDayOffset,
  );
  return _uniqueLocalTime(actualDay, minute);
}

DateTime? _uniqueLocalTime(DateTime day, int minute) {
  final value = DateTime(
    day.year,
    day.month,
    day.day,
    minute ~/ 60,
    minute % 60,
  );
  if (value.year != day.year ||
      value.month != day.month ||
      value.day != day.day ||
      value.hour != minute ~/ 60 ||
      value.minute != minute % 60) {
    return null;
  }
  final nextDay = DateTime(day.year, day.month, day.day + 1);
  if (day.timeZoneOffset != nextDay.timeZoneOffset &&
      !CalendarClock().uniqueMinute(day, minute)) {
    return null;
  }
  return value;
}

TaskValueBundleCalculation? _calculateDifference(
  TaskValueBundleVersion version,
  TaskForDate firstTask,
  TaskForDate secondTask,
) {
  if (firstTask.task.valueType == TaskValueType.duration &&
      secondTask.task.valueType == TaskValueType.duration) {
    final first = firstTask.durationSeconds;
    final second = secondTask.durationSeconds;

    if (first == null || second == null) {
      return null;
    }

    final value =
        version.direction == TaskValueBundleDirection.secondMinusFirst
            ? second - first
            : first - second;

    return TaskValueBundleCalculation(
      valueType: TaskValueType.duration,
      durationSeconds: value,
      unitLabel: 'Dauer',
    );
  }

  final first = _numberValueForCalculation(firstTask);
  final second = _numberValueForCalculation(secondTask);

  if (first == null || second == null) {
    return null;
  }

  final value =
      version.direction == TaskValueBundleDirection.secondMinusFirst
          ? second - first
          : first - second;

  return TaskValueBundleCalculation(
    valueType: TaskValueType.number,
    numberValue: value,
    unitLabel: firstTask.entryValue?.unitLabel ?? firstTask.task.valueUnitLabel,
  );
}

TaskValueBundleCalculation? _calculateSum(
  TaskForDate firstTask,
  TaskForDate secondTask,
) {
  if (firstTask.task.valueType == TaskValueType.duration &&
      secondTask.task.valueType == TaskValueType.duration) {
    final first = firstTask.durationSeconds;
    final second = secondTask.durationSeconds;

    if (first == null || second == null) {
      return null;
    }

    return TaskValueBundleCalculation(
      valueType: TaskValueType.duration,
      durationSeconds: first + second,
      unitLabel: 'Dauer',
    );
  }

  final first = _numberValueForCalculation(firstTask);
  final second = _numberValueForCalculation(secondTask);

  if (first == null || second == null) {
    return null;
  }

  return TaskValueBundleCalculation(
    valueType: TaskValueType.number,
    numberValue: first + second,
    unitLabel: firstTask.entryValue?.unitLabel ?? firstTask.task.valueUnitLabel,
  );
}

double? _numberValueForCalculation(TaskForDate task) {
  return task.entryValue?.normalizedNumberValue ?? task.entryValue?.numberValue;
}
