import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/project_create_screen.dart';
import 'package:momentum/features/projekte/presentation/project_detail_screen.dart';
import 'package:momentum/features/projekte/presentation/project_edit_screen.dart';
import 'project_completion_test.dart' show refresh;

void main() {
  late AppDatabase db;
  late ProjectRepository repo;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ProjectRepository(db);
    await repo.createProject(
      name: 'Gesundheit',
      description: '',
      colorHex: '#345678',
      taskIds: {},
      isCategory: true,
    );
  });
  Future<void> tap(WidgetTester t, String label) async {
    final item = find.text(label).last;
    await t.ensureVisible(item);
    await t.pumpAndSettle();
    await t.tap(item);
    await refresh(t);
  }

  testWidgets('Category shows tasks, lock and projects without a goals tab', (
    t,
  ) async {
    final id = (await db.select(db.projects).getSingle()).id;
    final tasks = AufgabenRepository(db);
    await repo.createProject(
      name: 'Volkslauf',
      description: '',
      colorHex: '#345678',
      taskIds: {},
      categoryId: id,
    );
    await tasks.createTask(
      name: 'Trinken',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: id,
    );
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 840);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: ProjectDetailScreen(
          projectId: id,
          repository: repo,
          aufgabenRepository: tasks,
        ),
      ),
    );
    await refresh(t);
    expect(find.text('Volkslauf'), findsOneWidget);
    expect(find.text('Ziele'), findsNothing);
    await tap(t, 'Sichtbarkeit');
    await tap(t, 'Privat machen');
    expect(find.text('Privat'), findsOneWidget);
    expect(
      await t.runAsync(
        () async => (await db.select(db.aufgaben).getSingle()).isPrivate,
      ),
      isTrue,
    );
    await tap(t, 'Privat');
    await tap(t, 'Freigaben übernehmen');
    expect(find.text('Sichtbarkeit'), findsOneWidget);
    await tap(t, 'Volkslauf');
    expect(find.text('Ziele'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await refresh(t);
    await db.close();
  });
  testWidgets('Category creation and edit never offer a goal plan or parent', (
    t,
  ) async {
    final c = (await db.select(db.projects).getSingle());
    for (final screen in [
      ProjectCreateScreen(repository: repo, category: true),
      ProjectEditScreen(repository: repo, project: c),
    ]) {
      await t.pumpWidget(MaterialApp(home: screen));
      await refresh(t);
      expect(find.text('Kategoriename'), findsOneWidget);
      expect(find.text('Privates Projekt'), findsNothing);
      expect(find.text('Projektziele'), findsNothing);
      await t.pumpWidget(const SizedBox.shrink());
      await refresh(t);
    }
    await db.close();
  });
}
