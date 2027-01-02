# Workout-Tracking in Momentum

Einstieg für weitere Chats. Zuerst [AGENTS.md](../../AGENTS.md), [Glossar](../../CONTEXT.md)
und [Masterplan](../00_overview/app_masterplan.md) lesen. Für die technische
Struktur gilt die jüngere Entscheidung für ein eigenes Flutter-Package.
Die ursprünglichen Ideen in Abschnitt 2 des Masterplans sind keine Freigabe
für Workout-Funktionen, Datenmodelle, Statistiken oder Empfehlungen.

## Jetzt testbar · Android 0.3.0+6

Die [Kompassstruktur 0.19](kompassstruktur.md) ist als Flutter-Oberfläche im Tracking-Package umgesetzt. Drei direkte Einstiege, verschachtelte Ringe, die Mitte zum Zurückgehen, Trainingsartfilter, Begriffs- und Profilsuche sowie die Übernahme in die Übungsauswahl verwenden die wirklichen Profile im lokalen Tagebuch. Die Web-Vorschau behält ihren eigenen Demoverlauf. Deren Zuordnungen sind keine Migration bestehender Trainings.

**Katalogpflege.** Ab Repository-Wurzel erzeugt `node docs/workout_tracking/kompass_vorschau/katalog.cjs docs/workout_tracking --flutter` die Datei `packages/workout_tracking/lib/src/compass_data.g.dart` aus demselben Katalog wie die Vorschau. Die Ausgabe enthält keine Demotrainings. Quelle, Dokumente, generierte Datei und Tests zusammen pflegen. Bei Ergänzungen müssen bisherige IDs dieselbe Bedeutung behalten. Die vom Generator vergebenen nummerierten Schlüssel dürfen bei Umordnungen nicht verschoben werden. Für eine Bedeutungsänderung neue IDs und einen versionierten Leser vorsehen. Der App-Build benötigt Node nicht.

**Daten.** In SQLite bleibt das Schema 2 unverändert. `classificationV1` am Übungsprofil enthält optionale weitere Merkmale. Format 3 ist die neue Version der Sicherung. Bestehende Sicherungen 1 und 2 bleiben lesbar. Keine nachträgliche Ableitung von Muskelköpfen, Arbeitsformen oder Isolation aus älteren Profilen. Standardeinträge mit ergänzten Profilen nutzen eine höhere Revision. Bereits verwendete Schnappschüsse, geänderte Vorlagen und Entwürfe behalten ihre eigenen Angaben. Vor einem Update sichern und keine ältere App über den neuen Stand installieren.

**Bedienung.** Details und Funktionsprofile sind über den Begriff am Kompass erreichbar. In der Bewegungsauswahl behalten die Armvergleiche die Bezeichnungen „Unilateral“ und „Bilateral“. Im Training und in der Bibliothek öffnet „Merkmal hinzufügen“ den Katalog. Eine Seitenangabe am erfassten Satz hat für die Auswertung Vorrang. Die Übungsliste durchsucht die aktuellen Profile. Bei einer geänderten oder gelöschten Vorlage kann der historische Treffer weiter im Verlauf stehen. Die Regeln gelten pro Übung und ihren Einträgen. Getrennte Merkmale mehrerer gleichzeitiger Teilhandlungen innerhalb derselben Übung erfordern eine spätere Erweiterung.

**Prüfung.** [Tests der Kompassstruktur](../../apps/tracking_app/test/catalog_test.dart) durchlaufen alle Katalogziele und prüfen unter anderem den BWS-Zugang, die Kursabkürzung, leere Treffer, den Vergleich einzelner Sätze und das Anlegen einer konkreten Übung. Die vorhandenen Package- und App-Tests zusätzlich ausführen.

## Vorheriger Stand · Android 0.2.0+4

Umsetzung auf `tracking/kompass` im separaten Tracking-Worktree. [Bedienung und Update](../../apps/tracking_app/README.md) und [Gestaltung](../../apps/tracking_app/DESIGN.md).

