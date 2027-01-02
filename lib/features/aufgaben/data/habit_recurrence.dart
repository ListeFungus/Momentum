abstract final class HabitRecurrence {
  static const none = 'none';
  static const daily = 'daily';
  static const chooseNext = 'choose_next';
  static const weeklyFixedDays = 'weekly_fixed_days';
  static const weeklyAfterCompletion = 'weekly_after_completion';
  static const monthlyFixedDays = 'monthly_fixed_days';
  static const customAfterCompletionPrefix = 'custom_after_completion:';

  /// Only tests fixed calendar restrictions. Completion-based rhythms depend
  /// on the last answer and are handled separately by the scheduler.
  static bool matchesCalendarDay(
    String recurrence,
    String activeDays,
    DateTime date,
  ) {
    if (recurrence == none || recurrence == chooseNext) return false;
    if (recurrence != weeklyFixedDays && recurrence != monthlyFixedDays) {
      return true;
    }
    final days =
        activeDays.split(',').map(int.tryParse).whereType<int>().toSet();
    if (recurrence == weeklyFixedDays) return days.contains(date.weekday);
    const lastDayOfMonth = 32;
    return days.contains(date.day) ||
        (days.contains(lastDayOfMonth) &&
            DateTime(date.year, date.month + 1, 0).day == date.day);
  }

  static String customAfterCompletion(int days) {
    return '$customAfterCompletionPrefix$days';
  }

  static bool isCustomAfterCompletion(String recurrence) {
    return recurrence.startsWith(customAfterCompletionPrefix);
  }

  static int customAfterCompletionDays(String recurrence) {
    final rawValue = recurrence.substring(customAfterCompletionPrefix.length);
    return int.tryParse(rawValue) ?? 7;
  }
}
