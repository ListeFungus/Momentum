# N06 / GitHub Issue #1: Android-Performance – Diagnose- und Umsetzungsplan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Laden, Tageswechsel und Ja-/Nein- sowie andere Eingaben reagieren auf dem betroffenen Android-Gerät wieder schnell und zuverlässig.

**Architecture:** Zuerst den betroffenen Build und eine unveränderte Datenbasis sichern und die Verzögerung an den Übergängen UI → Repository → Scheduler/Projektion → SQLite messen. Danach ausschließlich den nachgewiesenen Engpass korrigieren; bestehende Status-, Historien- und Planungsregeln bleiben maßgeblich.

**Tech Stack:** Flutter/Dart, Drift/SQLite, Android-Profiling.

**Spec:** [GitHub Issue #1](https://github.com/ListeFungus/Momentum/issues/1) und [Originalmeldung N06](../../10_tasks_habits/phase_20_private_test/mobile_test_round_2_2026_10_11.md#n06--app-insgesamt-sehr-langsam).

## Global Constraints

- N06 ist eine Nutzerbeobachtung, noch keine bestätigte technische Ursache oder beauftragte Codekorrektur.
- Installierte Buildnummer, Beginn, Kalt-/Warmstart-Verhalten und Datenmenge sind unbekannt; `pubspec.yaml` mit `1.0.0+5` beweist den installierten Build nicht.
- Vor Gerätetests Bestand sichern; keine Deinstallation, Datenlöschung oder riskante Rückmigration.
- Instanzstatus, Missed-Policies, Puffer, Carryover, Versionshistorie, Undo, Projekt-/Bündelzuordnung und Papierkorb erhalten.
- Abnahme: Vorher-/Nachher-Messung mit vergleichbaren Daten auf demselben Gerät, keine verlorenen Eingaben oder veränderte Historie. Ursache und Messwerte festhalten.

## Befund und Arbeitshypothesen

**Bestätigt:** Die Originalmeldung beschreibt mehrere Sekunden Verzögerung beim Laden, bei Eingaben und beim Tageswechsel nach Installation einer neueren Android-Version. Issue #1 hat keine Kommentare oder spätere Nutzerentscheidung.

**Statischer Codebefund, keine Ursachenbestätigung:** `watchTaskListForDate` startet vor dem ersten Stream-Wert `ensureEntriesForDate` ([Repository](../../../lib/features/aufgaben/data/aufgaben_repository.dart)); der Scheduler beginnt beim frühesten relevanten Startdatum, läuft Tag für Tag in einer Transaktion und fragt pro Tag Aufgaben/Einträge ab ([Scheduler](../../../lib/features/aufgaben/data/task_instance_scheduler.dart)). Der Startpfad ruft denselben Scheduler auf ([main.dart](../../../lib/main.dart)). Die Tagesliste löst Aufgaben und Kartenmetriken seriell auf; neun zusätzliche Tabellen-Streams können erneute Projektionen anstoßen. Seit dem Commit vom 26.10.2026 wird der Aufgabentyp beim Scheduler an mehreren Stellen erst nach dem Lesen gefiltert. Diese Punkte sind Messkandidaten, kein Beweis für die Verzögerung auf dem Gerät.

**Rangfolge für die Diagnose, jeweils falsifizierbar:**

1. **Historischer Scheduler-Durchlauf:** Falls er dominiert, steigt die Zeit mit dem Abstand zwischen ältestem Startdatum und gewähltem Tag; ein bereits vollständig vorbereiteter Tag bleibt trotzdem teuer.
2. **Tageslisten-Projektion:** Falls sie dominiert, steigt die Zeit mit sichtbaren Aufgaben/Bündeln und mit der Zahl der Repository-Abfragen pro Stream-Wert, auch ohne neue Instanzen.
3. **SQLite-Abfrageplan oder Sperrkonkurrenz:** Falls dies dominiert, zeigen Query-Zeiten bzw. `EXPLAIN QUERY PLAN` teure Scans oder Wartezeit zwischen parallelen Schreib- und Lesevorgängen.
4. **Stream-/Widget-Arbeit:** Falls dies dominiert, ist die Datenbereitstellung schnell, aber viele Stream-Emissionen oder lange Frames verzögern sichtbares Feedback.
5. **Kalenderprojektion:** Nur falls die Kalenderansicht betroffen ist: `watchRange` reagiert auf Tabellen-Updates und lädt/projiziert erneut ([CalendarRepository](../../../lib/features/calendar/data/calendar_repository.dart)).

## File Structure

- Diagnose-Instrumentierung bei den gemessenen Übergängen in `lib/main.dart`, `lib/features/aufgaben/data/aufgaben_repository.dart`, `lib/features/aufgaben/data/task_instance_scheduler.dart`, `lib/features/aufgaben/presentation/aufgaben_screen.dart` und bei Bedarf `lib/features/calendar/data/calendar_repository.dart`; später entfernen oder auf einen ausdrücklich gewollten Diagnosemodus begrenzen.
- Eine kleine reproduzierbare Regression an der tatsächlich gemessenen Naht in `test/features/aufgaben/data/aufgaben_repository_test.dart` oder einem fokussierten Scheduler-Test; UI-Test nur, wenn der Engpass dort liegt.
- Korrektur ausschließlich in den gemessenen Dateien. Eine Indexmigration in `lib/core/database/app_database.dart` nur nach belegtem Abfrageplan.
- Vorher-/Nachher-Protokoll als Ergänzung zu diesem Plan mit Build, Gerät, Datenumfang, Messmethode und Ergebnissen; keine privaten Rohdaten einchecken.

## Review Focus

- Mehrjährige Historie mit täglichen Habits: Tageswechsel bleibt korrekt und wird nicht erneut vollständig verarbeitet (Task 2).
- Historische Korrektur oder geänderte Definition: Missed- und Carryover-Ergebnisse bleiben korrekt (Task 2).
- Schnelle Folge mehrerer Antworten: jede Eingabe wird einmal gespeichert und korrekt angezeigt (Task 2/3).
- Aufgaben mit Bündeln und Kartenmetriken: keine veralteten oder fehlenden Werte nach einer Antwort (Task 2/3).
- Wiederaufnahme nach Mitternacht und Backup-Wiederherstellung: Instanzen und Historie bleiben konsistent (Task 3).

---

### Task 1: Betroffenen Ablauf reproduzieren und Kosten zuordnen

- [ ] Auf dem betroffenen Gerät vor Änderungen ein verifiziertes Backup erstellen und Wiederherstellbarkeit prüfen; Buildnummer, Android-Version, Gerätemodell, Anzahl Aufgaben/Instanzen und ungefähres Alter der Historie ohne Inhaltsdaten notieren.
- [ ] Die Nutzerbeobachtung mit genauen Schritten für Kaltstart, Warmstart, Tageswechsel und je eine Ja-/Nein- und Werteeingabe reproduzieren. Falls kein Gerät verfügbar ist: N06 als unbestätigt markieren und für die Durchführung Build, Gerät und geschützte Testdaten anfordern; keine Ursache als bestätigt ausgeben.
- [ ] In einem Android-Profil-Build auf demselben Datenbestand je Ablauf mehrfach messen: Touch → sichtbares Feedback, Touch → gespeicherter Wert, Navigation → erster/kompletter Listeninhalt; daneben Frame-Zeiten, Scheduler-Dauer, Tagesabfrage, Projektion/Kartenmetriken, DB-Transaktionsdauer und Stream-Emissionen erfassen.
- [ ] Eine kurze, deterministische Reproduktion mit denselben Datenbedingungen als **einen ausführbaren Prüfbefehl** oder ein wiederholbares Geräte-Testskript festhalten. Sie muss den gemeldeten Sekunden-Verzug erkennen; einen bloß erfolgreichen App-Start nicht als Signal verwenden.
- [ ] Messwerte und die verursachende Phase dokumentieren. Erst jetzt den betroffenen Korrekturpfad und dessen Datenfolgen festlegen. Andere Hypothesen mit Messwerten verwerfen oder offen lassen.

### Task 2: Nachgewiesenen Engpass gezielt beheben

- [ ] Vor der Änderung einen fehlenden Regressionstest an der gemessenen Naht schreiben und rot ausführen. Für Scheduler: alter Starttag, bereits vorbereiteter Folgetag, nachträgliche historische Änderung und Missed-/Carryover-Regel. Für Projektion: viele Aufgaben/Bündel und unveränderte Werte nach einer Emission. Für DB: betroffene Abfrage mit realistischem Datenumfang und Abfrageplan.
- [ ] **Wenn der Scheduler dominiert:** Wiederholte Arbeit auf bereits verarbeiteten Tagen vermeiden oder inkrementell abgrenzen. Vorher festlegen und testen, welche Änderungen einen historischen Neuabgleich auslösen; keine pauschale Abkürzung, die Missed-Policies, Carryover oder Versionshistorie überspringt. `task_instance_scheduler.dart` und gegebenenfalls Aufrufer in `aufgaben_repository.dart`/`main.dart` ändern.
- [ ] **Wenn die Tagesliste dominiert:** gemessene per-Aufgabe-/per-Bündel-Abfragen bündeln oder Ergebnisse pro Emission teilen; Stream-Neuberechnungen auf relevante Änderungen begrenzen. `aufgaben_repository.dart` ändern, ohne historische Definitionen oder Kartenmetriken zu verfälschen.
- [ ] **Wenn SQLite/Stream/UI dominiert:** nur den belegten Scan, Konflikt, Rebuild oder Frame-Engpass korrigieren. Indexänderungen mit Migrationstest absichern; visuelles Eingabe-Feedback nur so vorziehen, dass fehlgeschlagene Speicherung sichtbar zurückgenommen wird.
- [ ] Fokussierte Tests grün ausführen und denselben ursprünglichen Reproduktionsbefehl erneut laufen lassen. Bei mehreren nachgewiesenen Ursachen je Engpass einen getrennt messbaren Schritt durchführen.

### Task 3: Regression und Geräteabnahme

- [ ] Bestehende Repository-, Scheduler-, Kalender- und Backup-Tests für die betroffenen Pfade ausführen; zusätzlich die fünf Fälle unter „Review Focus“ an der jeweils passenden Naht absichern.
- [ ] Auf demselben Android-Gerät, Build-Modus und vergleichbaren Daten die Task-1-Messungen wiederholen. Vorher-/Nachher-Werte je Ablauf festhalten; kein gemeldeter Ablauf darf weiterhin mehrere Sekunden blockieren.
- [ ] Ja/Nein und Werteingaben, Tageswechsel, Historie, Missed-/Puffer-/Carryover-Verhalten, Undo und Backup-Restore anhand gespeicherter Werte vergleichen. Temporäre Instrumentierung entfernen; Diagnose, Korrektur, Tests und Geräteabnahme getrennt in Issue #1 dokumentieren.
- [ ] Issue #1 bis zur Geräteabnahme offen lassen; eine implementierte Korrektur allein erfüllt die Abnahme nicht.

## Stand 10.12.2026

ADB-Zugriff auf `emulator-5554` ist möglich. Der installierte Build hatte Version `1.0.0+5`; die Datenbank wurde vor Installation des neuen Debug-Builds gesichert und mit `PRAGMA quick_check=ok` geprüft. Sie enthielt keine Aufgaben oder Instanzen und eignet sich daher nicht zur Reproduktion der privaten Nutzerdaten. Der neue Build startet und der Kalenderwechsel Tag→Monat funktioniert sichtbar.

Ein synthetischer Test mit einem täglichen Habit und 90 Tagen Historie reproduzierte einen teuren, bereits vorbereiteten Tag (zweiter Scheduler-Durchlauf etwa 2,1 s). Die Hauptkosten entstanden durch das wiederholte Einlesen und Auflösen offener Einträge mit historischer Missed-Policy `none`. Eine SQL-Vorfilterung je Policy senkte denselben Durchlauf auf etwa 0,2 s. Die Regression liegt in `test/features/aufgaben/data/task_scheduler_probe_test.dart`; bestehende Repository-Tests prüfen die historischen Regeln.

Die Eingabelatenz und die Verzögerung auf dem ursprünglich betroffenen Android-Gerät sind noch nicht bestätigt. Dafür werden derselbe Gerätetyp/Build-Modus und ein vergleichbarer Datenbestand benötigt. Issue #1 bleibt bis dahin offen.
