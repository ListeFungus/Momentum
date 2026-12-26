import 'dart:io';
import 'dart:ui' as ui;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/projects_screen.dart';

class _Sync extends AccountSync {
  _Sync(AppDatabase db)
    : super(uid: 'me', database: db, firebase: MomentumFirebase.instance);
  final requests = <Map<String, Object?>>[];
  int revision = 0;
  bool revoked = false;
  bool checked = false;
  Map<String, Object?>? valueTask;
  String? outgoingId;
  @override
  int get sharingRevision => revision;
  void revoke() {
    revoked = true;
    revision++;
    notifyListeners();
  }

  @override
  Future<void> queueSharingRequest(
    String operation,
    Map<String, Object?> payload,
  ) async {
    requests.add(payload);
    if (payload['action'] == 'recordCheckbox') {
      checked = payload['completed'] == true;
    }
    revision++;
    notifyListeners();
  }

  @override
  Future<Map<String, dynamic>> sharedDay(
    String date, {
    bool refresh = false,
  }) async {
    Map<String, dynamic> task(
      String title,
      String id, {
      bool writable = true,
      bool done = false,
    }) => {
      'entry': id,
      'taskId': id,
      'title': title,
      'person': writable ? 'Anna' : 'Lena',
      'owner': writable ? 'anna' : 'lena',
      'day': date,
      'mode': 'checkbox',
      'taskType': 'task',
      'status': done ? 'success' : 'pending',
      'captured': done,
      'revision': 1,
      'grantId': 'grant-$id',
      if (writable) ...{
        'project': 'home',
        'projectName': 'Zuhause',
        'projectColor': '#9BD8C2',
        'recordingPath': 'record',
        'recordingVersion': 3,
        'correctionPath': 'correct',
        'correctionVersion': 4,
        'canEdit': true,
        'editPath': 'edit',
        'editVersion': 5,
      },
    };
    return {
      if (outgoingId != null)
        'outgoing': [
          {
            'kind': 'task',
            'objectId': outgoingId,
            'recipient': 'anna',
            'owner': 'me',
            'person': 'Anna',
            'rights': {'record': true},
          },
        ],
      'results': [
        if (valueTask != null) ...[
          {
            ...task('Lüften', 'air'),
            'taskType': 'habit',
            'mode': 'three_state',
            'successValue': 1,
          },
          {
            ...task('Wasser', 'water'),
            'taskType': 'habit',
            'mode': 'value',
            'task': valueTask,
            'record': {
              'id': 'water',
              'task_id': 'water',
              'scheduled_date': date,
              'created_at': 1,
              'updated_at': 1,
              'revision': 1,
              'status': 'pending',
              'note': '',
              'planning_origin': 'planned',
            },
          },
        ],
        if (!revoked) task('Einkaufen', 'shopping', done: checked),
        task('Reiseplan prüfen', 'trip', writable: false),
        if (!revoked) task('Altglas wegbringen', 'glass', done: true),
      ],
      'projects': [
        if (!revoked)
          for (final editable in [true, false])
            {
              'objectId': editable ? 'home' : 'plans',
              'grantId': editable ? 'home-access' : 'plans-access',
              'person': 'Anna',
              'owner': 'anna',
              'recipient': 'me',
              'incoming': true,
              'version': 3,
              'title': editable ? 'Zuhause' : 'Urlaub',
              'color': editable ? '#9BD8C2' : '#B7A7EA',
              'description': editable ? 'Einkäufe und Haushalt' : '',
              'rights': {'edit': editable, 'record': editable},
            },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> readSharedContent(
    String action,
    Map<String, Object?> data,
  ) async => {
    'name': 'Zuhause',
    'tasks': [
      {'name': 'Einkaufen', 'id': 'shopping', 'type': 'task'},
    ],
  };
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
  late AppDatabase db;
  late _Sync sync;
  late AufgabenRepository tasks;
  late ProjectRepository projects;
  late GlobalKey boundary;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory(), account: true);
    tasks = AufgabenRepository(db);
    projects = ProjectRepository(db);
    sync = _Sync(db);
    boundary = GlobalKey();
    await projects.createProject(
      name: 'Persönliches',
      description: 'Termine und kleine Erledigungen',
      colorHex: '#A7C7EA',
      taskIds: {},
    );
    await tasks.createTask(
      name: 'Paket abholen',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: (await db.select(db.projects).getSingle()).id,
      taskType: 'task',
      recurrence: 'none',
    );
  });
  Future<void> finish(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    await db.close();
  }

