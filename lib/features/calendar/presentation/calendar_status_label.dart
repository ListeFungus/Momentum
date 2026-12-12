import 'package:momentum/features/aufgaben/data/task_entry_status.dart';

String calendarStatusLabel(String? status) => switch (status) {
  null => 'Vorschau',
  TaskEntryStatus.pending => 'Offen',
  TaskEntryStatus.success => 'Erledigt',
  TaskEntryStatus.failure => 'Nicht erledigt',
  TaskEntryStatus.noEntry => 'Kein Eintrag',
  TaskEntryStatus.recorded => 'Erfasst',
  _ => 'Unbekannter Status',
};
