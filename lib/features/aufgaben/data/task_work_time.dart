part of 'task_work.dart';

class WorkSession {
  const WorkSession(
    this.id,
    this.started,
    this.seconds, {
    this.runningSince,
    this.finished = false,
    this.manual = false,
  });
  final String id;
  final DateTime started;
  final int seconds;
  final DateTime? runningSince;
  final bool finished;
  final bool manual;
  Duration duration(DateTime now) {
    final active = runningSince;
    return Duration(
      seconds:
          seconds +
          (active == null || now.isBefore(active)
              ? 0
              : now.difference(active).inSeconds),
    );
  }

  factory WorkSession.fromJson(Map<String, dynamic> row) => WorkSession(
    row['id'],
    DateTime.parse(row['started']),
    row['seconds'],
    runningSince: _date(row['runningSince']),
    finished: row['finished'],
    manual: row['manual'],
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'started': started.toIso8601String(),
    'seconds': seconds,
    'runningSince': runningSince?.toIso8601String(),
    'finished': finished,
    'manual': manual,
  };
}

extension TaskWorkTime on TaskWorkService {
  Future<void> _storeSessions(
    TaskWork state,
    List<WorkSession> sessions,
  ) async {
    state._data['sessions'] = sessions.map((s) => s.toJson()).toList();
    await _put(TaskWorkService._entry, state.entry.id, state._data);
  }

  Future<WorkCandidate?> running() async {
    final data = await _get('workTimer', 'active');
    final String? id = data['entryId'];
    if (id == null) return null;
    return (await candidates(ids: {id})).firstOrNull;
  }

  Future<void> start(
    String id, {
    String? pauseRunningId,
  }) => _db.transaction(() async {
    await _loadEntry(id, writable: true);
    final state = await read(id);
    if (!state.trackTime) {
      throw StateError('Aktiviere zuerst die Zeiterfassung für diese Aufgabe.');
    }
    if (state.blocked) throw StateError('Erledige zuerst die Voraussetzungen.');
    final active = await running();
    if (active != null) {
      if (active.entry.id == id) return;
      if (pauseRunningId != active.entry.id) {
        throw StateError('Für „${active.label}“ läuft bereits ein Timer.');
      }
      await pause(active.entry.id);
    }
    final sessions = state.sessions;
    final stamp = now().toUtc();
    final current = state.current;
    if (current != null) {
      sessions.removeWhere((s) => s.id == current.id);
    }
    sessions.add(
      WorkSession(
        current?.id ?? const Uuid().v4(),
        current?.started ?? stamp,
        current?.seconds ?? 0,
        runningSince: stamp,
      ),
    );
    await _storeSessions(state, sessions);
    await _put('workTimer', 'active', {'entryId': id});
  });

  Future<void> pause(String id) => _finish(id, false);
  Future<void> stop(String id) => _finish(id, true);

  Future<void> _finish(String id, bool finish) => _db.transaction(() async {
    await _loadEntry(id, writable: true);
    final state = await read(id);
    final active = state.current;
    if (active == null) return;
    final elapsed = active.duration(now()).inSeconds;
    final sessions = state.sessions;
    sessions.removeWhere((s) => s.id == active.id);
    if (elapsed != 0 || !finish) {
      sessions.add(
        WorkSession(active.id, active.started, elapsed, finished: finish),
      );
    }
    await _storeSessions(state, sessions);
    if ((await _get('workTimer', 'active'))['entryId'] == id) {
      await _remove('workTimer', 'active');
    }
  });

  Future<void> addMinutes(String entryId, int minutes) =>
      editMinutes(entryId, null, minutes);

  Future<void> editMinutes(String id, String? sessionId, int minutes) =>
      _db.transaction(() async {
        await _loadEntry(id, writable: true);
        if (minutes <= 0) {
          throw StateError('Bitte gib eine positive Dauer ein.');
        }
        final state = await read(id);
        final sessions = state.sessions;
        if (sessionId == null) {
          if (!state.trackTime) {
            throw StateError('Die Zeiterfassung ist deaktiviert.');
          }
          if (state.blocked) {
            throw StateError('Erledige zuerst die Voraussetzungen.');
          }
          sessions.add(
            WorkSession(
              const Uuid().v4(),
              now().toUtc(),
              minutes * 60,
              finished: true,
              manual: true,
            ),
          );
        } else {
          final index = sessions.indexWhere((s) => s.id == sessionId);
          if (index < 0 || !sessions[index].finished) {
            throw StateError('Die Sitzung ist nicht abgeschlossen.');
          }
          final old = sessions[index];
          sessions[index] = WorkSession(
            old.id,
            old.started,
            minutes * 60,
            finished: true,
            manual: old.manual,
          );
        }
        await _storeSessions(state, sessions);
      });

  Future<void> removeSession(String id, String sessionId) =>
      _db.transaction(() async {
        await _loadEntry(id, writable: true);
        final state = await read(id);
        final sessions = state.sessions;
        if (!sessions.any((s) => s.id == sessionId && s.finished)) {
          throw StateError('Stoppe zuerst den Timer.');
        }
        sessions.removeWhere((s) => s.id == sessionId);
        await _storeSessions(state, sessions);
      });
}
