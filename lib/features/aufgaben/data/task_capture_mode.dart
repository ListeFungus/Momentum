import 'task_types.dart';

abstract final class TaskCaptureMode {
  static const checkbox = 'checkbox';
  static const threeState = 'three_state';
  static const value = 'value';

  static const values = {checkbox, threeState, value};

  // Older habits stored as checkboxes have the same two choices as newer
  // three-state habits, including a possible negative success direction.
  static bool usesYesNo(String mode, String type) =>
      mode == threeState || (mode == checkbox && type == TaskTypes.habit);
}
