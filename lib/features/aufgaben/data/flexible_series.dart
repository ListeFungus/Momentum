import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/calendar/data/calendar_clock.dart';
import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'habit_recurrence.dart';
import 'task_entry_status.dart';
import 'task_lifecycle_service.dart';
import 'task_occurrence_identity.dart';
import 'task_definition_version_writer.dart';
import 'task_work.dart';

/// Null means no decision yet. An explicit end is a distinct, saved choice.
class NextOccurrence {
  const NextOccurrence(DateTime date, {this.minute, this.duration})
    : day = date;
  const NextOccurrence.end() : day = null, minute = null, duration = null;
  final DateTime? day;
  final int? minute, duration;
}

class FlexibleSeries {
  FlexibleSeries(this.db, this.now);
  final AppDatabase db;
  final DateTime Function() now;
  static const _kind = 'nextOccurrence';
  DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  void _validate(NextOccurrence choice, DateTime anchor) {
    final day = _day(choice.day!);
    if (!day.isAfter(_day(anchor))) {
      throw StateError('Bitte wähle einen Tag nach der Erledigung.');
    }
    final plan = CalendarPlanning(
      startMinute: choice.minute,
      durationMinutes: choice.duration,
    );
    plan.validate();
    CalendarClock(now: now).validate(day, plan);
  }

  /// Runs inside the same transaction as the answer. The link survives a
  /// calendar move and prevents deletion of a different scheduled occurrence.
  Future<void> change(
    TaskEntry entry, {
    required bool completed,
    DateTime? performedOn,
    NextOccurrence? next,
  }) async {
    final link = (db.select(db.featureRecords)
      ..where((r) => r.kind.equals(_kind) & r.entityId.equals(entry.id)));
    final existing = await link.getSingleOrNull();
    if (!completed) {
      if (existing == null) return;
      if (existing.payload.isNotEmpty) {
        final child =
            await (db.select(db.taskEntries)..where(
              (e) =>
                  e.id.equals(existing.payload) & e.taskId.equals(entry.taskId),
            )).getSingleOrNull();
        final work = TaskWorkService(db, now: now);
        if (child == null ||
            child.status != TaskEntryStatus.pending ||
            child.note.isNotEmpty ||
            child.respondedAt != null ||
            await work.hasProgress(child.id) ||
            await work.isProtected(child.id) ||
            await work.hasLinks(child.id)) {
          throw StateError(
            'Der Folgetermin wurde bereits bearbeitet. Bitte prüfe ihn zuerst.',
          );
        }
        await (db.delete(db.taskEntries)
          ..where((e) => e.id.equals(child.id))).go();
      }
      await (db.delete(
        db.featureRecords,
      )..where((r) => r.kind.equals(_kind) & r.entityId.equals(entry.id))).go();
      return;
    }
    if (existing != null) {
      if (next != null) {
        throw StateError('Der Folgetermin wurde schon festgelegt.');
      }
      return;
    }
    if (next == null) {
      throw StateError('Bitte lege den Folgetermin beim Abhaken fest.');
    }
    String id = '';
    if (next.day != null) {
      final date = _day(next.day!);
      _validate(next, performedOn ?? entry.scheduledDate);
      final current =
          await (db.select(db.aufgaben)
            ..where((t) => t.id.equals(entry.taskId))).getSingle();
      if (current.recurrence != HabitRecurrence.chooseNext ||
          date == _day(entry.scheduledDate) ||
          await (db.select(db.taskEntries)
                    ..where(
                      (e) =>
                          e.taskId.equals(entry.taskId) &
                          e.id.equals(entry.id).not() &
                          (e.status.equals(TaskEntryStatus.pending) |
                              e.scheduledDate.equals(date)),
                    )
                    ..limit(1))
                  .getSingleOrNull() !=
              null) {
        throw StateError(
          'Die Serie hat bereits einen anderen Termin. Bitte prüfe die Planung.',
        );
      }
      id = newTaskOccurrenceId(
        entry.taskId,
        date,
        synchronized: db.isAccountDatabase,
      );
      await db
          .into(db.taskEntries)
          .insert(
            TaskEntriesCompanion.insert(
              id: id,
              taskId: entry.taskId,
              scheduledDate: date,
              updatedAt: now(),
              createdAt: Value(now()),
              taskDefinitionVersionId: Value(
                await TaskDefinitionVersionWriter(
                  db,
                ).versionIdForScheduledDate(entry.taskId, date),
              ),
              plannedStartMinute: Value(next.minute),
              plannedDurationMinutes: Value(next.duration),
            ),
          );
    }
    await db
        .into(db.featureRecords)
        .insert(
          FeatureRecordsCompanion.insert(
            kind: _kind,
            entityId: entry.id,
            payload: id,
            updatedAt: Value(now()),
          ),
        );
  }

  Future<void> move(
    TaskEntry expected,
    NextOccurrence change,
  ) => db.transaction(() async {
    await TaskLifecycleService(
      db,
      now: now,
    ).ensureTaskWritable(expected.taskId);
    final entry =
        await (db.select(db.taskEntries)
          ..where((e) => e.id.equals(expected.id))).getSingleOrNull();
    final task =
        await (db.select(db.aufgaben)
          ..where((t) => t.id.equals(expected.taskId))).getSingle();
    if (entry == null ||
        entry.taskId != expected.taskId ||
        entry.revision != expected.revision ||
        entry.status != TaskEntryStatus.pending ||
        task.recurrence != HabitRecurrence.chooseNext ||
        change.day == null ||
        _day(change.day!).isBefore(_day(now()))) {
      throw StateError(
        'Nur ein offener Termin kann auf heute oder später verschoben werden.',
      );
    }
    final parent =
        await (db.select(db.featureRecords)..where(
          (r) => r.kind.equals(_kind) & r.payload.equals(entry.id),
        )).getSingleOrNull();
    final prev =
        parent == null
            ? null
            : await (db.select(db.taskEntries)
              ..where((e) => e.id.equals(parent.entityId))).getSingleOrNull();
    _validate(
      change,
      prev?.performedOn ??
          prev?.scheduledDate ??
          DateTime(
            task.startDate.year,
            task.startDate.month,
            task.startDate.day - 1,
          ),
    );
    if (await (db.select(db.taskEntries)
              ..where(
                (e) =>
                    e.taskId.equals(entry.taskId) &
                    e.scheduledDate.equals(_day(change.day!)) &
                    e.id.equals(entry.id).not(),
              )
              ..limit(1))
            .getSingleOrNull() !=
        null) {
      throw StateError('Für diesen Tag gibt es bereits einen Eintrag.');
    }
    await (db.update(db.taskEntries)
      ..where((e) => e.id.equals(entry.id))).write(
      TaskEntriesCompanion(
        originalScheduledDate: Value(
          entry.originalScheduledDate ?? entry.scheduledDate,
        ),
        scheduledDate: Value(_day(change.day!)),
        plannedStartMinute: Value(change.minute),
        plannedDurationMinutes: Value(change.duration),
        revision: Value(entry.revision + 1),
        updatedAt: Value(now()),
      ),
    );
    await TaskWorkService(db, now: now).rescheduled(entry);
  });
}
