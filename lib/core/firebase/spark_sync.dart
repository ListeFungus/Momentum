part of 'spark.dart';

const _answerFields = {
  'status',
  'revision',
  'updated_at',
  'responded_at',
  'finalized_at',
  'effective_at',
  'performed_on',
  'performed_on_source',
  'resolution_origin',
  'applied_missed_policy',
  'applied_missed_consequence',
  'checkbox_value',
  'number_value',
};
Json _publicEntry(Json e) => {
  ...e,
  'note': '',
  'task_definition_version_id': null,
  'original_scheduled_date': null,
};
Json _data(Json x) => Map<String, dynamic>.from(x);
String _idFor(String type, String id, [String? day]) => _uuid.v5(
  '61ca2c0c-6894-572e-a589-881d4606177d',
  jsonEncode([type, id, if (day != null) day]),
);
Json _voluntary(String task, String day) {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return {
    'id': _idFor('occurrence', task, day),
    'task_id': task,
    'scheduled_date': day,
    'task_definition_version_id': null,
    'planned_start_minute': null,
    'planned_duration_minutes': null,
    'original_scheduled_date': null,
    'created_at': now,
    'updated_at': now,
    'revision': 0,
    'status': 'pending',
    'planning_origin': 'planned',
    'responded_at': null,
    'finalized_at': null,
    'effective_at': null,
    'performed_on': null,
    'performed_on_source': null,
    'resolution_origin': null,
    'applied_missed_policy': null,
    'applied_missed_consequence': null,
    'checkbox_value': null,
    'number_value': null,
    'note': '',
  };
}

extension SparkSync on Spark {
  /// Only publish after a complete private round trip. A newer event must
  /// never be overwritten by the projection of an older device.
  Future<Json> publishProjectGoals(Json input) async {
    final id = identifier(input['project']);
    final projectPath = '$home/projects/$id';
    final archivePath = '$home/archives/goals_$id';
    final documents = await db.batch([home, projectPath]);
    final root = documents[home], project = documents[projectPath];
    if (root == null ||
        (root.data['changed'] as DateTime?)?.microsecondsSinceEpoch !=
            input['cursor']) {
      reject('aborted');
    }
    if (project == null || project.data['active'] != true) return {};
    final result = input['result'] as String?;
    final history = input['history'] as String?;
    final digest = history == null ? null : _hash(history);
    final large = input['historyTooLarge'] == true;
    if (project.data['goals'] == result &&
        project.data['goalHistory'] == digest &&
        (project.data['goalHistoryTooLarge'] == true) == large) {
      return {};
    }
    final writes = <Json>[
      db.put(
        home,
        {'changed': root.data['changed']},
        merge: true,
        previous: root,
      ),
      db.put(
        projectPath,
        {
          'goals': result,
          'goalHistory': digest,
          'goalHistoryTooLarge': large,
          'goalClosed':
              result != null && jsonDecode(result)['closedOn'] != null,
          'goalAborted':
              result != null && jsonDecode(result)['aborted'] == true,
        },
        merge: true,
        previous: project,
      ),
      if (history != null)
        db.put(archivePath, {
          'project': id,
          'digest': digest,
          'readings': history,
        })
      else if (project.data['goalHistory'] != null)
        db.remove(archivePath),
    ];
    for (final grant in await grants()) {
      final g = grant.data;
      if (g['owner'] == uid &&
          g['kind'] == 'project' &&
          (g['objectId'] == id || g['objectId'] == project.data['category']) &&
          g['status'] == 'accepted') {
        writes.add(touch(grant));
      }
    }
    await db.commit(writes);
    return {};
  }

