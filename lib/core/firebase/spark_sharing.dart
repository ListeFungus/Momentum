part of 'spark.dart';

String _grant(dynamic id) {
  if (id is! String || !RegExp(r'^[A-Za-z0-9_~-]{1,660}$').hasMatch(id)) {
    reject('invalid-argument');
  }
  return 'sparkGrants/$id';
}

Json _grantView(Document d, String uid) {
  final g = d.data;
  return {
    for (final k in [
      'owner',
      'recipient',
      'kind',
      'objectId',
      'rights',
      'history',
      'version',
      'title',
      'senderName',
      'sourceTitles',
    ])
      k: g[k],
    'invitationId': d.id,
    'grantId': d.id,
    'incoming': g['recipient'] == uid,
    'status': _expired(g) ? 'expired' : g['status'],
  };
}

String? _ownerRestriction(Json item, String day) {
  if ((item['blockedDays'] as List?)?.contains(day) == true) {
    return 'Wartet auf eine Voraussetzung';
  }
  if (item['hasSteps'] == true) return 'Checkliste beim Eigentümer bearbeiten';
  if (item['task']?['recurrence'] == 'choose_next') {
    return 'Folgetermin beim Eigentümer wählen';
  }
  return null;
}

extension SparkSharing on Spark {
  Future<Json> sharing(Json input) async {
    final action = input['action'];
    switch (action) {
      case 'projectContributions':
        return projectContributions(input);
      case 'listInvitations':
      case 'listGrants':
        return {
          'results': [
            for (final d in await grants())
              if (action == 'listInvitations' || d.data['status'] == 'accepted')
                {
                  ..._grantView(d, uid),
                  if (d.data['owner'] == uid) ...{
                    'recipientName': d.data['recipientName'],
                    'sources': d.data['sources'],
                  } else
                    'senderHandle': d.data['senderHandle'],
                },
          ],
        };
      case 'invite':
        return invite(input);
      case 'readProject':
        return project(input);
      case 'day':
      case 'readTask':
        return feed(input);
      case 'readBundle':
        return bundle(input);
      case 'recordCheckbox':
      case 'recordBoolean':
      case 'recordValue':
        return db.retry(() => record(input));
      case 'createProjectContent':
        return contribute(input);
      case 'editProject':
      case 'remove':
      case 'edit':
        return editItem(input);
      default:
        return changeGrant(input);
    }
  }

  Future<void> checkShareable(String id) async {
    final link = await db.require('$home/links/$id');
    final parent = link.data['project'];
    if (link.data['active'] != true ||
        (parent != null &&
            (await db.require('$home/projects/$parent')).data['private'] ==
                true)) {
      reject('permission-denied');
    }
  }

  Future<Json> invite(Json input) async {
    final recipient = identifier(input['recipient']),
        kind = identifier(input['kind']),
        id = identifier(input['objectId']);
    final path = _grant(_grantId(uid, recipient, kind, id));
    final previous = await db.get(path);
    if (previous?.data['offer'] == input['invitationId']) {
      return {'invitation': _grantView(previous!, uid)};
    }
    // The person picker offers new invitations only. A second device may
    // have invited this recipient since that list was loaded.
    if (input['newOnly'] == true &&
        previous != null &&
        (previous.data['status'] == 'accepted' ||
            previous.data['status'] == 'pending' && !_expired(previous.data))) {
      reject('already-exists');
    }
    final profile = await db.require('sparkProfiles/$uid');
    final sources = <String>[], titles = <String>[];
    final writes = <Json>[];
    String title;
    if (kind != 'project') await checkShareable(id);
    if (kind == 'project') {
      final p = await db.require('$home/projects/$id');
      if (p.data['active'] != true) reject();
      title = p.data['name'];
    } else if (kind == 'bundle') {
      final version =
          await bundleVersion(uid, id, _day(DateTime.now())) ?? reject();
      title = version['name'];
      if (input['includeSources'] == true) {
        for (final key in ['first_task_id', 'second_task_id']) {
          final task = identifier(version[key]);
          await checkShareable(task);
          final item = await db.require('$home/items/$task');
          sources.add(task);
          titles.add(item.data['task']['name']);
          writes.add(
            db.put('$home/sources/$recipient~$task', {
              'grant': path.split('/').last,
            }),
          );
        }
      }
    } else {
      title = (await db.require('$home/items/$id')).data['task']['name'];
    }
    final data = {
      'parties': [uid, recipient],
      'owner': uid,
      'recipient': recipient,
      'kind': kind,
      'objectId': id,
      'title': title,
      'senderName': profile.data['name'],
      'senderHandle': profile.data['handle'],
      'sources': sources,
      'sourceTitles': titles,
      'history': input['history'],
      'rights': input['rights'],
      'status': 'pending',
      'version': (previous?.data['version'] ?? 0) + 1,
      'offer': identifier(input['invitationId']),
    };
    await db.commit([
      ...writes,
      db.put(
        path,
        data,
        previous: previous,
        create: true,
        stamps: ['sent', 'changed'],
      ),
    ]);
    return {'invitation': input['invitationId']};
  }

