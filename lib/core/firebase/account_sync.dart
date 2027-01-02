import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:momentum/features/projekte/data/project_goal_repository.dart';

import 'package:momentum/core/firebase/spark_store.dart';
import 'package:flutter/foundation.dart';
import 'package:momentum/core/database/account_change_journal.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/calendar_dates.dart';
import 'package:momentum/core/database/personal_tables.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:momentum/core/settings/personal_reminders.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';

class AccountSync extends ChangeNotifier {
  AccountSync({
    required this.uid,
    required this.database,
    required this.firebase,
  });

  final String uid;
  final AppDatabase database;
  final MomentumFirebase firebase;
  AccountChangeJournal? _journal;
  StreamSubscription<Object?>? _localChanges;
  StreamSubscription<Object?>? _signal;
  StreamSubscription<Object?>? _grants;
  Timer? _timer;
  int _retries = 0;
  bool _limited = false;
  Future<void>? _running;
  bool _closed = false;
  bool _deleted = false;
  bool _initialComplete = false;
  bool _paused = false;
  bool _requested = false;
  bool _importing = false;
  bool _sending = false;
  String? _message;
  int _pending = 0;
  int? _sharingRevision;
  final _goalDigests = <String, String>{};
  (int, DateTime)? _lastGoalSync;
  Future<void>? _signalWork;
  final _sharedDays = <String, Future<Map<String, dynamic>>>{};
  final _monotonicClock = Stopwatch()..start();
  ({int serverTime, int elapsed, int wallTime})? _captureClock;

  bool get initialComplete => _initialComplete;
  bool get paused => _paused;
  bool get sending => _sending;
  String? get message => _message;
  int get pending => _pending;
  bool get deleted => _deleted;

  void markDeleted() => _deleted = true;
  int _dayRevision = 0;
  int get dayRevision => _dayRevision;
  void _entryChanged({bool invalidate = false}) {
    if (invalidate) _sharedDays.clear();
    _dayRevision++;
    if (!_closed) notifyListeners();
  }

  int? get sharingRevision => _sharingRevision;

  int? calibratedCaptureTime() {
    final clock = _captureClock;
    if (clock == null) return null;
    final elapsed = _monotonicClock.elapsedMilliseconds - clock.elapsed;
    final wallElapsed = DateTime.now().millisecondsSinceEpoch - clock.wallTime;
    if (elapsed > const Duration(hours: 24).inMilliseconds ||
        (elapsed - wallElapsed).abs() > 2000) {
      return null;
    }
    return clock.serverTime + elapsed;
  }

  Future<void>? _starting;

  Future<void> start() =>
      _starting ??= _start().catchError((Object error) {
        if (_closed) return;
        _message = 'Der Kontobestand konnte nicht geöffnet werden.';
        notifyListeners();
      });

