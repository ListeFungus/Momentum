import 'dart:convert';
import 'dart:typed_data';

import 'package:momentum/core/database/app_database.dart';

String? _day(DateTime? date) => date?.toIso8601String().split('T').first;
String? _time(int? minutes) =>
    minutes == null
        ? null
        : '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

/// Read only stored personal records. Do not start scheduling or synchronization.
Future<Uint8List> exportAnalysisJson(AppDatabase db) async {
  final data = await db.transaction(() async {
    final projects =
        await (db.select(db.projects)
          ..where((p) => p.trashedAt.isNull())).get();
    final tasks = {
      for (final t
          in await (db.select(db.aufgaben)
            ..where((t) => t.trashedAt.isNull())).get())
        t.id: t,
    };
    final versions = {
      for (final v in await db.select(db.taskDefinitionVersions).get()) v.id: v,
    };
    final entries = await db.select(db.taskEntries).get();
    entries.sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
    final values = {
      for (final v in await db.select(db.taskEntryValues).get()) v.entryId: v,
    };
    return {
      'format': 'momentum-analysis',
      'version': 1,
      'erstelltUTC': DateTime.now().toUtc().toIso8601String(),
      'hinweis':
          'Kalendertage und Uhrzeiten sind lokal. Ein Tagesversatz von -1 bedeutet Vortag, 1 bedeutet Folgetag. null steht für eine fehlende Angabe.',
      'projekte': [
        for (final p in projects) {'id': p.id, 'name': p.name},
      ],
      'aufgaben': [
        for (final t in tasks.values)
          {
            'id': t.id,
            'name': t.name,
            'projektId': t.projectId,
            'typ': t.taskType,
            'erfassung': t.erfassungsmodus,
            'rhythmus': t.recurrence,
            'beginn': _day(t.startDate),
            'fällig': _day(t.dueDate),
            'aktiv': t.isActive,
            'einheit': t.valueUnitLabel,
          },
      ],
      'einträge': [
        for (final e in entries)
          if (tasks[e.taskId] case final task?)
            (() {
              final v = versions[e.taskDefinitionVersionId];
              final measurement = values[e.id];
              return {
                'id': e.id,
                'aufgabeId': e.taskId,
                'versionId': e.taskDefinitionVersionId,
                'name': v?.name ?? task.name,
                'projektId': v == null ? task.projectId : v.projectId,
                'typ': v?.taskType ?? task.taskType,
                'erfassung': v?.captureMode ?? task.erfassungsmodus,
                'tag': _day(e.scheduledDate),
                'ursprünglicherTag': _day(e.originalScheduledDate),
                'planStart': _time(e.plannedStartMinute),
                'planDauerMinuten': e.plannedDurationMinutes,
                'status': e.status,
                'ausgeführtAm': _day(e.performedOn),
                'antwortUTC': e.respondedAt?.toUtc().toIso8601String(),
                'jaNein': e.checkboxValue,
                'zahl': measurement?.numberValue ?? e.numberValue,
                'einheit':
                    measurement?.unitLabel ??
                    v?.valueUnitLabel ??
                    task.valueUnitLabel,
                'einheitId':
                    measurement?.unitKey ??
                    v?.valueUnitKey ??
                    task.valueUnitKey,
                'dauerSekunden': measurement?.durationSeconds,
                'uhrzeit': _time(measurement?.timeMinutes),
                'tagesversatz':
                    measurement?.timeMinutes == null
                        ? null
                        : measurement!.dayOffset,
              };
            })(),
      ],
    };
  });
  return Uint8List.fromList(
    utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
  );
}
