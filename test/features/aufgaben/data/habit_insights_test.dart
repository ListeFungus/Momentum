import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/settings/local_preferences.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/unit_library.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle.dart';

void main() {
  final day = DateTime(2026, 10, 16);
  late AppDatabase db;
  late AufgabenRepository repo;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => day);
    await db.customStatement(
      "INSERT INTO projects (id,name) VALUES ('p','Test')",
    );
  });
  tearDown(() => db.close());
  Future<Aufgabe> tracking(
    String name, {
    String unit = 'kcal',
    bool required = false,
  }) async {
    await repo.createTask(
      name: name,
      beschreibung: 'privat',
      projectId: 'p',
      erfassungsmodus: 'value',
      valueType: 'number',
      valueUnitKey: 'custom',
      valueUnitLabel: unit,
      valueCommitment: required ? 'required' : 'pure_tracking',
    );
    return (db.select(db.aufgaben)
      ..where((t) => t.name.equals(name))).getSingle();
  }

  Future<void> record(Aufgabe t, double v) => repo.setTaskEntryValue(
    task: t,
    scheduledDate: day,
    valueType: 'number',
    numberValue: v,
  );

  test(
    'Analyse-JSON enthält Nullwerte und Umlaute ohne private Notizen, Restore lehnt es ab',
    () async {
      final task = await tracking('Äpfel', unit: 'Stück', required: true);
      await record(task, 0);
      await db.customStatement("UPDATE task_entries SET note = 'privat'");
      final service = BackupService(db);
      final before = await db.select(db.taskEntries).get();
      final bytes = await service.exportAnalysis();
      final text = utf8.decode(bytes);
      expect(text, isNot(contains('privat')));
      final json = jsonDecode(text);
      expect(json['einträge'].single['tag'], '2026-10-16');
      expect(json['einträge'].single['name'], 'Äpfel');
      expect(json['einträge'].single['zahl'], 0);
      expect(json['einträge'].single['einheit'], 'Stück');
      await expectLater(
        service.prepare(bytes),
        throwsA(isA<BackupException>()),
      );
      expect(await db.select(db.taskEntries).get(), before);
      await repo.ensureTaskInstancesUpToDate(date: DateTime(2026, 10, 17));
      final entries = await db.select(db.taskEntries).get();
      expect(entries, hasLength(2));
      expect((await db.select(db.taskEntryValues).getSingle()).numberValue, 0);
      expect(
        entries.singleWhere((e) => e.scheduledDate.day == 17).status,
        'pending',
      );
    },
  );

  test(
    'Messreihen, Bündel, Einheiten, Datenlücken und gespeicherte Reihenfolge',
    () async {
      final a = await tracking('Aufnahme'), b = await tracking('Verbrauch');
      final weight = await tracking('Gewicht', unit: 'kg');
      await repo.createValueBundle(
        name: 'Differenz',
        bundleType: TaskValueBundleType.difference,
        firstTaskId: a.id,
        secondTaskId: b.id,
        firstRoleLabel: 'A',
        secondRoleLabel: 'B',
        resultLabel: 'Saldo',
        validFrom: day,
      );
      await record(a, 1500);
      await record(b, 1300);
      await record(weight, 73.2);
      expect(await repo.customUnits(), ['kcal', 'kg']);
      final choices = await repo.measurementSources(null);
      final sources = [
        choices.singleWhere((c) => c.name == 'Gewicht'),
        choices.singleWhere((c) => c.bundle != null),
      ];
      final series = await repo.measurements(
        sources,
        DateTime(2026, 10, 10),
        day,
      );
      expect(series.first.points, {day: 73.2});
      expect(series.first.format(73.2), '73,2 kg');
      expect(series.last.points, {day: 200});
      expect(series.last.unit, 'kcal');
      expect(await repo.measurementSources('other'), isEmpty);
      final ids = sources.map((s) => s.id).toList();
      await repo.preferences.put('dashboard:p', {'selected': ids, 'days': 7});
      final after = await LocalPreferences(db).read('dashboard:p');
      expect(after['selected'], ids);
      expect(await LocalPreferences(db).read('dashboard:other'), isNull);
    },
  );

  test(
    'Hinweis nach zehn Kalendertagen, Null zählt, kein Pflichttermin',
    () async {
      final t = await tracking('Messung');
      await repo.setReminderInterval(t.id, 10);
      final after = DateTime(2026, 10, 26);
      expect(await repo.dueMeasurements(DateTime(2026, 10, 25)).first, isEmpty);
      expect(await repo.dueMeasurements(after).first, ['Messung']);
      expect(await db.select(db.taskEntries).get(), isEmpty);
      await record(t, 0);
      final later = AufgabenRepository(db, now: () => after);
      await later.setTaskEntryValue(
        task: t,
        scheduledDate: after,
        valueType: 'number',
        numberValue: 0,
      );
      expect(await later.dueMeasurements(after).first, isEmpty);
      await later.setReminderInterval(t.id, null);
      expect(
        await later.dueMeasurements(DateTime(2026, 11, 26)).first,
        isEmpty,
      );
      expect(await db.select(db.taskEntries).get(), hasLength(2));
    },
  );

  test('Erfolgsserien berücksichtigen geplante Tage und Nachträge', () async {
    await repo.createTask(
      name: 'Regelmäßig',
      beschreibung: '',
      projectId: null,
      erfassungsmodus: 'three_state',
      startDate: DateTime(2026, 10, 11),
    );
    final task = await db.select(db.aufgaben).getSingle();
    await repo.ensureTaskInstancesUpToDate();
    for (final d in [11, 12, 14, 15]) {
      await repo.setBooleanHabitValue(
        task: task,
        scheduledDate: DateTime(2026, 10, d),
        value: true,
      );
    }
    final stats = await repo.watchStreak(task.id).first;
    expect((stats.current, stats.longest, stats.breaks), (2, 2, 1));
    expect(stats.lastBreak?.day, 13);
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: DateTime(2026, 10, 13),
      value: true,
    );
    expect((await repo.watchStreak(task.id).first).current, 5);
  });
  test(
    'Einheiten behalten ihre ID und lassen frühere Messungen unberührt',
    () async {
      final lib = UnitLibrary(repo.preferences);
      await lib.save('Treppenstufen', 'Stufen');
      final id = (await lib.all()).single.id;
      await expectLater(lib.save('Stufe', 'Stufen'), throwsArgumentError);
      final task = await tracking('Treppen', unit: 'Stufen');
      await record(task, 125);
      await lib.save('Treppen', 'Etagen', id: id);
      expect((await lib.all()).single.id, id);
      await lib.remove(id);
      expect(await lib.all(), isEmpty);
      final value = await db.select(db.taskEntryValues).getSingle();
      expect(value.numberValue, 125);
      expect(value.unitLabel, 'Stufen');
      expect(await repo.customUnits(), ['Stufen']);
    },
  );
  test('Tagesbudget warnt erst oberhalb der aktivierten Grenzen', () async {
    expect((await repo.preferences.budget).warning([30, 60]), isNull);
    await repo.preferences.put('budget', {'tasks': 2, 'minutes': 60});
    final budget = await LocalPreferences(db).budget;
    expect(budget.warning([null, 60]), isNull);
    expect(budget.warning([null, null, null]), '3 von 2 Aufgaben');
    expect(budget.warning([30, 31]), '61 von 60 Min.');
    expect(
      budget.warning([60, 20, null]),
      contains('3 von 2 Aufgaben · 80 von 60 Min.'),
    );
  });
}
