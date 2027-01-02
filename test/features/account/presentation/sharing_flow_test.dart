import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:momentum/core/firebase/spark.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/features/account/presentation/people_screen.dart';
import 'package:momentum/features/account/presentation/sharing_directory.dart';

typedef _Row = Map<String, dynamic>;

const _lea = {'uid': 'lea', 'name': 'Lea Meyer', 'handle': 'lea.meyer'};
const _ben = {'uid': 'ben', 'name': 'Ben Hahn', 'handle': 'ben.hahn'};
const _jana = {'uid': 'jana', 'name': 'Jana Kurz', 'handle': 'jana.kurz'};

_Row _share(
  String id,
  String title, {
  bool incoming = false,
  String kind = 'task',
  _Row person = _lea,
  String status = 'accepted',
}) => {
  'grantId': id,
  'invitationId': id,
  'version': 3,
  'title': title,
  'objectId': id,
  'kind': kind,
  'status': status,
  'incoming': incoming,
  'senderName': incoming ? person['name'] : 'Mara',
  'owner': incoming ? person['uid'] : 'me',
  'recipient': incoming ? 'me' : person['uid'],
  'history': false,
  'sourceTitles': <String>[],
  'rights': {
    'record': !incoming,
    'correct': !incoming,
    'edit': !incoming,
    'create': !incoming && kind == 'project',
    'removeOwn': false,
  },
};

class _User extends Fake implements User {
  @override
  String get uid => 'me';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? currentUser = _User();
}

class _Clients extends Fake implements FirebaseClients {
  @override
  final auth = _Auth();
  final calls = <_Row>[];
  String? failure;
  bool unavailableContacts = false;
  bool unavailableGrants = false;
  final connections = <_Row>[
    for (final p in [_lea, _ben])
      {'state': 'accepted', 'profile': p, 'uid': p['uid']},
    {'state': 'pending', 'profile': _jana, 'uid': 'jana', 'incoming': true},
  ];
  final shares = <_Row>[
    _share('home', 'Wohnung renovieren', kind: 'project'),
    _share('shop', 'Einkaufen', incoming: true),
    _share('water', 'Wasser trinken', person: _ben),
    _share('walk', 'Spazieren gehen', incoming: true, status: 'pending'),
    _share('gym', 'Sport', kind: 'project', person: _ben, status: 'pending'),
  ];

  @override
  Future<_Row> call(
    String method,
    Map<String, Object?> data, {
    required Duration timeout,
  }) async {
    expect(data['account'], 'me');
    calls.add(data);
    final action = data['action'];
    if (action == 'listInvitations' && unavailableGrants ||
        action == 'list' && unavailableContacts) {
      throw const SparkException('unavailable');
    }
    if (action == 'invite') {
      if (failure case final error?) throw SparkException(error);
      shares.add({
        ..._share(
          data['objectId'] as String,
          'Wohnung renovieren',
          status: 'pending',
        ),
        ...data,
        'grantId': data['invitationId'],
      });
      return {'invitation': data['invitationId']};
    }
    if (const {
      'accept',
      'withdraw',
      'decline',
      'revoke',
      'leave',
      'access',
    }.contains(action)) {
      final record = shares.singleWhere(
        (r) => r['grantId'] == (data['grantId'] ?? data['invitationId']),
      );
      expect(data['grantVersion'] ?? data['offerVersion'], record['version']);
      record['version']++;
      record['status'] = switch (action) {
        'accept' || 'access' => 'accepted',
        'decline' => 'declined',
        'withdraw' => 'withdrawn',
        _ => 'ended',
      };
      if (action == 'access') {
        record['rights'] = data['rights'];
        record['history'] = data['history'];
      }
      return {};
    }
    return switch (data['action']) {
      'list' => {'connections': connections, 'requests': []},
      'listInvitations' => {'results': shares},
      'listGrants' => {
        'results': shares.where((s) => s['status'] == 'accepted').toList(),
      },
      'profile' => {
        'profile': {'name': 'Mara', 'handle': 'mara', 'uid': 'me'},
      },
      'find' => {
        'profile': switch (data['handle']) {
          '@jana.kurz' => _jana,
          '@mara' => {'uid': 'me', 'name': 'Mara', 'handle': 'mara'},
          '@lea.meyer' => _lea,
          _ => null,
        },
      },
      _ => throw StateError('Unexpected action ${data['action']}'),
    };
  }
}

class _Firebase extends Fake implements MomentumFirebase {
  final clients = _Clients();
  @override
  Future<_Clients> ready() async => clients;
}

