/// These columns represent civil dates. Timestamps such as created_at,
/// effective_at and responded_at are instants and must not be rebased.
const calendarDateColumns = <String, Set<String>>{
  'aufgaben': {'start_date', 'end_date', 'due_date'},
  'task_definition_versions': {
    'valid_from',
    'start_date',
    'end_date',
    'due_date',
  },
  'task_entries': {'scheduled_date', 'original_scheduled_date', 'performed_on'},
  'task_pending_definition_changes': {'effective_date'},
  'task_project_assignment_changes': {'effective_date'},
  'task_value_bundle_versions': {'valid_from', 'valid_to'},
};

Map<String, String> backupCalendarDates(
  Map<String, List<Map<String, Object?>>> tables,
) {
  final dates = <String, String>{};
  for (final table in calendarDateColumns.entries) {
    for (final row in tables[table.key] ?? const <Map<String, Object?>>[]) {
      for (final key in table.value) {
        final seconds = row[key];
        if (seconds is! int || dates.containsKey('$seconds')) continue;
        final local = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
        // Never guess the zone of an old or externally populated database.
        if (DateTime(local.year, local.month, local.day) == local) {
          dates['$seconds'] = local.toIso8601String().split('T').first;
        }
      }
    }
  }
  return dates;
}

void restoreCalendarDates(
  String table,
  Map<String, Object?> row,
  Map<String, dynamic> dates,
) {
  for (final key in calendarDateColumns[table] ?? const <String>{}) {
    final seconds = row[key];
    if (seconds is! int) continue;
    final value = dates['$seconds'];
    if (value == null) continue;
    final day = DateTime.parse(value as String);
    final midnight = DateTime.utc(day.year, day.month, day.day);
    final offset = midnight.millisecondsSinceEpoch ~/ 1000 - seconds;
    if (day.toIso8601String().split('T').first != value ||
        day.isUtc ||
        offset.abs() > 14 * 3600 ||
        offset % 60 != 0) {
      throw const FormatException('Ungültiger Kalendertag in der Sicherung.');
    }
    row[key] = day.millisecondsSinceEpoch ~/ 1000;
  }
}
