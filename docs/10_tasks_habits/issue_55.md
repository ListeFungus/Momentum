# #55 Antworten für vergangene Tage jederzeit nachtragen oder korrigieren

## Auftrag

[Issue #55](https://github.com/ListeFungus/Momentum/issues/55) betrifft einzelne
Antworten auf Aufgaben und Habits, auch lange nach Fristablauf. Fehlende
Antworten lassen sich nachtragen, ein Nein lässt sich in ein Ja ändern und
Zahlenwerte lassen sich berichtigen. Nur die gewählte Instanz soll sich ändern.
Die betroffenen Auswertungen sollen den neuen Stand anzeigen.

Der Nachtrag im Issue verlangt ausdrücklich auch den Zustand „Kein Eintrag“.
Beim Speichern muss der angezeigte Antworttag vorausgewählt und änderbar sein.
Das betrifft die Zuordnung der Antwort. Der tatsächliche Durchführungstag kann
davon abweichen.

[Einfaches Habit-Tracking aus #52](https://github.com/ListeFungus/Momentum/issues/52)
behält offene Tage, ein bewusstes Nein und den Wert 0. Die
[Konfiguration aus #48](https://github.com/ListeFungus/Momentum/issues/48)
bleibt separat. Für den Durchführungstag, Korrekturen und das Wiederöffnen
gelten weiterhin [P16-06, P16-08, P16-09 und P16-15](phase_16_history_editing/history_editing_plan.md).

## Befund und Umsetzung

Die erste Korrektur machte den automatischen Abschluss bearbeitbar. Beim
erneuten Test waren die Eingabefelder für „Kein Eintrag“ im lokalen Stand
vorhanden. Die Liste ordnete den Eintrag aber als abgeschlossen ein. Die
bisherige Rückfrage änderte nur den Durchführungstag. Ein Nein konnte ohne
Bestätigung gespeichert werden. Welche Version auf dem meldenden Gerät lief,
ist offen.

- In „Heute“ oder „Habits“ den Tag wählen. Vergangene fehlende Antworten mit
  Schreibrecht stehen unter „Zum Nachtragen“. Bereits beantwortete Einträge
  lassen sich direkt korrigieren. Die Legende endet am ausgewählten Datum.
  Diese Gruppierung ist eine Bedienentscheidung. Das Datenmodell bleibt gleich.
- Die Tageskarte, der Kalender, überfällige Einträge im Projekt, abgeschlossene
  einmalige Aufgaben und geteilte Eingaben verwenden dieselbe Tageswahl.
  „Für welchen Tag soll die Antwort gespeichert werden?“ zeigt den Namen,
  die vorgeschlagene Antwort und den bisherigen Stand. Mit den Pfeilen oder
  über das Datum lässt sich eine andere vergangene Instanz auswählen.
  Abbrechen schreibt nichts. Nur der bestätigte Tag wird geändert.
- Die ursprüngliche Instanz behält ID, geplanten Tag und Definitionsversion.
  Ihre damalige Erfolgsrichtung gilt. Die Eingabe aktualisiert die laufenden
  Auswertungen. Bereits geplante Folgetermine bleiben bestehen.
- Bei einem positiven Nachtrag den tatsächlichen Durchführungstag wählen.
  Die hervorgehobene Auswahl ist der vorgesehene Tag. Eine reine Wertkorrektur
  behält den bisherigen Durchführungstag. Bei einem Bündel gilt der Bezugstag
  des jeweiligen Teiltrackings.
- Als technische Entscheidung prüft der Schreibpfad die angezeigte Instanz
  und ihre Revision in einer Transaktion. „Rückgängig“ für eine nachträgliche
  Statusantwort gilt nur für die zugehörige Korrektur. Das stellt bei Bedarf
  auch den vorherigen automatischen Abschluss wieder her.
- Der Blick auf einen anderen Tag erzeugt keine neue Instanz. Ein fehlender
  Termin, eine andere Erfassungsart oder eine unpassende Maßeinheit sperren
  das Speichern. „Wähle einen anderen Tag“ führt zurück zur Auswahl. Einen
  Tag mit anderer Einheit direkt öffnen und den passenden Wert eingeben.
  Ein virtueller Messtag wird beim ersten Speichern noch einmal auf Fälligkeit
  und konkurrierende Eingaben geprüft.
- Bei geteilten Antworten gilt der Zugriff auf die konkrete Zielinstanz.
  Pfad der Freigabe, Version und Revision stammen von diesem Tag. Bei einer
  geänderten Berechtigung oder einem offenen Abgleich den Eintrag nach der
  Synchronisierung erneut öffnen. Keine eigene Kopie der fremden Aufgabe.

## Grenzen

Der Ablauf einer Frist sperrt keine Ersatzantwort. Nach Ablauf einer
automatischen Frist, bei einem bestehenden abschlussgebundenen Folgetermin
oder bei ausgeschöpfter Rückstandsgrenze ist das erneute Öffnen gesperrt.
Die App nennt den Grund. Bei einer abgehakten Aufgabe kann man stattdessen
direkt „Nicht erledigt“ wählen. Diese Unterscheidung im Dialog ist eine
abgeleitete Bedienentscheidung.

Bei einer inzwischen geänderten Instanz den Eintrag erneut öffnen. Aufgaben
im Papierkorb zuerst wiederherstellen. Der Kalender behält seine bestehenden
Bearbeitungssperren bei pausierter Planung und zukünftigen Vorschauen.
Nur fälliges reines Tracking darf eine bislang virtuelle Messung nachtragen.
Für empfangene Inhalte gelten weiter die freigegebene Historie und die Rechte
zum Erfassen bzw. Korrigieren. Die Aktion „Nicht erledigt“ für die klassische
Checkbox ist auf eigene Aufgaben begrenzt, da die gemeinsame Checkbox nur
Erledigen und Wiederöffnen unterstützt.

## Prüfung

Die folgenden Aufnahmen stammen aus gerenderten Flutter-Widgets mit Testdaten.
Der simulierte heutige Tag ist der 1. Januar 2027. „Gestern“ liegt im Vorjahr.

| Tagesliste vorher | Tagesliste jetzt | Tag bestätigen |
| --- | --- | --- |
| ![Graue Zuordnung unter Abgeschlossen](../uiux/nachtraege-55/vorher-390.png) | ![Eintrag unter Zum Nachtragen](../uiux/nachtraege-55/tagesliste-390.png) | ![Antwortdatum und Durchführungstag](../uiux/nachtraege-55/dialog-390.png) |

Zusätzlich geprüft bei 320 Pixel Breite, dunklem Farbschema und 130 % Schriftgröße
mit [langem Namen](../uiux/nachtraege-55/dialog-320.png) und
[fehlendem Termin](../uiux/nachtraege-55/kein-termin-320.png).

- [Daten- und Auswertungstests](../../test/features/aufgaben/data/past_answers_test.dart)
- [Widget-Tests für Tagesliste und Kalender](../../test/features/aufgaben/presentation/past_answers_test.dart)
- [Korrektur eines vor Serienbeginn erfassten Pflichtwerts](../../test/features/aufgaben/data/task_early_completion_test.dart)
- [Übertrag im Projekt mit heutigem Durchführungstag](../../test/features/projekte/presentation/project_completion_test.dart)
- [Geteilte Eingaben, geänderte Rechte und ausstehender Abgleich](../../test/features/account/presentation/shared_content_test.dart)

Für die manuelle Abnahme zuerst die Buildnummer festhalten. Heute eine
Antwort speichern, gestern „Kein Eintrag“ durch „Ja“ ersetzen und vorgestern
ein „Ja“ zu „Nein“ ändern. Beide Tage erneut öffnen. Heute muss unverändert
sein. Mit zwei Konten zusätzlich prüfen, ob der gewählte Tag nach dem
Abgleich auf beiden Geräten denselben Wert zeigt. Diese Geräteprüfung steht aus.
