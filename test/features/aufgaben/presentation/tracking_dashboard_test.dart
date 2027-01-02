import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/tracking_dashboard_screen.dart';

void main() {
  test(
    'Projektkonfiguration bleibt nach Schließen der lokalen SQLite-Datei erhalten',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'momentum_dashboard_test_',
      );
      final file = File('${dir.path}/dashboard.sqlite');
      final first = AppDatabase.forTesting(NativeDatabase(file));
      const data = {
        'days': 7,
        'selected': ['task:2', 'task:1'],
      };
      try {
        await AufgabenRepository(first).preferences.put('dashboard:p', data);
      } finally {
        await first.close();
      }
      final second = AppDatabase.forTesting(NativeDatabase(file));
      try {
        expect(
          await AufgabenRepository(second).preferences.read('dashboard:p'),
          data,
        );
      } finally {
        await second.close();
        await file.delete();
        await dir.delete();
      }
    },
  );
  late AppDatabase db;
  late AufgabenRepository repo;
  final today = DateTime(2026, 12, 30);
  Future<void> seed() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => today);
    await db.customStatement(
      "INSERT INTO projects (id,name) VALUES ('p','Beispiel')",
    );
    for (final n in ['A', 'B']) {
      await repo.createTask(
        name: n,
        beschreibung: '',
        erfassungsmodus: 'value',
        projectId: 'p',
        valueType: 'number',
        valueCommitment: 'pure_tracking',
        valueUnitKey: 'custom',
        valueUnitLabel: 'kg',
      );
      final task = (await db.select(db.aufgaben).get()).firstWhere(
        (e) => e.name == n,
      );
      await repo.setTaskEntryValue(
        task: task,
        scheduledDate: today,
        valueType: 'number',
        numberValue: n == 'A' ? 0 : 10,
      );
    }
  }

  testWidgets(
    'Projekt-Dashboard speichert Auswahl und Reihenfolge, zeigt 0 als Messwert',
    (t) async {
      await t.runAsync(seed);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 800);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(
        MaterialApp(
          home: TrackingDashboardScreen(repository: repo, projectId: 'p'),
        ),
      );
      await t.pumpAndSettle();
      await tap(find.text('Messreihen und Reihenfolge'));
      await tap(find.text('A'));
      await tap(find.text('B'));
      await tap(find.byTooltip('Nach oben'));
      await tap(find.text('Übernehmen'));
      await tap(find.text('7 Tage'));
      expect(find.text('Verlauf im Vergleich'), findsOneWidget);
      expect(find.text('0 kg'), findsWidgets);
      expect(find.text('10 kg'), findsWidgets);
      expect(
        t.getTopLeft(find.text('B').first).dy,
        lessThan(t.getTopLeft(find.text('A').first).dy),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      final saved = await repo.preferences.read('dashboard:p');
      expect(saved['days'], 7);
      expect(saved['selected'], hasLength(2));
      await db.close();
    },
  );
}
