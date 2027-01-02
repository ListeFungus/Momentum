import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import 'spark_store.dart';
part 'spark_people.dart';
part 'spark_sync.dart';
part 'spark_sharing.dart';
part 'spark_contributions.dart';
part 'spark_transfer.dart';

const _uuid = Uuid();
final _open = DateTime.utc(9999);
final _past = DateTime.utc(1970);
String _hash(Object data) =>
    sha256.convert(utf8.encode(jsonEncode(data))).toString();
String _rowKey(String table, List key) => _hash([table, key]);
String _day(DateTime date) => date.toIso8601String().substring(0, 10);
String _grantId(String owner, String recipient, String kind, String item) =>
    '$owner~$recipient~$kind~$item';
String _pair(String a, String b) => ([a, b]..sort()).join('~');

class Spark {
  Spark(this.db, {this.validateContribution});
  final SparkStore db;
  final Future<void> Function(String project, List<Json> changes)?
  validateContribution;
  String get uid => db.uid;
  String get home => 'spark/$uid';
  String row(String table, List key) => '$home/rows/${_rowKey(table, key)}';
  Future<List<Document>> grants() => db.query('sparkGrants', participant: uid);
  Json signal() => db.put(home, {}, stamps: ['changed']);
  Json touch(Document g) =>
      db.put(g.path, {}, previous: g, merge: true, stamps: ['changed']);
  Future<Json> call(String method, Json input) async {
    if (input['account'] != uid) reject('unauthenticated');
    return switch (method) {
      'profilesAndConnections' => people(input),
      'submitPrivateChange' => db.retry(() => submit(input)),
      'publishProjectGoals' => db.retry(() => publishProjectGoals(input)),
      'pullPrivateChanges' => pull(input),
      'privateImport' => importData(input),
      'sharing' => sharing(input),
      'transfers' => transfer(input),
      'accountLifecycle' => lifecycle(input),
      _ => reject('invalid-argument'),
    };
  }
}
