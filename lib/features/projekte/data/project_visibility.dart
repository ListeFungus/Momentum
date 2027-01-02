import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'project_goals.dart';

/// The flag belongs to the original item and follows subsequent assignments.
/// Visibility is independent of task definition versions and entry history.
class ProjectVisibility {
  ProjectVisibility(this._db);
  final AppDatabase _db;

  Future<void> checkParent(String? categoryId) async {
    if (categoryId == null) return;
    final p =
        await (_db.select(_db.projects)
          ..where((p) => p.id.equals(categoryId))).getSingleOrNull();
    if (p == null ||
        !p.isCategory ||
        p.trashedAt != null ||
        p.deletedAt != null ||
        p.archivedAt != null) {
      throw const GoalProblem('Wähle eine aktive Kategorie.');
    }
  }

  Future<void> checkSources(
    Iterable<String> ids, {
    String? exceptProject,
  }) async {
    final hidden = ids.toSet();
    if (hidden.isEmpty) return;
    for (final plan in await _db.select(_db.projectGoalPlans).get()) {
      if (plan.projectId == exceptProject) continue;
      final goals = ProjectGoalPlan.decode(plan.configuration).goals;
      for (final goal in goals) {
        if (goal.sources.any(hidden.contains)) {
          throw GoalProblem(
            '„${goal.title}“ nutzt diese Quelle. Löse zuerst die Verknüpfung im Projektziel.',
          );
        }
      }
    }
  }

  Future<void> setPrivate({
    required String? projectId,
    required String id,
    required bool bundle,
    required bool value,
  }) => _db.transaction(() async {
    if (projectId != null) {
      final project =
          await (_db.select(_db.projects)
            ..where((p) => p.id.equals(projectId))).getSingleOrNull();
      if (project == null ||
          project.archivedAt != null ||
          project.trashedAt != null ||
          project.deletedAt != null ||
          project.isPrivate) {
        throw const GoalProblem(
          'Die Sichtbarkeit kann nur in einer aktiven, nicht bereits privaten Zuordnung geändert werden.',
        );
      }
    }
    int changed;
    if (bundle) {
      changed = await (_db.update(_db.taskValueBundles)..where(
        (b) =>
            b.id.equals(id) &
            (projectId == null
                ? b.projectId.isNull()
                : b.projectId.equals(projectId)) &
            b.trashedAt.isNull(),
      )).write(TaskValueBundlesCompanion(isPrivate: Value(value)));
    } else {
      if (value) await checkSources([id]);
      changed = await (_db.update(_db.aufgaben)..where(
        (t) =>
            t.id.equals(id) &
            (projectId == null
                ? t.projectId.isNull()
                : t.projectId.equals(projectId)) &
            t.trashedAt.isNull(),
      )).write(AufgabenCompanion(isPrivate: Value(value)));
    }
    if (changed != 1) {
      throw const GoalProblem(
        'Die Zuordnung hat sich geändert. Öffne den Inhalt erneut.',
      );
    }
  });
}
