import 'dart:convert';

import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();
const _occurrenceNamespace = '61ca2c0c-6894-572e-a589-881d4606177d';

/// The performed day survives travel. The instants are fallbacks for older
/// answers and for outcomes without a performance, such as a missed deadline.
DateTime? recurrenceAnchor(TaskEntry entry) {
  if (TaskEntryStatus.isPositiveCompletion(entry.status) &&
      entry.performedOn != null) {
    return entry.performedOn;
  }
  return entry.effectiveAt ?? entry.finalizedAt;
}

String newTaskOccurrenceId(
  String taskId,
  DateTime date, {
  required bool synchronized,
}) {
  if (!synchronized) return _uuid.v4();
  return _uuid.v5(
    _occurrenceNamespace,
    jsonEncode(['occurrence', taskId, dayKey(date)]),
  );
}

String newTaskValueId(String entryId, {required bool synchronized}) {
  if (!synchronized) return _uuid.v4();
  return _uuid.v5(_occurrenceNamespace, jsonEncode(['value', entryId]));
}