class _Sync extends AccountSync {
  _Sync(_Firebase firebase, AppDatabase db)
    : super(uid: 'me', database: db, firebase: firebase);
  @override
  Future<bool> syncNow() async => synced;
  bool synced = true;
}

class _Store extends Fake implements SparkStore {
  @override
  String get uid => 'me';
  final doc = Document('sparkGrants/me~lea~project~home', {
    ..._share('home', 'Wohnung renovieren', kind: 'project', status: 'pending'),
    'sent': DateTime.now().toUtc(),
    'offer': 'one',
    'recipientName': 'Lea Meyer',
    'sources': ['a', 'b'],
  }, 'v1');
  @override
  Future<Document?> get(String path) async {
    expect(path, doc.path);
    return doc;
  }

  @override
  Future<List<Document>> query(
    String path, {
    Json equal = const {},
    Json after = const {},
    Map<String, List<String>> oneOf = const {},
    String? participant,
    void Function(DateTime)? clock,
  }) async {
    expect(path, 'sparkGrants');
    expect(participant, uid);
    return [
      doc,
      Document('sparkGrants/lea~me~task~shop', {
        ..._share('shop', 'Einkaufen', incoming: true),
        'senderHandle': 'lea.meyer',
        'sources': ['hidden'],
      }, 'v2'),
    ];
  }
}

