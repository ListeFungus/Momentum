import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';

enum GoalCountMode {
  success('Erfolgreiche Eingaben', 'Erfolgen', 'Jeder Erfolg zählt einmal.'),
  negative(
    'Negative Eingaben',
    'Nein-Antworten',
    'Nur ein bewusstes „Nein“ zählt. Automatische Fehlschläge zählen nicht.',
  ),
  active(
    'Alle aktiven Eingaben',
    'aktiven Eingaben',
    'Jede eigene Antwort zählt einmal, auch „Nein“. Automatische Einträge zählen nicht.',
  );

  const GoalCountMode(this.label, this.unit, this.hint);
  final String label;
  final String unit;
  final String hint;
}

abstract final class TaskGoalType {
  static const none = 'none';
  static const countPerPeriod = 'count_per_period';
  static const percentage = 'percentage';
  static const maxFailures = 'max_failures';
  static const rollingSuccessCount = 'rolling_success_count';
  // Keep the original goal types for success. The variants travel with the
  // same goal definition through version changes, sync and backups.
  static const negativePerPeriod = 'negative_per_period';
  static const activePerPeriod = 'active_per_period';
  static const negativePercentage = 'negative_percentage';
  static const activePercentage = 'active_percentage';
  static const rollingNegativeCount = 'rolling_negative_count';
  static const rollingActiveCount = 'rolling_active_count';

  static const _variants = {
    countPerPeriod: (negative: negativePerPeriod, active: activePerPeriod),
    percentage: (negative: negativePercentage, active: activePercentage),
    rollingSuccessCount: (
      negative: rollingNegativeCount,
      active: rollingActiveCount,
    ),
  };

  static String base(String type) {
    for (final entry in _variants.entries) {
      if (type == entry.value.negative || type == entry.value.active) {
        return entry.key;
      }
    }
    return type;
  }

  static bool isCountGoal(String type) => _variants.containsKey(base(type));

  static GoalCountMode mode(String type) {
    final variants = _variants[base(type)];
    if (type == variants?.negative) return GoalCountMode.negative;
    if (type == variants?.active) return GoalCountMode.active;
    return GoalCountMode.success;
  }

  static String withMode(String type, GoalCountMode mode) {
    final key = base(type);
    final variants = _variants[key];
    if (variants == null) return type;
    return switch (mode) {
      GoalCountMode.success => key,
      GoalCountMode.negative => variants.negative,
      GoalCountMode.active => variants.active,
    };
  }

  static bool canAnswerNo(String taskType, String captureMode) =>
      captureMode == TaskCaptureMode.threeState ||
      (taskType == TaskTypes.habit && captureMode == TaskCaptureMode.checkbox);

  static bool allowsMode(String type, String taskType, String captureMode) =>
      !isCountGoal(type) ||
      switch (mode(type)) {
        GoalCountMode.success => captureMode != TaskCaptureMode.value,
        GoalCountMode.negative => canAnswerNo(taskType, captureMode),
        GoalCountMode.active => true,
      };

  static const valueSumMin = 'value_sum_min';
  static const valueAverageMin = 'value_average_min';
  static const valueAverageMax = 'value_average_max';

  static bool usesWindowDays(String type, String period) =>
      base(type) == rollingSuccessCount ||
      (base(type) == percentage && period == GoalPeriod.days) ||
      type == valueSumMin ||
      type == valueAverageMin ||
      type == valueAverageMax;

  static const values = {
    none,
    negativePerPeriod,
    activePerPeriod,
    negativePercentage,
    activePercentage,
    rollingNegativeCount,
    rollingActiveCount,
    countPerPeriod,
    percentage,
    maxFailures,
    rollingSuccessCount,
    valueSumMin,
    valueAverageMin,
    valueAverageMax,
  };
}

abstract final class GoalPeriod {
  static const week = 'week';
  static const month = 'month';
  static const days = 'days';

  static const _standard = {week, month};
  static const values = {..._standard, days};

  static Set<String> forGoal(String type) =>
      TaskGoalType.base(type) == TaskGoalType.percentage ? values : _standard;

  // The app orders stored calendar keys as YYYY-MM-DD.
  static int maxDaysFrom(DateTime start) =>
      calendarDaysBetween(start, DateTime(9999, 12, 31)) + 1;

  static int requiredDays(int percent, int days) =>
      (percent * days + 99) ~/ 100;
}

abstract final class GoalPeriodAlignment {
  static const calendar = 'calendar';
  static const fromStartDate = 'from_start_date';

  static const values = {calendar, fromStartDate};
}
