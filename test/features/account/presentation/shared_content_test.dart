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
import 'package:momentum/features/account/presentation/shared_project_target.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_edit_screen.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/projekte/presentation/projects_screen.dart';

class _Sync extends AccountSync {
  _Sync(AppDatabase db)
    : super(uid: 'me', database: db, firebase: MomentumFirebase.instance);
  final requests = <Map<String, Object?>>[];
  int revision = 0;
  bool revoked = false;
  bool checked = false;
  String? missedShoppingDay;
  bool previousDayHabit = false;
  final pastHabit = <String, Map<String, dynamic>>{};
  Map<String, Object?>? habitDefinition;
  bool category = false;
  Map<String, Object?>? valueTask;
  final pastMeasurements = <String, Map<String, dynamic>>{};
  String? outgoingId;
  @override
  int get sharingRevision => revision;
  @override
  Future<bool> syncNow() async => false;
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
    final template =
        (await database
                .customSelect(
                  'SELECT * FROM aufgaben WHERE task_type = \'task\' LIMIT 1',
                )
                .getSingle())
            .data;
    Map<String, dynamic> task(
      String title,
      String id, {
      bool writable = true,
      bool done = false,
      String? scheduledDay,
    }) => {
      'task': transferAccountRow('aufgaben', {
        ...template,
        'id': id,
        'name': title,
        'project_id': null,
        if (id == 'air') ...{
          'task_type': 'habit',
          'recurrence': 'daily',
          'missed_policy': 'direct',
          'erfassungsmodus': 'three_state',
          'beschreibung': 'Am Morgen die Fenster öffnen',
          'question_text': 'Frische Luft?',
        },
      }, upload: true),
      'record': {
        'id': id,
        'task_id': id,
        'scheduled_date': scheduledDay ?? date,
        'created_at': 1,
        'updated_at': 1,
        'revision': 1,
        'status': done ? 'success' : 'pending',
        'note': '',
        'planning_origin': 'planned',
      },
      'answer': done ? 1 : null,
      'entry': id,
      'taskId': id,
      'title': title,
      'person': writable ? 'Anna' : 'Lena',
      'owner': writable ? 'anna' : 'lena',
      'day': scheduledDay ?? date,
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
    final habit = task('Lüften', 'air');
    habitDefinition = habit['task'];
    final shopping = task('Einkaufen', 'shopping', done: checked);
    if (date == missedShoppingDay) {
      shopping['record']['id'] = shopping['entry'] = 'shopping-$date';
      shopping['record']['status'] = shopping['status'] = 'no_entry';
    }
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
        if (pastHabit[date] case final past? when !revoked)
          {
            ...habit,
            ...past,
            'entry': past['record']['id'],
            'revision': past['record']['revision'],
            'answer': past['record']['checkbox_value'],
            'status': past['record']['status'],
            'taskType': 'habit',
            'mode': 'three_state',
            'successValue': 1,
          },
        if (previousDayHabit && !revoked)
          {
            ...task(
              'Lüften',
              'air',
              scheduledDay: dayKey(
                DateUtils.addDaysToDate(DateTime.parse(date), -1),
              ),
            ),
            'taskType': 'habit',
            'mode': 'three_state',
            'successValue': 1,
          },
        if (valueTask != null) ...[
          {
            ...task('Lüften', 'air'),
            'taskType': 'habit',
            'mode': 'three_state',
            'successValue': 1,
            'historyStatuses': {
              dayKey(DateUtils.addDaysToDate(DateTime.parse(date), -1)):
                  'success',
            },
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
        if (!revoked) shopping,
        task('Reiseplan prüfen', 'trip', writable: false),
        if (!revoked) task('Altglas wegbringen', 'glass', done: true),
      ],
      'projects': [
        if (category)
          {
            'objectId': 'home-category',
            'grantId': 'home-access',
            'isCategory': true,
            'owner': 'anna',
            'person': 'Anna',
            'recipient': 'me',
            'title': 'Familie',
            'rights': {'create': true, 'edit': true},
            'version': 3,
          },
        if (!revoked)
          for (final editable in [true, false])
            {
              'objectId': editable ? 'home' : 'plans',
              if (category && editable) 'categoryId': 'home-category',
              'grantId': editable ? 'home-access' : 'plans-access',
              'person': 'Anna',
              'owner': 'anna',
              'recipient': 'me',
              'incoming': true,
              'version': 3,
              'title': editable ? 'Zuhause' : 'Urlaub',
              'color': editable ? '#9BD8C2' : '#B7A7EA',
              'description': editable ? 'Einkäufe und Haushalt' : '',
              'rights': {
                'edit': editable,
                'record': editable,
                'create': editable,
              },
            },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> readSharedContent(
    String action,
    Map<String, Object?> data,
  ) async =>
      action == 'readTask' && data['taskId'] == 'air'
          ? {
            'task': habitDefinition,
            // The real API can also include older open occurrences.
            'entries': pastHabit.values.toList(),
          }
          : action == 'readTask' && pastMeasurements.isNotEmpty
          ? {
            'task': {
              ...valueTask!,
              'id': 'old-water',
              'name': 'Früherer Messwert',
            },
            'entries': [
              pastMeasurements[data['day']] ?? pastMeasurements.values.first,
            ],
          }
          : {
            'name': 'Zuhause',
            'tasks': [
              {'name': 'Einkaufen', 'id': 'shopping', 'type': 'task'},
              if (pastMeasurements.isNotEmpty)
                {
                  'name': 'Früherer Messwert',
                  'id': 'old-water',
                  'type': 'habit',
                },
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
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is Checkbox && w.semanticLabel == 'Einkaufen erledigt',
        ),
      );
      await t.pumpAndSettle();
      expect(sync.requests.single['grantId'], 'record');
      expect(find.text('2/4 erfasst'), findsOneWidget);
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is Checkbox && w.semanticLabel == 'Einkaufen erledigt',
        ),
      );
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
      await t.ensureVisible(find.byTooltip('Aufgabenoptionen'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Aufgabenoptionen'));
      await t.pumpAndSettle();
      expect(find.text('Teilen'), findsNothing);
      expect(find.text('In Papierkorb'), findsNothing);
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
    'Gemeinsame Kategorie filtert auch Einträge aus untergeordneten Projekten',
    (t) async {
      sync.category = true;
      await show(t);
      await t.tap(find.text('Alle Bereiche'));
      await t.pumpAndSettle();
      await t.tap(find.text('Familie').last);
      await t.pumpAndSettle();
      expect(find.text('Paket abholen'), findsNothing);
      expect(find.text('Reiseplan prüfen'), findsNothing);
      expect(find.text('Einkaufen'), findsOneWidget);
      expect(find.text('1/2 erfasst'), findsOneWidget);
      await finish(t);
    },
  );
  testWidgets(
    'Privat überstimmt auch zwischengespeicherte Einzelfreigaben im Tagesfeed',
    (t) async {
      final task = await db.select(db.aufgaben).getSingle();
      sync.outgoingId = task.id;
      await projects.visibility.setPrivate(
        projectId: task.projectId,
        id: task.id,
        bundle: false,
        value: true,
      );
      await show(t);
      expect(find.text('Paket abholen'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
      await t.tap(find.text('Gemeinsam'));
      await t.pumpAndSettle();
      expect(find.text('Paket abholen'), findsNothing);
      await t.tap(find.text('Privat'));
      await t.pumpAndSettle();
      expect(find.text('Paket abholen'), findsOneWidget);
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
      await t.tap(find.text('Alle Bereiche'));
      await t.pumpAndSettle();
      await t.tap(find.text('Zuhause').last);
      await t.pumpAndSettle();
      expect(find.text('1/2 erfasst'), findsOneWidget);
      expect(find.text('Paket abholen'), findsNothing);
      await finish(t);
    },
  );
  testWidgets(
    'Offenes Projekt-Habit von gestern bleibt im Feed und behält seinen Termin',
    (t) async {
      sync.previousDayHabit = true;
      await show(t);
      await t.tap(find.text('Habits').first);
      await t.pumpAndSettle();
      expect(find.text('Lüften'), findsOneWidget);
      expect(find.text('0/1 erfasst'), findsOneWidget);
      final yesterday = DateUtils.addDaysToDate(DateTime.now(), -1);
      final card = t.widget<TaskCard>(find.byType(TaskCard));
      expect(card.scheduledDate, yesterday);
      expect(card.task.project?.name, 'Zuhause');
      await t.tap(find.text('Privat'));
      await t.pumpAndSettle();
      expect(find.text('Lüften'), findsNothing);
      await t.tap(find.text('Gemeinsam'));
      await t.pumpAndSettle();
      await t.tap(find.text('Alle Bereiche'));
      await t.pumpAndSettle();
      await t.tap(find.text('Zuhause').last);
      await t.pumpAndSettle();
      expect(find.text('Lüften'), findsOneWidget);
      await t.tap(find.byTooltip('Ja'));
      await t.pumpAndSettle();
      expect(
        find.text('Für welchen Tag soll die Antwort gespeichert werden?'),
        findsOneWidget,
      );
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(sync.requests.single['entryId'], 'air');
      expect(sync.requests.single['performedOn'], dayKey(yesterday));
      sync.revoke();
      await t.pumpAndSettle();
      expect(find.text('Lüften'), findsNothing);
      await finish(t);
    },
  );

  const prompt = 'Für welchen Tag soll die Antwort gespeichert werden?';
  final yesterday = dayKey(DateUtils.addDaysToDate(DateTime.now(), -1));
  final earlier = dayKey(DateUtils.addDaysToDate(DateTime.now(), -2));

  testWidgets(
    '#55 Geteilte Aufgabe ohne Eintrag lässt sich nachträglich abhaken',
    (t) async {
      sync.missedShoppingDay = yesterday;
      await show(t);
      await t.tap(find.byTooltip('Vorheriger Tag'));
      await t.pumpAndSettle();
      expect(find.textContaining('Kein Eintrag'), findsWidgets);
      await t.tap(
        find.byWidgetPredicate(
          (w) => w is Checkbox && w.semanticLabel == 'Einkaufen erledigt',
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(prompt), findsOneWidget);
      expect(sync.requests, isEmpty);
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      final request = sync.requests.single;
      expect(request['entryId'], 'shopping-$yesterday');
      expect(request['performedOn'], yesterday);
      expect(request['completed'], true);
      expect(request['grantId'], 'correct');
      await finish(t);
    },
  );

  Future<void> openHistory(WidgetTester t, String label) async {
    for (final (day, status, revision) in [
      (earlier, 'success', 7),
      (yesterday, 'no_entry', 2),
    ]) {
      sync.pastHabit[day] = {
        'record': {
          'id': 'air-$day',
          'task_id': 'air',
          'scheduled_date': day,
          'created_at': 1,
          'updated_at': 1,
          'revision': revision,
          'status': status,
          'checkbox_value': status == 'success' ? 1 : null,
          'note': '',
          'planning_origin': 'planned',
        },
        'canCorrect': true,
        'correctionPath': 'correct-$day',
        'correctionVersion': revision + 10,
      };
    }
    await show(t);
    await t.tap(find.text('Habits').first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Vorheriger Tag'));
    await t.pumpAndSettle();
    expect(find.textContaining('Kein Eintrag'), findsWidgets);
    await t.tap(find.byTooltip(label));
    await t.pumpAndSettle();
    expect(find.text(prompt), findsOneWidget);
    expect(sync.requests, isEmpty);
  }

  testWidgets(
    '#55 Automatischer Misserfolg bleibt vom fehlenden Eintrag unterscheidbar',
    (t) async {
      await openHistory(t, 'Ja');
      expect(find.text('Bisher · Kein Eintrag'), findsOneWidget);
      final previous = sync.pastHabit[earlier]!['record'];
      previous['status'] = 'failure';
      previous['resolution_origin'] = 'automatic';
      previous['checkbox_value'] = null;
      await t.tap(find.byTooltip('Vorheriger Antworttag'));
      await t.pumpAndSettle();
      expect(find.text('Bisher · Automatischer Misserfolg'), findsOneWidget);
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(sync.requests, isEmpty);
      await finish(t);
    },
  );

  testWidgets('#55 Freigabe ersetzt Kein Eintrag erst nach Bestätigung', (
    t,
  ) async {
    await openHistory(t, 'Ja');
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    expect(sync.requests.single['entryId'], 'air-$yesterday');
    expect(sync.requests.single['performedOn'], yesterday);
    expect(sync.requests.single['answer'], true);
    expect(sync.requests.single['grantId'], 'correct-$yesterday');
    expect(sync.requests.single['baseRevision'], 2);
    expect(await db.select(db.aufgaben).get(), hasLength(1));
    await finish(t);
  });

  testWidgets(
    '#55 Freigabe ändert nur den neu gewählten Tag mit dessen Rechten',
    (t) async {
      await openHistory(t, 'Nein');
      await t.tap(find.byTooltip('Vorheriger Antworttag'));
      await t.pumpAndSettle();
      expect(find.text('Bisher · Ja'), findsOneWidget);
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      final request = sync.requests.single;
      expect(request['entryId'], 'air-$earlier');
      expect(request['performedOn'], earlier);
      expect(request['answer'], false);
      expect(request['grantId'], 'correct-$earlier');
      expect(request['grantVersion'], 17);
      expect(request['baseRevision'], 7);
      expect(await db.select(db.aufgaben).get(), hasLength(1));
      await finish(t);
    },
  );

  for (final reason in [
    'kein freigegebener Termin',
    'nur lesbar',
    'Abgleich ausstehend',
  ]) {
    testWidgets('#55 Freigabe sperrt Zieltag – $reason', (t) async {
      await openHistory(t, 'Nein');
      switch (reason) {
        case 'kein freigegebener Termin':
          sync.pastHabit.remove(earlier);
        case 'nur lesbar':
          sync.pastHabit[earlier]!['canCorrect'] = false;
        case 'Abgleich ausstehend':
          await (await db.accountJournal()).queueRequest('other', {
            'action': 'recordBoolean',
            'owner': 'anna',
            'entryId': 'air-$earlier',
          });
      }
      await t.tap(find.byTooltip('Vorheriger Antworttag'));
      await t.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Speichern');
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(sync.requests, isEmpty);
      await finish(t);
    });
  }

  for (final change in ['Entzug', 'neue Revision', 'anderer Zugriffspfad']) {
    testWidgets('#55 Freigabe prüft nach Auswahl erneut – $change', (t) async {
      await openHistory(t, 'Nein');
      await t.tap(find.byTooltip('Vorheriger Antworttag'));
      await t.pumpAndSettle();
      switch (change) {
        case 'Entzug':
          sync.revoke();
        case 'neue Revision':
          sync.pastHabit[earlier]!['record']['revision'] = 8;
        case 'anderer Zugriffspfad':
          sync.pastHabit[earlier]!['correctionPath'] = 'another-grant';
      }
      await t.pumpAndSettle();
      await t.tap(find.text('Speichern'));
      await t.pumpAndSettle();
      expect(sync.requests, isEmpty);
      await finish(t);
    });
  }

  Future<void> includeHabits() async {
    final task =
        (await db.customSelect('SELECT * FROM aufgaben').getSingle()).data;
    sync.valueTask = transferAccountRow('aufgaben', {
      ...task,
      'id': 'water',
      'name': 'Wasser',
      'project_id': null,
      'task_type': 'habit',
      'erfassungsmodus': 'value',
      'recurrence': 'daily',
      'value_type': 'number',
      'value_unit_key': 'ml',
      'value_unit_label': 'ml',
    }, upload: true);
  }

  testWidgets(
    'Eigene und empfangene Habits nutzen dieselbe Karte und Wochenleiste',
    (t) async {
      await includeHabits();
      final today = DateTime.now();
      await tasks.createTask(
        name: 'Lesen',
        beschreibung: '',
        erfassungsmodus: 'three_state',
        projectId: null,
        startDate: DateUtils.addDaysToDate(today, -7),
      );
      await show(t);
      await t.tap(find.text('Habits').first);
      await t.pumpAndSettle();
      expect(find.byType(TaskCard), findsNWidgets(3));
      expect(find.text('0/3 erfasst'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Lüften')).dy,
        lessThan(t.getTopLeft(find.text('Lesen')).dy),
      );
      expect(find.byTooltip('Nein'), findsNWidgets(2));
      expect(find.byTooltip('Geteilt mit Anna'), findsNWidgets(2));
      final yesterday = DateUtils.addDaysToDate(today, -1);
      expect(
        find.byTooltip(
          '${yesterday.day}.${yesterday.month}.${yesterday.year}: Erfolg',
        ),
        findsOneWidget,
      );
      expect(
        find.byTooltip(
          '${yesterday.day}.${yesterday.month}.${yesterday.year}: Keine Angabe',
        ),
        findsOneWidget,
      );
      await capture(t, 'Habits');
      await t.tap(find.text('Lüften'));
      await t.pumpAndSettle();
      expect(find.text('Am Morgen die Fenster öffnen'), findsOneWidget);
      expect(find.text('Täglich'), findsOneWidget);
      expect(find.text('Notiz hinzufügen'), findsNothing);
      await t.tap(find.text('Gemeinsam'));
      await t.pumpAndSettle();
      expect(find.text('Lesen'), findsNothing);
      expect(find.text('0/2 erfasst'), findsOneWidget);
      await t.tap(find.text('Privat'));
      await t.pumpAndSettle();
      expect(find.text('Lüften'), findsNothing);
      expect(find.text('0/1 erfasst'), findsOneWidget);
      expect(await db.select(db.aufgaben).get(), hasLength(2));
      await finish(t);
    },
  );

  Map<String, dynamic> measurement(
    String day,
    String performed,
    int revision,
  ) => {
    'record': {
      'id': 'entry-$day',
      'task_id': 'old-water',
      'revision': revision,
      'scheduled_date': day,
      'performed_on': performed,
      'created_at': 1,
      'updated_at': 1,
      'status': 'recorded',
      'note': '',
      'planning_origin': 'planned',
    },
    'value': {
      'id': 'reading-$day',
      'entry_id': 'entry-$day',
      'value_type': 'number',
      'number_value': 200.0,
      'unit_key': 'ml',
      'unit_label': 'ml',
      'day_offset': 0,
      'created_at': 1,
      'updated_at': 1,
    },
    'canCorrect': true,
    'correctionPath': 'correct-$day',
    'correctionVersion': revision + 1,
  };

  Future<String> openHistoricalMeasurement(WidgetTester t) async {
    await includeHabits();
    sync.pastMeasurements[earlier] = measurement(earlier, yesterday, 3);
    await show(t, project: true);
    await t.tap(find.text('Zuhause'));
    await t.pumpAndSettle();
    await t.tap(find.text('Früherer Messwert'));
    await t.pumpAndSettle();
    final previous =
        t.widget<TextField>(find.byType(TextField)).controller!.text;
    await t.enterText(find.byType(TextField), '220');
    await t.tap(find.text('Ändern'));
    await t.pumpAndSettle();
    expect(find.text(prompt), findsOneWidget);
    return previous;
  }

  testWidgets('Geteilte Detailansicht behält bei einer Korrektur den Messtag', (
    t,
  ) async {
    await openHistoricalMeasurement(t);
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    expect(find.text('Wann wurde es durchgeführt?'), findsNothing);
    expect(sync.requests.single['performedOn'], yesterday);
    expect(sync.requests.single['value'], containsPair('numberValue', 220));
    expect(sync.requests.single['grantId'], 'correct-$earlier');
    await finish(t);
  });

  testWidgets('#55 Geteilte Messung übernimmt den Messtag des neuen Ziels', (
    t,
  ) async {
    final previous = await openHistoricalMeasurement(t);
    final other = dayKey(DateUtils.addDaysToDate(DateTime.now(), -3));
    sync.pastMeasurements[other] = measurement(other, earlier, 6);
    await t.tap(find.byTooltip('Vorheriger Antworttag'));
    await t.pumpAndSettle();
    await t.tap(find.text('Speichern'));
    await t.pumpAndSettle();
    final request = sync.requests.single;
    expect(request['entryId'], 'entry-$other');
    expect(request['baseRevision'], 6);
    expect(request['performedOn'], earlier);
    expect(request['grantId'], 'correct-$other');
    expect(request['grantVersion'], 7);
    expect(request['value'], containsPair('numberValue', 220));
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      previous,
    );
    await finish(t);
  });

  testWidgets('Ja/Nein und Werte direkt in der Habitliste erfassen', (t) async {
    await includeHabits();
    await show(t, width: 320);
    expect(find.text('Lüften'), findsNothing);
    await t.tap(find.text('Habits').first);
    await t.pumpAndSettle();
    expect(find.text('0/2 erfasst'), findsOneWidget);
    expect(find.byType(TaskCard), findsNWidgets(2));
    expect(find.text('Frische Luft?'), findsOneWidget);
    expect(find.text('Einkaufen'), findsNothing);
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
  test(
    'Neue Projektaufgabe sendet genau einen Beitrag ohne lokale Kopie',
    () async {
      final before = await db.select(db.aufgaben).get();
      final target = SharedProjectTarget(
        SharingScope(sync: sync, child: const SizedBox()),
        'home',
        'home-access',
        'anna',
        'Zuhause',
        3,
      );
      await target.create(
        (repository, id) => repository.createTask(
          name: 'Brot',
          beschreibung: '',
          erfassungsmodus: 'checkbox',
          projectId: id,
          taskType: 'task',
          recurrence: 'none',
        ),
      );
      expect(await db.select(db.aufgaben).get(), before);
      final message = sync.requests.single;
      expect(message['action'], 'createProjectContent');
      expect(message['grantVersion'], 3);
      final changes = (message['changes'] as List).cast<Map>();
      expect(
        changes.map((c) => c['table']),
        containsAll(['aufgaben', 'task_entries', 'task_definition_versions']),
      );
      expect(
        changes.firstWhere(
          (c) => c['table'] == 'aufgaben',
        )['after']['project_id'],
        'home',
      );
      await db.close();
    },
  );
  testWidgets(
    'Empfangenes Projekt öffnet die vollständige Erstellung, Leserechte bleiben gesperrt',
    (t) async {
      await show(t, project: true);
      await t.tap(find.text('Urlaub'));
      await t.pumpAndSettle();
      expect(find.text('Aufgabe oder Habit erstellen'), findsNothing);
      expect(
        find.text('Eigene Inhalte kopieren oder verschieben'),
        findsNothing,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.text('Zuhause'));
      await t.pumpAndSettle();
      await t.tap(find.text('Aufgabe oder Habit erstellen'));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('create-task-name')),
        'Gemeinsame Aufgabe',
      );
      await t.tap(find.byKey(const ValueKey('create-task-save')));
      await t.pumpAndSettle();
      expect(sync.requests.single['action'], 'createProjectContent');
      expect(sync.requests.single['grantId'], 'home-access');
      expect((await db.select(db.aufgaben).getSingle()).name, 'Paket abholen');
      await finish(t);
    },
  );
  testWidgets(
    'Bearbeiten bietet das gemeinsame Ziel mit ausgewählter eigener Aufgabe an',
    (t) async {
      final task = await db.select(db.aufgaben).getSingle();
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => SharingScope(sync: sync, child: child!),
          home: TaskEditScreen(
            task: task,
            repository: tasks,
            projectRepository: projects,
          ),
        ),
      );
      await t.pumpAndSettle();
      final transfer = find.text('In eine Freigabe kopieren oder verschieben');
      await t.scrollUntilVisible(
        transfer,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(transfer);
      await t.tap(transfer);
      await t.pumpAndSettle();
      expect(find.text('Urlaub'), findsNothing);
      expect(find.text('Zuhause'), findsOneWidget);
      await t.tap(find.text('Zuhause'));
      await t.pumpAndSettle();
      expect(find.text('Verschieben'), findsOneWidget);
      expect(find.text('Paket abholen'), findsWidgets);
      await t.tap(find.text('Verschieben'));
      await t.pumpAndSettle();
      expect(find.textContaining('Projekteigentümer'), findsOneWidget);
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(sync.requests, isEmpty);
      expect(await db.select(db.aufgaben).getSingle(), task);
      await finish(t);
    },
  );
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
      expect(find.text('Aufgabe oder Habit erstellen'), findsOneWidget);
      expect(
        find.text('Eigene Inhalte kopieren oder verschieben'),
        findsOneWidget,
      );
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
