import 'dart:io';
import 'package:momentum/core/firebase/spark.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'spark_smoke.dart' show check, token;

Future<void> main() async {
  final uid = 'test${DateTime.now().microsecondsSinceEpoch}';
  final db = SparkStore(
    uid,
    () async => token(uid, true),
    emulator: '127.0.0.1:8188',
  );
  final spark = Spark(db);
  final today = DateTime.utc(2026, 12, 24);
  Json change(String table, Json data) => {
    'table': table,
    'key': [data['id']],
    'after': data,
  };
  final data = [
    for (var i = 0; i < 1000; i++)
      change('aufgaben', {
        'id': 't$i',
        'name': 'Aufgabe $i',
        'task_type': 'habit',
        'is_active': 1,
        'erfassungsmodus': 'checkbox',
        'success_value': 1,
      }),
    for (var i = 0; i < 2790; i++)
      change('task_entries', {
        'id': 'e$i',
        'task_id': 't${i % 1000}',
        'status': i == 0 ? 'pending' : 'success',
        'checkbox_value': i == 0 ? null : 1,
        'revision': 1,
        'note': '',
        'scheduled_date': today
            .subtract(Duration(days: (i ~/ 1000 + i % 1000) % 180))
            .toIso8601String()
            .substring(0, 10),
      }),
  ];
  final timer = Stopwatch()..start();
  var reads = 0, writes = 0;
  void report(String stage) {
    stdout.writeln(
      '$stage: ${db.reads - reads} document read requests, ${db.writes - writes} writes, ${timer.elapsedMilliseconds} ms',
    );
    reads = db.reads;
    writes = db.writes;
    timer.reset();
  }

  try {
    await spark.submit({
      'operation': 'initial',
      'changes': data,
    }, importing: true);
    report('1000 tasks and 2790 events');
    final initial = await spark.pull({'cursor': 0});
    check(initial['rows'].length == 3790, 'initial');
    report('first synchronization');
    final Json before = data[1000]['after'];
    await spark.submit({
      'operation': 'tick',
      'changes': [
        {
          ...change('task_entries', {
            ...before,
            'status': 'success',
            'checkbox_value': 1,
            'revision': 2,
          }),
          'before': before,
        },
      ],
    });
    report('checkbox');
    final next = await spark.pull({'cursor': initial['cursor']});
    check(next['rows'].length == 1, 'one row');
    report('delta');
  } finally {
    db.close();
  }
}
