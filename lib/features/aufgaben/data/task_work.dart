import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_definition_resolver.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:uuid/uuid.dart';

part 'task_work_time.dart';

DateTime _day(DateTime d, [int n = 0]) => DateTime(d.year, d.month, d.day + n);
int _days(DateTime start, DateTime end) =>
    DateTime.utc(
      end.year,
      end.month,
      end.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
DateTime? _date(String? value) => value == null ? null : DateTime.parse(value);
Set<String> _ids(dynamic value) =>
    value == null ? {} : Set<String>.from(value as List);

class WorkStep {
  const WorkStep(this.id, this.name);
  final String id;
  final String name;
  factory WorkStep.create(String name) =>
      WorkStep(const Uuid().v4(), name.trim());
  factory WorkStep.fromJson(Map<String, dynamic> data) =>
      WorkStep(data['id'], data['name']);
  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class WorkStatus {
  const WorkStatus(this.id, this.name, this.color, this.pause);
  final String id;
  final String name;
  final int color;
  final bool pause;
  factory WorkStatus.fromJson(Map<String, dynamic> data) =>
      WorkStatus(data['id'], data['name'], data['color'], data['pause']);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    'pause': pause,
  };
}

/// Template settings repeat. Prerequisite links belong to one concrete entry.
class TaskWorkDraft {
  const TaskWorkDraft({
    this.steps = const [],
    this.trackTime = false,
    this.requires = const {},
    this.entryId,
  });
  final List<WorkStep> steps;
  final bool trackTime;
  final Set<String> requires;
  final String? entryId;
  Map<String, dynamic> get template => {
    'steps': steps.map((s) => s.toJson()).toList(),
    'trackTime': trackTime,
  };
  factory TaskWorkDraft.fromJson(
    Map<String, dynamic> json, {
    String? entryId,
    Set<String> requires = const {},
  }) => TaskWorkDraft(
    steps: [for (final step in json['steps'] ?? []) WorkStep.fromJson(step)],
    trackTime: json['trackTime'] == true,
    requires: requires,
    entryId: entryId,
  );
  bool get empty => steps.isEmpty && !trackTime && requires.isEmpty;

  TaskWorkDraft forCapture(String mode) =>
      mode == TaskCaptureMode.checkbox || steps.isEmpty
          ? this
          : TaskWorkDraft(
            trackTime: trackTime,
            requires: requires,
            entryId: entryId,
          );
}

class WorkCandidate {
  const WorkCandidate(this.task, this.entry);
  final Aufgabe task;
  final TaskEntry entry;
  String get label =>
      task.recurrence == HabitRecurrence.none
          ? task.name
          : '${task.name} · ${entry.scheduledDate.day}.${entry.scheduledDate.month}.${entry.scheduledDate.year}';
}

/// A deadline hold does not move scheduledDate or interfere with reminders.
class WorkHold {
  WorkHold(Map<String, dynamic> data)
    : locked = data['locked'] == true,
      pausedAt = _date(data['pausedAt']),
      released = _date(data['released']),
      elapsed = data['elapsed'] ?? 0,
      carryUntil = _date(data['carryUntil']);
  bool locked;
  DateTime? pausedAt;
  DateTime? released;
  int elapsed;
  DateTime? carryUntil;
  bool get active => locked || pausedAt != null;
  bool activeThrough(DateTime day) =>
      active || (carryUntil != null && !_day(day).isAfter(carryUntil!));
  DateTime? effectiveDate(DateTime day, int after) {
    if (active) return null;
    final deadline = _day(day, after + elapsed);
    return released != null && !deadline.isAfter(released!)
        ? _day(released!, 1)
        : deadline;
  }

  Map<String, dynamic> toJson() => {
    'locked': locked,
    'pausedAt': pausedAt?.toIso8601String(),
    'released': released?.toIso8601String(),
    'elapsed': elapsed,
    'carryUntil': carryUntil?.toIso8601String(),
  };
}

class TaskWork {
  TaskWork._(this.entry, this._data, this.template, this.missing);
  final TaskEntry entry;
  final Map<String, dynamic> _data;
  final TaskWorkDraft template;
  final Map<String, String> missing;
  List<WorkStep> get steps => template.steps;
  bool get trackTime => template.trackTime;
  Set<String> get requires => _ids(_data['requires']);
  bool get blocked =>
      missing.isNotEmpty && entry.status == TaskEntryStatus.pending;
  WorkStatus? get status =>
      _data['status'] == null ? null : WorkStatus.fromJson(_data['status']);
  Set<String> get checked =>
      TaskEntryStatus.isPositiveCompletion(entry.status)
          ? steps.map((s) => s.id).toSet()
          : _ids(_data['checked']);
  Map<String, String> get notes =>
      Map<String, String>.from(_data['notes'] ?? {});
  List<WorkSession> get sessions => [
    for (final row in _data['sessions'] ?? []) WorkSession.fromJson(row),
  ];
  WorkSession? get current => sessions.where((s) => !s.finished).firstOrNull;
  Duration total(DateTime now) =>
      sessions.fold(Duration.zero, (sum, s) => sum + s.duration(now));
}

class TaskWorkService {
  TaskWorkService(this._db, {DateTime Function()? now})
    : now = now ?? DateTime.now;
  final AppDatabase _db;
  final DateTime Function() now;
  static const _template = 'workTemplate';
  static const _entry = 'workEntry';
  static const _hold = 'workHold';
  static const _status = 'workStatus';

  Future<Map<String, dynamic>> _get(String kind, String id) async {
    final row =
        await (_db.select(_db.featureRecords)..where(
          (t) => t.kind.equals(kind) & t.entityId.equals(id),
        )).getSingleOrNull();
    return row == null ? {} : jsonDecode(row.payload) as Map<String, dynamic>;
  }

  Future<void> _put(String kind, String id, Object value) async {
    await _db
        .into(_db.featureRecords)
        .insertOnConflictUpdate(
          FeatureRecord(
            kind: kind,
            entityId: id,
            payload: jsonEncode(value),
            updatedAt: now(),
          ),
        );
  }

  Future<void> _remove(String kind, String id) async {
    await (_db.delete(_db.featureRecords)
      ..where((r) => r.kind.equals(kind) & r.entityId.equals(id))).go();
  }

  Future<List<FeatureRecord>> _all(String kind) =>
      (_db.select(_db.featureRecords)..where((t) => t.kind.equals(kind))).get();
  Future<TaskEntry> _loadEntry(
    String id, {
    bool writable = false,
    bool open = false,
  }) async {
    final entry =
        await (_db.select(_db.taskEntries)
          ..where((e) => e.id.equals(id))).getSingleOrNull();
    if (entry == null) {
      throw StateError('Dieser Termin ist nicht mehr verfügbar.');
    }
    if (open && entry.status != TaskEntryStatus.pending) {
      throw StateError('Dieser Termin wurde bereits beantwortet.');
    }
    if (writable || open) {
      await TaskLifecycleService(
        _db,
        now: now,
      ).ensureTaskWritable(entry.taskId);
    }
    return entry;
  }

  Future<Map<String, WorkHold>> holds() async => {
    for (final item in await _all(_hold))
      item.entityId: WorkHold(jsonDecode(item.payload)),
  };

  Future<bool> carryTo(String entryId, DateTime day) async =>
      WorkHold(await _get(_hold, entryId)).activeThrough(day);

  Future<bool> isBlocked(String entryId) async =>
      WorkHold(await _get(_hold, entryId)).locked;
  Future<bool> isProtected(String entryId) async =>
      (await _get(_entry, entryId))['status'] != null ||
      await carryTo(entryId, now());

  Future<bool> hasProgress(String entryId) async {
    final data = await _get(_entry, entryId);
    return data['status'] != null ||
        _ids(data['checked']).isNotEmpty ||
        (data['notes'] as Map?)?.isNotEmpty == true ||
        (data['sessions'] as List?)?.isNotEmpty == true;
  }

  Future<bool> hasLinks(String entryId) async {
    final links =
        await (_db.select(_db.featureRecords)..where(
          (f) =>
              f.kind.equals(_entry) &
              f.payload.contains('"requires"') &
              (f.entityId.equals(entryId) | f.payload.contains(entryId)),
        )).get();
    return links.any((record) {
      final ids = _ids(jsonDecode(record.payload)['requires']);
      return record.entityId == entryId
          ? ids.isNotEmpty
          : ids.contains(entryId);
    });
  }

  Future<TaskWorkDraft> draft(String taskId, {String? entryId}) async {
    final selected =
        entryId == null
            ? await _currentEntry(taskId)
            : await _loadEntry(entryId);
    if (selected != null && selected.taskId != taskId) {
      throw StateError('Der Termin hat sich geändert.');
    }
    if (selected == null || selected.status != TaskEntryStatus.pending) {
      return TaskWorkDraft.fromJson(await _get(_template, taskId));
    }
    return TaskWorkDraft.fromJson(
      await _get(_template, taskId),
      entryId: selected.id,
      requires: _ids((await _get(_entry, selected.id))['requires']),
    );
  }

  Future<TaskEntry?> _currentEntry(String taskId) async {
    final rows =
        await (_db.select(_db.taskEntries)
              ..where(
                (e) =>
                    e.taskId.equals(taskId) &
                    e.status.equals(TaskEntryStatus.pending),
              )
              ..orderBy([(e) => OrderingTerm.desc(e.scheduledDate)]))
            .get();
    return rows
            .where((e) => !e.scheduledDate.isAfter(_day(now())))
            .firstOrNull ??
        rows.lastOrNull;
  }

  Future<TaskWork> read(String id) async {
    final entry = await _loadEntry(id);
    final data = await _get(_entry, id);
    final template = TaskWorkDraft.fromJson(
      data['template'] ?? await _get(_template, entry.taskId),
    );
    final missing = await _missing(_ids(data['requires']));
    return TaskWork._(entry, data, template, missing);
  }

  Stream<TaskWork> watch(String id) {
    final entries = _db.taskEntries;
    final work = _db.alias(_db.featureRecords, 'work');
    final templates = _db.alias(_db.featureRecords, 'templates');
    final query = _db.select(entries).join([
      leftOuterJoin(
        work,
        work.kind.equals(_entry) & work.entityId.equalsExp(entries.id),
      ),
      leftOuterJoin(
        templates,
        templates.kind.equals(_template) &
            templates.entityId.equalsExp(entries.taskId),
      ),
    ])..where(entries.id.equals(id));
    return query.watchSingleOrNull().where((row) => row != null).asyncMap((
      row,
    ) async {
      final entry = row!.readTable(entries);
      final Map<String, dynamic> data = jsonDecode(
        row.readTableOrNull(work)?.payload ?? '{}',
      );
      final template = TaskWorkDraft.fromJson(
        data['template'] ??
            jsonDecode(row.readTableOrNull(templates)?.payload ?? '{}'),
      );
      final missing = await _missing(_ids(data['requires']));
      return TaskWork._(entry, data, template, missing);
    });
  }

  Future<void> configure(
    Aufgabe task,
    TaskWorkDraft settings, {
    bool creating = false,
    bool? wasOneTime,
  }) => _db.transaction(() async {
    if (task.taskType != TaskTypes.task && !settings.empty) {
      throw StateError('Diese Einstellungen gelten für Aufgaben.');
    }
    if (settings.steps.isNotEmpty &&
        task.erfassungsmodus != TaskCaptureMode.checkbox) {
      throw StateError('Schritte sind bei Aufgaben zum Abhaken möglich.');
    }
    if (settings.steps.any((s) => s.name.trim().isEmpty || s.id.isEmpty) ||
        settings.steps.map((s) => s.id).toSet().length !=
            settings.steps.length) {
      throw StateError('Bitte prüfe die Schritte der Checkliste.');
    }
    await TaskLifecycleService(_db, now: now).ensureTaskWritable(task.id);
    final previous = await _get(_template, task.id);
    final next = settings.template;
    if (jsonEncode(previous) != jsonEncode(next)) {
      if (!creating) {
        final entries =
            await (_db.select(_db.taskEntries)
              ..where((e) => e.taskId.equals(task.id))).get();
        for (final e in entries) {
          final oneTime = wasOneTime ?? task.recurrence == HabitRecurrence.none;
          final snapshot =
              e.status != TaskEntryStatus.pending ||
              (!oneTime &&
                  (e.scheduledDate.isBefore(_day(now())) ||
                      e.note.isNotEmpty ||
                      await hasProgress(e.id) ||
                      await isProtected(e.id)));
          final data = await _get(_entry, e.id);
          if (snapshot && data['template'] == null) {
            data['template'] = previous;
            await _put(_entry, e.id, data);
          } else if (!snapshot && data.isNotEmpty) {
            final keep = settings.steps.map((s) => s.id).toSet();
            final checked = _ids(data['checked']);
            final notes = Map<String, String>.from(data['notes'] ?? {});
            if ({...checked, ...notes.keys}.any((id) => !keep.contains(id))) {
              if (task.erfassungsmodus != TaskCaptureMode.checkbox) {
                throw StateError(
                  'Diese Checkliste wurde bereits begonnen. Behalte das Abhaken bei, damit Schritte und Notizen erhalten bleiben.',
                );
              }
              throw StateError(
                'Ein Schritt mit Fortschritt oder Notiz kann nicht entfernt werden.',
              );
            }
            data.remove('template');
            await _put(_entry, e.id, data);
          }
        }
      }
      await _put(_template, task.id, next);
    }
    if (settings.entryId == null && settings.requires.isEmpty) return;
    final id = settings.entryId ?? (await _currentEntry(task.id))?.id;
    if (id == null) {
      if (settings.requires.isNotEmpty) {
        throw StateError(
          'Wähle die Voraussetzungen am ersten geplanten Termin.',
        );
      }
      return;
    }
    final entry = await _loadEntry(id);
    if (entry.taskId != task.id) {
      throw StateError('Bitte wähle den Termin erneut aus.');
    }
    final old = _ids((await _get(_entry, id))['requires']);
    if (settings.requires.length != old.length ||
        !settings.requires.containsAll(old)) {
      await link(id, settings.requires);
    }
  });

  Future<void> setStep(String id, String step, {bool? done, String? note}) =>
      _db.transaction(() async {
        await _loadEntry(id, open: true);
        final value = await read(id);
        if (!value.steps.any((s) => s.id == step)) {
          throw StateError('Der Schritt hat sich geändert.');
        }
        final checked = value.checked;
        if (done != null) {
          if (value.blocked && done) {
            throw StateError('Erledige zuerst die Voraussetzungen.');
          }
          if (done) {
            checked.add(step);
          } else {
            checked.remove(step);
          }
          if (checked.length == value.steps.length) {
            throw StateError('Bitte bestätige den Abschluss der Hauptaufgabe.');
          }
          value._data['checked'] = checked.toList();
        }
        if (note != null) {
          final notes = value.notes;
          if (note.trim().isEmpty) {
            notes.remove(step);
          } else {
            notes[step] = note.trim();
          }
          value._data['notes'] = notes;
        }
        await _put(_entry, id, value._data);
      });

  Future<List<WorkStatus>> statuses() async => [
    for (final row in await _all(_status))
      WorkStatus.fromJson(jsonDecode(row.payload)),
  ];
  Future<WorkStatus> createStatus(String name, int color, bool pause) async {
    if (name.trim().isEmpty) throw StateError('Gib dem Status einen Namen.');
    final status = WorkStatus(const Uuid().v4(), name.trim(), color, pause);
    await _put(_status, status.id, status);
    return status;
  }

  Future<void> assign(String id, WorkStatus? status) =>
      _db.transaction(() async {
        final entry = await _loadEntry(id, open: true);
        final data = await _get(_entry, id);
        data['status'] = status?.toJson();
        await _put(_entry, id, data);
        final hold = WorkHold(await _get(_hold, id));
        final today = _day(now());
        if (status?.pause == true) {
          hold.pausedAt ??= today;
        } else if (hold.pausedAt != null) {
          final from =
              hold.pausedAt!.isAfter(entry.scheduledDate)
                  ? hold.pausedAt!
                  : entry.scheduledDate;
          if (today.isAfter(from)) hold.elapsed += _days(from, today);
          hold.pausedAt = null;
        }
        await _saveHold(entry, hold);
      });

  Future<List<WorkCandidate>> candidates({
    String? except,
    Set<String>? ids,
  }) async {
    final entries = _db.taskEntries;
    final tasks = _db.aufgaben;
    final query = _db.select(entries).join([
      innerJoin(tasks, tasks.id.equalsExp(entries.taskId)),
    ]);
    query.where(
      tasks.trashedAt.isNull() & tasks.taskType.equals(TaskTypes.task),
    );
    if (except != null) query.where(entries.id.equals(except).not());
    if (ids != null) {
      query.where(entries.id.isIn(ids));
    } else {
      query.where(
        tasks.isActive.equals(true) &
            entries.status.equals(TaskEntryStatus.pending),
      );
    }
    query.orderBy([
      OrderingTerm.desc(entries.scheduledDate),
      OrderingTerm.asc(tasks.name),
    ]);
    return [
      for (final row in await query.get())
        WorkCandidate(row.readTable(tasks), row.readTable(entries)),
    ];
  }

  Future<Map<String, String>> _missing(
    Set<String> requires, {
    String? changing,
    String? status,
  }) async {
    if (requires.isEmpty) return {};
    final sources = await candidates(ids: requires);
    final missing = {
      for (final id in requires) id: 'Termin nicht mehr verfügbar',
    };
    for (final source in sources) {
      final e = source.entry;
      final effective = e.id == changing ? status! : e.status;
      if (TaskEntryStatus.isPositiveCompletion(effective)) {
        missing.remove(e.id);
      } else {
        missing[e.id] = source.label;
      }
    }
    return missing;
  }

  Future<void> link(String id, Set<String> requires) =>
      _db.transaction(() async {
        final target = await _loadEntry(id, open: true);
        final task =
            await (_db.select(_db.aufgaben)
              ..where((t) => t.id.equals(target.taskId))).getSingle();
        if (task.taskType != TaskTypes.task) {
          throw StateError('Nur Aufgabentermine lassen sich verknüpfen.');
        }
        if (requires.isNotEmpty) {
          final sources = await candidates(ids: requires);
          if (sources.length != requires.length) {
            throw StateError('Ein Termin fehlt. Bitte prüfe die Auswahl.');
          }
          final pending = requires.toList();
          final visited = <String>{};
          while (pending.isNotEmpty) {
            final key = pending.removeLast();
            if (key == id) {
              throw StateError('Diese Verknüpfung würde einen Kreis erzeugen.');
            }
            if (visited.add(key)) {
              pending.addAll(_ids((await _get(_entry, key))['requires']));
            }
          }
        }
        final data = await _get(_entry, id);
        data['requires'] = requires.toList();
        await _put(_entry, id, data);
        await _setLocked(target, (await _missing(requires)).isNotEmpty);
      });

  Future<void> _saveHold(TaskEntry entry, WorkHold hold) async {
    if (!hold.active && hold.elapsed == 0 && hold.released == null) {
      await _remove(_hold, entry.id);
      return;
    }
    final current =
        await (_db.select(_db.aufgaben)
          ..where((t) => t.id.equals(entry.taskId))).getSingle();
    final task = await TaskDefinitionResolver(
      _db,
      now: now,
    ).taskForEntry(current, entry);
    final buffer =
        task.missedPolicy == MissedPolicy.buffer ? task.missedBufferDays : 0;
    final end = hold.effectiveDate(entry.scheduledDate, buffer + 1);
    hold.carryUntil = end == null ? null : _day(end, -1);
    await _put(_hold, entry.id, hold);
  }

  Future<void> _setLocked(TaskEntry entry, bool locked) async {
    final hold = WorkHold(await _get(_hold, entry.id));
    if (hold.locked == locked) return;
    hold.locked = locked;
    hold.released = locked ? null : _day(now());
    await _saveHold(entry, hold);
    await _blockDay(entry, locked);
  }

  Future<void> _blockDay(
    TaskEntry entry,
    bool locked, {
    DateTime? previousDay,
  }) async {
    // Shared writers must not receive the names or identifiers of private prerequisites.
    final previous =
        await (_db.select(_db.featureRecords)..where(
          (f) => f.kind.equals('taskBlocked') & f.entityId.equals(entry.taskId),
        )).getSingleOrNull();
    final blocked =
        previous == null ? <String>{} : _ids(jsonDecode(previous.payload));
    if (previousDay != null) blocked.remove(dayKey(previousDay));
    if (locked) {
      blocked.add(dayKey(entry.scheduledDate));
    } else {
      blocked.remove(dayKey(entry.scheduledDate));
    }
    if (blocked.isEmpty) {
      await _remove('taskBlocked', entry.taskId);
    } else {
      await _put('taskBlocked', entry.taskId, blocked.toList()..sort());
    }
  }

  /// Moving a pending occurrence keeps its identity, including any hold, but
  /// shared users can only see the projected day and never the prerequisite.
  Future<void> rescheduled(TaskEntry before) async {
    final data = await _get(_hold, before.id);
    if (data.isEmpty) return;
    final hold = WorkHold(data);
    final moved = await _loadEntry(before.id);
    await _saveHold(moved, hold);
    if (hold.locked) {
      await _blockDay(moved, true, previousDay: before.scheduledDate);
    }
  }

  /// Remote answers and lifecycle changes don't pass through beforeAnswer.
  /// Only a changed lock is persisted, so receiving a snapshot is idempotent.
  Future<void> refreshLinks() => _db.transaction(() async {
    final records =
        await (_db.select(_db.featureRecords)..where(
          (f) => f.kind.equals(_entry) & f.payload.contains('"requires"'),
        )).get();
    for (final record in records) {
      final links = _ids(jsonDecode(record.payload)['requires']);
      if (links.isEmpty) continue;
      final target =
          await (_db.select(_db.taskEntries)
            ..where((e) => e.id.equals(record.entityId))).getSingleOrNull();
      if (target == null) continue;
      await _setLocked(
        target,
        target.status == TaskEntryStatus.pending &&
            (await _missing(links)).isNotEmpty,
      );
    }
  });

  Future<void> pauseForTrash(String taskId) async {
    final active = await running();
    if (active?.entry.taskId == taskId) await pause(active!.entry.id);
  }

  Future<void> purge(String taskId) async {
    final entries =
        _db.selectOnly(_db.taskEntries)
          ..addColumns([_db.taskEntries.id])
          ..where(_db.taskEntries.taskId.equals(taskId));
    await (_db.delete(_db.featureRecords)..where(
      (f) =>
          (f.kind.isIn([_hold, _entry]) & f.entityId.isInQuery(entries)) |
          (f.kind.isIn([_template, 'taskBlocked']) & f.entityId.equals(taskId)),
    )).go();
  }

  /// Called within the transaction that changes a real occurrence, including
  /// corrections and undo. The last checklist step follows this same write.
  Future<void> beforeAnswer(TaskEntry entry, String next) async {
    if (entry.status == next) return;
    final positive = TaskEntryStatus.isPositiveCompletion(next);
    final wasPositive = TaskEntryStatus.isPositiveCompletion(entry.status);
    final data = await _get(_entry, entry.id);
    final requires = _ids(data['requires']);
    if (requires.isNotEmpty) {
      final missing = await _missing(requires);
      if (positive && !wasPositive && missing.isNotEmpty) {
        throw StateError('Noch offen: ${missing.values.join(', ')}.');
      }
      await _setLocked(
        entry,
        next == TaskEntryStatus.pending && missing.isNotEmpty,
      );
    }
    if (positive == wasPositive) return;
    final dependents =
        await (_db.select(_db.featureRecords)..where(
          (f) => f.kind.equals(_entry) & f.payload.contains(entry.id),
        )).get();
    for (final record in dependents) {
      final links = _ids(
        (jsonDecode(record.payload) as Map<String, dynamic>)['requires'],
      );
      if (!links.contains(entry.id)) continue;
      final target =
          await (_db.select(_db.taskEntries)
            ..where((e) => e.id.equals(record.entityId))).getSingleOrNull();
      if (target == null || target.status != TaskEntryStatus.pending) continue;
      final missing = await _missing(links, changing: entry.id, status: next);
      await _setLocked(target, missing.isNotEmpty);
    }
  }
}
