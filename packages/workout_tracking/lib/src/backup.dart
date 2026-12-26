part of '../workout_tracking.dart';

class _BackupPage extends StatefulWidget {
  const _BackupPage(this.diary);
  final Diary diary;
  @override
  State<_BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<_BackupPage> {
  Diary get diary => widget.diary;
  bool busy = false;
  String? error;
  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              error =
                  e is FormatException
                      ? 'Sicherung ungültig oder zu neu. Wähle eine andere Datei. Dein Bestand bleibt erhalten.'
                      : 'Datei konnte nicht verarbeitet werden. Prüfe Speicherort und Zugriffsrechte.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String summary(Journal j) => [
    _count(j.history.length, 'Training', 'Trainings'),
    _count(j.exercises.length, 'Übung', 'Übungen'),
    if (j.draft != null) '1 Entwurf',
  ].join(' · ');
  Future<void> export() async {
    final bytes = diary.data.backup();
    Journal.restore(bytes);
    if (await diary.store.exportBytes(bytes) && mounted) {
      _message(context, 'Sicherung gespeichert.');
    }
  }

  Future<void> restore(bool previous) async {
    Journal? next;
    if (previous) {
      next = diary.store.previous();
    } else {
      final bytes = await diary.store.importBytes();
      if (bytes == null) return;
      next = Journal.restore(bytes);
    }
    if (!mounted || next == null) return;
    if (!await _ask(
          context,
          'Daten ersetzen?',
          'Auf dem Gerät\n${summary(diary.data)}\n\nAus der Sicherung\n${summary(next)}\n\nDer aktuelle Stand wird ersetzt. Du kannst genau diesen Schritt hier rückgängig machen.',
          'Ersetzen',
        ) ||
        !mounted) {
      return;
    }
    diary.restore(next);
    _message(context, 'Trainingsdaten wiederhergestellt.');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Datensicherung')),
      body: SafeArea(
        child: _narrow(
          ListView(
            padding: _insets,
            children: [
              Text('Auf diesem Gerät', style: context.fonts.titleLarge),
              _sm,
              Text(summary(diary.data)),
              _gap,
              _detail(
                context,
                'Deine Daten liegen lokal. Es gibt noch keinen Cloud-Abgleich. Sichere sie regelmäßig außerhalb der App, besonders vor einem Gerätewechsel oder einer Deinstallation.',
              ),
              _title(context, 'Sicherung erstellen'),
              _detail(
                context,
                'Die JSON-Datei enthält auch deine Notizen und ist unverschlüsselt. Wähle einen privaten Speicherort.',
              ),
              _gap,
              FilledButton.icon(
                onPressed: busy ? null : () => run(export),
                icon: const Icon(Icons.file_download_outlined),
                label: const Text('Sicherung speichern'),
              ),
              _gap,
              _title(context, 'Wiederherstellen'),
              _detail(
                context,
                'Wir prüfen die Datei vor dem Ersetzen und zeigen dir, was sie enthält.',
              ),
              _gap,
              OutlinedButton.icon(
                onPressed: busy ? null : () => run(() => restore(false)),
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Sicherung auswählen'),
              ),
              if (diary.store.hasPrevious)
                TextButton(
                  onPressed: busy ? null : () => run(() => restore(true)),
                  child: const Text('Vorigen Stand wiederherstellen'),
                ),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Text(error!, style: TextStyle(color: context.colors.error)),
            ],
          ),
        ),
      ),
    ),
  );
}