- Gewünscht sind der Kompass als Startansicht, die Liste zum Auswählen mit optionaler Bildansicht sowie der direkte Weg von der letzten Ebene zu gefilterten Übungen. Der Vergleich wechselt z. B. von Ziehen zu den Zugrichtungen und danach zur Ausführung. Unilateral und bilateral bleiben unabhängige Merkmale eines Übungsprofils. Eine Körperseite beim Eintrag sagt allein nichts über die Ausführung aus.
- „Zuletzt“ berücksichtigt zunächst alle abgeschlossenen Trainingstage bis heute. „Häufigkeit“ zählt Sätze, standardmäßig heute und die 29 vorangehenden Kalendertage. Jede passende Übung trägt ihre Sätze pro Gruppe einmal bei, auch bei mehreren passenden Richtungen. Untergruppen müssen sich bei überlappenden oder fehlenden Angaben nicht zur Gesamtzahl addieren.
- Technische Festlegung für Altdaten und Eingaben ohne ausdrückliche Satzangabe. Gewicht oder Wiederholungen gelten als Satz. Eine reine Zeit, Strecke oder Durchführung aktualisiert den letzten Trainingstag. Die explizite Satzangabe hat Vorrang. Über Plus lässt sich ein Satz ohne Messwerte bestätigen.
- SQLite bleibt auf Schema 2. Die neuen optionalen Felder `execution` am Übungsprofil und `counted` am Eintrag werden im bestehenden Datensatz gespeichert. Historische Profile bleiben unverändert. Sicherungen im Format 1 bleiben lesbar. Neue Daten und Sicherungen im Format 2 benötigen mindestens 0.2.0. Vor dem Update sichern, kein Downgrade mit neuen Daten.
- Tests im Package prüfen Zeitgrenzen, Doppelerfassung und Sicherungen. Die App-Tests prüfen die vollständige Auswahl bis zum Abschluss, Bildauswahl und schmale Displays.

## Vorheriger Stand · Android 0.1.1

Der anschließende Auftrag gibt die erste eigenständige App mit groben
Kategorien frei. Vorrang hat „Zuerst sehen, was lange zurückliegt“.
[Bedienung, Installation, Updates und Datensicherung](../../apps/tracking_app/README.md)
sowie [Prüfung der Oberfläche](ux_pruefung_0_1.md) beschreiben den umgesetzten Stand.
Die Nummern der fachlichen Entwürfe sind unabhängig von der App-Version.

- Fertig sind die freie Einheit mit einem fortsetzbaren Entwurf, 25 Vorlagen,
  eigene Übungen, optionale Zuordnungen, Verlauf und Korrekturen.
- „Am längsten her“ ordnet je Bewegung, Muskelbereich, Übung oder Trainingsart
  nach dem letzten erfassten Tag. Der Suchzeitraum umfasst die ganze Historie.
  Der Streifen zeigt die letzten 14 Tage. „Links“ und „Dehnen“ müssen gemeinsam
  zu einer Übung passen. Eine zweite Übung derselben Einheit genügt dafür nicht.
  Beim Öffnen eines Treffers bleibt die vollständige Einheit erreichbar.
- 0.1.1 ergänzt die unten beschriebenen Bewegungsmuster für Suche, Erstellung,
  laufende Einheiten und den Rückblick. Einzelmuskeln, weitere Gelenkaktionen,
  Rollen und Arbeitsformen, Planfunktionen, Therapie, Habit-Anbindung und Cloud
  bleiben eigene Ausbauschritte. Keine automatische Schätzung von Belastung.
  Die Reihenfolge und der konkrete Zuschnitt dieser Ausbauschritte sind offen.

## Bewegungsauswahl in 0.1.1

Die gewünschte Unterteilung von Drücken und Ziehen nach Richtung gilt auch
direkt im Training. Grundlage sind [Anatomie und Bewegung](anatomie_und_bewegung.md)
und die [Beispiele aus dem Kurs](bewegungsmuster_kraftkurs.md).
Die folgende Auswahl ist der erste umgesetzte Teil des Katalogs.

| Gruppe | Verfeinerung | Beispiele |
|---|---|---|
| Drücken | Horizontal, vertikal, schräg | Bankdrücken, Schulterdrücken |
| Ziehen | Horizontal, vertikal, schräg | Rudern am Kabel, Klimmzug |
| Heben | Hüftknick | Kreuzheben |
| Beugen | Kniebeuge, Stufe, Ausfallschritt | Kniebeuge, Ausfallschritt |
| Core | Bewegen oder stabilisieren, dann Beugung, Streckung, Seitneigung oder Rotation bzw. Widerstand dagegen | BWS strecken, Unterarmstütz, Antirotation |
| Weitere | Tragen, Greifen, Fortbewegen, Springen, Drehen, Gelenkbewegung | Bestehende Obergruppen bleiben erhalten |

