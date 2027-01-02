import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/task_card_metric.dart';
import 'parallel_goals.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_for_date.dart';

class TaskForDate {
  TaskForDate({
    required this.task,
    required this.entry,
    required this.entryValue,
    required this.project,
    this.projectedDate,
    this.cardMetrics = const [],
    this.goals = const [],
    List<TaskValueBundleForDate> linkedValueBundles = const [],
    TaskValueBundleForDate? linkedValueBundle,
  }) : linkedValueBundles =
           linkedValueBundle == null
               ? linkedValueBundles
               : [...linkedValueBundles, linkedValueBundle];

  final Aufgabe task;
  final TaskEntry? entry;
  final TaskEntryValue? entryValue;
  final Project? project;

  /// A fixed occurrence can be shown before it has a stored entry.
  final DateTime? projectedDate;
  DateTime? get scheduledDate => entry?.scheduledDate ?? projectedDate;
  final List<TaskCardMetric> cardMetrics;
  final List<GoalProgress> goals;
  TaskCardMetric? get cardMetric => cardMetrics.firstOrNull;
  final List<TaskValueBundleForDate> linkedValueBundles;
  TaskValueBundleForDate? get linkedValueBundle =>
      linkedValueBundles.firstOrNull;

  bool get isCompleted =>
      entry != null && TaskEntryStatus.isPositiveCompletion(entry!.status);

  bool get isAnswered =>
      entry != null && TaskEntryStatus.isResolved(entry!.status);

  bool? get booleanValue => entry?.checkboxValue;

  double? get numberValue => entryValue?.numberValue;

  int? get durationSeconds => entryValue?.durationSeconds;

  int? get timeMinutes => entryValue?.timeMinutes;

  int get timeDayOffset => entryValue?.dayOffset ?? 0;

  String get note => entry?.note ?? '';

  // An occurrence can explicitly have its time removed.
  int? get plannedStartMinute =>
      entry == null ? task.plannedStartMinute : entry!.plannedStartMinute;

  static void orderByStartTime(List<TaskForDate> tasks) {
    if (!tasks.any((item) => item.plannedStartMinute != null)) return;
    // Keep the existing project/name order for equal times and untimed tasks.
    final indexed =
        tasks.indexed.toList()..sort((a, b) {
          final order = (a.$2.plannedStartMinute ?? 1440).compareTo(
            b.$2.plannedStartMinute ?? 1440,
          );
          return order == 0 ? a.$1.compareTo(b.$1) : order;
        });
    tasks.setAll(0, indexed.map((item) => item.$2));
  }
}
