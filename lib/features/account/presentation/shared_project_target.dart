import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/features/account/presentation/content_transfer_dialog.dart';
import 'package:momentum/features/account/presentation/sharing_scope.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';

class SharedProjectTarget {
  const SharedProjectTarget(
    this.scope,
    this.id,
    this.grant,
    this.owner,
    this.name,
    this.version,
  );
  final SharingScope scope;
  final String id, grant, owner, name;
  final int version;

  /// Build a complete task graph in isolation. Never attach a foreign project
  /// to a local row or enqueue it as an ordinary personal write.
  Future<void> create(
    Future<void> Function(AufgabenRepository, String) save,
  ) async {
    final scratch = AppDatabase.forTesting(
      NativeDatabase.memory(),
      account: true,
    );
    try {
      final journal = await scratch.accountJournal();
      await scratch.customStatement(
        'INSERT INTO projects (id, name) VALUES (?, ?)',
        [id, name],
      );
      await journal.acknowledge(
        (await journal.nextOperation()).first.operationId,
      );
      await save(AufgabenRepository(scratch), id);
      final changes = await journal.nextOperation();
      final operation = changes.first.operationId;
      await scope.sync.queueSharingRequest(operation, {
        'action': 'createProjectContent',
        'projectId': id,
        'grantId': grant,
        'grantVersion': version,
        'operation': operation,
        'changes': [
          for (final change in changes)
            {
              'table': change.table,
              'key': change.key,
              'before': null,
              'after': transferAccountRow(
                change.table,
                change.after,
                upload: true,
              ),
            },
        ],
      });
    } finally {
      await scratch.close();
    }
  }

  Future<void> transfer(BuildContext context, {String? taskId}) =>
      showDialog<void>(
        context: context,
        builder:
            (_) => ContentTransferDialog(
              scope: scope,
              owner: owner,
              grant: grant,
              project: id,
              projectName: name,
              initialTaskId: taskId,
            ),
      );
}

Future<SharedProjectTarget?> chooseSharedProject(BuildContext context) async {
  final scope = SharingScope.maybeOf(context);
  if (scope == null) return null;
  final data = scope.sync.sharedDay(dayKey(DateTime.now()));
  return showModalBottomSheet<SharedProjectTarget>(
    context: context,
    showDragHandle: true,
    builder:
        (context) => SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: FutureBuilder<Map<String, dynamic>>(
            future: data,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Freigaben konnten nicht geladen werden.');
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              final projects =
                  (snapshot.data!['projects'] as List? ?? const [])
                      .whereType<Map>()
                      .where(
                        (p) =>
                            p['archived'] != true &&
                            p['rights']?['create'] == true,
                      )
                      .toList();
              return ListView(
                shrinkWrap: true,
                children: [
                  Text(
                    'Geteilte Kategorien und Projekte',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (projects.isEmpty)
                    const Text(
                      'Keine Freigaben mit dem Recht „Neue Inhalte erstellen“.',
                    ),
                  for (final p in projects)
                    ListTile(
                      leading: Icon(
                        p['isCategory'] == true
                            ? Icons.folder_outlined
                            : Icons.flag_outlined,
                      ),
                      title: Text(p['title'] as String),
                      subtitle: Text(
                        p['person'] ?? p['senderName'] ?? 'Geteilt',
                      ),
                      onTap:
                          () => Navigator.pop(
                            context,
                            SharedProjectTarget(
                              scope,
                              p['objectId'],
                              p['grantId'],
                              p['owner'],
                              p['title'],
                              (p['version'] as num).toInt(),
                            ),
                          ),
                    ),
                ],
              );
            },
          ),
        ),
  );
}
