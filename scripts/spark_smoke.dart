import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:momentum/core/firebase/spark.dart';
import 'package:momentum/core/firebase/spark_store.dart';

// Emulator identities only. No project credentials, Admin SDK or live fallback.
String token(String uid, bool verified) {
  String encode(Json map) =>
      base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return "${encode({'alg': 'none'})}.${encode({'sub': uid, 'user_id': uid, 'email_verified': verified, 'iss': 'https://securetoken.google.com/demo-momentum', 'aud': 'demo-momentum', 'iat': now, 'exp': now + 3600})}.";
}

void check(bool ok, String label) {
  if (!ok) throw StateError(label);
}

Future<void> denied(Future<dynamic> Function() action) async {
  try {
    await action();
  } on SparkException catch (e) {
    if (e.code == 'permission-denied') return;
    rethrow;
  }
  throw StateError('Expected permission-denied');
}

Future<void> main() async {
  final run = DateTime.now().microsecondsSinceEpoch.toString();
  final accounts = <Spark>[];
  Spark user(String name, {bool verified = true}) {
    final uid = '$name$run';
    final s = Spark(
      SparkStore(
        uid,
        () async => token(uid, verified),
        emulator: '127.0.0.1:8188',
      ),
    );
    accounts.add(s);
    return s;
  }

  final a = user('alice'),
      b = user('bob'),
      c = user('carol'),
      second = user('alice'),
      unverified = user('unverified', verified: false);
  try {
    final empty = await a.pull({'cursor': 0});
    check(empty['revision'] == 0 && empty['rows'].isEmpty, 'empty account');
    stdout.writeln('Empty initial pull: ${a.db.reads} document read requests');
    await denied(() => unverified.pull({'cursor': 0}));
    for (final s in [a, b, c]) {
      await s.people({
        'action': 'saveProfile',
        'name': s.uid[0],
        'handle': s.uid,
      });
    }
    check(
      (await a.people({
            'action': 'find',
            'handle': '@${b.uid.toUpperCase()}',
          }))['profile']['uid'] ==
          b.uid,
      'exact search',
    );
    await denied(() => c.db.query('sparkNames'));
    const png =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=';
    final avatar = await a.people({'action': 'setAvatar', 'png': png});
    check(
      (await b.people({
            'action': 'getAvatar',
            'target': a.uid,
            'version': avatar['profile']['avatarVersion'],
            'handle': a.uid,
          }))['png'] ==
          png,
      'profile image',
    );
    await a.people({'action': 'setAvatar', 'png': null});
    await denied(() => c.db.query('sparkImages'));
    final chunk = jsonEncode([
      {
        'table': 'projects',
        'key': ['sample'],
        'before': null,
        'after': {'id': 'sample', 'name': 'Test'},
      },
    ]);
    final digest =
        sha256
            .convert(
              utf8.encode('${'0' * 64}${sha256.convert(utf8.encode(chunk))}'),
            )
            .toString();
    final start = {
      'action': 'start',
      'importId': 'import',
      'rows': 1,
      'digest': digest,
    };
    await c.importData(start);
    await c.importData({
      'action': 'stage',
      'importId': 'import',
      'offset': 0,
      'chunk': chunk,
    });
    check(
      (await c.pull({'cursor': 0}))['rows'].isEmpty,
      'import staging is private',
    );
    check((await c.importData(start))['uploaded'] == 1, 'resume import');
    await c.importData({'action': 'activate', 'importId': 'import'});
    check(
      (await c.importData(start))['state'] == 'active' &&
          (await c.pull({'cursor': 0}))['rows'].length == 1,
      'atomic activation',
    );
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final selected = DateTime.parse(today);
    final yesterday = DateTime.utc(
      selected.year,
      selected.month,
      selected.day - 1,
    ).toIso8601String().substring(0, 10);
    Json task(String id) => {
      'id': id,
      'name': 'Einkaufen',
      'project_id': 'private',
      'task_type': 'task',
      'recurrence': 'daily',
      'is_active': 1,
      'erfassungsmodus': 'checkbox',
      'value_commitment': 'none',
      'success_value': 1,
    };
    Json entry(String id, String t) => {
      'id': id,
      'task_id': t,
      'scheduled_date': today,
      'status': 'pending',
      'revision': 1,
      'note': 'private text',
      'checkbox_value': null,
    };
    Json change(String table, Json data, [Json? before]) => {
      'table': table,
      'key': [data['id']],
      'before': before,
      'after': data,
    };
    final initial = {
      'operation': 'initial',
      'changes': [
        change('projects', {'id': 'private', 'name': 'Haushalt'}),
        change('aufgaben', task('shopping')),
        change('aufgaben', task('secret')),
        change('task_entries', entry('event', 'shopping')),
        change('task_entries', entry('other', 'secret')),
        change('task_entries', {
          ...entry('closed', 'shopping'),
          'scheduled_date': yesterday,
          'status': 'success',
          'checkbox_value': 1,
        }),
      ],
    };
    await a.submit(initial);
    await second.submit(initial);
    final first = await second.pull({'cursor': 0});
    check(first['rows'].length == 6, 'six private rows');
    final cursor = first['cursor'];
    stdout.writeln(
      'Second installation: ${second.db.reads} reads including replay',
    );
    final rights = {
      'record': true,
      'correct': true,
      'edit': true,
      'create': true,
      'removeOwn': false,
    };
    Future<String> invite(
      String kind,
      String id,
      String offer, {
      bool writable = true,
    }) async {
      await a.invite({
        'recipient': b.uid,
        'kind': kind,
        'objectId': id,
        'invitationId': offer,
        'history': false,
        'rights': {for (final k in rights.keys) k: writable && rights[k]!},
      });
      return '${a.uid}~${b.uid}~$kind~$id';
    }

    final direct = await invite('task', 'shopping', 'first');
    final path = 'spark/${a.uid}/sparkEvents/event';
    final accept = {
      'action': 'accept',
      'invitationId': direct,
      'offerVersion': 1,
    };
    await denied(() => c.changeGrant(accept));
    await denied(() => b.db.require(path));
    await denied(() => b.db.require('spark/${a.uid}/items/shopping'));
    await b.changeGrant(accept);
    await b.changeGrant(accept);
    await denied(() => c.db.require(path));
    await denied(
      () => c.db.commit([
        c.db.put(path, {'data': {}}, merge: true),
      ]),
    );
    await denied(() => b.db.get('spark/${a.uid}/sparkEvents/closed'));
    await denied(() => b.db.require('spark/${a.uid}/sparkEvents/other'));
    await denied(() => b.db.query('spark/${a.uid}/rows'));
    await denied(
      () => b.db.commit([
        b.db.put('sparkGrants/$direct', {'history': true}, merge: true),
      ]),
    );
    Future<List> day() => b
        .feed({'action': 'day', 'day': today})
        .then((d) => d['results'] as List);
    final items = await day();
    check(
      items.length == 1 &&
          items.single['historyStatuses'][today] == 'pending' &&
          !items.single['historyStatuses'].containsKey(yesterday) &&
          !jsonEncode(items).contains('private') &&
          items.single['project'] == null,
      'filtered day: $items',
    );
    final current = await b.db.require(path);
    check(!jsonEncode(current.data['data']).contains('private'), 'note leak');
    final operation = {
      'operation': 'check',
      'taskId': 'shopping',
      'owner': a.uid,
      'entryId': 'event',
      'grantId': direct,
      'grantVersion': 2,
      'action': 'recordCheckbox',
      'baseRevision': 1,
      'completed': true,
      'performedOn': today,
    };
    final r = b.db.reads, w = b.db.writes;
    await b.record(operation);
    stdout.writeln(
      'Shared checkbox: ${b.db.reads - r} document reads, ${b.db.writes - w} writes before listeners and rule lookups',
    );
    await b.record(operation);
    final after = await a.pull({'cursor': cursor});
    check(
      after['rows'].length == 1 &&
          after['rows'].single['data']['status'] == 'success' &&
          after['rows'].single['data']['note'] == 'private text',
      'owner projection',
    );
    check((await a.db.require(path)).data['actor'] == b.uid, 'actor');
    final Json checked = after['rows'].single['data'];
    await a.submit({
      'operation': 'note',
      'changes': [
        change('task_entries', {
          ...checked,
          'note': 'new private note',
        }, checked),
      ],
    });
    check(
      (await a.db.require(path)).data['data']['status'] == 'success',
      'editing a note preserves shared completion',
    );
    await b.record({
      ...operation,
      'operation': 'undo',
      'completed': false,
      'baseRevision': 2,
    });
    final proj = await invite('project', 'private', 'project', writable: false);
    await b.changeGrant({
      'action': 'accept',
      'invitationId': proj,
      'offerVersion': 1,
    });
    check((await day()).length == 2, 'project deduplication');
    await a.changeGrant({
      'action': 'revoke',
      'grantId': direct,
      'grantVersion': 2,
    });
    await denied(
      () => b.db.commit([
        b.db.put(
          'spark/${a.uid}',
          {'grant': proj, 'kind': 'event', 'id': 'event'},
          stamps: ['changed'],
        ),
      ]),
    );
    await denied(
      () => b.db.commit([
        b.db.put('sparkGrants/$proj', {
          'changed': DateTime.now(),
          'version': 3,
          'history': true,
        }, merge: true),
      ]),
    );
    await denied(
      () => b.record({
        ...operation,
        'operation': 'readonly',
        'grantId': proj,
        'baseRevision': 3,
      }),
    );
    await denied(
      () => b.db.commit([
        b.db.put(path, {'editor': b.uid}, merge: true),
      ]),
    );
    await invite('task', 'shopping', 'again');
    await b.changeGrant({...accept, 'offerVersion': 4});
    await denied(
      () => b.record({...operation, 'operation': 'offline', 'baseRevision': 3}),
    );
    await b.record({
      ...operation,
      'operation': 'new',
      'grantVersion': 5,
      'baseRevision': 3,
    });
    check(
      (await day()).where((e) => e['status'] == 'success').length == 1,
      're-entry',
    );
    final Json firstAnswer = (await a.db.require(path)).data['data'];
    final open = {
      ...firstAnswer,
      'status': 'pending',
      'checkbox_value': null,
      'revision': 3,
      'performed_on': null,
    };
    await a.submit({
      'operation': 'concurrent-owner',
      'changes': [change('task_entries', firstAnswer, open)],
    });
    check(
      (await a.db.require(path)).data['second'] == 'concurrent-owner',
      'two confirmations, guest first',
    );
    await b.record({
      ...operation,
      'operation': 'undoAgain',
      'completed': false,
      'grantVersion': 5,
      'baseRevision': 4,
    });
    final Json reopened = (await a.db.require(path)).data['data'];
    await a.submit({
      'operation': 'owner-first',
      'changes': [
        change('task_entries', {...firstAnswer, 'revision': 6}, reopened),
      ],
    });
    await b.record({
      ...operation,
      'operation': 'second-confirmation',
      'grantVersion': 5,
      'baseRevision': 5,
    });
    final shared = (await day()).singleWhere((e) => e['entry'] == 'event');
    check(
      shared['both'] == true && shared['revision'] == 6,
      'two confirmations, owner first',
    );
    await a.submit({
      'operation': 'tracking',
      'changes': [
        change('aufgaben', {
          ...task('water'),
          'erfassungsmodus': 'value',
          'value_type': 'number',
          'value_unit_key': 'ml',
          'value_unit_label': 'ml',
          'value_commitment': 'pure_tracking',
          'start_date': today,
        }),
      ],
    });
    final water = await invite('task', 'water', 'tracker');
    await b.changeGrant({
      'action': 'accept',
      'invitationId': water,
      'offerVersion': 1,
    });
    final tracker = (await day()).firstWhere((e) => e['taskId'] == 'water');
    final drink = {
      'operation': 'drink',
      'action': 'recordValue',
      'taskId': 'water',
      'entryId': tracker['entry'],
      'owner': a.uid,
      'grantId': water,
      'grantVersion': 2,
      'baseRevision': 0,
      'virtual': true,
      'scheduledDay': today,
      'performedOn': today,
      'value': {
        'numberValue': 123,
        'durationSeconds': null,
        'timeMinutes': null,
        'dayOffset': 0,
      },
    };
    await b.record(drink);
    await b.record({
      ...drink,
      'operation': 'parallel',
      'value': {...drink['value'] as Map, 'numberValue': 170},
    });
    final measurement = await b.db.require(
      'spark/${a.uid}/sparkEvents/${tracker['entry']}',
    );
    check(measurement.data['alternatives'].length == 1, 'parallel measurement');
    check(
      (await day()).firstWhere((e) => e['taskId'] == 'water')['status'] ==
          'recorded',
      'tracking',
    );
    final projectEdit = {
      'action': 'editProject',
      'projectId': 'private',
      'operation': 'edit-project',
      'grantId': proj,
      'grantVersion': 2,
      'changes': {
        'name': 'Zuhause',
        'color_hex': '#9BD8C2',
        'description': 'Einkäufe',
        'deleted_at': 1,
      },
    };
    await denied(() => b.sharing(projectEdit));
    await denied(
      () => b.db.commit([
        b.db.put(
          'spark/${a.uid}/contributions/noedit',
          {
            'action': 'editProject',
            'creator': b.uid,
            'grant': proj,
            'version': 2,
            'project': 'private',
            'task': null,
            'payload': '{}',
          },
          create: true,
          stamps: ['changed'],
        ),
      ]),
    );
    final overview = await b.feed({'action': 'day', 'day': today});
    check(
      overview['projects'].single['title'] == 'Haushalt' &&
          overview['projects'].single['rights']['edit'] == false,
      'read-only project in regular list',
    );
    await a.changeGrant({
      'action': 'access',
      'grantId': proj,
      'grantVersion': 2,
      'history': false,
      'rights': rights,
    });
    await denied(() => b.sharing(projectEdit));
    await b.sharing({...projectEdit, 'grantVersion': 3});
    await a.pull({'cursor': 0});
    final updated = await b.feed({'action': 'day', 'day': today});
    check(
      updated['projects'].single['title'] == 'Zuhause' &&
          updated['projects'].single['color'] == '#9BD8C2' &&
          updated['projects'].single['description'] == 'Einkäufe' &&
          updated['results'].first['projectName'] == 'Zuhause',
      'project edit and active membership',
    );
    await b.people({
      'action': 'invite',
      'target': a.uid,
      'invitationId': 'connect',
    });
    await a.people({
      'action': 'accept',
      'target': b.uid,
      'invitationId': 'connect',
    });
    check(
      (await b.people({'action': 'list'}))['connections'].single['state'] ==
          'accepted',
      'contact',
    );
    await b.people({'action': 'block', 'target': a.uid});
    await denied(() => b.db.require(path));
    await b.people({'action': 'unblock', 'target': a.uid});
    await denied(() => b.db.require(path));
    await a.lifecycle({'action': 'delete', 'confirmed': true});
    check(
      (await c.people({'action': 'find', 'handle': a.uid}))['profile'] == null,
      'name removed',
    );
    stdout.writeln('Spark sharing smoke passed');
  } finally {
    for (final s in accounts) {
      s.db.close();
    }
  }
}
