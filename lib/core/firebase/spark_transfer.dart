part of 'spark.dart';

Json _change(String table, Json data, [Json? before]) => {
  'table': table,
  'key': [data['id']],
  'before': before,
  'after': data,
};

extension SparkTransfer on Spark {
  Future<Json> contribute(Json input) async {
    final grant = await active(input);
    final g = grant.data;
    final id = identifier(input['operation']);
    final path = 'spark/${g['owner']}/contributions/$id';
    final receipt = '$home/receipts/$id';
    if (await db.get(receipt) != null) return {};
    final projectEdit = input['action'] == 'editProject';
    final target =
        (projectEdit || input['action'] == 'createProjectContent')
            ? identifier(input['projectId'] ?? g['objectId'])
            : g['objectId'];
    if (target != g['objectId'] &&
        (await db.require(
              'spark/${g['owner']}/projects/$target',
            )).data['category'] !=
            g['objectId']) {
      reject('permission-denied');
    }
    if (input['action'] == 'createProjectContent' &&
        (g['kind'] != 'project' ||
            g['rights']['create'] != true ||
            input['grantVersion'] != g['version'])) {
      reject('permission-denied');
    }
    if (projectEdit &&
        (g['kind'] != 'project' ||
            g['rights']['edit'] != true ||
            input['grantVersion'] != g['version'])) {
      reject('permission-denied');
    }
    final edit = input['action'] == 'edit' || input['action'] == 'remove';
    await db.commit([
      db.put(
        path,
        {
          'action':
              projectEdit
                  ? 'editProject'
                  : edit
                  ? input['action']
                  : 'create',
          'creator': uid,
          'grant': grant.id,
          'version': g['version'],
          'project': target,
          'task': input['taskId'],
          'payload': jsonEncode(
            edit ? {'name': input['name']} : input['changes'],
          ),
        },
        create: true,
        stamps: ['changed'],
      ),
      db.put(receipt, {'done': true}, create: true),
      notifyOwner(g['owner'], grant, id, 'contribution'),
    ]);
    return {};
  }

  Future<Json> editItem(Json input) => contribute(input);

