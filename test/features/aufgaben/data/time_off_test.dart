import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';

void main() {
  test(
    'Neue Routinen ab Zuordnung nur persönlich, Ausnahmen über Vorlagen-ID',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.customStatement(
        "INSERT INTO projects(id,name) VALUES ('p','Haushalt')",
      );
      final repo = AufgabenRepository(db, now: () => DateTime(2027, 7, 9));
      final template = TimeOffSelection(groups: {'p'});
      await template.save(db, 't1');
      await template.save(db, 't2');
      await TimeOffPeriod(
        id: 'trip',
        templateId: 't1',
        name: 'Urlaub',
        rules: template,
        sharedGroups: {'p'},
        from: DateTime(2027, 7, 8),
        through: DateTime(2027, 7, 10),
        tasks: {},
      ).write(db);
      Future<String> create(String name, String optOut) async {
        await repo.createTask(
          name: name,
          beschreibung: '',
          projectId: 'p',
          taskType: 'task',
          erfassungsmodus: 'checkbox',
          timeOffChoices: {optOut: false},
        );
        return (await db.select(db.aufgaben).get())
            .singleWhere((t) => t.name == name)
            .id;
      }

      final auto = await create('Küche', 't2');
      final skipped = await create('Bad', 't1');
      final index = await TimeOffIndex.load(db);
      expect(index.excludes(auto, DateTime(2027, 7, 8)), isFalse);
      expect(index.personalOnly(auto, repo.today), isTrue);
      expect(index.excludes(auto, repo.today, shared: true), isFalse);
      expect(index.excludes(skipped, repo.today), isFalse);
    },
  );
  test(
    'inclusive dates, personal scope, overlapping periods and resuming',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final day = DateTime(2027, 7, 5);
      final period = TimeOffPeriod(
        id: 'a',
        name: 'Urlaub',
        from: day,
        through: DateTime(2027, 7, 11),
        tasks: {'abc', 'def'},
        shared: {'def'},
      );
      await period.write(db);
      final index = await TimeOffIndex.load(db);
      expect(index.excludes('abc', day), isTrue);
      expect(index.excludes('abc', day, shared: true), isFalse);
      expect(index.excludes('def', day, shared: true), isTrue);
      expect(index.excludes('def', DateTime(2027, 7, 11, 22)), isTrue);
      expect(index.label(DateTime(2027, 7, 12)), isNull);
      await TimeOffPeriod(
        id: 'b',
        name: 'Unterwegs',
        from: day,
        through: day,
        tasks: {'abc'},
      ).write(db);
      await period.remove(db);
      final remaining = await TimeOffIndex.load(db);
      expect(remaining.excludes('abc', day), isTrue);
      expect(remaining.excludes('def', day), isFalse);
      expect(remaining.label(day), 'Unterwegs');
    },
  );
}
