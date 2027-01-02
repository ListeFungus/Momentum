import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  // Backup validation intentionally opens a separate in-memory database.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final day = DateTime(2026, 12, 30);
  const all = ProjectGoalPlan(
    goals: [
      ProjectGoal(id: 'todo', title: 'Alles', kind: ProjectGoalKind.tasks),
    ],
  );
  final invalid = throwsA(isA<GoalProblem>());
  test(
    'v27 keeps old IDs, archive, tasks and goal plans. Journal picks up new fields',
    () async {
      final dir = await Directory.systemTemp.createTemp('category-test-');
      final file = File('${dir.path}/old.sqlite');
      var db = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      await db.customStatement(
        "INSERT INTO projects(id,name) VALUES ('old','Reise'),('saved','Schule'),('goal','Zertifikat')",
      );
      final repo = ProjectRepository(db, now: () => day);
      await repo.archiveProject('saved');
      await repo.goals.save('goal', all, revision: 0);
      await AufgabenRepository(db, now: () => day).createTask(
        name: 'Buchen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: 'old',
      );
      final task = await db.select(db.aufgaben).getSingle();
      final entries = await db.select(db.taskEntries).get();
      await db.close();
      final raw = sqlite3.open(file.path);
      for (final table in ['projects', 'aufgaben', 'task_value_bundles']) {
        raw.execute('ALTER TABLE $table DROP COLUMN is_private');
      }
      raw.execute('ALTER TABLE projects DROP COLUMN category_id');
      raw.execute('ALTER TABLE projects DROP COLUMN is_category');
      raw.execute(
        'CREATE TRIGGER sync_aufgaben_update AFTER UPDATE ON aufgaben BEGIN SELECT 1; END',
      );
      raw.execute('PRAGMA user_version=27');
      raw.dispose();
      db = AppDatabase.forTesting(NativeDatabase(file), account: true);
      final journal = await db.accountJournal();
      final upgraded = ProjectRepository(db, now: () => day);
      expect(
        (await upgraded.watchArchivedProjects().first).single.isCategory,
        isTrue,
      );
      expect(
        {
          for (final row in await upgraded.watchProjects().first)
            row.id: row.isCategory,
        },
        {'old': true, 'goal': false},
      );
      expect(await db.select(db.aufgaben).getSingle(), task);
      expect(await db.select(db.taskEntries).get(), entries);
      expect(
        (await upgraded.goals.load('goal')).plan.goals.single.title,
        'Alles',
      );
      await upgraded.visibility.setPrivate(
        projectId: 'old',
        id: task.id,
        bundle: false,
        value: true,
      );
      expect(
        (await journal.nextOperation()).any(
          (c) => c.table == 'aufgaben' && c.after?['is_private'] == 1,
        ),
        isTrue,
      );
      expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    },
  );

  late AppDatabase db;
  late ProjectRepository repo;
  Future<void> prepare() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    repo = ProjectRepository(db, now: () => day);
    await db.customStatement(
      "INSERT INTO projects(id,name,is_category) VALUES ('c','Gesundheit',1),('p','Lauf',0)",
    );
  }

  Future<void> move(String id, String? parent, {bool hidden = false}) =>
      repo.updateProject(
        projectId: id,
        name: 'Test',
        description: '',
        colorHex: '#345678',
        categoryId: Value(parent),
        isPrivate: hidden,
      );
  Future<String> createTask(String name, {bool hidden = false}) async {
    await AufgabenRepository(db, now: () => day).createTask(
      name: name,
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: 'p',
      taskType: 'task',
      recurrence: 'none',
      isPrivate: hidden,
    );
    return (await db.select(db.aufgaben).get())
        .singleWhere((t) => t.name == name)
        .id;
  }

  test(
    'Only a category can have child projects, only a project can have goals',
    () async {
      await prepare();
      await expectLater(move('c', 'c'), invalid);
      await expectLater(move('p', 'p'), invalid);
      await expectLater(repo.goals.save('c', all, revision: 0), invalid);
      await move('p', 'c', hidden: true);
      await repo.goals.save('p', all, revision: 0);
      final task = await createTask('Start');
      final backup = BackupService(db);
      await backup.restore(await backup.prepare(await backup.export()));
      final p = (await repo.watchChildren('c').first).single;
      expect(p.id, 'p');
      expect(p.isPrivate, isTrue);
      expect((await db.select(db.aufgaben).getSingle()).id, task);
      await repo.deleteProject('c');
      await repo.purgeProject('c');
      final child = (await repo.watchProjects().first).single;
      expect(child.categoryId, isNull);
      expect(child.isPrivate, isTrue);
      expect((await db.select(db.aufgaben).getSingle()).projectId, 'p');
      expect((await repo.goals.load('p')).plan.goals, hasLength(1));
    },
  );
  test(
    'Private tasks stay out of public totals, explicit goal sources cannot be made private',
    () async {
      await prepare();
      await move('p', 'c');
      final visible = await createTask('Wettkampf');
      final hidden = await createTask('Privater Termin', hidden: true);
      await repo.goals.save('p', all, revision: 0);
      final state = await repo.goals.load('p');
      expect(state.result.scores.single.value, '0 von 2 erledigt');
      final public = ProjectGoalResult.fromJson(
        jsonDecode(state.sharedProjection()['result'] as String),
      );
      expect(public.scores.single.value, '0 von 1 erledigt');
      ProjectGoalPlan selected(String source) => ProjectGoalPlan(
        goals: [
          ProjectGoal(
            id: 'task',
            title: 'Finish',
            kind: ProjectGoalKind.tasks,
            sources: [source],
          ),
        ],
      );
      await expectLater(
        repo.goals.save('p', selected(hidden), revision: 1),
        invalid,
      );
      await repo.goals.save('p', selected(visible), revision: 1);
      await db.customStatement(
        "INSERT INTO projects(id,name,is_private) VALUES ('private','Nur ich',1)",
      );
      await expectLater(
        AufgabenRepository(db, now: () => day).assignTaskProjectFromDate(
          taskId: visible,
          projectId: 'private',
          effectiveDate: day,
        ),
        invalid,
      );
      expect((await repo.watchGoalSources('p').first).map((t) => t.id), [
        visible,
      ]);
      await expectLater(
        repo.visibility.setPrivate(
          projectId: 'p',
          id: visible,
          bundle: false,
          value: true,
        ),
        invalid,
      );
      await expectLater(
        repo.visibility.setPrivate(
          projectId: 'c',
          id: visible,
          bundle: false,
          value: true,
        ),
        invalid,
      );
      expect(
        (await db.select(db.aufgaben).get())
            .singleWhere((t) => t.id == visible)
            .isPrivate,
        isFalse,
      );
    },
  );
}