  Future<void> acceptContribution(Document proposal) async {
    final p = proposal.data;
    final changes = <Json>[];
    try {
      final payload = jsonDecode(p['payload']);
      if (p['action'] == 'create' || p['action'] == 'editProject') {
        final project = await db.require(
          '$home/projects/${identifier(p['project'])}',
        );
        final grant = (await db.require(_grant(p['grant']))).data;
        if (project.data['active'] != true ||
            grant['owner'] != uid ||
            grant['recipient'] != p['creator'] ||
            grant['status'] != 'accepted' ||
            grant['version'] != p['version'] ||
            grant['kind'] != 'project' ||
            (grant['objectId'] != p['project'] &&
                grant['objectId'] != project.data['category']) ||
            grant['rights'][p['action'] == 'create' ? 'create' : 'edit'] !=
                true) {
          reject();
        }
        if (grant['objectId'] != p['project'] &&
            (await db.require(
                  '$home/projects/${grant['objectId']}',
                )).data['active'] !=
                true) {
          reject();
        }
      }
      if (p['action'] == 'editProject') {
        // A contribution can change visible fields only, never ownership,
        // membership, ordering or lifecycle state.
        final id = identifier(p['project']);
        final old =
            (await db.require(row('projects', [id]))).data['data'] as Json;
        if (old['trashed_at'] != null || old['deleted_at'] != null) reject();
        final fields = payload as Json;
        final name = (fields['name'] as String?)?.trim();
        final color = fields['color_hex'] as String?;
        final description = (fields['description'] as String?)?.trim();
        if (name != null && (name.isEmpty || name.length > 200) ||
            color != null && !RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(color) ||
            description != null && description.length > 10000) {
          reject();
        }
        changes.add(
          _change('projects', {
            ...old,
            if (name != null) 'name': name,
            if (color != null) 'color_hex': color,
            if (description != null) 'description': description,
            'revision': (old['revision'] as int? ?? 0) + 1,
            'updated_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
          }, old),
        );
      } else if (p['action'] == 'edit' || p['action'] == 'remove') {
        final id = identifier(p['task']);
        await checkShareable(id);
        final remove = p['action'] == 'remove';
        final name = remove ? 'remove' : (payload['name'] as String).trim();
        if (name.isEmpty || name.length > 200) reject();
        final old =
            (await db.require(row('aufgaben', [id]))).data['data'] as Json;
        if (remove) {
          final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          changes.add(
            _change('aufgaben', {
              ...old,
              'trashed_at': now,
              'purge_at': now + 604800,
              'lifecycle_revision': old['lifecycle_revision'] + 1,
            }, old),
          );
        } else {
          changes.add(_change('aufgaben', {...old, 'name': name}, old));
          final versions = await db.query(
            '$home/rows',
            equal: {'data.task_id': id},
          );
          for (final v in versions.where(
            (d) =>
                d.data['table'] == 'task_definition_versions' &&
                d.data['data']['superseded_at'] == null,
          )) {
            final data = v.data['data'] as Json;
            if (data['name'] == old['name']) {
              changes.add(
                _change('task_definition_versions', {
                  ...data,
                  'name': name,
                }, data),
              );
            }
          }
        }
      } else {
        changes.addAll(
          _incomingRows(payload, p['project'], proposal.id, false),
        );
        await validateContribution?.call(p['project'], changes);
      }
    } on SparkException catch (e) {
      if (!{
        'permission-denied',
        'failed-precondition',
        'not-found',
        'invalid-argument',
      }.contains(e.code)) {
        rethrow;
      }
      changes.clear();
    } on FormatException {
      changes.clear();
    } on TypeError {
      changes.clear();
    } on StateError {
      changes.clear();
    }
    if (changes.isEmpty) {
      await db.commit([db.remove(proposal.path)]);
      return;
    }
    await submit(
      {
        'operation': _hash(['contribution', proposal.id]),
        'changes': changes,
      },
      source: p['creator'],
      extra: [db.remove(proposal.path, previous: proposal)],
    );
  }

