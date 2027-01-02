import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import '../data/time_off.dart';

class TimeOffField extends StatefulWidget {
  const TimeOffField({
    super.key,
    required this.db,
    required this.projectId,
    required this.changes,
    this.taskId,
  });
  final AppDatabase db;
  final String? projectId, taskId;
  final Map<String, bool> changes;
  @override
  State<TimeOffField> createState() => _TimeOffFieldState();
}

class _TimeOffFieldState extends State<TimeOffField> {
  late final _data = load();
  Future<(Map<String, TimeOffSelection>, Map<String, Project>)> load() async {
    return (
      await TimeOffSelection.load(widget.db),
      {
        for (final p in await widget.db.select(widget.db.projects).get())
          p.id: p,
      },
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snapshot) {
      if (snapshot.data == null || snapshot.data!.$1.isEmpty) {
        return const SizedBox.shrink();
      }
      final (rules, groups) = snapshot.data!;
      final parent = groups[widget.projectId];
      String? source(TimeOffSelection rule) =>
          rule.groups.contains(widget.projectId)
              ? parent?.name
              : rule.groups.contains(parent?.categoryId)
              ? groups[parent?.categoryId]?.name
              : null;
      bool enabled(String id) {
        final rule = rules[id]!;
        return widget.changes[id] ??
            (!rule.except.contains(widget.taskId) &&
                (rule.include.contains(widget.taskId) || source(rule) != null));
      }

      final picked =
          rules.entries
              .where((e) => enabled(e.key))
              .map((e) => e.value.name)
              .toList();
      return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Aussetzen bei'),
        subtitle: Text(
          picked.isEmpty ? 'Keine Auszeit ausgewählt' : picked.join(' · '),
        ),
        children: [
          for (final e in rules.entries)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(e.value.name),
              subtitle:
                  source(e.value) == null
                      ? null
                      : Text('Über ${source(e.value)}'),
              value: enabled(e.key),
              onChanged:
                  (v) => setState(() => widget.changes[e.key] = v == true),
            ),
        ],
      );
    },
  );
}
