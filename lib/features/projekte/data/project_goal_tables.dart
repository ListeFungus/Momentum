import 'package:drift/drift.dart';
import 'projects_table.dart';

/// The plan is one atomic configuration. Manual readings sync independently.
@DataClassName('StoredProjectGoals')
class ProjectGoalPlans extends Table {
  TextColumn get projectId =>
      text().references(Projects, #id, onDelete: KeyAction.cascade)();
  TextColumn get configuration => text()();
  TextColumn get completion => text().nullable()();
  // Drift resolves the reference on its generated table.
  // ignore: recursive_getters
  IntColumn get revision => integer().check(revision.isBiggerThanValue(0))();
  @override
  Set<Column<Object>> get primaryKey => {projectId};
}

@DataClassName('ProjectGoalReading')
class ProjectGoalReadings extends Table {
  TextColumn get id => text()();
  TextColumn get projectId =>
      text().references(
        ProjectGoalPlans,
        #projectId,
        onDelete: KeyAction.cascade,
      )();
  TextColumn get goalId => text()();
  TextColumn get day => text().withLength(min: 10, max: 10)();
  RealColumn get amount => real()();
  DateTimeColumn get createdAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}