void main() {
  setUpAll(() async {
    for (final (family, path) in [
      ('Roboto', 'test/assets/Roboto-Regular.ttf'),
      ('MaterialIcons', 'test/assets/materialicons-regular.otf'),
    ]) {
      final bytes = await File(path).readAsBytes();
      await (FontLoader(family)
        ..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
  });

  late _Sync sync;
  late _Firebase firebase;
  late GlobalKey boundary;
  setUp(() async {
    firebase = _Firebase();
    sync = _Sync(
      firebase,
      AppDatabase.forTesting(NativeDatabase.memory(), account: true),
    );
    boundary = GlobalKey();
    await sync.database.customSelect('SELECT 1').get();
  });
  tearDown(() async {
    sync.dispose();
    await sync.database.close();
  });

  Future<void> show(
    WidgetTester t, {
    Widget? home,
    double width = 390,
    double scale = 1,
    bool dark = false,
    String kind = 'project',
    String id = 'home',
    String? sources,
    bool category = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, width == 320 ? 690 : 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: dark ? MomentumTheme.dark() : MomentumTheme.light(),
        builder:
            (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: RepaintBoundary(
                key: boundary,
                child: SharingScope(sync: sync, child: child!),
              ),
            ),
        home:
            home ??
            Scaffold(
              body: Builder(
                builder:
                    (context) => FilledButton(
                      onPressed:
                          () => SharingScope.share(
                            context,
                            kind: kind,
                            id: id,
                            title: 'Wohnung renovieren',
                            sources: sources,
                            isCategory: category,
                          ),
                      child: const Text('Teilen'),
                    ),
              ),
            ),
      ),
    );
    await t.pumpAndSettle();
    if (home == null) {
      await t.tap(find.text('Teilen'));
      await t.pumpAndSettle();
    }
  }

  Future<void> capture(WidgetTester t, String name) async {
    const path = String.fromEnvironment('SHARING_CAPTURE');
    if (path.isEmpty) return;
    await t.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await Directory(path).create(recursive: true);
      await File('$path/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  Future<void> tap(WidgetTester t, String label) async {
    final hit = find.text(label).first;
    if (hit.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        hit,
        200,
        scrollable:
            find
                .byWidgetPredicate(
                  (w) =>
                      w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first,
      );
    }
    await t.ensureVisible(hit);
    await t.pumpAndSettle();
    await t.tap(hit);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Person wählen, Rollen prüfen, lesend einladen und Status anzeigen',
    (t) async {
      await show(t);
      expect(find.text('Lea Meyer'), findsOneWidget);
      expect(find.text('Ben Hahn'), findsOneWidget);
      expect(find.text('Jana Kurz'), findsNothing);
      expect(find.textContaining('Freigaben verwalten'), findsOneWidget);
      await capture(t, 'teilen-390');
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await tap(t, 'Ben Hahn');
      await capture(t, 'rechte-390');
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      expect(find.text('Bisherigen Verlauf freigeben'), findsOneWidget);
      await tap(t, 'Nur ansehen');
      await tap(t, 'Einladen');
      final invite = firebase.clients.calls.singleWhere(
        (c) => c['action'] == 'invite',
      );
      expect(invite['recipient'], 'ben');
      expect(invite['kind'], 'project');
      expect(invite['history'], isFalse);
      expect(invite['newOnly'], isTrue);
      expect((invite['rights'] as Map).values, everyElement(false));
      expect(find.textContaining('Einladung an Ben Hahn'), findsOneWidget);
      expect(find.textContaining('Einladung ausstehend'), findsOneWidget);
      await capture(t, 'gesendet-390');
      await tap(t, 'Ben Hahn');
      await tap(t, 'Zurückziehen');
      expect(
        firebase.clients.calls.singleWhere(
          (r) => r['action'] == 'withdraw',
        )['offerVersion'],
        3,
      );
      expect(find.text('Einladen'), findsNothing);
    },
  );

  testWidgets(
    'Nach Richtung gruppiert, Einladungen getrennt, Annahme mit Version',
    (t) async {
      await show(t, home: const SharedAccessScreen(), dark: true);
      expect(find.text('Mit mir geteilt'), findsOneWidget);
      expect(find.text('Von mir geteilt'), findsOneWidget);
      expect(find.textContaining('An Lea Meyer'), findsOneWidget);
      expect(find.textContaining('Von Lea Meyer'), findsOneWidget);
      expect(find.text('Spazieren gehen'), findsNothing);
      expect(find.text('Öffnen'), findsOneWidget);
      await capture(t, 'freigaben-390');
      await tap(t, 'Einladungen');
      await capture(t, 'einladungen-390');
      expect(find.text('Spazieren gehen'), findsOneWidget);
      expect(find.text('Einkaufen'), findsNothing);
      expect(find.text('Öffnen'), findsNothing);
      expect(find.text('Rechte anpassen'), findsNothing);
      await tap(t, 'Annehmen');
      final action = firebase.clients.calls.singleWhere(
        (c) => c['action'] == 'accept',
      );
      expect(action['invitationId'], 'walk');
      expect(action['offerVersion'], 3);
      expect(find.text('Öffnen'), findsNWidgets(2));
      await capture(t, 'angenommen-390');
    },
  );

  testWidgets(
    'Connections führen nur zu Inhalten dieser Person, auch mit großer Schrift',
    (t) async {
      await show(
        t,
        home: const PeopleScreen(
          view: PeopleView.connections,
          accountUid: 'me',
        ),
        width: 320,
        scale: 1.3,
      );
      await capture(t, 'kontakte-320');
      await tap(t, 'Lea Meyer');
      await capture(t, 'person-320');
      expect(find.text('Einkaufen'), findsOneWidget);
      expect(find.text('Wasser trinken'), findsNothing);
      expect(find.text('Sport'), findsNothing);
      await tap(t, 'Rechte anpassen');
      await tap(t, 'Nur ansehen');
      await tap(t, 'Bisherigen Verlauf freigeben');
      await tap(t, 'Speichern');
      expect(find.textContaining('Lea Meyer'), findsWidgets);
      expect(
        firebase.clients.calls.where((c) => c['action'] == 'access'),
        isEmpty,
      );
      await tap(t, 'Bestätigen');
      final action = firebase.clients.calls.singleWhere(
        (c) => c['action'] == 'access',
      );
      expect(action['grantVersion'], 3);
      expect(action['grantId'], 'home');
      expect(action['history'], isTrue);
      expect((action['rights'] as Map).values, everyElement(false));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Personen unterscheiden Connections, weitere Beteiligte und inaktive Anfragen',
    (t) async {
      final c = firebase.clients;
      c.shares.addAll([
        {
          ..._share('read', 'Lesen'),
          'recipient': 'guest',
          'recipientName': 'Toni Lind',
        },
        {
          ..._share('past', 'Schlafen', status: 'withdrawn'),
          'recipient': 'former',
          'recipientName': 'Arne',
        },
        {..._share('wrong', 'Fremdes Konto'), 'owner': 'stranger'},
      ]);
      await show(t, home: const SharedAccessScreen());
      await tap(t, 'Personen');
      await capture(t, 'personen-390');
      expect(find.text('Toni Lind'), findsOneWidget);
      expect(find.text('Arne'), findsNothing);
      expect(find.text('Jana Kurz'), findsNothing);
      await tap(t, 'Toni Lind');
      expect(find.text('Lesen'), findsOneWidget);
      expect(find.text('Wohnung renovieren'), findsNothing);
      expect(find.text('Fremdes Konto'), findsNothing);
      expect(find.text('Verlassen'), findsNothing);
      await tap(t, 'Zugriff entziehen');
      await tap(t, 'Abbrechen');
      expect(c.calls.where((r) => r['action'] == 'revoke'), isEmpty);
    },
  );

  testWidgets(
    'Exakte Suche, keine Selbstfreigabe, kein Versand bei ausstehendem Abgleich',
    (t) async {
      firebase.clients.connections.clear();
      sync.synced = false;
      await show(
        t,
        kind: 'task',
        id: 'test',
        width: 320,
        scale: 1.3,
        dark: true,
      );
      Future<void> search(String q) async {
        await t.enterText(find.byType(TextField), q);
        await t.testTextInput.receiveAction(TextInputAction.search);
        await t.pumpAndSettle();
      }

      await search('@mara');
      expect(find.text('Wähle eine andere Person.'), findsOneWidget);
      await search('@jana.kurz');
      expect(find.text('Jana Kurz'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'xxx');
      await t.pumpAndSettle();
      expect(find.text('Jana Kurz'), findsNothing);
      await search('@jana.kurz');
      await tap(t, 'Jana Kurz');
      await tap(t, 'Rechte anpassen');
      await tap(t, 'Erledigen und Werte erfassen');
      await tap(t, 'Einladen');
      expect(
        firebase.clients.calls.where((r) => r['action'] == 'invite'),
        isEmpty,
      );
      expect(find.textContaining('Gleiche zuerst'), findsOneWidget);
      await capture(t, 'abgleich-320');
      sync.synced = true;
      await tap(t, 'Einladen');
      final invitation = firebase.clients.calls.singleWhere(
        (c) => c['action'] == 'invite',
      );
      expect(invitation['recipient'], 'jana');
      expect(invitation['rights'], {
        'record': false,
        'correct': false,
        'edit': true,
        'create': false,
        'removeOwn': false,
      });
      expect(find.text('Jana Kurz'), findsOneWidget);
    },
  );

  testWidgets(
    'Bündelquellen bleiben explizit und optional, nur eine Einladung bei Wiederholung',
    (t) async {
      final c = firebase.clients;
      c.failure = 'unavailable';
      await show(
        t,
        kind: 'bundle',
        id: 'sleep',
        sources: 'Einschlafen · Aufstehen',
      );
      await tap(t, 'Lea Meyer');
      await tap(t, 'Einladen');
      final first = c.calls.last;
      expect(first['includeSources'], isFalse);
      expect(first['rights']['record'], isFalse);
      expect(find.textContaining('Keine Bestätigung'), findsOneWidget);
      c.failure = null;
      await tap(t, 'Einladen');
      final second = c.calls.lastWhere((r) => r['action'] == 'invite');
      expect(first['invitationId'], second['invitationId']);
      expect(second['history'], isFalse);
    },
  );

  testWidgets(
    'Bündelquellen und Verlauf erfordern explizite Auswahl, neue Rechte erhalten eine neue Kennung',
    (t) async {
      final c = firebase.clients;
      c.failure = 'unavailable';
      await show(
        t,
        kind: 'bundle',
        id: 'sleep',
        sources: 'Einschlafen · Aufstehen',
      );
      await tap(t, 'Lea Meyer');
      await tap(t, 'Einladen');
      final first = c.calls.last;
      c.failure = null;
      await tap(t, 'Quell-Trackings mitfreigeben');
      await tap(t, 'Bisherigen Verlauf freigeben');
      await tap(t, 'Einladen');
      final second = c.calls.lastWhere((r) => r['action'] == 'invite');
      expect(first['invitationId'], isNot(second['invitationId']));
      expect(second['history'], isTrue);
      expect(second['includeSources'], isTrue);
      expect(second['rights']['record'], isTrue);
    },
  );

  testWidgets(
    'Kategorie und Bündel bleiben getrennte Zugriffswege, eine direkte Einladung bleibt möglich',
    (t) async {
      final c = firebase.clients;
      c.shares.addAll([
        _share('family', 'Familie', kind: 'project'),
        {
          ..._share('food', 'Ernährung', kind: 'bundle'),
          'sources': ['grocery'],
        },
      ]);
      await sync.database.customStatement(
        "INSERT INTO projects (id,name,is_category) VALUES ('family','Familie',1)",
      );
      await sync.database.customStatement(
        "INSERT INTO projects (id,name,category_id) VALUES ('home','Wohnung renovieren','family')",
      );
      await sync.database.customStatement(
        "INSERT INTO aufgaben (id,name,project_id,erfassungsmodus,start_date) VALUES ('grocery','Obst kaufen','home','checkbox',1)",
      );
      await show(t, kind: 'task', id: 'grocery');
      for (final name in ['Wohnung renovieren', 'Familie', 'Ernährung']) {
        expect(find.textContaining('Über „$name“'), findsOneWidget);
      }
      expect(find.text('Lea Meyer'), findsOneWidget);
      await tap(t, 'Zusätzlich direkt einladen');
      expect(find.textContaining('Andere Freigaben'), findsOneWidget);
      await tap(t, 'Abbrechen');
      expect(c.calls.where((r) => r['action'] == 'invite'), isEmpty);
    },
  );

  testWidgets(
    'Einladungen ohne Connections zeigen bekannte Namen und bleiben bei Verbindungsfehler verwaltbar',
    (t) async {
      final c = firebase.clients;
      c.unavailableContacts = true;
      c.shares.first['recipientName'] = 'Lea Meyer';
      await show(t, home: const SharedAccessScreen(), width: 320, scale: 1.3);
      expect(
        find.textContaining('Einzelne Namen können fehlen.'),
        findsOneWidget,
      );
      expect(find.textContaining('Von Lea Meyer'), findsOneWidget);
      expect(find.textContaining('An Lea Meyer'), findsOneWidget);
      await tap(t, 'Zugriff entziehen');
      await t.ensureVisible(find.text('Zugriff entziehen').last);
      await t.tap(find.text('Zugriff entziehen').last);
      await t.pumpAndSettle();
      expect(
        c.calls.singleWhere((r) => r['action'] == 'revoke')['grantId'],
        'home',
      );
    },
  );

  testWidgets(
    'Fehlende Freigabeliste sperrt Versand, erneuter Versuch mit leeren Daten',
    (t) async {
      final c = firebase.clients;
      c.unavailableGrants = true;
      c.shares.clear();
      c.connections.clear();
      await show(t, category: true);
      expect(find.text('Einladen'), findsNothing);
      await capture(t, 'fehler-390');
      c.unavailableGrants = false;
      await tap(t, 'Erneut versuchen');
      expect(find.textContaining('Noch keine Connections'), findsOneWidget);
      await capture(t, 'leer-390');
    },
  );

  testWidgets('Empfangende können verlassen, jedoch keine Rechte vergeben', (
    t,
  ) async {
    final c = firebase.clients;
    c.shares.removeWhere((r) => r['incoming'] != true);
    await show(
      t,
      home: const SharedAccessScreen(
        person: SharePerson('lea', 'Lea Meyer', 'lea.meyer'),
      ),
      dark: true,
    );
    expect(find.text('Rechte anpassen'), findsNothing);
    expect(find.text('Zugriff entziehen'), findsNothing);
    await tap(t, 'Verlassen');
    await t.tap(find.text('Verlassen').last);
    await t.pumpAndSettle();
    expect(
      c.calls.singleWhere((r) => r['action'] == 'leave')['grantId'],
      'shop',
    );
    expect(find.text('Einkaufen'), findsNothing);
    await tap(t, 'Ablehnen');
    expect(
      c.calls.singleWhere((r) => r['action'] == 'decline')['invitationId'],
      'walk',
    );
    expect(find.textContaining('Ihr habt noch keine'), findsOneWidget);
  });

  test(
    'Spark projiziert Namen und Quellen nur für berechtigte Seiten',
    () async {
      final data = await Spark(_Store()).sharing({'action': 'listInvitations'});
      final rows = data['results'] as List;
      expect(rows.first['recipientName'], 'Lea Meyer');
      expect(rows.first['sources'], ['a', 'b']);
      expect(rows.last['senderHandle'], 'lea.meyer');
      expect(rows.last.containsKey('sources'), isFalse);
      expect(rows.last.containsKey('recipientName'), isFalse);
    },
  );

  test(
    'Zweites Gerät kann bestehende Einladung weder überschreiben noch duplizieren',
    () async {
      final service = Spark(_Store());
      final payload = {
        'kind': 'project',
        'objectId': 'home',
        'recipient': 'lea',
        'newOnly': true,
        'invitationId': 'one',
      };
      expect(
        (await service.invite(payload))['invitation']['status'],
        'pending',
      );
      await expectLater(
        service.invite({...payload, 'invitationId': 'two'}),
        throwsA(
          isA<SparkException>().having((e) => e.code, 'code', 'already-exists'),
        ),
      );
    },
  );
}
