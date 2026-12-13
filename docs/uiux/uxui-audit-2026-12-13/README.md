# UX/UI-Audit – Momentum (13. Dezember 2026)

**Umfang:** Deutsche Android-App bei 360 dp Breite; den Monatskalender zusätzlich bei 320 dp. Geprüft wurden Habits, Priorität, Gruppen samt Editor, Kalender (Monat, Tag, Detail), Projekte und der Einstieg in die Erstellung. Vorher und nachher wurden auf dem Emulator aufgenommen; ein Flutter-Widgettest ergänzt den schmalen Viewport. Zielgruppe: Personen, die täglich Aufgaben und Habits erfassen.

## Urteil

Die App hat eine erkennbare, ruhige Gestaltung und eine klare Hauptnavigation. Das Erstellen-Formular führt mit eingeklappten Zusatzbereichen gut durch den häufigen Fall. Die größten Reibungen lagen beim Lesen des Kalenders und beim Einstieg in eine leere Gruppe; diese Punkte wurden umgesetzt und erneut gerendert.

| Schwere | Anzahl | Bereiche |
| --- | ---: | --- |
| S4 – kritisch | 0 | – |
| S3 – schwer | 2 | Informationsarchitektur, Interaktion |
| S2 – mittel | 6 | Visuelle Gestaltung, kognitive Last, Zustände, Sprache, Fehlervermeidung |
| S1 – gering | 0 | – |

| Dimension | Befunde |
| --- | ---: |
| Bedienbarkeit | 0 |
| Barrierefreiheit | 0 |
| Visuelle Gestaltung | 2 |
| Inhalt und Sprache | 1 |
| Zustände und Daten | 1 |
| Anpassung an Bildschirmgrößen | 0 |
| Informationsarchitektur | 1 |
| Interaktion | 1 |
| Nutzerreise | 0 |
| Kognitive Last und Einstieg | 1 |
| Vertrauen | 0 |
| Fehlervermeidung und Korrektur | 1 |
| Wahrgenommene Geschwindigkeit | 0 |

## Stärken

- Die Hauptnavigation nennt die drei Ziele direkt und markiert die aktive Seite: [Habits](habits-before-emulator.png), [Kalender](calendar-month-before-emulator.png), [Projekte](projects-before-emulator.png).
- Die Habit-Liste zeigt Fortschritt und Zustände sichtbar; die Farben tragen nicht allein die Bedeutung, da eine Legende vorhanden ist: [Habits](habits-before-emulator.png).
- Das Erstellen-Formular zeigt zuerst die wichtigsten Felder und bietet für weitere Regeln aufklappbare Bereiche: [Erstellen](create-before-emulator.png).
- Der leere Projektbereich erklärt den nächsten Schritt und bietet „Projekt“ direkt an: [Projekte](projects-before-emulator.png).

## Befunde und Umsetzung

### S3 · Kalender: Wochentage und Zahlenbedeutung fehlen

**Dimension:** Informationsarchitektur. Im [Monatskalender vorher](calendar-month-before-emulator.png) beginnen die Datumskarten ohne Wochentagszeile; die fett gesetzten Zahlen haben keine sichtbare Bedeutung. **Umsetzung:** Wochentage, eine kurze Legende und sprechende Semantik für jede Tageskarte ergänzt. Die sechs Wochen passen bei 360 dp besser in den sichtbaren Bereich: [Monatskalender nachher](calendar-month-after-emulator.png).

### S3 · Tab-Wechsel hinterlässt einen großen Grafikrest

**Dimension:** Interaktion. Beim Wechsel zu „Gruppen“ blieb auf dem Emulator ein grüner, dreieckiger Tap-Effekt über den Tabs stehen: [vorher](tab-ripple-before-emulator.png). Auch nach mehrsekündigem Warten und erneutem Wechsel verschwand er nicht. **Umsetzung:** Der Ripple-Effekt der Aufgabentabs wird nicht mehr gezeichnet; die aktive Auswahl bleibt durch Textfarbe und Unterstreichung erkennbar: [nachher](groups-after-emulator.png). Der erneute Wechsel auf demselben Emulator zeigte keinen Grafikrest.

### S2 · Leere Kalendertage konkurrieren mit belegten Tagen

**Dimension:** Kognitive Last. Im [Monatskalender vorher](calendar-month-before-emulator.png) trägt fast jede Tageskarte eine fette „0“; belegte Tage stechen dadurch kaum heraus. **Umsetzung:** Nur Tage mit Terminen zeigen eine kleine Terminmarkierung und Anzahl: [Monatskalender nachher](calendar-month-after-emulator.png).

### S2 · Kalender: Statuslinks stehen zu eng

**Dimension:** Visuelle Gestaltung. In der [Tagesansicht vorher](calendar-day-before-emulator.png) laufen „Überfällig: 130“ und „Ohne Datum: 0“ sichtbar zusammen. **Umsetzung:** Abstände und Zeilenumbruch für die drei Links ergänzt: [Tagesansicht nachher](calendar-day-after-emulator.png).

### S2 · Android-Start zeigt die Flutter-Vorlage

**Dimension:** Visuelle Gestaltung. In der [App-Liste vorher](launcher-before-emulator.png) erscheint das Flutter-Standardsymbol mit dem kleingeschriebenen Namen „momentum“. **Umsetzung:** Ein ruhiges Häkchenmotiv in den vorhandenen Momentum-Farben für adaptive und ältere Android-Icons sowie passende helle und dunkle Startflächen ergänzt. Der App-Name lautet nun „Momentum“: [App-Liste nachher](launcher-after-emulator.png).

### S2 · Leere Gruppe wirkt wie abgeschlossene Arbeit

**Dimension:** Zustände und Daten. Die [Gruppe vorher](groups-before-emulator.png) zeigt „0 von 0 bearbeitet“ und „Keine Einträge“, ohne den nächsten Schritt anzubieten. **Umsetzung:** Eine eigene Beschreibung für leere Gruppen und „Einträge hinzufügen“ mit direktem Weg zum Gruppeneditor ergänzt; das Abschlusszeichen erscheint erst bei tatsächlichen Einträgen: [Gruppe nachher](groups-after-emulator.png).

### S2 · Vorzeichen statt verständlicher Fälligkeit

**Dimension:** Inhalt und Sprache. Die [Prioritätsliste vorher](priority-before-emulator.png) verwendet „-4 Tage“ und „+19 Tage“. **Umsetzung:** Relative Angaben als „Seit 4 Tagen überfällig“, „Morgen“ oder „In 19 Tagen“ formuliert: [Priorität nachher](priority-after-emulator.png).

### S2 · Löschaktion nutzt die normale Aktionsfarbe

**Dimension:** Fehlervermeidung. „Gruppe löschen“ sieht im [Editor vorher](group-editor-before-emulator.png) wie eine normale blaue Aktion aus. **Umsetzung:** Löschsymbol und Text verwenden die Fehlerfarbe; die vorhandene Bestätigung bleibt bestehen: [Editor nachher](group-editor-after-emulator.png).

## Grenzen der Prüfung

Die aktualisierte App wurde nach einem datenerhaltenden Austausch auf demselben Emulator geprüft; die Prüfsumme der App-Datenbank blieb erhalten. Der Widgettest prüft den Kalender zusätzlich bei [320 dp](calendar-month-narrow-after.png). Tablet- und Querformat, Screenreader-Fokusfolge, exakte Kontrastwerte sowie Animationen wurden nicht bewertet.

Screenshots reproduzieren: `flutter test tool/uxui/audit_capture_test.dart`.
