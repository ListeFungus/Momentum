import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/task_card_metric.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_calculation.dart';

class TaskValueBundleForDate {
  const TaskValueBundleForDate({
    required this.scheduledDate,
    required this.bundle,
    required this.version,
    required this.firstTask,
    required this.secondTask,
    required this.calculation,
    required this.status,
    this.project,
    this.cardMetrics = const [],
  });

  final DateTime scheduledDate;
  final TaskValueBundle bundle;
  final Project? project;
  bool get isPrivate => bundle.isPrivate || project?.isPrivate == true;
  final TaskValueBundleVersion version;
  final TaskForDate firstTask;
  final TaskForDate secondTask;
  final TaskValueBundleCalculation? calculation;
  final String status;
  final List<TaskCardMetric> cardMetrics;
  TaskCardMetric? get cardMetric => cardMetrics.firstOrNull;

  Set<String> get taskIds => {firstTask.task.id, secondTask.task.id};

  DateTime sourceDateFor(TaskForDate task) => calendarAddDays(
    scheduledDate,
    task.task.id == version.firstTaskId
        ? version.firstTaskDayOffset
        : version.secondTaskDayOffset,
  );

  bool get isPartial => status == TaskValueBundleDisplayStatus.partial;
}

class TaskListForDate {
  const TaskListForDate({
    required this.tasks,
    required this.valueBundles,
    this.recentEntries = const {},
    this.recentInterruptions = const {},
  });

  final List<TaskForDate> tasks;
  final List<TaskValueBundleForDate> valueBundles;

  /// Stored entries for the seven calendar days ending at the selected day.
  final Map<String, List<TaskEntry>> recentEntries;

  /// Paused or trashed calendar days within the visible history window.
  final Map<String, List<TaskPlanningInterruption>> recentInterruptions;
}