  Future<Json> transfer(Json input) async {
    final action = input['action'];
    if (action == 'list') {
      return {
        'requests': [
          for (final doc in await db.query('sparkTransfers', participant: uid))
            {
              ...doc.data,
              'id': doc.id,
              if (doc.data['state'] == 'confirmed') 'state': 'complete',
            },
        ],
      };
    }
    final id = identifier(input['id']), path = 'sparkTransfers/$id';
    if (action == 'preview' || action == 'propose') {
      final target = identifier(input['targetOwner']),
          task = identifier(input['task']),
          project = identifier(input['project']);
      final head = await db.require(home);
      final destination = await db.require('spark/$target/projects/$project');
      final destinationGrant =
          target == uid
              ? null
              : (await active({'grantId': input['destinationGrant']})).data;
      if (destinationGrant != null &&
          (destinationGrant['owner'] != target ||
              (destinationGrant['objectId'] != project &&
                  destinationGrant['objectId'] !=
                      destination.data['category']) ||
              destinationGrant['kind'] != 'project' ||
              destinationGrant['rights']['create'] != true)) {
        reject('permission-denied');
      }
      final destinationVersion = destinationGrant?['version'];
      final move = input['mode'] == 'transfer';
      final history = input['history'] == true;
      final isBundle = input['kind'] == 'bundle';
      final sourceIds = <String>{};
      final payload = <Json>[], sources = <String>[];
      String? title;
      if (isBundle) {
        await checkShareable(task);
        final root =
            (await db.require(row('task_value_bundles', [task]))).data['data']
                as Json;
        if (root['is_active'] != 1 || root['trashed_at'] != null) reject();
        final versions = await db.query(
          '$home/rows',
          equal: {'data.bundle_id': task},
        );
        payload.add(
          _change('task_value_bundles', {...root, 'project_id': project}),
        );
        for (final v in versions.where(
          (d) => d.data['table'] == 'task_value_bundle_versions',
        )) {
          final data = v.data['data'] as Json;
          final current =
              data['valid_to'] == null && data['cancelled_at'] == null;
          if (current) title = data['name'];
          if (history || current) {
            sourceIds.add(identifier(data['first_task_id']));
            sourceIds.add(identifier(data['second_task_id']));
            payload.add(
              _change('task_value_bundle_versions', {
                ...data,
                'previous_version_id': null,
              }),
            );
          }
        }
        if (title == null || sourceIds.length != 2) reject();
      } else {
        sourceIds.add(task);
      }
      var entries = 0, oldEntries = 0;
      for (final source in sourceIds) {
        await checkShareable(source);
        final original = await db.require(row('aufgaben', [source]));
        final data = original.data['data'] as Json;
        if (data['is_active'] != 1 ||
            data['trashed_at'] != null ||
            await db.get('$home/retired/$source') != null) {
          reject();
        }
        if (isBundle) {
          sources.add(data['name']);
        } else {
          title = data['name'];
        }
        final rows = await db.query(
          '$home/rows',
          equal: {'data.task_id': source},
        );
        final events = await db.query(
          '$home/sparkEvents',
          equal: {'task': source},
        );
        if (move) {
          for (final key in ['first_task_id', 'second_task_id']) {
            final mentions = await db.query(
              '$home/rows',
              equal: {'data.$key': source},
            );
            if (mentions.any(
              (r) =>
                  r.data['data']['bundle_id'] != task &&
                  r.data['data']['cancelled_at'] == null &&
                  r.data['data']['valid_to'] == null,
            )) {
              reject();
            }
          }
        }
        final open =
            events.where((d) => d.data['data']['status'] == 'pending').length;
        entries += open;
        oldEntries += events.length - open;
        final notes =
            history
                ? await db.batch(events.map((e) => row('task_entries', [e.id])))
                : <String, Document>{};
        final versions =
            rows
                .where((r) => r.data['table'] == 'task_definition_versions')
                .map((r) => r.data['data'] as Json)
                .toList()
              ..sort(
                (a, b) => b['version_number'].compareTo(a['version_number']),
              );
        final current =
            versions
                .where(
                  (v) =>
                      v['superseded_at'] == null &&
                      v['valid_from'].compareTo(_day(DateTime.now())) <= 0,
                )
                .firstOrNull;
        payload.addAll([
          _change('aufgaben', {...data, 'project_id': project}),
          for (final v in versions)
            if (history || v == current)
              _change('task_definition_versions', {
                ...v,
                'project_id': project,
                'previous_version_id': null,
              }),
          for (final e in events)
            if (history || e.data['data']['status'] == 'pending') ...[
              _change('task_entries', {
                ...e.data['data'] as Json,
                if (history)
                  'note':
                      notes[row('task_entries', [e.id])]
                          ?.data['data']?['note'] ??
                      '',
              }),
              if (e.data['value'] != null)
                _change('task_entry_values', e.data['value']),
            ],
        ]);
      }
      final affected = {task, ...sourceIds}.toList();
      final linked =
          (await grants())
              .where(
                (d) =>
                    affected.contains(d.data['objectId']) &&
                    d.data['status'] == 'accepted',
              )
              .length;
      final fingerprint = _hash([
        head.version,
        destination.version,
        destinationVersion,
        task,
        project,
        target,
        history,
        move,
        linked,
      ]);
      final info = {
        'fingerprint': fingerprint,
        'title': title,
        'sources': sources,
        'affected': affected,
        'destinationIds': [for (final key in affected) _destinationId(id, key)],
        'projectTitle': destination.data['name'],
        'openEntries': entries,
        'oldEntries': oldEntries,
        'previousGrants': linked,
      };
      if (action == 'preview') return info;
      if (input['fingerprint'] != fingerprint) reject('aborted');
      if (utf8.encode(jsonEncode(payload)).length > 700000) {
        reject('resource-exhausted');
      }
      await db.commit([
        db.put(path, {
          ...info,
          'source': uid,
          'targetOwner': target,
          'parties': [uid, target],
          'project': project,
          'destinationGrant': input['destinationGrant'],
          'destinationVersion': destinationVersion,
          'mode': input['mode'],
          'history': history,
          'task': task,
          'state': 'pending',
          'payload': jsonEncode(payload),
          'sourceStamp': head.data['changed'],
        }, create: true),
      ]);
      return info;
    }
    final doc = await db.require(path);
    final t = doc.data;
    if (action == 'decline' || action == 'withdraw') {
      await db.commit([
        db.put(
          path,
          {'state': action == 'decline' ? 'declined' : 'withdrawn'},
          merge: true,
          previous: doc,
        ),
      ]);
      return {};
    }
    if (action != 'confirm' || t['targetOwner'] != uid) {
      reject('permission-denied');
    }
    if (t['state'] == 'confirmed') return {};
    if (t['source'] == uid &&
        (await db.require(home)).data['changed'] != t['sourceStamp']) {
      reject('aborted');
    }
    final changes = _unpackTransfer(jsonDecode(t['payload']), t['project'], id);
    await validateContribution?.call(t['project'], changes);
    final extra = [
      db.put(path, {'state': 'confirmed'}, merge: true, previous: doc),
    ];
    if (t['mode'] == 'transfer') {
      final owner = t['source'];
      if (owner != uid) {
        extra.add(
          db.put('spark/$owner', {'transfer': id}, stamps: ['changed']),
        );
      }
      for (final item in t['affected']) {
        extra.add(
          db.put(
            'spark/$owner/retired/${identifier(item)}',
            {'transfer': id},
            create: true,
            stamps: ['changed'],
          ),
        );
      }
    }
    await submit(
      {
        'changes': changes,
        'operation': _hash(['transfer', id]),
      },
      source: t['source'],
      extra: extra,
    );
    return {};
  }

