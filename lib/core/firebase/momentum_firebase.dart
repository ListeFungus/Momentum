import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

enum FirebaseReadiness { disabled, idle, starting, ready, failed }

class MomentumFirebase extends ChangeNotifier {
  static const projectId = 'demo-momentum';
  static const region = 'europe-west3';
  static const _emulatorEnabled = bool.fromEnvironment(
    'MOMENTUM_FIREBASE_EMULATORS',
  );
  static const _host = String.fromEnvironment(
    'MOMENTUM_FIREBASE_HOST',
    defaultValue: '10.0.2.2',
  );

  static final instance = MomentumFirebase._();

  MomentumFirebase._();

  final bool enabled =
      kDebugMode &&
      _emulatorEnabled &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;
  FirebaseReadiness _readiness = FirebaseReadiness.idle;
  FirebaseReadiness get readiness =>
      enabled ? _readiness : FirebaseReadiness.disabled;
  Future<FirebaseClients>? _starting;
  FirebaseClients? _clients;

  /// Cloud entry points await this before reading auth or contacting any SDK.
  /// Offline data paths do not depend on it.
  Future<FirebaseClients> ready() {
    if (!enabled) {
      return Future.error(
        StateError('Cloud-Funktionen sind für diesen Build deaktiviert.'),
      );
    }
    final clients = _clients;
    if (clients != null) return Future.value(clients);
    return _starting ??= _connect();
  }

  Future<FirebaseClients> _connect() async {
    _readiness = FirebaseReadiness.starting;
    notifyListeners();
    try {
      final app = await Firebase.initializeApp(demoProjectId: projectId);
      if (app.options.projectId != projectId) {
        throw StateError('Unerwartetes Firebase-Projekt.');
      }

      final firestore = FirebaseFirestore.instanceFor(app: app);
      firestore.settings = const Settings(persistenceEnabled: false);
      firestore.useFirestoreEmulator(_host, 8080, automaticHostMapping: false);

      final storage = FirebaseStorage.instanceFor(
        app: app,
        bucket: 'gs://$projectId.appspot.com',
      );
      await storage.useStorageEmulator(
        _host,
        9199,
        automaticHostMapping: false,
      );

      final auth = FirebaseAuth.instanceFor(app: app);
      await auth.useAuthEmulator(_host, 9099, automaticHostMapping: false);

      final clients = FirebaseClients._(auth, firestore, storage);
      _clients = clients;
      _readiness = FirebaseReadiness.ready;
      return clients;
    } catch (_) {
      _readiness = FirebaseReadiness.failed;
      rethrow;
    } finally {
      _starting = null;
      notifyListeners();
    }
  }
}

class FirebaseClients {
  const FirebaseClients._(this.auth, this.firestore, this.storage);

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final FirebaseStorage storage;

  /// The Android callable SDK rejects the demo project's placeholder key
  /// while building its context. Use the callable protocol on the emulator port.
  Future<Map<String, dynamic>> call(
    String method,
    Map<String, Object?> data, {
    required Duration timeout,
  }) async {
    final user = auth.currentUser;
    if (user == null || user.uid != data['account']) {
      throw FirebaseFunctionsException(
        code: 'unauthenticated',
        message: 'The current account has changed.',
      );
    }

    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    try {
      return await _post(client, user, method, data).timeout(timeout);
    } on TimeoutException {
      throw FirebaseFunctionsException(
        code: 'deadline-exceeded',
        message: 'The emulator did not respond in time.',
      );
    } on IOException {
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'The Functions emulator is unavailable.',
      );
    } on FormatException {
      throw FirebaseFunctionsException(
        code: 'internal',
        message: 'Invalid callable response.',
      );
    } on FirebaseAuthException catch (error) {
      throw FirebaseFunctionsException(
        code:
            error.code == 'network-request-failed'
                ? 'unavailable'
                : 'unauthenticated',
        message: 'The emulator session could not be verified.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _post(
    HttpClient client,
    User user,
    String method,
    Map<String, Object?> data,
  ) async {
    final token = await user.getIdToken();
    if (token == null || auth.currentUser?.uid != user.uid) {
      throw FirebaseFunctionsException(
        code: 'unauthenticated',
        message: 'The current account has changed.',
      );
    }
    final request = await client.postUrl(
      Uri(
        scheme: 'http',
        host: MomentumFirebase._host,
        port: 5001,
        pathSegments: [
          MomentumFirebase.projectId,
          MomentumFirebase.region,
          method,
        ],
      ),
    );
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    request.add(utf8.encode(jsonEncode({'data': data})));
    final response = await request.close();
    final payload = jsonDecode(await response.transform(utf8.decoder).join());
    if (payload case {'error': final Map error}) {
      final status = error['status'] as String?;
      throw FirebaseFunctionsException(
        code: status?.toLowerCase().replaceAll('_', '-') ?? 'internal',
        message: error['message'] as String? ?? 'Callable failed.',
        details: error['details'],
      );
    }
    if (payload case {
      'result': final Map<String, dynamic> result,
    } when response.statusCode == HttpStatus.ok) {
      return result;
    }
    throw FirebaseFunctionsException(
      code: 'internal',
      message: 'Invalid callable response.',
    );
  }
}
