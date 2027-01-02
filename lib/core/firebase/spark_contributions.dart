part of 'spark.dart';

// Older clients sometimes set an actor even for automatic expiry. A later
// correction to that event is ambiguous unless we witnessed its origin.
bool _attributable(Json? event) =>
    event == null ||
    event['actorKnown'] == true ||
    event['corrected'] == null ||
    event['corrected'] == event['actor'];

/// Aggregate only the project memberships and event ranges this account can read.
/// Grants to a single task never reveal the name or totals of its project.
extension SparkContributions on Spark {
  Future<Json> projectContributions(Json input) async {
    final from = DateTime.parse("${input['from']}T00:00:00Z");
    final through = DateTime.parse("${input['through']}T00:00:00Z");
    if (from.isAfter(through)) reject('invalid-argument');
    final names = <String, String>{'self': 'Du'};
    final mine = <String, String?>{};
    final received = <String, Json>{};
    var unnamed = 0;
    final paths = <(String, String), DateTime>{};
    final requestedOwner = input['owner'];
    final projectId = input['projectId'];
    var partial = false;
    var selected = false;
    final active =
        (await grants()).where((g) => g.data['status'] == 'accepted').toList();
    String? member(Json event) {
      final actor = event['actor'];
      if (actor == null || event['data']?['resolution_origin'] != 'manual') {
        return null;
      }
      // Legacy automatic outcomes could carry the owner's uid. With
      // conflicting attribution there is no reliable manual actor.
      if (!_attributable(event)) return null;
      if (actor == uid) return 'self';
      final key = _hash(actor);
      names.putIfAbsent(key, () => 'Mitglied ${++unnamed}');
      return key;
    }

    for (final grant in active) {
      final g = grant.data;
      if (g['owner'] == uid) {
        names[_hash(g['recipient'])] = g['recipientName'] ?? 'Mitglied';
      } else {
        names[_hash(g['owner'])] = g['senderName'] ?? 'Mitglied';
      }
    }
    final own = await db.batch([
      for (final id in input['own'] as List)
        '$home/sparkEvents/${identifier(id)}',
    ]);
    for (final event in own.values) {
      if (input['revisions'] != null &&
          input['revisions'][event.id] != event.data['data']['revision']) {
        partial = true;
        continue;
      }
      mine[event.id] = member(event.data);
    }
    if (own.length < (input['own'] as List).length) partial = true;
    for (final grant in active) {
      final g = grant.data;
      if (g['kind'] != 'project' ||
          g['owner'] == uid ||
          input['includeReceived'] != true) {
        continue;
      }
      final String owner = g['owner'], root = g['objectId'];
      if (requestedOwner != null && owner != requestedOwner) continue;
      Future<void> include(Document project, {DateTime? inherited}) async {
        if (project.data['active'] != true) return;
        if (projectId != null && root != projectId && project.id != projectId) {
          return;
        }
        selected = true;
        final members = await db.query('${project.path}/members');
        for (final item in members) {
          if (item.data['kind'] == 'bundle') continue;
          final key = (owner, item.id);
          var lower = _past;
          if (g['history'] != true) {
            lower = g['accepted'];
            for (final date in [inherited, item.data['joined'] as DateTime?]) {
              if (date != null && date.isAfter(lower)) lower = date;
            }
          }
          if (paths[key] == null || lower.isBefore(paths[key]!)) {
            paths[key] = lower;
          }
        }
      }

      try {
        final rootProject = await db.require('spark/$owner/projects/$root');
        await include(rootProject);
        if (rootProject.data['isCategory'] == false) continue;
        final children = await db.query('${rootProject.path}/children');
        for (final child in children) {
          if (projectId != null && root != projectId && child.id != projectId) {
            continue;
          }
          final project = await db.require('spark/$owner/projects/${child.id}');
          if (project.data['category'] == root) {
            await include(
              project,
              inherited: child.data['joined'] as DateTime? ?? _open,
            );
          }
        }
      } on SparkException catch (e) {
        if (!{'permission-denied', 'not-found'}.contains(e.code)) rethrow;
        partial = true;
      }
    }
    if (requestedOwner != null && !selected) reject('permission-denied');

    final days = [
      for (
        var d = from;
        !d.isAfter(through);
        d = d.add(const Duration(days: 1))
      )
        _day(d),
    ];
    Future<void> readTask((String, String) key) async {
      final (owner, taskId) = key;
      final bound = paths[key]!;
      try {
        final item = await db.require('spark/$owner/items/$taskId');
        final task = item.data['task'];
        if (task?['task_type'] != 'task' ||
            task?['value_commitment'] == 'pure_tracking') {
          return;
        }
        final excluded = Set<String>.from(
          item.data['excludedDays'] ?? const [],
        );
        for (var i = 0; i < days.length; i += 30) {
          final window = days.skip(i).take(30).toList();
          for (final field in ['data.scheduled_date', 'data.performed_on']) {
            final events = await db.query(
              'spark/$owner/sparkEvents',
              equal: {'task': taskId},
              oneOf: {field: window},
              after: {'closed': bound == _past ? DateTime.utc(1969) : bound},
            );
            for (final occurrence in events) {
              final event = occurrence.data;
              if (bound != _past &&
                  !(event['closed'] as DateTime).isAfter(bound)) {
                continue;
              }
              final data = event['data'];
              if (excluded.contains(data['scheduled_date'])) continue;
              final done =
                  const {'success', 'recorded'}.contains(data['status']) &&
                  data['resolution_origin'] != 'automatic';
              final id = _hash([owner, occurrence.id]);
              received[id] = {
                'id': id,
                'due': data['scheduled_date'],
                'done': done,
                'planned': data['planning_origin'] != 'voluntary_pause',
                if (done) 'performed': data['performed_on'],
                if (done) 'actor': member(event),
              };
            }
          }
        }
      } on SparkException catch (e) {
        if (!{
          'permission-denied',
          'not-found',
          'failed-precondition',
        }.contains(e.code)) {
          rethrow;
        }
        partial = true;
      }
    }

    final keys = paths.keys.toList();
    for (var i = 0; i < keys.length; i += 4) {
      await Future.wait(keys.skip(i).take(4).map(readTask));
    }
    return {
      'actors': mine,
      'names': names,
      'received': received.values.toList(),
      'partial': partial,
    };
  }
}
