import 'dart:io';

import 'package:momentum/core/firebase/spark_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/core/backup/backup_service.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    required this.service,
    required this.onRestore,
    this.canReplace = true,
    super.key,
  });
  final BackupService service;
  final Future<void> Function(PreparedBackup) onRestore;
  final bool canReplace;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  String? _message;
  bool _isError = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(() {
          _isError = true;
          _message = switch (error) {
            BackupException() => error.message,
            SparkException(code: 'aborted') =>
              'Der Kontobestand hat sich verändert. Beende die laufende Übernahme unter Konto & Synchronisierung und prüfe die Datei erneut.',
            SparkException(code: 'failed-precondition') =>
              'Ein Teil der Sicherung verweist auf Daten, die im Konto fehlen oder gelöscht wurden. Prüfe die Übernahme unter Konto & Synchronisierung.',
            SparkException() =>
              'Der Kontoabgleich wurde unterbrochen. Prüfe die Verbindung und setze die Übernahme unter Konto & Synchronisierung fort.',
            _ =>
              'Die Datei konnte nicht verarbeitet werden. Bitte Speicherort und freien Speicher prüfen und erneut versuchen.',
          };
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export({bool analysis = false}) => _run(() async {
    final bytes =
        analysis
            ? await widget.service.exportAnalysis()
            : await widget.service.export();
    final stamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final path = await FilePicker.platform.saveFile(
      dialogTitle:
          analysis
              ? 'Daten für die Auswertung speichern'
              : 'Sicherung speichern',
      fileName:
          analysis ? 'momentum-analyse-$stamp.json' : 'momentum-$stamp.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: bytes,
    );
    if (path == null) return;
    // The mobile picker writes the bytes through the system document provider;
    // desktop implementations return a path for the caller to write.
    if (!Platform.isAndroid && !Platform.isIOS) {
      await File(path).writeAsBytes(bytes, flush: true);
    }
    if (mounted) {
      setState(
        () =>
            _message =
                analysis
                    ? 'Analysedatei gespeichert.'
                    : 'Sicherung gespeichert. Bewahre eine Kopie auch außerhalb dieses Handys auf.',
      );
    }
  });

  Future<void> _import() => _run(() async {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: false,
    );
    if (selection == null) return;
    final file = selection.files.single;
    if (file.size > BackupService.maxFileBytes) {
      throw const BackupException('Die Sicherungsdatei ist größer als 50 MB.');
    }
    final bytes = await file.xFile.readAsBytes();
    final backup = await widget.service.prepare(bytes);
    if (!mounted) return;
    final date = backup.createdAt.toLocal();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: Text(
              widget.canReplace
                  ? 'Gesamten Bestand ersetzen?'
                  : 'Sicherung ins Konto übernehmen?',
            ),
            content: SingleChildScrollView(
              child: Text(
                'Sicherung vom ${date.day}.${date.month}.${date.year}, '
                '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}\n'
                '${backup.taskCount} Aufgaben/Habits · ${backup.entryCount} Einträge\n\n'
                '${backup.hasAmbiguousDays ? "Einige Einträge haben keine eindeutige Tageszuordnung. Bei einer anderen Zeitzone können sie am falschen Tag erscheinen. Stelle die ursprüngliche Zeitzone ein und prüfe die Sicherung erneut.\n\n" : ""}'
                '${widget.canReplace ? 'Alle aktuellen Daten werden durch diese Sicherung ersetzt. Seitdem neu erfasste Daten gehen dabei verloren. Exportiere bei Bedarf zuerst deinen aktuellen Stand. Danach öffnet sich die Startseite.' : 'Momentum fügt neue Inhalte hinzu. Der aktuelle Stand bekannter Inhalte, Löschungen und Freigaben gelten weiter. Gleichnamige Inhalte können als getrennte Aufgaben erscheinen.'}',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  widget.canReplace ? 'Bestand ersetzen' : 'Übernehmen',
                ),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    await widget.onRestore(backup);
    if (mounted) {
      setState(
        () =>
            _message =
                widget.canReplace
                    ? 'Sicherung wiederhergestellt.'
                    : 'Übernahme bestätigt. Momentum gleicht den Bestand ab.',
      );
    }
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Import & Export'),
        automaticallyImplyLeading: !_busy,
      ),
      body: ListView(
        padding: MomentumSpacing.formInsets(context),
        children: [
          Text(
            'Deine Datensicherung',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const Text(
            'Eine Datei für deinen vollständigen Momentum-Bestand – inklusive Einträgen, Historie, Projekten und Papierkorb.',
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Sicherung exportieren'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _import,
            icon: const Icon(Icons.restore_outlined),
            label: const Text('Sicherung importieren'),
          ),
          const SizedBox(height: 20),
          Text(
            widget.canReplace
                ? 'Die Datei ist unverschlüsselt. Speichere sie an einem Ort, auf den nur berechtigte Personen Zugriff haben. Ein Import ersetzt den gesamten Bestand; es werden keine Daten zusammengeführt.'
                : 'Die Datei ist unverschlüsselt. Die Übernahme fügt dem Konto neue Inhalte hinzu. Aktuelle Kontodaten und Freigaben behalten ihren Stand.',
          ),
          const Divider(height: 40),
          Text(
            'Daten auswerten',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Lesbare JSON-Datei mit eigenen Aufgaben, Habits, Projekten und allen gespeicherten Einträgen samt Werten und Einheiten. Ohne Papierkorb und private Notizen. Die Datei ist unverschlüsselt und eignet sich nur für die Auswertung.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _export(analysis: true),
            icon: const Icon(Icons.data_object),
            label: const Text('Analysedaten exportieren'),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: LinearProgressIndicator(),
            ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _message!,
                  style: TextStyle(
                    color:
                        _isError ? Theme.of(context).colorScheme.error : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