**Technische Entscheidungen.** Das [Modell](../../packages/workout_tracking/lib/src/model.dart)
speichert pro Zuordnung den genauesten ausgewählten Pfad. Ein Eintrag
`push.horizontal` zählt unter Drücken und horizontalem Drücken. Zwei passende
Übungen derselben Einheit ergeben einen Treffer je Obergruppe. Die Körperseite
bleibt ein Merkmal des Eintrags. Bei kombinierten Übungen gehören Richtung und
Bewegung immer zum selben Pfad. Das [gemeinsame Auswahlfeld](../../packages/workout_tracking/lib/src/movement_picker.dart)
wird in Bibliothek, Training, Bearbeitung und Rückblick verwendet.

**Update von 0.1.0.** Vorhandene grobe Zuordnungen bleiben gültig. Ein alter
Eintrag `push` erscheint bei „Alle“ und „Offen“. Keine Richtung wird aus dem
Namen geraten. Bei unveränderten Vorlagen verwenden neue Einträge die neu
klassifizierte Fassung. Eigene Änderungen an Vorlagen und frühere Einheiten
behalten ihren Stand. Bei Bedarf die Zuordnung in der jeweiligen Ausführung
bearbeiten. SQLite bleibt auf Schema 2, die Sicherung auf Format 1. Neue
Bewegungscodes erfordern beim Einlesen mindestens die App-Version 0.1.1.

## Fachlicher Einstieg

**Trainingskompass · Klickvorschau 0.19.** [Vollständige Kompassstruktur, Bedienwege und Kontrollfälle](kompassstruktur.md) mit [reproduzierbarer Offline-Vorschau](kompass_vorschau/). Diese Fassung führt die beiden vorigen Entwürfe zusammen und bleibt getrennt von der Flutter-App.

**Körperkompass · Entwurf 0.18.** [Vier feste Einstiege ohne Favoritenauswahl](koerperkompass.md) mit getrennter Auswertung von Übungsart und bewegten Gelenkbereichen. Bisher als Vorschau ausgearbeitet.

**Bewegung im Kompass · Vorschlag 0.17.** Die [Bewegungshierarchie für die Sportansicht](bewegungshierarchie.md) ordnet die fünf Einstiege, die 20 Kursgruppen und B01–B22. Die Demowochen zeigen, wie Richtung und Ausführung in beliebiger Reihenfolge zum selben Ergebnis führen sollen. Der Vorschlag ist noch nicht in der App umgesetzt.

Der [Produktentwurf](produktkonzept.md) führt durch das vollständige Zielbild.
**Aktueller Einstieg · Entwurf 0.16.** [Was habe ich wann zuletzt wie trainiert?](muskelfunktionen.md) führt von der freien Übungserstellung zur kombinierten Suche und einem überprüfbaren Beispielmonat. Die [Gesamtprüfung](muskelfunktionen_pruefung.md) schließt Schritt 6 für den gewählten Katalog ab. Sie ordnet die 408 ausgewählten anatomischen Referenzen ein und verbindet die 98 Bewegungs- und Strukturbezüge mit den Funktionskapiteln. Die fachliche Begutachtung durch unabhängige Personen bleibt offen.

**Neue Fachkapitel.** [Schultergürtel, Schulter und Brust](schulter_muskeln.md) · [Oberarm und Ellenbogen](oberarm_muskeln.md) · [Unterarm, Hand und Griff](unterarm_hand_muskeln.md) · [Kopf und Mimik](kopf_muskeln.md) · [Kiefer, Zunge und Stimme](kiefer_stimme_muskeln.md). Die Kürzel führen durch die Dokumente. Die Sportansicht beginnt mit einfachen Namen. Die Fachansicht nutzt dieselben Angaben mit mehr Kontext. Eine Umsetzung oder Therapieempfehlung ist damit nicht freigegeben.

**Rumpf · Entwurf 0.15.** [Becken, Rumpf und Wirbelsäule](rumpf_funktionen.md) verbindet die 24 Grundaufgaben der Wirbelsäule mit Muskelprofilen, Atmung und Beckenboden. [Richtungen und Gegenproben](rumpf_pruefung.md) erschließen 66 Profile, 32 anatomische Bezüge und 32 Prüffälle. Das Beispiel „BWS aktiv gestreckt“ zeigt, wie sich gleichzeitige und aufeinanderfolgende Aufgaben unterscheiden.