  Future<Json> changeGrant(Json input) async {
    final doc = await db.require(
      _grant(input['invitationId'] ?? input['grantId']),
    );
    final g = doc.data, action = input['action'];
    final status = switch (action) {
      'accept' || 'access' => 'accepted',
      'withdraw' => 'withdrawn',
      'decline' => 'declined',
      'leave' || 'revoke' => 'ended',
      _ => reject('invalid-argument'),
    };
    final version = input['offerVersion'] ?? input['grantVersion'];
    if (g['version'] != version) {
      if (g['status'] == status &&
          g['version'] == version + 1 &&
          action != 'access') {
        return {};
      }
      reject();
    }
    await db.commit([
      db.put(
        doc.path,
        {
          'status': status,
          'version': version + 1,
          if (action == 'accept')
            'recipientName':
                (await db.require('sparkProfiles/$uid')).data['name'],
          if (action == 'access') ...{
            'history': input['history'],
            'rights': input['rights'],
          },
        },
        merge: true,
        previous: doc,
        stamps: ['changed', if (action == 'accept') 'accepted'],
      ),
    ]);
    return {};
  }

  Future<Document> active(Json input) async {
    final grant = await db.require(_grant(input['grantId']));
    final g = grant.data;
    if (g['recipient'] != uid ||
        g['status'] != 'accepted' ||
        input['grantVersion'] != null &&
            g['version'] != input['grantVersion']) {
      reject('permission-denied');
    }
    return grant;
  }

  Future<Json> project(Json input) async {
    final grant = await active(input);
    final g = grant.data;
    final owner = g['owner'],
        id = identifier(input['projectId'] ?? g['objectId']);
    final path = 'spark/$owner/projects/$id';
    final project = await db.require(path);
    if (g['kind'] != 'project' ||
        (g['objectId'] != id && project.data['category'] != g['objectId'])) {
      reject('permission-denied');
    }
    String? readings;
    if (g['history'] == true && project.data['goalHistory'] != null) {
      try {
        final history = await db.get('spark/$owner/archives/goals_$id');
        if (history?.data['digest'] == project.data['goalHistory']) {
          readings = history?.data['readings'] as String?;
        }
      } on SparkException catch (e) {
        // A downgraded grant or an older ruleset may deny just the history.
        if (e.code != 'permission-denied') rethrow;
      }
    }
    final members = await db.query('$path/members');
    // Each item's rules also read its grant, project, link and retirement
    // state. Bound each multi-read so a large project can still be opened.
    final items = <String, Document>{};
    for (var i = 0; i < members.length; i += 2) {
      final paths = members
          .skip(i)
          .take(2)
          .map((d) => 'spark/$owner/items/${d.id}');
      items.addAll(await db.batch(paths));
    }
    final tasks = <Json>[];
    for (final d in items.values) {
      final task = d.data['task'];
      final bundle = d.data['kind'] == 'bundle';
      final name =
          bundle
              ? ((await bundleVersion(
                owner,
                d.id,
                _day(DateTime.now()),
              ))?['name'])
              : task['name'];
      if (name != null) {
        tasks.add({
          'id': d.id,
          'type': bundle ? 'bundle' : task['task_type'],
          'name': name,
        });
      }
    }
    return {
      'name': project.data['name'],
      'isCategory': project.data['isCategory'] ?? project.data['goals'] == null,
      if (project.data['goals'] != null) 'goals': project.data['goals'],
      if (readings != null) 'goalReadings': readings,
      if (g['history'] == true && project.data['goalHistoryTooLarge'] == true)
        'goalHistoryTooLarge': true,
      'tasks': tasks,
      'canCreate': g['rights']['create'],
      'grantVersion': g['version'],
    };
  }

