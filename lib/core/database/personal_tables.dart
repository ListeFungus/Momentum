// The personal backup format is versioned independently of the local database.
// Additions to the database are excluded unless the backup contract admits them.
const personalSchemaVersion = 30;

/// Compatibility for complete rows written before categories or early work.
/// The legacy container id is also the Firebase grant id and must be kept.
void restoreContainerDefaults(
  String table,
  Map<String, Object?> row, {
  bool hasGoal = false,
}) {
  if (table == 'projects' && !row.containsKey('is_category')) {
    row['is_category'] = hasGoal ? 0 : 1;
    row['category_id'] = null;
  }
  if (const {'projects', 'aufgaben', 'task_value_bundles'}.contains(table)) {
    row.putIfAbsent('is_private', () => 0);
  }
  if (table == 'aufgaben') row.putIfAbsent('allow_early_completion', () => 0);
}

const personalTables = <String, int>{
  'projects': 22,
  'aufgaben': 22,
  'task_definition_versions': 22,
  'task_entries': 22,
  'task_entry_values': 22,
  'task_value_bundles': 22,
  'task_value_bundle_versions': 22,
  'task_card_metric_preferences': 22,
  'task_pending_definition_changes': 22,
  'task_project_assignment_changes': 22,
  'task_correction_operations': 22,
  'task_correction_items': 22,
  'task_planning_interruptions': 22,
  'entity_deletion_markers': 22,
  'project_deletion_batches': 22,
  'project_deletion_batch_items': 22,
  'card_display_settings': 23,
  'card_expansion_preferences': 23,
  'calendar_settings': 24,
  'task_type_changes': 25,
  'task_display_groups': 26,
  'task_display_group_members': 26,
  'project_goal_plans': 27,
  'project_goal_readings': 27,
  'feature_records': 30,
};