**Knie bis Fuß · Entwurf 0.14.** [Knie, Unterschenkel und Fuß](knie_bis_fuss.md) führen Schritt 6 fort. Der [Vergleich nach Bewegung und Aufgabe](knie_bis_fuss_pruefung.md) erschließt 38 Profile, die Bezüge L05 bis L29 und 28 Prüffälle. Das Beispiel „Wade rechts“ trennt Kräftigung, Dehnung und Einzelziel. Der Entwurf bleibt ein fachlicher Vorschlag.

**Hüfte · Entwurf 0.13.** [Schritt 6 zu Muskelfunktionen an der Hüfte](hueftfunktionen.md) verbindet Muskelwahl, Stellung und Aufgabe für die Sportansicht und die spätere Fachansicht. Die [Übersicht nach sechs Richtungen](hueftfunktionen_pruefung.md) führt zu 23 Profilen und 18 Gegenproben. Die Hüfte war der Pilot für diese Darstellung.

**Gelenkpositionen · Entwurf 0.12.** [Schritt 5 zu Gelenkpositionen](gelenkpositionen.md) zeigt den Weg von „Knie gebeugt“ bis zu kombinierten Stellungen. Der [Stellungskatalog](gelenkpositionen_katalog.md) knüpft an alle bisherigen Gelenkbezüge an. [Winkel, Tests und Gegenproben](gelenkpositionen_pruefung.md) beschreiben die Grenzen von Vergleichen.

**Gelenke und Bewegungsrichtungen · Entwurf 0.11.** Die [Gelenke und anatomischen Bewegungsrichtungen](gelenke.md) ergänzen die Schritte 3 und 4. Für den Breitensport genügt eine kurze Angabe wie „Hüfte strecken“. Die [spätere Fachansicht](gelenke_fachansicht.md) beginnt beim Zielmuskel. Beide Zugänge teilen sich den Katalog und die [fachlichen Gegenproben](gelenke_pruefung.md).

**Muskelkatalog · Entwurf 0.10.** Das [Muskelverzeichnis für 21 Körperregionen](muskeln.md) führt von alltagstauglichen Gruppen zu einzelnen Muskeln und benannten Anteilen. Der [Quellenabgleich](muskeln_pruefung.md) erklärt den Umfang, anatomische Varianten und Grenzen der Zuordnung.

**Körperregionen · Entwurf 0.9.** Die [anatomischen Kategorien von Kopf bis Fuß](koerperregionen.md) ordnen Körperregionen, Unterregionen und überlappende Suchwege. Festgelegt ist die unabhängige Auswahl der Merkmale. Die vorgeschlagene Gliederung in fünf Bereiche und 21 Regionen bleibt zur fachlichen Abstimmung.