  Future<Json> lifecycle(Json input) async {
    final shares = await grants();
    final projects = await db.query('$home/projects');
    if (input['action'] == 'preview') {
      return {
        'projects': projects.length,
        'outgoing': shares.where((d) => d.data['owner'] == uid).length,
        'incoming': shares.where((d) => d.data['recipient'] == uid).length,
      };
    }
    if (input['confirmed'] != true || input['action'] != 'delete') reject();
    final profile = await db.get('sparkProfiles/$uid');
    final changes = <Json>[];
    for (final d in shares) {
      if (d.data['owner'] == uid) {
        changes.add(db.remove(d.path));
      } else if (d.data['status'] == 'accepted' ||
          d.data['status'] == 'pending' && !_expired(d.data)) {
        await changeGrant({
          'action': d.data['status'] == 'accepted' ? 'leave' : 'decline',
          'grantId': d.id,
          'grantVersion': d.data['version'],
        });
      }
    }
    for (final d in projects) {
      for (final m in await db.query('${d.path}/members')) {
        changes.add(db.remove(m.path));
      }
      for (final child in await db.query('${d.path}/children')) {
        changes.add(db.remove(child.path));
      }
      changes.add(db.remove(d.path));
    }
    for (final collection in [
      'rows',
      'receipts',
      'chunks',
      'imports',
      'links',
      'sources',
      'archives',
      'items',
      'notes',
      'proofs',
      'sparkEvents',
      'contributions',
      'retired',
      'slots',
    ]) {
      for (final doc in await db.query('$home/$collection')) {
        if (collection == 'items' && doc.data['kind'] == 'bundle') {
          for (final v in await db.query('$home/bundles/${doc.id}/versions')) {
            changes.add(db.remove(v.path));
          }
        }
        changes.add(db.remove(doc.path));
      }
    }
    for (var i = 0; i < changes.length; i += 300) {
      await db.commit(changes.skip(i).take(300).toList());
    }
    final pairs = await db.query('sparkPairs', participant: uid);
    final transfers = await db.query('sparkTransfers', participant: uid);
    await db.commit([
      for (final t in transfers) db.remove(t.path),
      for (final p in pairs)
        if (p.data['state'] != 'blocked' || p.data['by'] == uid)
          db.remove(p.path),
      if (profile != null) ...[
        if (profile.data['avatarVersion'] != null)
          db.remove('sparkImages/${profile.data['handle']}'),
        db.remove('sparkNames/${profile.data['handle']}'),
        db.remove(profile.path),
      ],
      db.remove(home),
    ]);
    return {'deleted': true};
  }
}