  Future<Json> submit(
    Json input, {
    bool importing = false,
    String? source,
    List<Json> extra = const [],
  }) async {
    final operation = identifier(input['operation']);
    final receipt = '$home/receipts/$operation';
    if ((await db.get(receipt)) case final Document done) return done.data;
    final changes = <String, Json>{};
    for (final raw in input['changes'] as List) {
      final c = _data(raw);
      final path = row(c['table'], c['key']);
      changes[path] = {
        ...c,
        if (changes.containsKey(path)) 'before': changes[path]!['before'],
      };
    }
    final current = await db.batch(changes.keys);
    final entries = <String, Json>{}, values = <String, Json?>{};
    final items = <String>{}, projects = <String>{};
    final writes = <Json>[];
    var denied = 0;
    for (final pair in changes.entries) {
      final c = pair.value, old = current[pair.key];
      final table = c['table'];
      final Json? before = c['before'],
          after = c['after'],
          remote = old?.data['data'];
      if (importing && old != null) continue;
      Json? data = after;
      if (old != null && remote == null && after != null) {
        data = null;
        denied++;
      } else if (remote != null && after != null) {
        data = {...remote};
        if (before != null) {
          for (final key in after.keys) {
            if (!remote.containsKey(key) || before[key] != after[key]) {
              data[key] = after[key];
            }
          }
        } else if (table != 'task_entries') {
          denied++;
        }
      }
      final key = c['key'] as List;
      final id = key.first;
      if (table == 'feature_records' && key.length == 2) {
        // Share only the booleans/days needed to enforce a permitted
        // response. No timer, notes, prerequisite identifiers or reason.
        final field = switch (id) {
          'taskBlocked' => 'blockedDays',
          'timeOffShared' => 'excludedDays',
          'workTemplate' => 'hasSteps',
          _ => null,
        };
        if (field != null) {
          final taskId = identifier(key[1]);
          final payload = data == null ? null : jsonDecode(data['payload']);
          items.add(taskId);
          writes.add(
            db.put('$home/items/$taskId', {
              field:
                  field == 'hasSteps'
                      ? (payload?['steps'] as List?)?.isNotEmpty == true
                      : [
                        for (final d in payload as List? ?? const [])
                          if (d is String &&
                              RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d))
                            d,
                      ],
            }, merge: true),
          );
        }
      }
      if (table == 'task_entries') {
        entries[id] = {...c, 'data': data};
        continue;
      }
      if (table == 'task_entry_values') {
        final entry = (data ?? before ?? remote)?['entry_id'];
        if (entry != null) values[entry] = data;
        // The value belongs to the event, never to an independent second answer.
        if (data != null) continue;
      }
      writes.add(
        db.put(
          pair.key,
          {'table': table, 'key': key, 'data': data},
          previous: old,
          create: true,
          stamps: ['changed'],
        ),
      );
      if (table == 'projects') {
        projects.add(id);
        final parent = data?['category_id'] as String?;
        final previousParent = remote?['category_id'] as String?;
        final hidden = data?['is_private'] == 1;
        final active =
            data != null &&
            !hidden &&
            data['trashed_at'] == null &&
            data['deleted_at'] == null;
        if (previousParent != null && previousParent != parent) {
          projects.add(previousParent);
          writes.add(db.remove('$home/projects/$previousParent/children/$id'));
        }
        final joined =
            parent != null &&
            active &&
            (parent != previousParent ||
                remote?['trashed_at'] != null ||
                remote?['is_private'] == 1);
        if (parent != null) {
          projects.add(parent);
          final member = '$home/projects/$parent/children/$id';
          writes.add(
            active
                ? db.put(
                  member,
                  {'project': id},
                  merge: true,
                  stamps: [if (joined) 'joined'],
                )
                : db.remove(member),
          );
        }
        if (!active) writes.add(db.remove('$home/archives/goals_$id'));
        writes.add(
          db.put(
            '$home/projects/$id',
            {
              'active': active,
              'isCategory': data?['is_category'] != 0,
              'category': active ? parent : null,
              'private': hidden,
              'name': data?['name'] ?? '',
              'description': data?['description'],
              'color': data?['color_hex'],
              'archived': data?['archived_at'] != null,
            },
            merge: active,
            stamps: [if (joined) 'categoryJoined'],
          ),
        );
      }
      if (table == 'aufgaben' || table == 'task_value_bundles') {
        items.add(id);
        final project = data?['project_id'];
        final previous = remote?['project_id'];
        final joined =
            project != previous ||
            remote?['is_private'] == 1 ||
            remote?['trashed_at'] != null;
        final active =
            data != null &&
            data['is_private'] != 1 &&
            data['trashed_at'] == null &&
            data['is_active'] == 1;
        if (previous != null && previous != project) {
          projects.add(previous);
          writes.add(db.remove('$home/projects/$previous/members/$id'));
        }
        if (project != null) {
          projects.add(project);
          final path = '$home/projects/$project/members/$id';
          writes.add(
            active
                ? db.put(
                  path,
                  {'kind': table == 'aufgaben' ? 'task' : 'bundle'},
                  merge: true,
                  stamps: [if (joined) 'joined'],
                )
                : db.remove(path),
          );
        }
        writes.add(
          db.put(
            '$home/links/$id',
            {'project': project, 'active': active},
            merge: true,
            stamps: [if (old == null || joined) 'joined'],
          ),
        );
        final itemPath = '$home/items/$id';
        writes.add(
          db.put(itemPath, {
            'kind': table == 'aufgaben' ? 'task' : 'bundle',
            'task': data == null ? null : {...data, 'project_id': null},
            if (old == null) 'creator': source ?? uid,
          }, merge: true),
        );
      }
      if (table == 'task_value_bundle_versions' && data != null) {
        final bundle = data['bundle_id'];
        items.add(bundle);
        writes.add(
          db.put('$home/bundles/$bundle/versions/$id', {
            ...data,
            'previous_version_id': null,
          }),
        );
      }
    }
    final eventIds = {...entries.keys, ...values.keys};
    final events = await db.batch(
      eventIds.map((id) => '$home/sparkEvents/$id'),
    );
    for (final id in eventIds) {
      final path = '$home/sparkEvents/$id';
      final doc = events[path], change = entries[id];
      final old = doc?.data;
      final Json? previous = old?['data'], before = change?['before'];
      Json? data = change != null ? change['data'] : previous;
      if (importing && old != null) continue;
      final task = (data ?? previous ?? before)?['task_id'];
      if (task == null) continue;
      items.add(task);
      if (data == null) {
        if (doc != null) writes.add(db.remove(path, previous: doc));
        if (previous != null) {
          writes.add(
            db.remove('$home/slots/$task~${previous['scheduled_date']}'),
          );
        }
        final p = row('task_entries', [id]);
        writes.add(
          db.put(
            p,
            {
              'table': 'task_entries',
              'key': [id],
              'data': null,
            },
            stamps: ['changed'],
          ),
        );
        continue;
      }
      final stale =
          previous != null &&
          change != null &&
          (before == null || before['revision'] != previous['revision']) &&
          !(previous['resolution_origin'] == 'automatic' &&
              data['resolution_origin'] == 'manual');
      final Json? local = change?['after'];
      final both =
          stale &&
          previous['status'] == 'success' &&
          local?['status'] == 'success' &&
          local?['checkbox_value'] == 1 &&
          previous['checkbox_value'] == 1 &&
          before?['status'] == 'pending' &&
          before?['revision'] == old?['base'] &&
          old?['actor'] != uid &&
          local?['performed_on'] == previous['performed_on'];
      final answering =
          !stale &&
          (previous == null ||
              values.containsKey(id) ||
              before?['status'] != local?['status'] ||
              before?['responded_at'] != local?['responded_at'] ||
              before?['performed_on'] != local?['performed_on'] ||
              before?['checkbox_value'] != local?['checkbox_value']);
      if (answering && local != null) {
        data = {
          ...data,
          for (final k in _answerFields)
            if (local.containsKey(k)) k: local[k],
        };
      }
      if (previous != null && !answering) {
        if (stale && data['status'] != previous['status']) denied++;
        data = {...data, for (final k in _answerFields) k: previous[k]};
      }
      if (previous != null &&
          answering &&
          data['revision'] <= previous['revision']) {
        data = {...data, 'revision': previous['revision'] + 1};
      }
      final closed = data['status'] != 'pending';
      if (previous?['scheduled_date'] != data['scheduled_date']) {
        if (previous != null) {
          writes.add(
            db.remove('$home/slots/$task~${previous['scheduled_date']}'),
          );
        }
        writes.add(
          db.put('$home/slots/$task~${data['scheduled_date']}', {
            'id': id,
          }, create: true),
        );
      }
      final firstClose = closed && previous != null && old!['closed'] == _open;
      // Automatic expiry never identifies the person who did the work.
      final actor =
          data['resolution_origin'] == 'automatic'
              ? null
              : previous?['resolution_origin'] == 'automatic' && answering
              ? (source ?? uid)
              : old?['actor'] ?? (closed ? (source ?? uid) : null);
      final value =
          answering && values.containsKey(id) ? values[id] : old?['value'];
      writes.add(
        db.put(
          path,
          {
            'task': task,
            'data': _publicEntry(data),
            'value': value,
            'actor': closed ? actor : null,
            if (closed &&
                data['resolution_origin'] == 'manual' &&
                (previous?['resolution_origin'] == 'automatic' ||
                    _attributable(old)))
              'actorKnown': true,
            'corrected':
                !closed
                    ? null
                    : answering &&
                        previous != null &&
                        previous['status'] != 'pending'
                    ? uid
                    : old?['corrected'],
            'operation': answering ? operation : old?['operation'] ?? operation,
            'base': answering ? (before?['revision']) : old?['base'],
            'second':
                answering ? null : old?['second'] ?? (both ? operation : null),
            'editor': uid,
            'alternatives': answering ? [] : old?['alternatives'] ?? [],
            if (!firstClose)
              'closed': closed ? (old?['closed'] ?? _past) : _open,
          },
          previous: doc,
          create: true,
          stamps: ['changed', if (firstClose) 'closed'],
        ),
      );
      if (change != null) {
        final p = row('task_entries', [id]);
        writes.add(
          db.put(
            p,
            {
              'table': 'task_entries',
              'key': [id],
              'data': data,
            },
            previous: current[p],
            create: true,
            stamps: ['changed'],
          ),
        );
        final note = data['note'];
        if (note != '' || before?['note'] != null && before?['note'] != '') {
          writes.add(
            db.put(
              '$home/notes/$id',
              {'task': task, 'note': note},
              stamps: ['changed'],
            ),
          );
        }
      }
    }
    if (items.isNotEmpty || projects.isNotEmpty) {
      final links = await db.batch(items.map((id) => '$home/links/$id'));
      projects.addAll(
        links.values.map((d) => d.data['project']).whereType<String>(),
      );
      final containers = await db.batch(
        projects.map((id) => '$home/projects/$id'),
      );
      projects.addAll(
        containers.values.map((d) => d.data['category']).whereType<String>(),
      );
      for (final grant in await grants()) {
        final g = grant.data;
        if (g['owner'] != uid || g['status'] != 'accepted') continue;
        if (items.contains(g['objectId']) ||
            projects.contains(g['objectId']) ||
            (g['sources'] as List).any(items.contains)) {
          writes.add(touch(grant));
        }
      }
    }
    final result = {'denied': denied};
    await db.commit([
      ...extra,
      ...writes,
      db.put(receipt, result, create: true),
      signal(),
    ]);
    return result;
  }

  Future<Json> pull(Json input) async {
    final cursor = input['cursor'] as int;
    final lower = DateTime.fromMicrosecondsSinceEpoch(cursor, isUtc: true);
    final stamp = (await db.get(home))?.data['changed'] as DateTime?;
    final until = stamp?.microsecondsSinceEpoch ?? 0;
    if (until < cursor) reject('out-of-range');
    if (until == cursor) {
      return {'rows': [], 'cursor': cursor, 'revision': cursor};
    }
    DateTime? server;
    final pages = await Future.wait([
      for (final collection in [
        'rows',
        'sparkEvents',
        'contributions',
        'retired',
      ])
        db.query(
          '$home/$collection',
          after: {'changed': lower},
          clock: (t) => server = t,
        ),
    ]);
    final rows = {for (final d in pages.first) d.path: d.data};
    final events = pages[1];
    final missing = events
        .map((d) => row('task_entries', [d.id]))
        .where((p) => !rows.containsKey(p));
    rows.addAll((await db.batch(missing)).map((k, v) => MapEntry(k, v.data)));
    for (final e in events) {
      final p = row('task_entries', [e.id]);
      final Json? base = rows[p]?['data'];
      final record = _data(e.data['data']);
      rows[p] = {
        'table': 'task_entries',
        'key': [e.id],
        'data': {
          ...record,
          if (base != null)
            for (final k in [
              'note',
              'task_definition_version_id',
              'original_scheduled_date',
            ])
              k: base[k],
        },
      };
      final value = e.data['value'];
      if (value != null) {
        final key = [value['id']];
        rows[row('task_entry_values', key)] = {
          'table': 'task_entry_values',
          'key': key,
          'data': value,
        };
      }
    }
    for (final marker in pages[3]) {
      final taskId = identifier(marker.id);
      final retire = <Json>[];
      for (final table in ['aufgaben', 'task_value_bundles']) {
        final path = row(table, [taskId]);
        final original = await db.get(path);
        final data = original?.data['data'];
        if (data == null || data['is_active'] == 0) continue;
        final archived = {
          ...original!.data,
          'data': {...data as Json, 'is_active': 0, 'project_id': null},
        };
        rows[path] = archived;
        retire.add(
          db.put(path, archived, previous: original, stamps: ['changed']),
        );
        final project = data['project_id'];
        if (project != null) {
          retire.add(db.remove('$home/projects/$project/members/$taskId'));
        }
        for (final grant in await grants()) {
          final g = grant.data;
          if (g['owner'] != uid || g['status'] != 'accepted') continue;
          if (g['objectId'] == taskId) {
            retire.add(
              db.put(
                grant.path,
                {'status': 'ended', 'version': g['version'] + 1},
                merge: true,
                previous: grant,
                stamps: ['changed'],
              ),
            );
          } else if (g['objectId'] == project) {
            retire.add(touch(grant));
          }
        }
      }
      if (retire.isNotEmpty) await db.commit([...retire, signal()]);
    }
    for (final proposal in pages[2]) {
      await acceptContribution(proposal);
    }
    if (pages[2].isNotEmpty) return pull(input);
    return {
      'cursor': until,
      'revision': until,
      'rows': rows.values.toList(),
      if (server != null) 'serverTime': server!.millisecondsSinceEpoch,
    };
  }

  Future<Json> importData(Json input) async {
    final id = identifier(input['importId']);
    final path = '$home/imports/$id';
    final previous = await db.get(path);
    final state = previous?.data;
    if (input['action'] == 'status') return state ?? {};
    if (input['action'] == 'start') {
      if (state != null) return state;
      final info = {
        'state': 'staged',
        'uploaded': 0,
        'digest': input['digest'],
        'sourceRows': input['rows'],
        'hash': '0' * 64,
      };
      await db.commit([db.put(path, info, create: true)]);
      return info;
    }
    if (state == null || state['state'] != 'staged') reject();
    if (input['action'] == 'stage') {
      final text = input['chunk'] as String;
      final offset = state['uploaded'] as int;
      if (input['offset'] != offset) reject('aborted');
      final hash =
          sha256
              .convert(
                utf8.encode(
                  '${state['hash']}${sha256.convert(utf8.encode(text))}',
                ),
              )
              .toString();
      await db.commit([
        db.put('$home/chunks/$id-$offset', {'chunk': text}, create: true),
        db.put(path, {
          ...state,
          'hash': hash,
          'uploaded': offset + (jsonDecode(text) as List).length,
        }, previous: previous),
      ]);
      return {};
    }
    final cancel = input['action'] == 'cancel';
    if (!cancel &&
        (input['action'] != 'activate' ||
            state['hash'] != state['digest'] ||
            state['uploaded'] != state['sourceRows'])) {
      reject();
    }
    final changes = <dynamic>[], cleanup = <Json>[];
    while (changes.length < state['uploaded']) {
      final chunk = await db.require('$home/chunks/$id-${changes.length}');
      changes.addAll(jsonDecode(chunk.data['chunk']) as List);
      cleanup.add(db.remove(chunk.path));
    }
    final finish = [
      ...cleanup,
      db.put(path, {
        ...state,
        'state': cancel ? 'cancelled' : 'active',
      }, previous: previous),
    ];
    if (cancel) {
      await db.commit(finish);
    } else {
      await submit(
        {'operation': id, 'changes': changes},
        importing: true,
        extra: finish,
      );
    }
    return {};
  }
}
