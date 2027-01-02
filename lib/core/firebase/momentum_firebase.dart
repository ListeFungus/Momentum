import 'dart:async';
import 'spark.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/firebase/account_sync.dart'
    show transferAccountRow;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:flutter/foundation.dart';

enum FirebaseReadiness { disabled, idle, starting, ready, failed }

class MomentumFirebase extends ChangeNotifier {
  static const _preview = bool.fromEnvironment('MOMENTUM_SPARK');
  static const _play = bool.fromEnvironment('MOMENTUM_PLAY');
  // Only the explicit Android development launch opts into real accounts.
  static const _debugLive = bool.fromEnvironment('MOMENTUM_DEBUG_SPARK');
  static const _live =
      (kReleaseMode && (_preview != _play) && !_debugLive) ||
      (kDebugMode && _debugLive && !_preview && !_play);
  static const projectId = _live ? 'momentum-dev-79fbc' : 'demo-momentum';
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
      ((_live && !_emulatorEnabled) ||
          (!_play &&
              !_preview &&
              !_debugLive &&
              kDebugMode &&
              _emulatorEnabled)) &&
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
      // FlutterFire also resolves the default app when it creates a delegate
      // for a named app. Keep the existing named demo session across updates.
      if (!_live) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: '12345',
            appId: '1:1:android:1',
            messagingSenderId: '1',
            projectId: projectId,
          ),
        );
      }
      final app =
          _live
              ? await Firebase.initializeApp()
              : await Firebase.initializeApp(demoProjectId: projectId);
      if (app.options.projectId != projectId) {
        throw StateError('Unerwartetes Firebase-Projekt.');
      }

      final firestore = FirebaseFirestore.instanceFor(app: app);
      firestore.settings = const Settings(persistenceEnabled: false);
      final auth = FirebaseAuth.instanceFor(app: app);
      if (!_live) {
        firestore.useFirestoreEmulator(
          _host,
          8080,
          automaticHostMapping: false,
        );
        await auth.useAuthEmulator(_host, 9099, automaticHostMapping: false);
      }
      final clients = FirebaseClients._(auth, firestore);
      _clients = clients;
      _readiness = FirebaseReadiness.ready;
      return clients;
    } catch (error, stack) {
      if (kDebugMode) {
        debugPrint(
          'Firebase initialization failed: ${error is FirebaseException ? error.code : error.runtimeType}',
        );
        debugPrintStack(stackTrace: stack, maxFrames: 5);
      }
      _readiness = FirebaseReadiness.failed;
      rethrow;
    } finally {
      _starting = null;
      notifyListeners();
    }
  }
}

class FirebaseClients {
  FirebaseClients._(this.auth, this.firestore);
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  Future<Json> call(
    String method,
    Map<String, Object?> data, {
    required Duration timeout,
  }) async {
    final user = auth.currentUser;
    if (user == null || !user.emailVerified || user.uid != data['account']) {
      reject('unauthenticated');
    }
    final db = SparkStore(
      user.uid,
      () async {
        final token = await user.getIdToken();
        if (token == null || auth.currentUser?.uid != user.uid) {
          reject('unauthenticated');
        }
        return token;
      },
      emulator:
          MomentumFirebase._live ? null : '${MomentumFirebase._host}:8080',
    );
    try {
      final result = await Spark(
        db,
        validateContribution: checkSharedRows,
      ).call(method, Map<String, dynamic>.from(data)).timeout(timeout);
      if (auth.currentUser?.uid != user.uid) reject('unauthenticated');
      if (method == 'accountLifecycle' && result['deleted'] == true) {
        await user.delete();
      }
      return result;
    } on TimeoutException {
      reject('deadline-exceeded');
    } on IOException {
      reject('unavailable');
    } on FirebaseAuthException catch (e) {
      reject(
        e.code == 'network-request-failed' ? 'unavailable' : 'unauthenticated',
      );
    } finally {
      db.close();
    }
  }
}

Future<void> checkSharedRows(String project, List<Json> changes) async {
  try {
    final content = <String, List<Map<String, Object?>>>{};
    for (final c in changes) {
      final String table = c['table'];
      (content[table] ??= []).add(
        transferAccountRow(table, c['after'], upload: false)!,
      );
    }
    await BackupService.checkContribution(project, content);
  } on BackupException {
    reject();
  }
}
