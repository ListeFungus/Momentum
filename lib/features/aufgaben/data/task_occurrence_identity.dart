import 'dart:convert';

import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();
const _occurrenceNamespace = '61ca2c0c-6894-572e-a589-881d4606177d';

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
