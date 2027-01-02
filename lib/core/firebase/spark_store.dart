import 'dart:async';
import 'dart:convert';
import 'dart:io';

typedef Json = Map<String, dynamic>;

class SparkException implements Exception {
  const SparkException(this.code);
  final String code;
  @override
  String toString() => 'SparkException($code)';
}

Never reject([String code = 'failed-precondition']) =>
    throw SparkException(code);
String identifier(dynamic id) {
  if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,160}$').hasMatch(id)) {
    reject('invalid-argument');
  }
  return id;
}

class Document {
  const Document(this.path, this.data, this.version);
  final String path;
  final Json data;
  final String version;
  String get id => path.split('/').last;
}

// Only Firebase user ID tokens are accepted. REST lets the same optimistic
// commits, queries and preconditions run against the emulator in Dart tests.
class SparkStore {
  SparkStore(this.uid, this.token, {String? emulator})
    : base =
          emulator == null
              ? 'https://firestore.googleapis.com/v1'
              : 'http://$emulator/v1',
      root =
          'projects/${emulator == null ? "momentum-dev-79fbc" : "demo-momentum"}/databases/(default)/documents';
  final String uid, base, root;
  final Future<String> Function() token;
  final _http = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  int reads = 0, writes = 0;
  void close() => _http.close(force: true);

  Future<dynamic> _request(String suffix, [Json? body]) async {
    final auth = await token();
    final uri = Uri.parse('$base/$root$suffix');
    final request = await _http.openUrl(body == null ? 'GET' : 'POST', uri);
    request.followRedirects = false;
    request.headers.set('Authorization', 'Bearer $auth');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    final payload = jsonDecode(await response.transform(utf8.decoder).join());
    if (response.statusCode == 404 && body == null) return null;
    final error =
        payload is List
            ? (payload.isEmpty ? null : payload.last['error'])
            : payload['error'];
    if (response.statusCode >= 300 || error != null) {
      final code =
          (error?['status'] as String?)?.toLowerCase().replaceAll('_', '-') ??
          'unavailable';
      reject(code);
    }
    return payload;
  }

  static Json _encode(dynamic v) => switch (v) {
    null => {'nullValue': null},
    int n => {'integerValue': '$n'},
    double n when n.isFinite => {'doubleValue': n},
    bool b => {'booleanValue': b},
    String s => {'stringValue': s},
    DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
    Map m => {
      'mapValue': {'fields': _fields(m)},
    },
    List a => {
      'arrayValue': {'values': a.map(_encode).toList()},
    },
    _ => reject('invalid-argument'),
  };
  static Json _fields(Map data) => {
    for (final e in data.entries) e.key as String: _encode(e.value),
  };
  static dynamic _decode(dynamic v) => switch (v) {
    {'integerValue': final n} => int.parse('$n'),
    {'timestampValue': final String s} => DateTime.parse(s),
    {'mapValue': final Map m} => _map(m['fields']),
    {'arrayValue': final Map a} => [
      for (final x in a['values'] ?? []) _decode(x),
    ],
    _ => v.values.first,
  };
  static Json _map(dynamic fields) => {
    for (final e in (fields as Map? ?? {}).entries)
      e.key as String: _decode(e.value),
  };
  Document _doc(dynamic raw) => Document(
    (raw['name'] as String).substring(root.length + 1),
    _map(raw['fields']),
    raw['updateTime'],
  );
  Future<Document?> get(String path) async {
    reads++;
    final result = await _request('/$path');
    return result == null ? null : _doc(result);
  }

  Future<Document> require(String path) async =>
      await get(path) ?? reject('not-found');

  Future<Map<String, Document>> batch(Iterable<String> paths) async {
    final keys = paths.toSet().toList();
    final docs = <String, Document>{};
    for (var i = 0; i < keys.length; i += 100) {
      final part = keys.skip(i).take(100);
      final result = await _request(':batchGet', {
        'documents': [for (final path in part) '$root/$path'],
      });
      reads += part.length;
      for (final item in result) {
        if (item['found'] != null) {
          final doc = _doc(item['found']);
          docs[doc.path] = doc;
        }
      }
    }
    return docs;
  }

  Future<List<Document>> query(
    String path, {
    Json equal = const {},
    Json after = const {},
    Map<String, List<String>> oneOf = const {},
    String? participant,
    void Function(DateTime)? clock,
  }) async {
    final slash = path.lastIndexOf('/');
    final parent = slash < 0 ? '' : '/${path.substring(0, slash)}';
    final filters = [
      for (final e
          in {
            ...equal,
            ...after,
            ...oneOf,
            if (participant != null) 'parties': participant,
          }.entries)
        if (e.value == null)
          {
            'unaryFilter': {
              'field': {'fieldPath': e.key},
              'op': 'IS_NULL',
            },
          }
        else
          {
            'fieldFilter': {
              'field': {'fieldPath': e.key},
              'op':
                  after.containsKey(e.key)
                      ? 'GREATER_THAN'
                      : oneOf.containsKey(e.key)
                      ? 'IN'
                      : e.key == 'parties'
                      ? 'ARRAY_CONTAINS'
                      : 'EQUAL',
              'value': _encode(e.value),
            },
          },
    ];
    final result = await _request('$parent:runQuery', {
      'structuredQuery': {
        'from': [
          {'collectionId': path.substring(slash + 1)},
        ],
        if (filters.isNotEmpty)
          'where':
              filters.length == 1
                  ? filters.first
                  : {
                    'compositeFilter': {'op': 'AND', 'filters': filters},
                  },
      },
    });
    final docs = <Document>[];
    for (final item in result) {
      if (item['readTime'] != null) {
        clock?.call(DateTime.parse(item['readTime']));
      }
      if (item['document'] != null) docs.add(_doc(item['document']));
    }
    reads += docs.isEmpty ? 1 : docs.length;
    return docs;
  }

  Json put(
    String path,
    Json data, {
    Document? previous,
    bool create = false,
    List<String> stamps = const [],
    bool merge = false,
  }) => {
    'update': {'name': '$root/$path', 'fields': _fields(data)},
    if (merge) 'updateMask': {'fieldPaths': data.keys.toList()},
    if (previous != null)
      'currentDocument': {'updateTime': previous.version}
    else if (create)
      'currentDocument': {'exists': false},
    if (stamps.isNotEmpty)
      'updateTransforms': [
        for (final field in stamps)
          {'fieldPath': field, 'setToServerValue': 'REQUEST_TIME'},
      ],
  };
  Json remove(String path, {Document? previous}) => {
    'delete': '$root/$path',
    if (previous != null) 'currentDocument': {'updateTime': previous.version},
  };
  Future<void> commit(List<Json> changes) async {
    if (changes.isEmpty) return;
    await _request(':commit', {'writes': changes});
    writes += changes.length;
  }

  Future<Json> retry(Future<Json> Function() action) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await action();
      } on SparkException catch (e) {
        if (attempt >= 2 ||
            !{
              'aborted',
              'already-exists',
              'failed-precondition',
            }.contains(e.code)) {
          rethrow;
        }
        await Future<void>.delayed(Duration(milliseconds: 100 << attempt));
      }
    }
  }
}
