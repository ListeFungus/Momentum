import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' hide Session;
import 'package:tracking_app/local_store.dart';
import 'package:tracking_app/main.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  test('SQLite v1 auf v2, Prozessneustart, Sicherung und Umkehrung', () {
    final temp = Directory.systemTemp.createTempSync('tracking_test_');
    addTearDown(() => temp.deleteSync(recursive: true));
    final path = '${temp.path}/diary.sqlite';
    final db = sqlite3.open(path);
    db.execute(
      'CREATE TABLE workouts (id TEXT PRIMARY KEY NOT NULL, payload TEXT NOT NULL)',
    );
    db.userVersion = 1;
    final s = Session(
      '2026-04-02',
      entries: [
        Activity(library.first, [const Effort(kg: 30.5, reps: 5)]),
      ],
    );
    final r = Journal().update('s.${s.id}', s).records.values.single;
    db.execute('INSERT INTO workouts VALUES (?,?)', [
      r.key,
      jsonEncode(r.toJson()),
    ]);
    db.dispose();
    final store = LocalStore(sqlite3.open(path));
    expect(store.db.userVersion, 2);
    final d = Diary(store);
    expect(d.data.draft!.count, 1);
    d.saveSession(d.data.draft!.change(finished: true));
    final bytes = d.data.backup();
    store.db.dispose();
    final again = LocalStore(sqlite3.open(path));
    addTearDown(again.db.dispose);
    expect(again.load().history.single.entries.single.sets.single.kg, 30.5);
    again.replace(Journal());
    expect(again.load().records, isEmpty);
    expect(again.hasPrevious, isTrue);
    again.replace(again.previous()!);
    expect(again.load().backup(), bytes);
    again.db.execute(
      "CREATE TRIGGER broken BEFORE INSERT ON workouts BEGIN SELECT RAISE(ABORT,'no'); END",
    );
    expect(
      () => again.replace(Journal.restore(bytes)),
      throwsA(isA<SqliteException>()),
    );
    expect(again.load().backup(), bytes);
  });
  test('Unbekannte neuere Datenbank wird nicht zurückgesetzt', () {
    final db = sqlite3.openInMemory();
    db.userVersion = 3;
    expect(() => LocalStore(db), throwsUnsupportedError);
  });
  testWidgets('Systemtheme und kompakte Darstellung', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final store = LocalStore(sqlite3.openInMemory());
    addTearDown(store.db.dispose);
    final platform = t.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await t.pumpWidget(TrackingApp(open: () async => store));
    await t.pumpAndSettle();
    final view = find.byType(WorkoutTrackingView);
    expect(Theme.of(t.element(view)).brightness, Brightness.light);
    expect(find.text('Was liegt lange zurück?'), findsOneWidget);
    platform.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(Theme.of(t.element(view)).brightness, Brightness.dark);
    await t.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Übungen'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Übung erstellen'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Eigene Übung');
    await t.tap(find.text('Übung speichern'));
    await t.pumpAndSettle();
    expect(store.load().exercises.last.name, 'Eigene Übung');
    await t.pumpWidget(const SizedBox());
  });
}
