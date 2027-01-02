# #12 · Kategorien von abschließbaren Projekten und Zielen trennen

## Ausgangspunkt und Entscheidung

[Issue #12](https://github.com/ListeFungus/Momentum/issues/12) und
[N10 der zweiten Testrunde](../phase_20_private_test/mobile_test_round_2_2026_10_11.md#n10--projekte-als-kategorien-neue-ebene-projekt--ziel)
beschreiben dauerhaft genutzte Kategorien wie Ernährung, einzelne Aufgaben und Habits
sowie abschließbare Vorhaben mit Zielen. Zum ursprünglichen Wunsch gehören auch
wiederholbare Durchläufe, bei denen frühere Messreihen erhalten bleiben.

Am 30. Dezember wurde für die Kategorien festgelegt, dass die bisherigen Projekte
Kategorien werden. Die bisherigen Versionen kannten keine Projekte mit Zielplan.
Eine Freigabe soll alle Inhalte einschließen. Einzelne Inhalte dürfen privat
bleiben, sofern die Ausnahme klar erkennbar ist und der Zugriff zuverlässig endet.
Für [Projektziele](project_goals_2026_12_30.md) gelten weiterhin der manuelle
Abschluss und die Freigabe der zum Projekt gehörenden Messwerte.

## Bedienung

- Unter **Projekte → Erstellen** stehen Kategorie und Projekt zur Wahl.
  Eine Kategorie kann direkt Aufgaben, Habits und Wertebündel enthalten.
  Unter **Projekt hinzufügen** in einer Kategorie ist die Zuordnung vorausgewählt.
  Bestehende Projekte lassen sich unter **Projekt bearbeiten → Kategorie** verschieben.
- Im Tagesfeed schließt der Filter für eine Kategorie auch die zugehörigen
  Projekte ein. Eine zusätzliche Einzelfreigabe erzeugt keine zweite Aufgabe.
  Die Analyse einer Kategorie folgt den direkt zugeordneten Inhalten und ihren
  zeitlichen Zuordnungen. Jedes Projekt hat seine eigene Auswertung.
- Der Freigabedialog erklärt, dass bestehende und neue Inhalte mit den
  gewählten Rechten geteilt werden. Dazu gehören die sichtbaren Projekte der
  Kategorie und ihre Ziele. Die Einstellung für den bisherigen Verlauf bleibt
  wirksam. In einem bereits geteilten Bereich gelten die Rechte sofort nach
  der Synchronisierung des neu zugeordneten Inhalts.
- Beim Anlegen eigener Inhalte lässt sich **Privat** vor dem Speichern wählen.
  Später führt **Sichtbarkeit → Privat machen** in der Übersicht zur gleichen
  Einstellung. Im Feed gibt es die Aktion auch im Kartenmenü. Ein Schloss markiert
  die Ausnahme. **Projekt bearbeiten → Privates Projekt** schützt das gesamte
  Vorhaben inklusive Zielen. Das Eigentümerkonto verwaltet die Sichtbarkeit.
- Beim Aufheben der Ausnahme greifen vorhandene Freigaben wieder, gegebenenfalls
  mit Verlauf. Das Schloss sperrt nach der Synchronisierung auch früher erteilte
  Einzelfreigaben. Alte Einladungen können den damaligen Titel enthalten.
  Bereits angezeigte oder kopierte Informationen und noch nicht synchronisierte
  Offlineansichten lassen sich nicht rückwirkend zurückholen.

## Technische Entscheidungen und Grenzen

- In Drift 28 bleiben IDs, Zuordnungen, Verlauf, Farben, Sortierung, Archiv und
  Papierkorb erhalten. Die Freigaben verwenden weiterhin den bisherigen Schlüssel.
  Beim ersten Öffnen nach dem Update werden alte Behälter als Kategorien markiert.
  Als Schutz für Zwischenstände bleibt ein bereits gespeicherter Projektzielplan
  mit seinem Projekt erhalten. Dasselbe gilt für alte Sicherungen und Kontodaten.
  Nach dem Update neu angelegte Projekte bleiben auch ohne Ziele Projekte.
- Ein Projekt hat höchstens eine Kategorie. Eine weitere Kategorieebene und
  Kategorien mit Zielplänen werden beim Schreiben abgewiesen. Für ein Ziel legt
  man ein Projekt an. Beim endgültigen Löschen einer Kategorie bleiben die
  Projekte mit ihren eigenen Inhalten erhalten. Die Löschoption für Inhalte
  bezieht sich nur auf direkte Zuordnungen.
- Ein privater Einzelinhalt behält sein Schloss bei einem Wechsel der Zuordnung.
  Der Schutz eines gesamten Projektes gilt während der Zugehörigkeit. Ein
  Wertebündel und seine eigenständigen Quellen haben eigene Sichtbarkeiten.
  Eine Berechnung braucht Zugriff auf beide Quellen. Private Quellen dürfen
  über die Bündelfreigabe keinen zusätzlichen Zugriff erhalten.
- Wenn ein Ziel eine Quelle ausdrücklich nutzt, nennt der Hinweis das Ziel.
  Die Verknüpfung muss zuerst gelöst werden. Ein Wechsel in ein privates
  Projekt darf keine verknüpfte Quelle an ein fremdes Projekt weitergeben.
  Ist das Ziel eines vorgeplanten Wechsels inzwischen privat und eine Quelle
  gebunden, entfällt der Wechsel. Nach dem Lösen der Verknüpfung lässt er
  sich neu einplanen.
- Bei „Alle Aufgaben“ wertet das Eigentümerkonto alle zugeordneten Aufgaben
  aus. Geteilte Summen berücksichtigen nur sichtbare Aufgaben. Ein eingefrorener
  Stand mit privaten Aufgaben erhält in der Freigabe keine Zahlenangabe.
- Zusatzrechte für eine Kategorie beruhen auf der bestehenden Projektfreigabe.
  Ein Kind verweist auf seine Kategorie. Der Zeitpunkt der Aufnahme begrenzt
  den Verlauf bei Freigaben ohne frühere Einträge. Die Firestore-Regeln prüfen
  den tatsächlichen Zugriff auch bei direkten Dokumentabfragen und Schreibversuchen.

## Prüfung und Auslieferung

Am 30. Dezember 2026 bestanden 354 Flutter-Tests. Die statische Analyse
meldete keine Befunde. Die zusätzlichen Prüfungen decken direkte Freigaben,
Kategoriezuordnungen, Zugriffe mit und ohne Verlauf, den manuellen Wechsel
auf privat und die beiden Quellen eines geteilten Wertebündels ab.

Die Datenbanktests verwenden temporäre Dateien und In-Memory-Datenbanken.
Die Widgettests prüfen unter anderem die schmale Ansicht, das Schloss und den
Kategoriefilter. Die ergänzenden Testskripte verwenden ausschließlich den
lokalen Firestore-Emulator mit dem Demoprojekt auf 127.0.0.1, Port 8188.

```text
flutter test --no-pub test/features/projekte/data/categories_test.dart test/features/projekte/presentation/categories_test.dart test/features/account/presentation/shared_content_test.dart
flutter test --no-pub scripts/spark_drift_test.dart scripts/category_sharing_test.dart
dart scripts/spark_smoke.dart
```

Vor der Verwendung mit echten geteilten Daten müssen die aktualisierten
Regeln aus `firestore.rules` bereitgestellt und die beteiligten Apps aktualisiert
werden. Die lokale Prüfung ändert weder das Firebase-Projekt noch installierte
Apps. Der Datenbankwechsel erfolgt beim nächsten vollständigen Start der neuen
Version. Bei mehreren Geräten zuerst alle ausstehenden Änderungen abgleichen.
Ältere App-Versionen kennen die neuen Spalten im Kontotransport nicht.

## Weitere Wünsche aus #12

Für einen neuen Durchlauf aus einer Vorlage, Pause, Abbruch und die Abgrenzung
zu [Projektphasen #20](https://github.com/ListeFungus/Momentum/issues/20)
stehen eigene Entscheidungen aus. Das Wiederöffnen eines abgeschlossenen
Projekts setzt dieselbe Durchführung fort.