  Future<void> show(
    WidgetTester t, {
    bool project = false,
    double width = 390,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: MomentumTheme.dark(),
        builder: (_, child) => SharingScope(sync: sync, child: child!),
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            appBar: AppBar(
              title: Text(project ? 'Projekte' : 'Aufgaben und Habits'),
            ),
            body:
                project
                    ? ProjectsScreen(
                      repository: projects,
                      aufgabenRepository: tasks,
                    )
                    : AufgabenScreen(
                      aufgabenRepository: tasks,
                      projectRepository: projects,
                    ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> capture(WidgetTester t, String name) async {
    const path = String.fromEnvironment('SHARED_CAPTURE');
    if (path.isEmpty) return;
    await t.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$path/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'Heute mischt eigene und empfangene Aufgaben, respektiert Rechte und Entzug',
    (t) async {
      await show(t);
      expect(find.text('OFFEN · 3'), findsOneWidget);
      expect(find.text('ERFASST · 1'), findsOneWidget);
      expect(find.text('1/4 erfasst'), findsOneWidget);
      expect(find.text('Gemeinsam'), findsOneWidget);
      expect(find.byTooltip('Nur ansehen'), findsOneWidget);
      await capture(t, 'Aufgaben');
      await t.tap(find.byTooltip('Geteilt mit Lena'));
      await t.pumpAndSettle();
      expect(find.text('Nur ansehen'), findsOneWidget);
      await t.tap(find.text('Schließen'));
      await t.pumpAndSettle();
      await t.tap(find.byType(Checkbox).at(1));
      await t.pumpAndSettle();
      expect(sync.requests.single['grantId'], 'record');
      expect(find.text('2/4 erfasst'), findsOneWidget);
      await t.tap(find.byType(Checkbox).at(1));
      await t.pumpAndSettle();
      expect(sync.requests.last['grantId'], 'correct');
      await t.tap(find.text('Privat'));
      await t.pumpAndSettle();
      expect(find.text('Einkaufen'), findsNothing);
      expect(find.text('0/1 erfasst'), findsOneWidget);
      await t.tap(find.text('Gemeinsam'));
      await t.pumpAndSettle();
      expect(find.text('Paket abholen'), findsNothing);
      expect(find.text('1/3 erfasst'), findsOneWidget);
      sync.revoke();
      await t.pumpAndSettle();
      expect(find.text('Einkaufen'), findsNothing);
      expect(find.text('0/1 erfasst'), findsOneWidget);
      await finish(t);
    },
  );
  testWidgets(
    'Bearbeiten verwendet ausschließlich den erlaubten Zugriff auf die Aufgabe',
    (t) async {
      await show(t, width: 320);
      await t.tap(find.text('Reiseplan prüfen'));
      await t.pumpAndSettle();
      expect(find.text('Bearbeiten'), findsNothing);
      await t.tap(find.text('Einkaufen'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bearbeiten'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), 'Wochenmarkt');
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(sync.requests.single, containsPair('grantId', 'edit'));
      expect(sync.requests.single, containsPair('grantVersion', 5));
      expect(sync.requests.single, containsPair('name', 'Wochenmarkt'));
      await finish(t);
    },
  );
  testWidgets(
    'Projekt und Person filtern, ausgehenden Inhalt nur einmal zählen',
    (t) async {
      sync.outgoingId = (await db.select(db.aufgaben).getSingle()).id;
      await show(t);
      expect(find.byTooltip('Geteilt mit Anna'), findsNWidgets(3));
      await t.tap(find.text('Alle Personen'));
      await t.pumpAndSettle();
      await t.tap(find.text('Anna').last);
      await t.pumpAndSettle();
      expect(find.text('1/3 erfasst'), findsOneWidget);
      await t.tap(find.text('Alle Projekte'));
      await t.pumpAndSettle();
      await t.tap(find.text('Zuhause').last);
      await t.pumpAndSettle();
      expect(find.text('1/2 erfasst'), findsOneWidget);
      expect(find.text('Paket abholen'), findsNothing);
      await finish(t);
    },
  );
  testWidgets('Ja/Nein und Werte direkt in der Habitliste erfassen', (t) async {
    final task =
        (await db.customSelect('SELECT * FROM aufgaben').getSingle()).data;
    sync.valueTask = transferAccountRow('aufgaben', {
      ...task,
      'id': 'water',
      'name': 'Wasser',
      'project_id': null,
      'task_type': 'habit',
      'erfassungsmodus': 'value',
      'value_type': 'number',
      'value_unit_key': 'ml',
      'value_unit_label': 'ml',
    }, upload: true);
    await show(t, width: 320);
    await t.tap(find.text('Habits').first);
    await t.pumpAndSettle();
    expect(find.text('0/2 erfasst'), findsOneWidget);
    await t.tap(find.byTooltip('Nein'));
    await t.pumpAndSettle();
    expect(sync.requests.single['action'], 'recordBoolean');
    expect(sync.requests.single['answer'], false);
    await t.enterText(find.byType(TextField), '220');
    await t.tap(find.byTooltip('Wert speichern'));
    await t.pumpAndSettle();
    expect(sync.requests.last['action'], 'recordValue');
    expect(sync.requests.last['value'], containsPair('numberValue', 220));
    await finish(t);
  });
  testWidgets(
    'Projektkarten zeigen nur erlaubte Aktionen, keine lokalen Kopien',
    (t) async {
      await show(t, project: true);
      expect(find.text('Persönliches'), findsOneWidget);
      expect(find.text('Zuhause'), findsOneWidget);
      expect(find.text('Urlaub'), findsOneWidget);
      expect(find.byTooltip('Projektoptionen'), findsNWidgets(2));
      await capture(t, 'Projekte');
      await t.tap(find.text('Zuhause'));
      await t.pumpAndSettle();
      expect(find.text('Einkaufen'), findsOneWidget);
      await t.tap(find.byType(Checkbox).first);
      await t.pumpAndSettle();
      expect(sync.requests.single['grantId'], 'record');
      sync.requests.clear();
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Projektoptionen').last);
      await t.pumpAndSettle();
      expect(find.text('Projekt archivieren'), findsNothing);
      expect(find.text('In Papierkorb'), findsNothing);
      await t.tap(find.text('Projekt bearbeiten'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Wohnung');
      await t.ensureVisible(find.text('Änderungen speichern'));
      await t.tap(find.text('Änderungen speichern'));
      await t.pumpAndSettle();
      expect(sync.requests.single['grantId'], 'home-access');
      expect(sync.requests.single['changes'], {'name': 'Wohnung'});
      expect((await db.select(db.projects).getSingle()).name, 'Persönliches');
      await finish(t);
    },
  );
}