  Future<void> _start() async {
    final journal = await database.accountJournal();
    final position = await journal.position();
    if (_closed) return;
    _journal = journal;
    _initialComplete = position.read<int>('complete') == 1;
    _paused = position.read<int>('paused') == 1;
    _pending = await journal.pendingCount();
    if (_closed) return;
    notifyListeners();
    _localChanges = database
        .tableUpdates()
        .asyncMap((_) => refreshPending())
        .listen((count) {
          if (count > 0 && !_limited) request();
        }, onError: (Object _) {});
    final clients = await firebase.ready();
    if (!_isCurrentSession(clients)) return;
    void onError(Object error) {
      if (_closed) return;
      _message =
          'Der Live-Abgleich wurde unterbrochen. Bitte erneut verbinden.';
      notifyListeners();
    }

    _signal = clients.firestore
        .doc('spark/$uid')
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
          if (_isCurrentSession(clients) &&
              !snapshot.metadata.isFromCache &&
              !_limited) {
            request();
          }
        }, onError: onError);
    _grants = clients.firestore
        .collection('sparkGrants')
        .where('parties', arrayContains: uid)
        .snapshots()
        .listen((snapshot) {
          if (!_isCurrentSession(clients) || snapshot.metadata.isFromCache) {
            return;
          }
          _signalWork = _sharingChanged((_sharingRevision ?? 0) + 1);
          if (!_limited &&
              snapshot.docChanges.any((d) => d.doc.data()?['owner'] == uid)) {
            request();
          }
        }, onError: onError);
    request();
  }

  bool _isCurrentSession(FirebaseClients clients) =>
      !_closed && clients.auth.currentUser?.uid == uid;

  Future<void> _sharingChanged(int? revision) async {
    if (revision == _sharingRevision) return;
    _sharingRevision = revision;
    _sharedDays.clear();
    await _journal!.invalidateSharingProjections();
    if (!_closed) notifyListeners();
  }

  void request() {
    if (_closed || _deleted || _paused || _importing || _journal == null) {
      return;
    }
    _requested = true;
    _running ??= Future<void>.microtask(_run).whenComplete(() {
      _running = null;
      if (_requested) request();
    });
  }

  Future<bool> syncNow() async {
    await start();
    if (_closed || _paused || _importing || _journal == null) return false;
    request();
    await _running;
    final count = await refreshPending();
    return !_closed && !_paused && count == 0 && _message == null;
  }

  Future<int> refreshPending() async {
    final journal = _journal;
    if (_closed || journal == null) return _pending;
    final count = await journal.pendingCount();
    if (!_closed && _pending != count) {
      _pending = count;
      notifyListeners();
    }
    return count;
  }

  Future<void> queueSharingRequest(
    String operation,
    Map<String, Object?> payload,
  ) async {
    final journal = _journal;
    if (journal == null || _closed) {
      throw StateError('The account is unavailable.');
    }
    await journal.queueRequest(operation, payload);
    if (payload['entryId'] != null) _entryChanged();
    await refreshPending();
    request();
  }

  Future<Map<String, dynamic>> readSharedContent(
    String action,
    Map<String, Object?> fields,
  ) async =>
      _call(await firebase.ready(), 'sharing', {'action': action, ...fields});

  Future<Map<String, dynamic>> sharedDay(
    String date, {
    bool refresh = false,
  }) async {
    if (refresh) _sharedDays.remove(date);
    final revision = _sharingRevision;
    final day = await _sharedDays.putIfAbsent(date, () => _loadSharedDay(date));
    final pending = await _journal!.pendingSharedEntries();
    if (_closed || revision != _sharingRevision) {
      throw StateError('Sharing access changed.');
    }
    if (pending.isEmpty) return day;

    final byEntry = {
      for (final change in pending)
        (change['owner'], change['entryId']): change,
    };
    return {
      ...day,
      'results': [
        for (final entry in (day['results'] as List).cast<Map>())
          _applyQueuedEntry(entry, byEntry[(entry['owner'], entry['entry'])]),
      ],
    };
  }

  Map _applyQueuedEntry(Map entry, Map<String, dynamic>? change) {
    if (change == null ||
        change['taskId'] != entry['taskId'] ||
        change['baseRevision'] != entry['revision']) {
      return entry;
    }
    final access = entry['status'] == 'pending' ? 'recording' : 'correction';
    final value = change['action'] == 'recordValue';
    final check = change['action'] == 'recordCheckbox';
    final answer =
        check ? (change['completed'] == true ? true : null) : change['answer'];
    final completed = value || answer != null;
    if (change['grantId'] != entry['${access}Path'] ||
        change['grantVersion'] != entry['${access}Version']) {
      return entry;
    }
    return {
      ...entry,
      'status':
          !completed
              ? 'pending'
              : value
              ? 'recorded'
              : check || answer == (entry['successValue'] == 1)
              ? 'success'
              : 'failure',
      'answer':
          answer == null
              ? null
              : answer == true
              ? 1
              : 0,
      if (value) 'pendingValue': change['value'],
      'completionLabel': completed ? 'Du' : null,
      'both': false,
      'captured': completed,
      'pendingSync': true,
    };
  }

  Future<Map<String, dynamic>> _loadSharedDay(String date) async {
    final journal = _journal!;
    // Earlier cached rows lack the task definition needed by TaskCard.
    final key = 'shared-day:v2:$date';
    final revision = _sharingRevision;
    try {
      final clients = await firebase.ready();
      final data = await _call(clients, 'sharing', {
        'action': 'day',
        'day': date,
      });
      if (revision != _sharingRevision) {
        throw StateError('Sharing access changed.');
      }
      if (_isCurrentSession(clients)) {
        await journal.cacheProjection(key, data);
        final breaks = await TimeOffIndex.load(database);
        final completed = (data['results'] as List)
            .where((row) => row['isExcused'] == true ||
                (row['status'] != null && row['status'] != 'pending') ||
                (!breaks.isEmpty && breaks.excludes(
                  'shared:${row['owner']}:${row['taskId']}',
                  DateTime.parse(row['day'] as String),
                )))
            .map((row) => row['entry'] as String);
        await PersonalReminders.cancel(uid, completed);
      }
      return data;
    } on SparkException catch (error) {
      _sharedDays.remove(date);
      if (_closed) rethrow;
      if (const {'permission-denied', 'unauthenticated'}.contains(error.code)) {
        await journal.discardProjection(key);
        rethrow;
      }
      await _signalWork;
      if (_closed || revision != _sharingRevision) rethrow;
      final previous = await journal.cachedProjection(key);
      if (previous == null) rethrow;
      return previous;
    }
  }

  Future<void> runImport(
    Future<void> Function(
      Future<Map<String, dynamic>> Function(Map<String, Object?>) call,
    )
    activity,
  ) async {
    if (_closed || _importing || _paused) {
      throw StateError('Sync is paused or unavailable.');
    }
    _importing = true;
    _requested = false;
    try {
      await _running;
      final clients = await firebase.ready();
      await activity((data) => _call(clients, 'privateImport', data));
    } finally {
      _importing = false;
      request();
    }
  }

  Future<void> waitForIdle() async {
    await _running;
  }

  Future<void> setPaused(bool value) async {
    if (_closed || _journal == null) return;
    await _journal!.setPaused(value);
    if (_closed) return;
    _paused = value;
    notifyListeners();
    if (!value) request();
  }

  Future<void> _run() async {
    _sending = true;
    notifyListeners();
    try {
      final clients = await firebase.ready();
      while (_requested && _isCurrentSession(clients) && !_paused) {
        _requested = false;
        await _sync(clients);
        _retries = 0;
        _limited = false;
        _timer?.cancel();
      }
      if (!_isCurrentSession(clients) || _paused) _requested = false;
    } on SparkException catch (error) {
      _requested = false;
      if (kDebugMode) {
        debugPrint('Momentum sync: ${error.code}');
      }
      _limited = error.code == 'resource-exhausted';
      if ({
            'unavailable',
            'deadline-exceeded',
            'aborted',
          }.contains(error.code) &&
          _retries < 6) {
        _timer?.cancel();
        _timer = Timer(Duration(seconds: 3 << _retries++), request);
      }
      _message = switch (error.code) {
        'resource-exhausted' =>
          'Das kostenlose Kontingent oder die Größe eines Vorgangs ist erreicht. Deine Änderungen bleiben lokal gespeichert.',
        'unauthenticated' || 'permission-denied' =>
          'Bitte melde dich erneut an, um den Abgleich fortzusetzen.',
        'aborted' =>
          'Der Kontobestand wurde verändert. Der Abruf wird wiederholt.',
        'out-of-range' =>
          'Der Kontostand auf diesem Gerät ist neuer als der Serverstand. Die lokalen Daten bleiben erhalten.',
        'failed-precondition' =>
          'Eine Änderung wartet auf einen gültigen Kontostand.',
        _ => 'Der Abgleich wartet auf eine Verbindung.',
      };
    } catch (_) {
      _requested = false;
      _message =
          'Der Abgleich wurde unterbrochen. Deine lokalen Änderungen bleiben erhalten.';
    } finally {
      if (!_closed) {
        try {
          await refreshPending();
        } finally {
          _sending = false;
          if (!_closed) notifyListeners();
        }
      }
    }
  }

  Future<void> _sync(FirebaseClients clients) async {
    final journal = _journal!;
    var declined = false;
    while (_isCurrentSession(clients) && !_paused) {
      final operation = await journal.nextOperation();
      if (!_isCurrentSession(clients) || _paused) return;
      if (operation.isEmpty) break;
      final changes = [
        for (final change in operation)
          {
            'table': change.table,
            'key': change.key,
            'before': transferAccountRow(
              change.table,
              change.before,
              upload: true,
            ),
            'after': transferAccountRow(
              change.table,
              change.after,
              upload: true,
            ),
          },
      ];
      final operationId = operation.first.operationId;
      final result = await _call(clients, 'submitPrivateChange', {
        'operation': operationId,
        'changes': changes,
      });
      if (!_isCurrentSession(clients)) return;
      declined |= (result['denied'] as num) > 0;
      await journal.acknowledge(operationId);
    }
    if (!_isCurrentSession(clients) || _paused) return;

    var declinedSharing = false;
    while (_isCurrentSession(clients) && !_paused) {
      final queued = await journal.nextRequest();
      if (queued == null || !_isCurrentSession(clients) || _paused) break;
      final operation = queued.read<String>('operation_id');
      final payload =
          jsonDecode(queued.read<String>('payload')) as Map<String, Object?>;
      try {
        await _call(clients, 'sharing', payload);
        if (!_isCurrentSession(clients)) return;
        await journal.finishRequest(operation, rejected: false);
        if (payload['entryId'] != null) _entryChanged(invalidate: true);
      } on SparkException catch (error) {
        if (!_isCurrentSession(clients)) return;
        if (error.code != 'permission-denied' &&
            error.code != 'already-exists' &&
            error.code != 'not-found' &&
            error.code != 'failed-precondition') {
          rethrow;
        }
        declinedSharing = true;
        await journal.finishRequest(operation, rejected: true);
        _sharedDays.clear();
        await journal.invalidateSharingProjections();
        _entryChanged(invalidate: true);
      }
    }
    if (!_isCurrentSession(clients) || _paused) return;

    final position = await journal.position();
    final previousCursor = position.read<int>('cursor');
    int? cursor;
    try {
      cursor = await _download(clients, journal, previousCursor);
    } on SparkException catch (error) {
      if (error.code != 'aborted') rethrow;
      if (!_isCurrentSession(clients) || _paused) return;
      cursor = await _download(clients, journal, previousCursor);
    }
    if (cursor == null || !_isCurrentSession(clients) || _paused) return;
    if (cursor != previousCursor || !_initialComplete) {
      final published = await journal.publishDownload(cursor);
      if (!_isCurrentSession(clients)) return;
      if (!published) {
        _requested = true;
        return;
      }
      await TaskWorkService(database).refreshLinks();
      _initialComplete = true;
    }
    await _publishGoals(clients, journal, cursor);
    _message =
        declinedSharing
            ? 'Eine gemeinsame Änderung konnte mit dem aktuellen Zugriff nicht übernommen werden.'
            : declined
            ? 'Einige Änderungen konnten wegen eines neueren oder gelöschten Eintrags nicht übernommen werden.'
            : null;
  }

  Future<void> _publishGoals(
    FirebaseClients clients,
    AccountChangeJournal journal,
    int cursor,
  ) async {
    final goals = ProjectGoalRepository(database);
    final version = (cursor, goals.today);
    if (_lastGoalSync == version) return;
    final rows = await database.select(database.projectGoalPlans).get();
    if (rows.isEmpty) {
      _goalDigests.clear();
      _lastGoalSync = version;
      return;
    }
    final projects = await database.select(database.projects).get();
    final active = {
      for (final p in projects)
        if (p.trashedAt == null && p.deletedAt == null) p.id: p.revision,
    };
    _goalDigests.removeWhere((key, _) => !active.containsKey(key));
    for (final row in rows) {
      if (!_isCurrentSession(clients) || _paused) return;
      final id = row.projectId;
      if (!active.containsKey(id)) continue;
      final values = (await goals.load(id)).sharedProjection();
      final digest =
          sha256
              .convert(utf8.encode(jsonEncode([active[id], values])))
              .toString();
      if (_goalDigests[id] == digest) continue;
      if (await journal.pendingOperations() != 0) {
        _requested = true;
        return;
      }
      await _call(clients, 'publishProjectGoals', {
        'project': id,
        'cursor': cursor,
        ...values,
      });
      _goalDigests[id] = digest;
    }
    _lastGoalSync = version;
  }

  Future<int?> _download(
    FirebaseClients clients,
    AccountChangeJournal journal,
    int previousCursor,
  ) async {
    var cursor = previousCursor;
    int? revision;
    String? importCursor;
    await journal.resetDownload();
    do {
      final elapsed = _monotonicClock.elapsedMilliseconds;
      final wallTime = DateTime.now().millisecondsSinceEpoch;
      final page = await _call(clients, 'pullPrivateChanges', {
        'cursor': cursor,
        if (revision == null) 'includeServerTime': true,
        if (revision != null) 'until': revision,
        if (importCursor != null) 'afterImportRow': importCursor,
      });
      if (!_isCurrentSession(clients) || _paused) return null;
      if (page['serverTime'] case final int serverTime) {
        final roundTrip = _monotonicClock.elapsedMilliseconds - elapsed;
        if (roundTrip <= 1000 &&
            (DateTime.now().millisecondsSinceEpoch - wallTime - roundTrip)
                    .abs() <
                2000) {
          _captureClock = (
            serverTime: serverTime,
            elapsed: elapsed + roundTrip ~/ 2,
            wallTime: wallTime + roundTrip ~/ 2,
          );
        }
      }
      revision = (page['revision'] as num).toInt();
      final nextCursor = (page['cursor'] as num).toInt();
      final nextImportCursor = page['afterImportRow'] as String?;
      if (nextCursor < cursor ||
          nextCursor > revision ||
          (nextCursor == cursor &&
              cursor != revision &&
              (nextImportCursor == null || nextImportCursor == importCursor))) {
        throw StateError('The sync cursor did not advance.');
      }
      await journal.stage([
        for (final rawRow in page['rows'] as List)
          _readRow(Map<String, Object?>.from(rawRow as Map)),
      ]);
      cursor = nextCursor;
      importCursor = nextImportCursor;
    } while (cursor < revision);
    return cursor;
  }

  Future<Map<String, dynamic>> _call(
    FirebaseClients clients,
    String method,
    Map<String, Object?> data,
  ) async {
    if (!_isCurrentSession(clients)) throw StateError('Account changed.');
    return clients.call(
      method,
      {'account': uid, 'schema': personalSchemaVersion, ...data},
      timeout:
          method == 'privateImport' ||
                  method == 'pullPrivateChanges' ||
                  method == 'submitPrivateChange'
              ? const Duration(minutes: 3)
              : const Duration(seconds: 20),
    );
  }

  RemoteAccountRow _readRow(Map<String, Object?> row) {
    final name = row['table'];
    if (!personalTables.containsKey(name)) {
      throw const FormatException('Unknown table.');
    }
    final table = database.allTables.firstWhere(
      (table) => table.actualTableName == name,
    );
    final columns = table.$columns.map((column) => column.$name).toSet();
    final key = (row['key'] as List).cast<Object>();
    final keys = table.$primaryKey.map((column) => column.$name).toList();
    final data = row['data'];
    final image = data == null ? null : Map<String, Object?>.from(data as Map);
    if (image != null) restoreContainerDefaults(name as String, image);
    if (key.length != keys.length ||
        (image != null &&
            (image.length != columns.length ||
                !columns.containsAll(image.keys)))) {
      throw const FormatException('Unknown row format.');
    }
    for (var index = 0; index < key.length; index++) {
      if (image != null && image[keys[index]] != key[index]) {
        throw const FormatException('Inconsistent key.');
      }
    }
    return RemoteAccountRow(
      name as String,
      key,
      transferAccountRow(name, image, upload: false),
    );
  }

  Future<void> stop() async {
    _closed = true;
    await _starting;
    _timer?.cancel();
    await _localChanges?.cancel();
    await _signal?.cancel();
    await _grants?.cancel();
    await _signalWork;
    await _running;
  }
}

// Drift stores DateTime as seconds since epoch. Transport local calendar days
// as dates so opening the same account in another zone does not change the day.

Map<String, Object?>? transferAccountRow(
  String table,
  Map<String, Object?>? row, {
  required bool upload,
}) {
  if (row == null) return null;
  if (!upload) {
    row = Map<String, Object?>.of(row);
    restoreContainerDefaults(table, row);
  }
  final dateColumns = calendarDateColumns[table] ?? const <String>{};
  return row.map((field, value) {
    if (value == null || !dateColumns.contains(field)) {
      return MapEntry(field, value);
    }
    if (upload) {
      final day = DateTime.fromMillisecondsSinceEpoch(
        (value as num).toInt() * 1000,
      );
      final normalized = DateTime.utc(day.year, day.month, day.day);
      return MapEntry(field, normalized.toIso8601String().split('T').first);
    }
    final day = DateTime.parse(value as String);
    return MapEntry(field, day.millisecondsSinceEpoch ~/ 1000);
  });
}