**Grundlagen · Entwurf 0.8.** [Alle Klassifikationstiefen im Überblick](klassifikationstiefen.md) verbindet Anatomie, Bewegung, Gelenkaktionen, Muskelarbeit, Ausführung und Methode. Für die [beiden Formen der Isometrie](klassifikationstiefen.md#isometrische-kraftaufgabe) gibt es getrennte Definitionen und Gegenbeispiele.

**Eingabe · Entwurf 0.7.** Der [Übungsbaukasten](uebungsbaukasten.md) beginnt mit der direkten Eingabe von Name, Muskeln und optionalen Merkmalen. Geführte Bewegungsauswahl und Vorlagen sind gleichwertige Alternativen. Die [Ableitungsregeln](muskelaufgaben.md) trennen Hauptaufgabe, Begleitaufgabe und freiwilligen Fokus. Die [Gegenprüfung](baukasten_pruefung.md) dokumentiert Grenzfälle und Quellen.

Die frühere Grundannahme „Brust vorgewählt, Trizeps nur mitbeteiligt“ ist für neue Standardprofile aufgehoben. Die Auswahl der Griffbreite ist freiwillig. Die persönlichen Fälle A und B unter [Bankdrücken](bankdruecken_profil.md) bleiben als Detailbeispiele erhalten. [Studien zum Bankdrücken](bankdruecken_fachquellen.md) erklären die Grenzen möglicher Wirkungsangaben.

Die drei fachlichen Vertiefungen aus 0.6 sind entsprechend überarbeitet.

1. Das [Übungsprofil](uebungsprofil.md) erklärt, welche Angaben schon mit einem Namen möglich sind und wie eine präzise Zuordnung entsteht.
2. Der Abschnitt [Muskelbeteiligung](muskelbeteiligung.md) unterscheidet persönlichen Schwerpunkt, mechanische Aufgabe, Arbeitsform und Herkunft.
3. Der Abschnitt [Übungen und Varianten](uebungen_und_varianten.md) trennt die Identität einer Übung, das Wiederverwenden einer Form und die Vergleichbarkeit konkreter Ausführungen.

Die Grenzen zwischen einzelnen Übungen sind Vorschläge zur Abstimmung. Grundlage bleiben **Entwurf 0.4** und die **anatomische Ergänzung 0.5**.

- [Wirbelsäule mit 24 Kombinationen](anatomie_rumpf_und_hals.md#wirbelsäule-im-training) und [weitere anatomische Unterscheidungen](bewegungsdifferenzierung.md) für Schulter, Hand, Becken, Knie und Fuß

- [Von fünf Kursgruppen bis zum Muskelanteil](anatomie_und_bewegung.md) mit Prioritäten und durchgerechnetem Beispiel über 28 Tage
- [Alle 20 Kursgruppen, weitere Bewegungen und Muskelzuordnungen](bewegung_zu_muskulatur.md)
- [Schulter bis Finger](anatomie_obere_extremitaet.md) · [Rumpf, Hals und Kiefer](anatomie_rumpf_und_hals.md) · [Hüfte bis Zehen](anatomie_untere_extremitaet.md)
- [Studien, Fallbeispiele und Grenzen einer späteren Fachansicht](anatomie_fachpruefung.md)

Die folgenden Bestandteile aus 0.3 bleiben die Grundlage.

- [Grundprinzip und Regeln](klassifizierung.md)
- [Trainingsarten, Bewegungen, Körperauswahl und Messbezug](klassifikationskatalog.md)
- [Übungsprofile, Doppelprüfung und Prüfbogen](klassifizierungsbeispiele.md)
- [Bewegungsmuster aus dem Ganzkörper-Kraftkurs](bewegungsmuster_kraftkurs.md) mit Vier-Tage-Zyklus, Übungsstufen und Filterbeispielen
- [Fachquellen und Vergleich mit anderen Produkten](fachliche_pruefung.md)

Für die Bedienung [Kategorien und Filter](kategorien_und_filter.md)
und [Was liegt länger zurück?](trainingsanalyse.md) lesen. Für die spätere
Abnahme gibt es [Prüfverläufe und Ausbaustufen](konzeptpruefung.md).
Die Entwürfe enthalten Vorschläge und sind kein Umsetzungsauftrag.

## Entscheidung und Grenzen

- Ein Repository, ein Workout-Modul, zwei mögliche Einbindungen. Heute startet
  [tracking_app](../../apps/tracking_app/lib/main.dart) das Modul. Später kann
  Momentum dasselbe [WorkoutTrackingView](../../packages/workout_tracking/lib/workout_tracking.dart)
  in seine Navigation aufnehmen. Die Einzel-App bleibt eigenständig lauffähig.
- Das Package kennt weder Momentum noch die Android-App. Es bekommt Theme und
  Navigation über den Widget-Baum. Die App besitzt `MaterialApp`, `Scaffold` und
  den Prozessstart. Es stellt außerdem den Speicher für das Modul bereit.
- Abgeleitete technische Wahl für die erste Testumgebung: Android, eigene
  ID `de.upgear.tracking_app` und separate Debug-ID mit Suffix `.debug`.
  Für Updates ID und Signierschlüssel beibehalten. Flutter 3.29.3 / Dart 3.7.2.
  Die lokale Pfadabhängigkeit benötigt weder Veröffentlichung noch einen
  gemeinsamen Pub-Workspace. Das Root-Pubspec bleibt unverändert.
- Gemeinsames Design ist [geplant](design.md). Noch kein ausgelagertes Theme.
  M-003 bleibt als dunkellila Bereichsakzent berücksichtigt.

## Start und Prüfung

Die Repository-Wurzel des Tracking-Worktrees in VS Code öffnen. In PowerShell
einmal die Abhängigkeiten auflösen und anschließend **Workout-Tracking** oder
**Momentum** unter „Ausführen und Debuggen“ wählen. Vor F5 das Android-Gerät
über „Flutter: Select Device“ auswählen. Die Auswahl „Momentum“ startet den
Stand dieses Worktrees. Die Einzel-App startet ohne Firebase.

```powershell
flutter pub get
Push-Location packages/workout_tracking
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
Pop-Location
Push-Location apps/tracking_app
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
Pop-Location
flutter analyze --no-pub
flutter test --no-pub --timeout 2m
```

Für die Einzel-App allein reichen `flutter pub get` und `flutter run` im
Ordner `apps/tracking_app`. Für mehrere Geräte die ID aus `flutter devices`
mit `-d` angeben. Bei `offline` zuerst `adb devices -l` prüfen und im
Android Device Manager „Cold Boot“ verwenden. Kein „Wipe Data“.
Die bestehenden visuellen Momentum-Tests schreiben PNGs unter
`docs/uiux/minimal-checklist-verification`. Diese vor einem Commit prüfen.

## Daten, Anmeldung und Integration

Momentum öffnet Drift/SQLite über `AppDatabase` und verwaltet Repositories,
Backup und Theme-Einstellung im Host. Die [Firebase-Grundintegration](../firebase_setup.md)
und die [Sync-Vorbereitung](../10_tasks_habits/phase_19_sync_preparation/sync_preparation_plan.md)
gehören zur Haupt-App. Vor Anschluss den dann aktuellen Stand des parallelen
Firebase-Sharing-Branches prüfen. Keine Firebase-Konfiguration kopieren und
keine vorhandenen Tabellen, Backups oder Cloud-Regeln für das Fundament ändern.

Getrennte Android-IDs bedeuten getrennte Datenbereiche. Gemeinsamer Quellcode
überträgt keine Daten. Version 0.1 speichert pro Installation ein Tagebuch.
Die folgenden technischen Festlegungen dienen der ersten Version.

- [Modell](../../packages/workout_tracking/lib/src/model.dart) mit stabilen IDs,
  Revisionen, UTC-Änderungszeit, Löschmarkierungen und lokalem Trainingstag.
  Einträge tragen ihr damaliges Übungsprofil. Spätere Änderungen der Vorlage
  ändern die erfasste Einheit nicht. Vorhandene Bibliotheks-IDs und
  Klassifikationscodes niemals für eine andere Bedeutung wiederverwenden.
- [SQLite](../../apps/tracking_app/lib/local_store.dart) hinter `WorkoutStore`.
  Schema 2 erweitert Schema 1 transaktional um einen Rücksprung vor dem Import.
  Unbekannte Versionen und fehlerhafte Datensätze verhindern das Öffnen.
  Kein Rücksetzen auf eine leere Datenbank. Vor Änderungen Migrationen mit
  Altbeständen und einem unterbrochenen Schreibvorgang prüfen.
- JSON-Sicherung `momentum.workout`, Format 3 ab 0.3.0, Import auch für Formate 1 und 2. Die SHA-256-Prüfsumme erkennt
  versehentliche Änderungen. Die Datei enthält Klartext. Beim Einlesen zuerst
  Format, Felder, Schlüssel und Zusammenhänge prüfen, erst nach Bestätigung
  ersetzen. Bei neuen Feldern die bisher strikte Prüfung durch versionierte
  Leser ergänzen und alte Sicherungen weiter unterstützen.
- Vor der ersten Cloud-Anbindung Konto- und Gerätezuordnung, Konflikte,
  Löschungen, doppelte Importe und Rechte klären. Der erste Umzug muss zuerst
  mit einer Kopie einschließlich eigener Übungen und Entwurf geprüft werden.
  Die bestehende Momentum-Sicherung umfasst die Einzel-App nicht.

Nach M-005 bleiben Trainingsrohdaten beim Workout, Planung und Erledigung bei
Aufgaben/Habits. Verbindungen explizit abbilden, keine fremden Tabellen ändern.

## Git und Planung

- `git status -sb` und `git worktree list` vor jeder Arbeit prüfen.
  `tracking/v0.1` enthält `tracking/foundation` und den Stand `d48d7a9` von `main`.
  Vor einem PR den aktuellen Stand von `momentum/main` prüfen. Danach kurze
  Branches `tracking/<thema>` von aktuellem `momentum/main` und zeitnahe PRs.
  Kein dauerhaft paralleler Entwicklungszweig. Bei gleichzeitiger Arbeit z. B.
  `git fetch momentum main`, dann
  `git worktree add --no-track -b tracking/<thema> ../momentum-<thema> momentum/main`.
  Nie fremde Änderungen stagen, zurücksetzen oder zwischen Chats verschieben.
- Im [Repository](https://github.com/ListeFungus/Momentum/projects) das bereits
  existierende separate Workout-Project verwenden. Der öffentliche Abruf hat
  keinen Projektlink geliefert. Mit autorisiertem `gh project list --owner ListeFungus`
  die Nummer verifizieren, dann `gh project item-list <nummer> --owner ListeFungus`.
  Kein Ersatzprojekt erstellen. Das vorhandene Setup-Skript zielt auf das
  allgemeine Momentum-Project.
- [Issue-Konventionen](../agents/issue-tracker.md) übernehmen. Status und
  Priorität im Workout-Project, Details in den verknüpften Issues, Entscheidungen
  hier. Vor dem Anlegen auf Duplikate prüfen. Das Label `area: tracking` ist
  bereits für Aufgaben/Habits in Verwendung.

### Vorschlag zur Ersteinrichtung auf GitHub

Die folgenden Angaben sind eine Vorlage. Angelegte Tickets und den
Bearbeitungsstand ausschließlich auf GitHub pflegen.

| Ebene | Vorschlag | Abnahme |
|---|---|---|
| Milestone | M05 – Workout Tracker MVP | Vorhandenen gleichnamigen Meilenstein wiederverwenden. Der Produktumfang wird später festgelegt. |
| Epic | Technisches Fundament der Workout-App | `epic`, `area: workout`, Teilaufgaben nativ verlinken |
| Sub-Issue | Modul und Android-Startprojekt voneinander trennen | `technical`, beide Apps nebeneinander startbar, keine Workout-Daten oder Cloud-Zugriffe |
| Sub-Issue | Tests und Entwicklungsumgebung prüfen | `technical`, Analyse und Tests aller drei Projekte grün, Android-Gerätetest dokumentiert |
| Sub-Issue | Gemeinsames Design abstimmen | `concept`, Beispieländerung und Grenzen beider Apps geklärt, Umsetzung separat freigeben |

`area: workout`, `technical` und M05 vor Nutzung auf Existenz prüfen.
Bei offenen Punkten `needs-triage`. Eine Geräteabnahme bleibt bis zur
tatsächlichen Prüfung offen. Keine automatische Schließung durch einen PR.

## Historischer Test des Platzhalters am 23.12.2026

Die folgenden Angaben betreffen allein das frühere Fundament. Für aktuelle
Builds gilt die [Anleitung zu 0.1](../../apps/tracking_app/README.md).

Auf Basis von `45cfc49` bestanden die statische Analyse und 269 Momentum-Tests
sowie je ein Widget-Test für Package und App. Die bestehenden Backup-Tests
meldeten Drift-Warnungen zu mehreren Datenbankinstanzen. Der Tracking-Code
öffnet selbst keine Datenbank.

Auf dem Pixel 8 (API 36, x86-64) waren Momentum und die Sharing-Testversion
bereits installiert. Die vorhandene Momentum-App erhielt nach langsamem Start
den Fensterfokus. Das ist kein Gerätetest eines neuen Momentum-Builds.
Die Tracking-App startete separat. Titel und Platzhalter waren im Android-UI-Baum
sichtbar. Die APKs für Debug wurden gebaut, ihre Installation scheiterte auf
diesem AVD an `INSTALL_FAILED_INSUFFICIENT_STORAGE`. Vor F5 ausreichend
Speicher bereitstellen oder ein anderes Testgerät verwenden.

Für den platzsparenden Starttest wurde in `apps/tracking_app` folgender Build
verwendet (lokaler Testschlüssel, kein Store-Release, kein Hot Reload).

```powershell
flutter build apk --release --no-pub --target-platform android-x64 --split-per-abi
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-x86_64-release.apk
adb -s emulator-5554 shell am start -W -n de.upgear.tracking_app/.MainActivity
```

Geräte-ID vorher prüfen. Der Pixel 8 wurde für diese Sitzung ohne Snapshot,
mit Softwaregrafik und ohne Audio gestartet. Seine Konfiguration wurde nicht
dauerhaft geändert.