// Never apply a collaborator's primary keys, private project links or arbitrary
// table operations. Re-key the task graph inside the owner's namespace.
List<Json> _incomingRows(List raw, String project, String seed, bool history) {
  final rows = raw.map((r) => _data(r)).toList();
  final task = rows.lastWhere((r) => r['table'] == 'aufgaben')['after'] as Json;
  final original = identifier(task['id']);
  String remap(String id) => _destinationId(seed, id);
  final id = remap(original);
  final changes = <Json>[
    _change('aufgaben', {
      ...task,
      'id': id,
      'project_id': project,
      'is_private': 0,
      'trashed_at': null,
      'purge_at': null,
    }),
  ];
  final versions = <String>{};
  final entries = <String, String>{};
  for (final c in rows.where((r) => r['table'] == 'task_definition_versions')) {
    final data = c['after'] as Json;
    if (data['task_id'] != original) reject();
    final key = identifier(data['id']);
    versions.add(key);
    changes.add(
      _change(c['table'], {
        ...data,
        'id': remap(key),
        'task_id': id,
        'project_id': project,
        'previous_version_id': null,
      }),
    );
  }
  for (final c in rows.where((r) => r['table'] == 'task_entries')) {
    final data = c['after'] as Json;
    if (data['task_id'] != original ||
        !history && data['status'] != 'pending') {
      reject();
    }
    final version = data['task_definition_version_id'];
    final entry = _idFor('occurrence', id, data['scheduled_date']);
    entries[data['id']] = entry;
    changes.add(
      _change(c['table'], {
        ...data,
        'id': entry,
        'task_id': id,
        'task_definition_version_id':
            versions.contains(version) ? remap(version) : null,
      }),
    );
  }
  if (history) {
    for (final c in rows.where((r) => r['table'] == 'task_entry_values')) {
      final data = c['after'] as Json;
      final entry = entries[data['entry_id']] ?? reject();
      changes.add(
        _change(c['table'], {
          ...data,
          'id': _idFor('value', entry),
          'entry_id': entry,
        }),
      );
    }
  }
  return changes;
}

List<Json> _unpackTransfer(List raw, String project, String id) {
  final rows = raw.map((r) => _data(r)).toList();
  final changes = <Json>[];
  final mapping = <String, String>{};
  for (final task in rows.where((r) => r['table'] == 'aufgaben')) {
    final source = identifier(task['after']['id']);
    final events =
        rows
            .where(
              (r) =>
                  r['table'] == 'task_entries' &&
                  r['after']['task_id'] == source,
            )
            .map((r) => r['after']['id'])
            .toSet();
    final graph = _incomingRows(
      [
        task,
        for (final r in rows)
          if (r['after']['task_id'] == source ||
              events.contains(r['after']['entry_id']))
            r,
      ],
      project,
      id,
      true,
    );
    mapping[source] = graph.first['after']['id'];
    changes.addAll(graph);
  }
  if (mapping.isEmpty || mapping.length > 2) reject();
  String mapped(String key) => _destinationId(id, key);
  for (final r in rows) {
    final d = r['after'] as Json;
    if (r['table'] == 'task_value_bundles') {
      changes.add(
        _change(r['table'], {
          ...d,
          'id': mapped(d['id']),
          'project_id': project,
          'is_private': 0,
        }),
      );
    }
    if (r['table'] == 'task_value_bundle_versions') {
      changes.add(
        _change(r['table'], {
          ...d,
          'id': mapped(d['id']),
          'bundle_id': mapped(d['bundle_id']),
          'previous_version_id': null,
          for (final field in ['first_task_id', 'second_task_id'])
            field: mapping[d[field]] ?? reject(),
        }),
      );
    }
  }
  return changes;
}

String _destinationId(String seed, String key) =>
    _uuid.v5('61ca2c0c-6894-572e-a589-881d4606177d', jsonEncode([seed, key]));