  Future<Json> feed(Json input) async {
    final day = input['day'] as String;
    final single = input['action'] == 'readTask';
    final all =
        (await grants()).where((d) => d.data['status'] == 'accepted').toList();
    final paths = <(String, String), List<Document>>{};
    final projects = <String, Json>{};
    final joined = <String, DateTime>{};
    final people = <String, String>{};
    final avatars = <String, String>{};
    for (final grant in all) {
      final g = grant.data;
      final String owner = g['owner'], id = g['objectId'];
      if (single && input['owner'] != owner) continue;
      final String other = owner == uid ? g['recipient'] : owner;
      if (!people.containsKey(other)) {
        people[other] =
            (owner == uid ? g['recipientName'] : g['senderName']) ?? 'Mitglied';
        if (!single) {
          try {
            // Recipient profiles are readable only for eligible connections.
            final profile =
                owner == uid
                    ? (await db.get('sparkProfiles/$other'))?.data
                    : g['senderHandle'] == null
                    ? null
                    : (await this.people({
                      'action': 'find',
                      'handle': g['senderHandle'],
                    }))['profile'];
            if (profile?['uid'] == other) {
              people[other] = profile['name'];
              if (profile['avatarVersion'] != null) {
                final image = await this.people({
                  'action': 'getAvatar',
                  'target': other,
                  'handle': profile['handle'],
                  'version': profile['avatarVersion'],
                });
                if (image['png'] case final String png) avatars[other] = png;
              }
            }
          } on SparkException catch (e) {
            if (!{'not-found', 'permission-denied'}.contains(e.code)) rethrow;
          } on FormatException {
            // Invalid images fall back to initials.
          }
        }
      }
      if (owner == uid) continue;
      void add(String task) {
        if (!single || task == input['taskId']) {
          (paths[(owner, task)] ??= []).add(grant);
        }
      }

      if (g['kind'] == 'project') {
        Future<void> include(Document project, {DateTime? inherited}) async {
          if (project.data['active'] != true) return;
          final key = '$owner/${project.id}';
          // A child retains its real identity. Recordings must be proved with
          // the actual category grant, even when the child is also shared.
          final candidate =
              inherited == null
                  ? grant
                  : Document(grant.path, {
                    ...g,
                    'objectId': project.id,
                    'inheritedFrom': id,
                  }, grant.version);
          if (inherited == null || !projects.containsKey(key)) {
            projects[key] = {
              ..._grantView(candidate, uid),
              'title': project.data['name'],
              'person': people[owner],
              'color': project.data['color'],
              'description': project.data['description'],
              'archived': project.data['archived'] == true,
              'goalClosed': project.data['goalClosed'] == true,
              'goalAborted': project.data['goalAborted'] == true,
              'isCategory':
                  project.data['isCategory'] ?? project.data['goals'] == null,
              if (inherited != null) 'categoryId': id,
              if (inherited == null && projects[key]?['categoryId'] != null)
                'categoryId': projects[key]!['categoryId'],
            };
          } else {
            projects[key]!['categoryId'] = id;
          }
          for (final member in await db.query('${project.path}/members')) {
            if (single && member.id != input['taskId']) continue;
            final attached = member.data['joined'] as DateTime? ?? _past;
            joined['${grant.id}/${member.id}'] =
                inherited != null && inherited.isAfter(attached)
                    ? inherited
                    : attached;
            (paths[(owner, member.id)] ??= []).add(candidate);
          }
        }

        try {
          final project = await db.require('spark/$owner/projects/$id');
          await include(project);
          if (project.data['isCategory'] != false) {
            for (final child in await db.query('${project.path}/children')) {
              final item = await db.get('spark/$owner/projects/${child.id}');
              if (item != null && item.data['category'] == id) {
                await include(
                  item,
                  inherited: child.data['joined'] as DateTime? ?? _open,
                );
              }
            }
          }
        } on SparkException catch (e) {
          if (!{'not-found', 'permission-denied'}.contains(e.code)) rethrow;
        }
      } else {
        add(id);
        for (final source in g['sources']) {
          add(source);
        }
      }
    }
    final results = <Json>[];
    Json? detail;
    for (final item in paths.entries) {
      final (owner, id) = item.key;
      final candidates = item.value;
      try {
        final doc = await db.require('spark/$owner/items/$id');
        final task = doc.data['task'] as Json;
        final projectPath =
            candidates.where((p) => p.data['kind'] == 'project').firstOrNull;
        final projectView = projects['$owner/${projectPath?.data['objectId']}'];
        final projectData = {
          'project': projectPath?.data['objectId'],
          'projectName': projectView?['title'],
          'projectColor': projectView?['color'],
          'isCategory': projectView?['isCategory'] == true,
        };
        if (doc.data['kind'] == 'bundle') {
          final version = await bundleVersion(owner, id, day);
          if (version != null) {
            results.add({
              'kind': 'bundle',
              'owner': owner,
              'person': people[owner],
              'bundleId': id,
              'title': version['name'],
              'entry': id,
              'day': day,
              'grantId': candidates.first.id,
              ...projectData,
            });
          }
          continue;
        }
        DateTime bound(Document d) {
          if (d.data['history'] == true) return _past;
          final accepted = d.data['accepted'] as DateTime;
          final added = joined['${d.id}/$id'];
          return added != null && added.isAfter(accepted) ? added : accepted;
        }

        final earliest = candidates
            .map(bound)
            .reduce((a, b) => a.isBefore(b) ? a : b);
        final history =
            !single &&
                    task['recurrence'] != null &&
                    task['recurrence'] != 'none'
                ? <String, String>{}
                : null;
        final historyInputs = <String, Json>{};
        final records = await visibleEvents(
          owner,
          id,
          day,
          earliest,
          history: history,
          historyInputs: historyInputs,
        );
        if (task['value_commitment'] == 'pure_tracking' &&
            task['start_date'].compareTo(day) <= 0 &&
            records.every((e) => e['data']['scheduled_date'] != day) &&
            !DateTime.parse(day).isBefore(
              DateTime(
                earliest.toLocal().year,
                earliest.toLocal().month,
                earliest.toLocal().day,
              ),
            )) {
          records.add({
            'data': _voluntary(id, day),
            'virtual': true,
            'closed': _open,
          });
        }
        final details = <Json>[];
        for (final event in records) {
          final record = event['data'] as Json;
          final closed = event['closed'] as DateTime;
          final permitted =
              candidates
                  .where(
                    (p) =>
                        p.data['history'] == true || closed.isAfter(bound(p)),
                  )
                  .toList();
          if (permitted.isEmpty) continue;
          final restriction = _ownerRestriction(
            doc.data,
            record['scheduled_date'],
          );
          final recording =
              restriction != null
                  ? null
                  : permitted
                      .where((p) => p.data['rights']['record'] == true)
                      .firstOrNull;
          final correction =
              restriction != null
                  ? null
                  : permitted
                      .where((p) => p.data['rights']['correct'] == true)
                      .firstOrNull;
          final access = {
            if (restriction != null) 'ownerOnly': restriction,
            if ((doc.data['excludedDays'] as List?)?.contains(
                  record['scheduled_date'],
                ) ==
                true)
              'isExcused': true,
            'recordingPath': recording?.id,
            'recordingVersion': recording?.data['version'],
            'correctionPath': correction?.id,
            'correctionVersion': correction?.data['version'],
          };
          final actor = event['actor'];
          final label =
              actor == null
                  ? null
                  : actor == uid
                  ? 'Du'
                  : actor == owner
                  ? people[owner]
                  : 'Mitglied';
          if (single) {
            if (permitted.any((p) => p.data['history'] == true) &&
                event['virtual'] != true) {
              record['note'] =
                  (await db.get(
                    'spark/$owner/notes/${record['id']}',
                  ))?.data['note'] ??
                  '';
            }
            details.add({
              'record': record,
              'virtual': event['virtual'] == true,
              'value': event['value'],
              'canRecord': recording != null,
              'canCorrect': correction != null,
              ...access,
              'completionLabel': label,
              'both': event['second'] != null,
              'alternatives': event['alternatives'] ?? [],
              if (event['corrected'] != null)
                'correctionLabel':
                    event['corrected'] == uid ? 'Du' : people[owner],
            });
          } else {
            results.add({
              'owner': owner,
              'person': people[owner],
              'title': task['name'],
              'taskId': id,
              'taskType': task['task_type'],
              'mode': task['erfassungsmodus'],
              'answer': record['checkbox_value'],
              'successValue': task['success_value'],
              if (permitted
                      .where((p) => p.data['rights']['edit'] == true)
                      .firstOrNull
                  case final edit?) ...{
                'canEdit': true,
                'editPath': edit.id,
                'editVersion': edit.data['version'],
              },
              'task': task,
              'record': record,
              if (history != null) 'historyStatuses': history,
              if (historyInputs.isNotEmpty) 'historyInputs': historyInputs,
              if (task['erfassungsmodus'] == 'value') ...{
                'value': event['value'],
                'virtual': event['virtual'] == true,
              },
              'grantId': permitted.first.id,
              'entry': record['id'],
              'revision': record['revision'],
              'day': record['scheduled_date'],
              'status': record['status'],
              'captured':
                  record['status'] == 'recorded' ||
                  record['checkbox_value'] != null,
              'completionLabel': label,
              'both': event['second'] != null,
              if (permitted.any((path) => path.data['kind'] == 'project'))
                ...projectData,
              ...access,
            });
          }
        }
        final edit =
            candidates
                .where((p) => p.data['rights']['edit'] == true)
                .firstOrNull;
        final remove =
            candidates
                .where(
                  (p) =>
                      p.data['kind'] == 'project' &&
                      p.data['rights']['removeOwn'] == true &&
                      doc.data['creator'] == uid,
                )
                .firstOrNull;
        detail = {
          'task': task,
          'entries': details,
          'removePath': remove?.id,
          'removeVersion': remove?.data['version'],
          'editPath': edit?.id,
          'editVersion': edit?.data['version'],
        };
      } on SparkException catch (e) {
        if (single || !{'not-found', 'permission-denied'}.contains(e.code)) {
          rethrow;
        }
      }
    }
    if (single) return detail ?? reject('permission-denied');
    results.sort((a, b) => a['day'].compareTo(b['day']));
    final outgoing = all.where((g) => g.data['owner'] == uid).toList();
    for (final grant in outgoing.toList()) {
      if (grant.data['kind'] != 'project') continue;
      final id = grant.data['objectId'];
      try {
        for (final child in await db.query('$home/projects/$id/children')) {
          outgoing.add(
            Document(grant.path, {
              ...grant.data,
              'objectId': child.id,
            }, grant.version),
          );
        }
      } on SparkException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }
    }
    final ownEvents =
        outgoing.isEmpty
            ? <Document>[]
            : await db.query(
              '$home/sparkEvents',
              equal: {'data.scheduled_date': day},
            );
    return {
      'results': results,
      'projects': projects.values.toList(),
      'avatars': avatars,
      'outgoing': [
        for (final g in outgoing)
          {
            ..._grantView(g, uid),
            'person': people[g.data['recipient']],
            'both': [
              for (final e in ownEvents)
                if (e.data['second'] != null) e.id,
            ],
            'completed': [
              for (final e in ownEvents)
                if (e.data['actor'] == g.data['recipient']) e.id,
            ],
          },
      ],
    };
  }

  Future<List<Json>> visibleEvents(
    String owner,
    String id,
    String day,
    DateTime bound, {
    Map<String, String>? history,
    Map<String, Json>? historyInputs,
  }) async {
    final path = 'spark/$owner/sparkEvents';
    // Query only the seven calendar days, with exactly the same access
    // boundary as the selected day. Never infer a missed day from a gap.
    final selected = DateTime.parse(day);
    final days = [
      for (var i = 0; i < 7; i++)
        _day(DateTime.utc(selected.year, selected.month, selected.day - i)),
    ];
    final records = await Future.wait([
      db.query(
        path,
        equal: {'task': id, if (history == null) 'data.scheduled_date': day},
        oneOf: history == null ? const {} : {'data.scheduled_date': days},
        // Bind the field even for history grants so the rules can evaluate
        // closure time on a query. Include the legacy epoch sentinel.
        after: {'closed': bound == _past ? DateTime.utc(1969) : bound},
      ),
      db.query(path, equal: {'task': id, 'closed': _open}),
    ]);
    final selectedEvents = <Json>[];
    for (final doc in records.first) {
      final record = doc.data['data'] as Json;
      if (history != null &&
          (bound == _past || (doc.data['closed'] as DateTime).isAfter(bound))) {
        history[record['scheduled_date']] = record['status'];
        // Same authorized events and date range as the markers. No notes or
        // measured values are needed to distinguish manual answers.
        if (record['resolution_origin'] != null) {
          historyInputs?[record['scheduled_date']] = {
            'origin': record['resolution_origin'],
            'negative': record['checkbox_value'] == 0,
          };
        }
      }
      if (record['scheduled_date'] == day) selectedEvents.add(doc.data);
    }
    return [
      ...selectedEvents,
      for (final doc in records.last)
        if (doc.data['data']['scheduled_date'].compareTo(day) < 0) doc.data,
    ];
  }

  Future<Json> record(Json input) async {
    final grant = await active(input);
    final g = grant.data;
    final owner = identifier(g['owner']),
        task = identifier(input['taskId']),
        id = identifier(input['entryId']);
    final operation = identifier(input['operation']);
    final receipt = '$home/receipts/$operation';
    if (await db.get(receipt) != null) return {};
    final path = 'spark/$owner/sparkEvents/$id';
    final sharedItem = (await db.require('spark/$owner/items/$task')).data;
    final item = sharedItem['task'] as Json;
    Document? previous;
    if (input['virtual'] == true) {
      final existing = await visibleEvents(
        owner,
        task,
        input['scheduledDay'],
        g['history'] == true ? _past : g['accepted'],
      );
      if (existing.any((e) => e['data']['id'] == id)) {
        previous = await db.require(path);
      }
    } else {
      previous = await db.require(path);
    }
    final old = previous?.data;
    final data =
        old?['data'] as Json? ?? _voluntary(task, input['scheduledDay']);
    if (_ownerRestriction(sharedItem, data['scheduled_date']) != null) {
      reject('permission-denied');
    }
    if (data['id'] != id ||
        data['task_id'] != task ||
        owner != input['owner']) {
      reject();
    }
    final value = input['action'] == 'recordValue',
        check = input['action'] == 'recordCheckbox';
    final answer =
        check ? (input['completed'] == true ? true : null) : input['answer'];
    final answered = value || answer != null;
    if (check &&
        answered &&
        data['status'] == 'success' &&
        data['checkbox_value'] == 1) {
      if (old?['actor'] == owner &&
          old?['second'] == null &&
          old?['base'] == input['baseRevision'] &&
          input['baseRevision'] is int &&
          data['performed_on'] == input['performedOn']) {
        await db.commit([
          db.put(
            path,
            {'second': operation, 'editor': uid},
            previous: previous,
            merge: true,
            stamps: ['changed'],
          ),
          proof(owner, id, grant),
          touch(grant),
          notifyOwner(owner, grant, id, 'event'),
          db.put(receipt, {'done': true}, create: true),
        ]);
      }
      return {};
    }
    final correction = data['status'] != 'pending';
    final parallel = value && old?['base'] == input['baseRevision'];
    if (data['revision'] != input['baseRevision'] && !parallel) reject();
    if (g['rights']['record'] != true ||
        correction && g['rights']['correct'] != true) {
      reject('permission-denied');
    }
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Json? measured;
    if (value) {
      final raw = input['value'];
      final n = raw['numberValue'];
      const factors = {'l': 1000, 'km': 1000, 'cm': 0.01, 'h': 3600, 'min': 60};
      measured = {
        'id': old?['value']?['id'] ?? 'shared-$id',
        'entry_id': id,
        'value_type': item['value_type'],
        'number_value': n,
        'normalized_number_value':
            n == null ? null : n * (factors[item['value_unit_key']] ?? 1),
        'unit_key': item['value_unit_key'],
        'unit_label': item['value_unit_label'],
        'duration_seconds': raw['durationSeconds'],
        'time_minutes': raw['timeMinutes'],
        'day_offset': raw['dayOffset'],
        'created_at': old?['value']?['created_at'] ?? now,
        'updated_at': now,
      };
    }
    final success = check || answer == (item['success_value'] == 1);
    final updated = {
      ...data,
      'revision': data['revision'] + 1,
      'updated_at': now,
      'status':
          !answered
              ? 'pending'
              : value
              ? 'recorded'
              : success
              ? 'success'
              : 'failure',
      'checkbox_value':
          answer == null
              ? null
              : answer
              ? 1
              : 0,
      'number_value': measured?['number_value'],
      'performed_on': answered ? input['performedOn'] : null,
      'performed_on_source': answered ? 'user' : null,
      for (final key in ['responded_at', 'finalized_at', 'effective_at'])
        key: answered ? now : null,
      'resolution_origin': answered ? 'manual' : null,
      'applied_missed_policy': null,
      'applied_missed_consequence': null,
    };
    final first = answered && (old == null || old['closed'] == _open);
    final next = {
      'data': updated,
      'task': task,
      'editor': uid,
      'actor':
          !answered
              ? null
              : data['resolution_origin'] == 'automatic'
              ? uid
              : (old?['actor'] ?? uid),
      if (answered &&
          correction &&
          (data['resolution_origin'] == 'automatic' || _attributable(old)))
        'actorKnown': true,
      'second': null,
      'corrected':
          !answered
              ? null
              : correction
              ? uid
              : old?['corrected'],
      'value': measured,
      'operation': operation,
      'base': input['baseRevision'],
      'alternatives': [
        if (parallel) ...[
          ...?old?['alternatives'],
          {
            'id': old?['operation'],
            'value': old?['value'],
            'performedOn': data['performed_on'],
          },
        ],
      ],
      if (!first) 'closed': answered ? (old?['closed'] ?? _open) : _open,
    };
    await db.commit([
      db.put(
        path,
        next,
        previous: previous,
        create: true,
        stamps: ['changed', if (first) 'closed'],
      ),
      if (previous == null)
        db.put('spark/$owner/slots/$task~${data['scheduled_date']}', {
          'id': id,
        }, create: true),
      proof(owner, id, grant),
      touch(grant),
      notifyOwner(owner, grant, id, 'event'),
      db.put(receipt, {'done': true}, create: true),
    ]);
    return {};
  }

  Json proof(String owner, String id, Document grant) => db.put(
    'spark/$owner/proofs/$id',
    {'grant': grant.id, 'version': grant.data['version'], 'editor': uid},
    stamps: ['changed'],
  );
  Json notifyOwner(String owner, Document grant, String id, String kind) =>
      db.put(
        'spark/$owner',
        {'grant': grant.id, 'id': id, 'kind': kind},
        stamps: ['changed'],
      );

  Future<Json?> bundleVersion(String owner, String id, String day) async {
    final versions = await db.query(
      'spark/$owner/bundles/$id/versions',
      equal: {'valid_to': null, 'cancelled_at': null},
    );
    return versions
        .map((d) => d.data)
        .where(
          (v) =>
              v['cancelled_at'] == null &&
              v['valid_from'].compareTo(day) <= 0 &&
              (v['valid_to'] == null || v['valid_to'].compareTo(day) >= 0),
        )
        .firstOrNull;
  }

  Future<Json> bundle(Json input) async {
    final grant = await active(input);
    final owner = grant.data['owner'] as String, day = input['day'] as String;
    final version = await bundleVersion(
      owner,
      identifier(input['bundleId']),
      day,
    );
    if (version == null) return {'status': 'empty'};
    final result = <String, dynamic>{'version': version, 'status': 'available'};
    for (final role in ['first', 'second']) {
      final date = _day(
        DateTime.parse(
          '${day}T00:00:00Z',
        ).add(Duration(days: version['${role}_task_day_offset'])),
      );
      final id = version['${role}_task_id'];
      try {
        final info = await feed({
          'action': 'readTask',
          'owner': owner,
          'taskId': id,
          'day': date,
        });
        final entry =
            (info['entries'] as List)
                .where(
                  (e) =>
                      e['record']['scheduled_date'] == date &&
                      e['value'] != null,
                )
                .firstOrNull;
        if (entry == null) return {'status': 'missingAccess'};
        result[role] = {
          'task': info['task'],
          'entry': entry['record'],
          'value': entry['value'],
        };
      } on SparkException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        return {'status': 'missingAccess'};
      }
    }
    return result;
  }
}
