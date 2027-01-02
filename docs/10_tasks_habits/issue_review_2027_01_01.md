# Momentum · Die 47 offenen Issues am 1. Januar 2027

> **Nachtrag zur Umsetzung.** Die neun anschließend lokal integrierten Issues sind mit Bedienwegen und Abnahmefällen in der [Umsetzungsübersicht](umsetzung_neun_issues_2027_01_01.md) beschrieben. Die folgenden Bestandszahlen und technischen Befunde dokumentieren den Zeitpunkt der Abstimmung vor den Änderungen.

Die erneute Prüfung aller [offenen GitHub-Issues](https://github.com/ListeFungus/Momentum/issues) einschließlich der Kommentare zu #10, #19 und #55 ergab zwei Änderungen seit dem [letzten Stand](issue_review_2026_12_31.md). Die Hinweise zu „Kein Eintrag“ und zur Tageswahl ergänzen #55. Die installierte Version ist Thema des neuen Issues #57.

- **32 Issues** haben eine Umsetzung im lokalen Stand. 22 sind in der Bestandsübersicht zusammengefasst, zehn haben konkrete offene Geräte- oder Kontoabnahmen. Diese Zahlen enthalten den Sammelauftrag #36.
- **Neun Issues** haben bestätigte Anforderungen für die noch ausstehenden Änderungen. Das betrifft #12, #13, #19, #21, #22, #26, #29, #48 und #56.
- **Sechs Issues** sind als Konzepte oder zurückgestellte Funktionen erfasst. Dazu gehören die mit #12 geklärten Projektphasen aus #20 sowie #27, das zusammen mit #14 zurückgestellt wurde.

Damit ist die fachliche Abstimmung dieser Runde abgeschlossen. Die GitHub-Issues bleiben für die Umsetzung oder Abnahme offen. Die folgenden Abschnitte unterscheiden bestätigte Regeln von technischen Empfehlungen.

## Was sich in der App geändert hat

Bei [#55](issue_55.md) steht „Kein Eintrag“ für zurückliegende Tage mit Korrekturrecht in „Zum Nachtragen“. Wer eine Antwort speichert, sieht zuerst den gewählten Tag, die bisherige Antwort und die geplante Änderung. Für einen anderen Tag wird genau dessen Eintrag geladen. Reine Wertkorrekturen behalten den bisherigen Durchführungstag. Änderungen während der Auswahl werden abgefangen. Für die spätere Geräteabnahme enthält die [Beschreibung zu #55](issue_55.md) Vergleichsbilder und konkrete Prüfschritte.

Für #57 liest [Optionen → App-Version](../../lib/core/settings/options_screen.dart) bereits die Paketdaten des installierten Builds aus. Die Android-Bundles 12 und 13 enthalten beide den Versionsnamen 1.0.0. Der [zusätzliche Test](../../test/core/settings/options_screen_test.dart) startet die Ansicht mit den zwei unterschiedlichen Buildnummern. Es gibt keine getrennte Patchnummer.

## Ergebnisse der Abstimmung

### #19 und #48 · Unteraufgaben und bestehende Aufgaben

**Bestätigt für #19** ist der Abschluss in beiden Richtungen. Wer „Bad putzen“ abhakt, erledigt alle noch offenen Schritte mit. Wer nach Dusche, Toilette und Waschbecken zuletzt den Boden abhakt, erledigt damit automatisch die Hauptaufgabe. Bei drei von vier Häkchen ist sie noch offen. Ein frei gewählter Bearbeitungsstatus wie „Warte auf Antwort“ bleibt vom Abschluss getrennt.

**Vorschlag für die Rücknahme** ist, den Zustand unmittelbar vor der Aktion wiederherzustellen. Waren drei Schritte bereits erledigt, bleibt nach „Rückgängig“ nur der vierte offen.

**Bestätigt für die erste Umsetzung ist Variante A.** Jedes Vorkommen der Hauptaufgabe hat seine eigene Checkliste. Schritte erscheinen innerhalb der Hauptaufgabe, lassen sich einzeln abhaken und können eigene Notizen enthalten. Die Fälligkeit ist gemeinsam. „Bad putzen“ zählt einmal in der Projektstatistik. Bei der nächsten Wiederholung beginnt die Checkliste erneut. Frühere Häkchen und Notizen bleiben dem jeweiligen Termin zugeordnet.

**Variante B bleibt für später offen.** Einzelne Schritte könnten dann als eigenständige Aufgaben mit eigenen Terminen, Erinnerungen, Prioritäten und Kalendereinträgen geführt werden. Für die spätere Erweiterung empfiehlt sich eine stabile Kennung pro Schritt, unabhängig von Titel und Reihenfolge. Das ist eine technische Empfehlung.

### #48 · Bestätigte Regel „Ab jetzt“

Alle Einstellungen einer bestehenden Aufgabe sollen über „Bearbeiten“ änderbar sein, einschließlich der Umstellung auf Unteraufgaben. Niemand muss dazu die alte Aufgabe löschen oder die neue selbst anlegen. Beim Speichern wird die Änderung für die Zukunft übernommen. Frühere Einträge und Auswertungen bleiben unverändert. Die bereits festgelegte Ausnahme zur Umwandlung einer einmaligen Aufgabe in ein Habit bleibt bestehen.

| Zustand beim Speichern | Bestätigtes Verhalten | Beispiel „Spiegel reinigen“ hinzufügen |
| --- | --- | --- |
| Noch nicht begonnen | Die Änderung gilt sofort für den offenen Eintrag. | Aus 0 von 4 wird 0 von 5. |
| Bereits erledigt | Die Erledigung bleibt unverändert. | 4 von 4 bleibt erledigt. Heute entsteht keine weitere Aufgabe. |
| Wiederkehrend und angefangen | Der laufende Termin behält die bisherige Fassung. Die Änderung gilt ab der nächsten Wiederholung. | Heute bleibt es bei 3 von 4. Der nächste Termin beginnt mit 0 von 5. |
| Einmalig und angefangen | Die Änderung gilt sofort. Vorhandener Fortschritt und Notizen bleiben erhalten. | Aus 3 von 4 wird 3 von 5. Die bisherigen drei Häkchen bleiben gesetzt. |

**Technischer Stand.** Die Tabelle beschreibt die vereinbarte Abnahme. Im [Bearbeitungsformular](../../lib/features/aufgaben/presentation/task_edit_screen.dart) werden Rhythmusänderungen bisher für morgen vorgemerkt. Der [Schreibpfad](../../lib/features/aufgaben/data/aufgaben_repository.dart) sperrt noch Änderungen an der Messkonfiguration. Die neuen Regeln sind noch zu integrieren. Sie betreffen die Struktur der Aufgabe. Die Korrektur einzelner Antworten über #55 bleibt unabhängig davon möglich.

### #19 · Bestätigte Bearbeitungsstatus

Nutzer können eigene Status mit Namen und Farbe anlegen und wiederverwenden. Der gewählte Status erscheint direkt auf der Aufgabenkarte. Er ist unabhängig vom Abschluss und vom Fortschritt der Checkliste. Beim Anlegen eines Status lässt sich wählen, was mit der Frist passiert.

| Einstellung | Beispiel | Wirkung |
| --- | --- | --- |
| Frist läuft weiter | In Bearbeitung | Die bisherigen Fristen und Folgen der Aufgabe bleiben aktiv. |
| Frist pausiert | Warte auf Antwort | Solange dieser Status gilt, ruht die Frist. Für diese Zeit entstehen keine negativen Konsequenzen. |

**Abgeleitete Umsetzungsregeln.** Die Pause gilt für den betroffenen offenen Termin. Beim Fortsetzen bleibt die vor der Pause verfügbare Restzeit einschließlich eines Puffers erhalten. Der Wechsel zwischen zwei pausierenden Status verlängert die Restzeit nicht doppelt. Ein neuer fester Serientermin startet unabhängig davon. Bei einer Wiederholung nach Abschluss erzeugt der Wartestatus keinen Folgetermin.

**Prüffall.** „Arzttermin vereinbaren“ steht bei zwei von drei Schritten. Während „Warte auf Antwort“ überschreitet die Aufgabe den ursprünglichen Fälligkeitstag. Beim nächsten App-Start ist die Aufgabe weiterhin offen, hat zwei Häkchen und keinen automatischen Misserfolg. Im Vergleichsfall „In Bearbeitung“ greift die konfigurierte Fristregel. Die Prüfung gehört auch in den [Schreibpfad beim Tageswechsel](../../lib/features/aufgaben/data/task_instance_scheduler.dart).

### #13 · Nächsten Wiederholungstermin beim Erledigen einer Aufgabe festlegen

Der [Originalwunsch N11](phase_20_private_test/mobile_test_round_2_2026_10_11.md) ergänzt die bestehenden Rhythmen um eine wählbare Wiederholungsart. Den ersten Termin regulär festlegen. Beim Erledigen einen Folgetermin über „Morgen“, „In 5 Tagen“, „In 1 Woche“, „In 2 Wochen“ oder ein frei gewähltes Datum einplanen. Uhrzeit und Dauer bleiben optional. Beim nächsten Abschluss ist ein anderer Abstand möglich.

**Bestätigt für #13** sind die Auswahl beim Abhaken und die folgenden fünf Regeln.

1. „Abbrechen“ lässt die Aufgabe unerledigt. Es entsteht kein Folgetermin.
2. „Ohne Folgetermin abschließen“ erledigt die Aufgabe und beendet die Serie. Die Historie bleibt erhalten.
3. Die Abstände zählen ab dem tatsächlichen Erledigungstag. Bei einem Nachtrag ist der bestätigte Durchführungstag maßgeblich.
4. Der nächste Termin lässt sich nachträglich verschieben.
5. „Rückgängig“ entfernt einen noch unbearbeiteten Folgetermin und öffnet die ursprüngliche Aufgabe wieder.

**Abgeleitete Umsetzungsregeln.** Abschluss und genau einen ausgewählten Folgetermin zusammen speichern. Bei einem Abbruch nach dem letzten Haken einer Checkliste bleiben die zuvor einzeln gesetzten Häkchen erhalten. Einen bereits bearbeiteten Folgetermin bei einer Rücknahme schützen und den Grund anzeigen. Die Abstände in lokalen Kalendertagen rechnen, auch über eine Zeitumstellung.

**Prüffall.** Die Aufgabe war am 3. Mai fällig, wurde am 4. Mai erledigt und am 6. Mai nachgetragen. „In 1 Woche“ ergibt genau einen Termin am 11. Mai. Nach „Rückgängig“ ist der ursprüngliche Eintrag wieder offen und der noch unbearbeitete Folgetermin verschwunden.

### #21 · Aufgabenzeit mit Timer und manuellen Zeiteinträgen erfassen

Der [Originalwunsch #016 und #017](phase_20_private_test/mobile_test_feedback_2026_10.md) unterscheidet den geschätzten Aufwand von der gemessenen Arbeitszeit. Das [Tagesbudget](../../lib/features/aufgaben/presentation/aufgaben_screen.dart) nutzt bisher die geplanten Minuten. „Dauer“ existiert bereits als Messwert. Für die tatsächliche Arbeitszeit sollen mehrere Sitzungen pro Aufgabe nachvollziehbar sein.

**Bestätigt für #21.** Die Zeitmessung ist optional. Bei aktivierter Zeitmessung zeigt die ausgeklappte Aufgabenkarte die geplante und die tatsächlich erfasste Dauer sowie die einzelnen Sitzungen.

- Timer starten, pausieren und stoppen oder Zeit manuell eintragen. Beide Eingabewege lassen sich kombinieren.
- Es läuft höchstens ein Timer gleichzeitig. Ein laufender Timer läuft auch nach Schließen der App weiter.
- Mehrere Sitzungen pro Aufgabentermin werden summiert. Jede Sitzung lässt sich einzeln bearbeiten und löschen.
- Das Stoppen des Timers und das Erledigen der Aufgabe sind unabhängige Aktionen. Ein späterer Statistikvergleich soll geplante und tatsächliche Dauer gegenüberstellen.

**Abgeleitete Umsetzungsregeln.** Beim Wechsel zu einer anderen Aufgabe das Pausieren des laufenden Timers anbieten. Start und Pausen lokal sichern, damit die Zeit auch offline und nach einem Neustart nachvollziehbar bleibt. Die erfasste Zeit verändert das geplante Tagesbudget nicht.

**Prüffall.** Für „Bad putzen“ sind 45 Minuten geplant. Nach 20 Minuten per Timer und 12 Minuten manuell zeigt die Karte 32 Minuten an. Nach einem Neustart bleibt die Summe gleich. Eine Korrektur von 12 auf 10 Minuten ergibt 30 Minuten, das Löschen dieser Sitzung 20 Minuten. Die Aufgabe bleibt offen und die Planung bei 45 Minuten.

### #22 · Externe Kalender in Momentum anzeigen oder synchronisieren

Der [Originalwunsch #019](phase_20_private_test/mobile_test_feedback_2026_10.md) sieht externe Termine neben den eigenen Aufgaben vor.

**Bestätigt für #22 ist Variante A.** Nutzer wählen einzeln aus, welche bereits auf dem Gerät verfügbaren Kalender eingeblendet werden. Momentum liest die Termine und zeigt sie neben eigenen Aufgaben an. Farbe und Kalendersymbol kennzeichnen externe Termine. Antippen öffnet den Termin in der ursprünglichen Kalender-App. Momentum überträgt externe Termine nicht an Firebase.

**Variante B bleibt für später offen.** Eine Synchronisierung in beide Richtungen könnte das Erstellen, Verschieben und Bearbeiten externer Termine in Momentum sowie die Übertragung von Momentum-Aufgaben in einen externen Kalender umfassen.

**Abgeleitete Umsetzungsregeln.** Der lokale Kalender bleibt bei verweigertem oder entzogenem Zugriff nutzbar. Externe Termine erzeugen keine Aufgabeninstanzen, fließen nicht in die Aufgabenstatistik ein und werden nicht über Projekte freigegeben.

### #26 · Mehrere aktive Ziele für eine Aufgabe oder ein Habit ermöglichen

Der [Originalwunsch](release_ideas.md) verbindet eine kurzfristige und eine langfristige Perspektive auf dieselben Eingaben. Die bisherigen [Zielarten](../../lib/features/aufgaben/data/task_goal.dart) und die [Kartenanzeige](../../lib/features/aufgaben/data/task_card_metric.dart) bilden die Grundlage.

**Bestätigt für #26.** Für Aufgaben und Habits mit Ja/Nein-Antworten oder Messwerten können mehrere Ziele gleichzeitig aktiv sein. Jedes Ziel hat ein eigenes Zeitfenster, wird unabhängig ausgewertet und lässt sich einzeln bearbeiten, pausieren und archivieren. Frühere Zielbewertungen bleiben erhalten.

Das frei gewählte Hauptziel erscheint auf der kompakten Karte. Aufgeklappt sind alle Ziele sichtbar. Die Wahl des Hauptziels bestimmt nur die Anzeige. Eine gemeinsame Gesamtbewertung ist vorerst nicht vorgesehen.

**Beispiel.** An fünf der letzten sieben Tage und an 21 der letzten 30 Tage wurde gelesen. Das kurzfristige Ziel von fünf Tagen ist erreicht. Für das langfristige Ziel von 80 % stehen 70 % zu Buche. Beide Ergebnisse bleiben nebeneinander sichtbar.

### #14 und #27 · Monitoring und Skaleneingaben

**Gemeinsam zurückgestellt.** Fragebögen gehören zum Monitoring. Diagnostik und Monitoring sollen später einen gemeinsamen Bereich erhalten. Die Tagesübersicht kann einen fälligen Check-in öffnen, ohne eine zweite Messung anzulegen. Einfache Zahlentrackings bleiben erhalten. Skalen sollen als wiederverwendbare Eingabe auch für andere Bereiche wie Workouts nutzbar sein. Siehe [Masterplan](../00_overview/app_masterplan.md#3-diagnostik).

Der [Strukturplan](task_structure_plan.md) sieht eine optionale Skala als Eingabe für Messwerte vor. Die [bestehende Zahleneingabe](../../lib/features/aufgaben/data/task_value_draft.dart) unterscheidet bereits zwischen einem leeren Feld und dem Zahlenwert 0.

**Ideen für die spätere Ausarbeitung.** Stimmung und Energie von 1 bis 10, Schmerz und Stress von 0 bis 10, jeweils in Einerschritten. Zusätzlich eigene Skalen mit Minimum, Maximum, Schrittweite und Beschriftung der beiden Endpunkte anbieten. Zahlen, Schieberegler und Smileys sind mögliche Eingabeformen. Kein Wert ist vorausgewählt. Die Bewertungsrichtung ist pro Skala wählbar. Höhere Werte, niedrigere Werte oder eine neutrale Darstellung sind möglich.

Verlauf, Durchschnitt und optionale Ziele verwenden dieselben Messwerte. Fehlende Angaben bleiben Lücken. Bei den Werten 0 und 4 sowie einem Tag ohne Eingabe beträgt der Durchschnitt 2. Die App zieht keine medizinischen Schlüsse aus den Werten.

### #29 · Aufgaben mit Abhängigkeiten verknüpfen

Der [Strukturplan](task_structure_plan.md) beschreibt eine Aufgabe B, die erst nach Aufgabe A begonnen werden kann. Beide Aufgaben behalten ihre eigenen Einträge und Termine.

**Bestätigt für #29.** Beim Erstellen und Bearbeiten lassen sich mehrere Voraussetzungen für eine einzelne Aufgabe oder einen konkreten Wiederholungstermin wählen. Die gesperrte Aufgabe bleibt sichtbar und zeigt, welche Voraussetzungen fehlen. Sobald alle erfüllt sind, kann die Aufgabe abgehakt werden. Verknüpfungen lassen sich jederzeit entfernen. Direkte und indirekte Kreise sind ausgeschlossen. Abhängigkeiten zwischen ganzen Serien bleiben für später offen.

**Fälligkeit bleibt aktiv.** Eine Abhängigkeit verhindert das Abhaken. Die Frist läuft während der Sperre weiter. Beim Freigeben bleibt der ursprüngliche Termin erhalten. Ein bewusst gesetzter Bearbeitungsstatus mit Fristpause aus #19 ist davon unabhängig.

**Prüffall.** „Regal aufbauen“ ist am Freitag fällig. Solange „Lieferung annehmen“ offen ist, zeigt die Karte am Freitag sowohl die Fälligkeit als auch den Grund der Sperre. Wird die Lieferung am Freitag angenommen, lässt sich die Aufgabe direkt abhaken. Uhrzeit und Fälligkeit bleiben gleich.

**Bestätigt für den Tageswechsel.** Erinnerungen und Überfälligkeit bleiben aktiv. Eine gesperrte Aufgabe bleibt offen und erhält während der Sperre keinen automatischen negativen Abschluss. Auch ein automatisches „Kein Eintrag“ würde sie aus der offenen Liste entfernen. Nach der Freigabe bleibt sie mindestens bis zum Ende des Freigabetags abhakbar. Ein längerer bestehender Puffer bleibt erhalten. Die Statistik erfasst die tatsächliche Verspätung. Spätere Änderungen an einer Voraussetzung öffnen eine bereits erledigte Folgeaufgabe nicht wieder.

**Prüffall über den Tageswechsel.** Am Samstagmorgen ist „Regal aufbauen“ gesperrt und seit Freitag überfällig. Sobald die Lieferung am Samstag angenommen wird, kann die Aufgabe direkt in der offenen Liste abgehakt werden. Bei Erledigung am Samstag verzeichnet die Statistik einen Tag Verspätung. Der Freitag bleibt der Fälligkeitstag.

**Technischer Stand.** Die [Tests der bisherigen Fristfolgen](../../test/features/aufgaben/data/aufgaben_repository_test.dart) und der [Test zum Wiederöffnen](../../test/features/aufgaben/presentation/past_answers_test.dart) zeigen, dass eine automatische Fristfolge das erneute Öffnen verhindern kann. Der Schutz muss daher auch beim Tageswechsel greifen. Die Abhängigkeiten aus #29 sind noch nicht implementiert.

### #12 und #20 · Pause, Abschluss und erneute Durchführung

**Bestätigtes Bedienkonzept für Auszeiten.** Die [Urlaubsvorlage mit Tagesansicht](../uiux/auszeiten/konzept.md) bündelt Kategorien, Projekte, Aufgaben und Habits. Neue Routinen folgen der Auswahl, einzelne Ausnahmen sind möglich. „Ohne Wertung“ erhält den Rhythmus und die Serie, ohne Erinnerungen oder Rückstände zu erzeugen. Feste Fälligkeiten bleiben aktiv. Bei geteilten Inhalten gilt „Nur für mich“. „Für alle“ braucht eine ausdrückliche Auswahl und die passende Berechtigung. Die Umsetzung steht aus.

**Bestehendes Verhalten.** Der [manuelle Abschluss](../../lib/features/projekte/data/project_goal_repository.dart) hält den Zielstand fest. Wiederöffnen setzt denselben Durchlauf fort. Ein Messwert kann mehreren Projekten dienen. Die [bestehenden Tests](../../test/features/projekte/data/project_goals_test.dart) prüfen dieses Verhalten.

**Bestätigt für „Sechs Wochen Keto“.** Eine Auszeit allein lässt die Projektlaufzeit unverändert. Wer das ganze Projekt auswählt, kann zusätzlich „Projektlaufzeit ebenfalls pausieren“ wählen. Vor der Bestätigung zeigt Momentum das bisherige und das neue Zielende. Bei einem Dauerziel von 42 Tagen bleiben nach 21 aktiven Tagen und einer Woche Projektpause noch 21 Tage übrig. Das Zielende verschiebt sich vom 25. Juli auf den 1. August. Ein fest vereinbartes Enddatum bleibt stehen. Der Abschluss bleibt manuell.

Während der Projektpause entfallen neue Termine für reine Projektroutinen wie „Keto-Makros erfassen“. Pausentage zählen dabei nicht als verpasst. Feste Kalendertermine bleiben stehen. Eine übergreifende Messreihe wie „Gewicht“ läuft weiter und erhält keine zweite Kopie.

**Bestätigt für die Historie.** Ein Abbruch erhält den bisherigen Fortschritt. Wiederöffnen führt denselben Verlauf fort. Ein neuer Durchlauf übernimmt die Vorlage, beginnt mit eigenem Fortschritt und erhält den alten Verlauf zum Vergleich. Projektphasen ermöglichen zum Beispiel den Vergleich der Gewichtswerte vor, während und nach Keto. Übergreifende Trackings laufen weiter.

**Abgeleitete Regeln.** Eine persönliche Auszeit darf das Zielende eines gemeinsamen Projekts nicht verschieben. Eine Phase grenzt den Zeitraum für die Auswertung ein. Ob die Projektroutinen pausieren, steuert die Auszeit. Überlappende Pausentage verlängern ein Dauerziel jeweils nur einmal.

### #56 · Gemeinsame Projekte · Erledigungen pro Person, Projektquote und Tagesdurchschnitt

**Originalauftrag.** Für einen frei wählbaren Zeitraum die Anzahl und auf Wunsch den Anteil der Erledigungen je Person zeigen. Die Auswertung gilt für gemeinsame Projekte und Kategorien. Projektquote und Tagesdurchschnitt sollen je Projekt und über alle Projekte verfügbar sein.

**Bestätigt für #56.** Die beiden Zeitbezüge gelten für den gewählten Bereich und die Gesamtansicht.

- **Im Zeitraum erledigt.** Beiträge und Tagesdurchschnitt richten sich nach dem tatsächlichen Durchführungstag aus [#55](issue_55.md). Der Tagesdurchschnitt teilt die Zahl der Erledigungen durch alle ausgewählten Kalendertage einschließlich der Tage ohne Erledigungen. Der Anteil einer Person bezieht sich auf alle Erledigungen im Zeitraum. Ohne Erledigungen entfallen die Prozentanteile.
- **Im Zeitraum fällig.** Die Projektquote zeigt, wie viele der im Zeitraum fälligen Aufgaben inzwischen erledigt sind. Eine spätere Erledigung verbessert die Quote des ursprünglichen Zeitraums. Die Verspätung bleibt sichtbar. Ohne Fälligkeiten entfällt die Quote.

**Rechenbeispiel aus [#56](https://github.com/ListeFungus/Momentum/issues/56).** In zehn Tagen waren 40 Aufgaben fällig. Davon wurden 30 innerhalb dieser zehn Tage erledigt. Weitere Erledigungen gab es in diesem Beispiel nicht. Die Projektquote beträgt 75 %, der Durchschnitt drei Erledigungen je Kalendertag. Max hat 18 abgehakt (60 %), Anna zwölf (40 %).

| Termin | Beitrag der Person und Tagesdurchschnitt | Projektquote |
| --- | --- | --- |
| Fällig am 31. Juli, erledigt am 2. August, eingetragen am 4. August | August | Juli, nachträglich als erledigt und zwei Tage verspätet |
| Fällig am 2. August, erledigt am 31. Juli | Juli | August, vorzeitig erledigt |

**Bestätigt für die Zuordnung.** Der gültige Abschluss zählt einmal für die Person, die abgehakt hat. Eine reine Korrektur überträgt den Beitrag nicht. Wiederöffnen nimmt ihn zurück, erneutes Abhaken ordnet ihn neu zu. Bei unklarer Zuordnung erscheint „Unbekannt“. Persönliche Auszeiten verändern die gemeinsame Statistik nicht.

**Abgeleitete Prüffälle.** Ein über Kategorie und Projekt sichtbarer Termin zählt in der Gesamtansicht einmal. Bei zwei Erledigungen von Anna und einer ohne belegbare Person beträgt Annas Anteil zwei von drei. Eine [für alle ausgesetzte Routine](../uiux/auszeiten/konzept.md) bleibt im betreffenden Zeitraum gemeinsam ohne Wertung.

**Prüffall zum Monatswechsel.** Am 31. Juli sind zehn Aufgaben fällig, neun werden sofort erledigt. Anna erledigt die letzte am 2. August und trägt sie am 4. August nach. Die Juliquote steigt von 90 % auf 100 %. Die Zahl der im Juli erledigten Aufgaben bleibt bei neun. Annas Beitrag und die Erledigung für den Tagesdurchschnitt gehören zum 2. August.

**Technischer Befund.** Beim [Abgleich](../../lib/core/firebase/spark_sync.dart) kann ein Konto bereits infolge eines automatischen Abschlusses hinterlegt sein. Eine [spätere Antwort](../../lib/core/firebase/spark_sharing.dart) kann diese Zuordnung übernehmen. Für neue Daten empfiehlt sich eine eindeutige Zuordnung des wirksamen manuellen Abschlusses. Die letzte Bearbeitung allein belegt keine Erledigung.

## Fachliche Entscheidungen

| Originalauftrag | Entscheidung und Empfehlung |
| --- | --- |
| [#12](https://github.com/ListeFungus/Momentum/issues/12) · Kategorien von abschließbaren Projekten und Zielen trennen | Kategorien, Übernahme alter Projekte, private Ausnahmen, gemeinsame Ziele und manueller Abschluss sind umgesetzt. Die optionale Laufzeitpause, der Abbruch mit erhaltenem Fortschritt und die erneute Durchführung aus Vorlage sind bestätigt. Umsetzung dieser Ergänzungen offen. |
| [#13](https://github.com/ListeFungus/Momentum/issues/13) · Nächsten Wiederholungstermin beim Erledigen einer Aufgabe festlegen | Bestätigt sind die flexible Terminwahl ab dem tatsächlichen Durchführungstag, Abbruch, ausdrückliches Serienende, Verschieben und Rücknahme eines unbearbeiteten Folgetermins. Umsetzung offen. |
| [#19](https://github.com/ListeFungus/Momentum/issues/19) · Unteraufgaben, Checklisten und frei definierbare Bearbeitungsstatus | Bestätigt sind Variante A mit gemeinsamem Abschluss sowie wiederverwendbare Status mit Name, Farbe und wählbarer Fristpause. Variante B bleibt für später offen. Umsetzung offen. |
| [#21](https://github.com/ListeFungus/Momentum/issues/21) · Aufgabenzeit mit Timer und manuellen Zeiteinträgen erfassen | Bestätigt sind optionale Zeiterfassung, ein aktiver Timer auch bei geschlossener App, manuelle Eingaben sowie einzeln bearbeitbare und löschbare Sitzungen. Umsetzung offen. |
| [#22](https://github.com/ListeFungus/Momentum/issues/22) · Externe Kalender in Momentum anzeigen oder synchronisieren | Variante A ist bestätigt. Ausgewählte Gerätekalender lesend einblenden und Termine in der Kalender-App öffnen. Variante B mit Synchronisierung in beide Richtungen bleibt für später offen. Umsetzung offen. |
| [#26](https://github.com/ListeFungus/Momentum/issues/26) · Mehrere aktive Ziele für eine Aufgabe oder ein Habit ermöglichen | Unabhängige Ziele für Ja/Nein und Messwerte, wählbares Hauptziel, Einzelverwaltung und Erhalt früherer Bewertungen sind bestätigt. Umsetzung offen. |
| [#29](https://github.com/ListeFungus/Momentum/issues/29) · Aufgaben mit Abhängigkeiten verknüpfen | Fälligkeit und Erinnerungen bleiben aktiv. Die gesperrte Aufgabe bleibt mindestens bis zum Ende des Freigabetags offen. Die tatsächliche Verspätung zählt. Umsetzung offen. |
| [#48](https://github.com/ListeFungus/Momentum/issues/48) · Bestehende Aufgaben vollständig über „Bearbeiten“ ändern und bisherige Historie erhalten | „Ab jetzt“ ist bestätigt. Die vier Fälle für unbegonnene, abgeschlossene, laufende wiederkehrende und laufende einmalige Aufgaben sind oben festgehalten. Umsetzung offen. |
| [#56](https://github.com/ListeFungus/Momentum/issues/56) · Gemeinsame Projekte: Erledigungen pro Person, Projektquote und Tagesdurchschnitt anzeigen | Bestätigt sind Beiträge und Tagesdurchschnitt nach Durchführungstag und die Projektquote nach Fälligkeit. Der gültige Abschluss zählt einmal. Unbelegte Zuordnungen erscheinen als „Unbekannt“. Umsetzung offen. |

## Konzepte und zurückgestellte Funktionen

Die [bisherigen Varianten und Beispiele](issue_review_2026_12_30.md) werden durch die gemeinsame Entscheidung zu #14 und #27 ergänzt.

| Originalauftrag | Stand der Ausarbeitung |
| --- | --- |
| [#14](https://github.com/ListeFungus/Momentum/issues/14) · Eigenen Monitoringbereich für Messwerte und Check-ins konzipieren | Gemeinsam mit #27 zurückgestellt. Fragebögen gehören zum Monitoring. Fällige Check-ins bleiben über die Tagesansicht erreichbar. |
| [#27](https://github.com/ListeFungus/Momentum/issues/27) · Skaleneingaben für Stimmung, Energie und Schmerz hinzufügen | Gemeinsam mit #14 zurückgestellt. Wiederverwendbare Skaleneingabe für den späteren Bereich Diagnostik und Monitoring vorsehen. |
| [#18](https://github.com/ListeFungus/Momentum/issues/18) · Aufgaben durch spielerische Paarvergleiche priorisieren | Der Vergleich erzeugt einen Entwurf. Die bestehende Reihenfolge erst nach ausdrücklicher Übernahme ändern. |
| [#20](https://github.com/ListeFungus/Momentum/issues/20) · Zeitlich begrenzte Projektphasen mit historischen Auswertungen | Bestätigt sind Zeitfenster für historische Vergleiche. Übergreifende Trackings laufen unabhängig weiter. Umsetzung offen. |
| [#46](https://github.com/ListeFungus/Momentum/issues/46) · Konzept prüfen: Erfolgsquoten nachträglich auswerten und Aufgabenerstellung vereinfachen | [Rechenbeispiel](issue_review_2026_12_30.md) für 25 von 32 Terminen ergibt 78,1 %. Bei gleichen Aufgabengewichten sind es 87,5 %. Termine als Standard empfehlen und die bestehenden Ziele aus #45 erhalten. |
| [#47](https://github.com/ListeFungus/Momentum/issues/47) · Kalender für zukünftige Tage öffnen und Vorschau für abhängige Aufgaben klären | Vorblättern und „+1?“ sind vorhanden. Vorgeschlagen ist höchstens eine bedingte Vorschau ohne neue Instanz. Regeln für feste Folgetermine aus #54 bleiben erhalten. |

## Konkrete Geräte- und Kontoabnahmen

| Originalauftrag | Lokaler Stand und Abnahme |
| --- | --- |
| [#1](https://github.com/ListeFungus/Momentum/issues/1) · App reagiert beim Laden, Tageswechsel und Eingaben sehr langsam | Der Tageswechsel wurde bereits beschleunigt. Start und Eingabeverzögerung auf dem betroffenen Handy bei gleichem Datenbestand vergleichen. |
| [#5](https://github.com/ListeFungus/Momentum/issues/5) · Projektansicht: direkte Aufgaben- und Habit-Eingabe auf dem Handy nachtesten | Direkte Eingaben sind vorhanden. Überfällige Einträge verwenden jetzt die Tageswahl aus #55. Noch auf dem Handy mit einem eigenen Projekt prüfen. |
| [#30](https://github.com/ListeFungus/Momentum/issues/30) · Datumsverschiebung und zusätzliche Aufgabeninstanzen bei Zeitzonenwechsel prüfen | Dateibasierte Zeitzonentests liegen vor. Einen echten Wechsel mit gesichertem Bestand prüfen, auch auf doppelte Termine und verschobene Antworten. |
| [#32](https://github.com/ListeFungus/Momentum/issues/32) · Willkommensseite bei jedem Kaltstart als zusätzlichen Schritt prüfen | Direktstart vorhanden. Kaltstart mit bestehenden Daten auf dem Handy prüfen. |
| [#33](https://github.com/ListeFungus/Momentum/issues/33) · Tägliche Ja/Nein-Habits bei langer Tracking-Liste leichter erreichbar machen | [Neuer Test](../../test/features/aufgaben/presentation/habit_order_test.dart) mit 20 Trackings, davon vier Uhrzeiten. Ja, Nein und Rücknahme erhalten den ungespeicherten Uhrzeitwert. Den früheren Emulatornachweis für den geänderten Build ergänzen. |
| [#36](https://github.com/ListeFungus/Momentum/issues/36) · P2 · Aufgaben, Kalender und Trackings verbessern und neun Issues prüfen | Sammelauftrag zu #4–9 und #31–33. Die Restpunkte sind bei den einzelnen Issues erfasst. [Bisheriger Android-Test](../superpowers/reports/2026-12-12-p2-android-qa.md). |
| [#51](https://github.com/ListeFungus/Momentum/issues/51) · Freigegebene Projekte: Nur der Ersteller kann Aufgaben hinzufügen oder hineinverschieben | Projektbeiträge werden für Bearbeitungsrechte geprüft. Verschieben und Neuanlegen noch mit zwei echten Konten testen. |
| [#53](https://github.com/ListeFungus/Momentum/issues/53) · Teilen von Aufgaben und Projekten sowie Verwaltung gemeinsamer Inhalte und Connections überarbeiten | [Teilen und Verwaltung](../uiux/sharing-53.md) ist integriert. In beiden Rollen prüfen, welche Inhalte nach einem Entzug sichtbar bleiben. |
| [#55](https://github.com/ListeFungus/Momentum/issues/55) · Antworten für vergangene Tage jederzeit nachtragen oder korrigieren | [Antworttag und Korrekturen](issue_55.md) erweitert. Gestern und vorgestern mit dem aktualisierten Build und anschließend mit einem zweiten berechtigten Konto prüfen. |
| [#57](https://github.com/ListeFungus/Momentum/issues/57) · Installierte App-Version und Buildnummer in den Einstellungen anzeigen | Die Versionszeile ist vorhanden. Der Neustart wurde für 1.0.0 (12) und 1.0.0 (13) simuliert. Die Prüfung nach einem echten Update steht aus. |

## Im lokalen Stand bereits enthalten

| Originalauftrag | Lokaler Stand und Abnahme |
| --- | --- |
| [#3](https://github.com/ListeFungus/Momentum/issues/3) · Fasten-Bündel: Zeitdifferenz über Mitternacht wird nicht berechnet | Zeit über Mitternacht und Rollenzuordnung sind abgedeckt. |
| [#4](https://github.com/ListeFungus/Momentum/issues/4) · Links in Aufgabenbeschreibungen direkt öffnen | Links in der Beschreibung öffnen sich direkt. |
| [#6](https://github.com/ListeFungus/Momentum/issues/6) · Aufgabenbeschreibungen ohne Bearbeiten markieren und kopieren | Beschreibungen lassen sich markieren und kopieren. |
| [#7](https://github.com/ListeFungus/Momentum/issues/7) · Kalender: Aufgaben direkt über ein Kurzmenü erledigen | Das Kurzmenü speichert jetzt auch nach Wechsel des Antworttags nur den gewählten Eintrag. |
| [#8](https://github.com/ListeFungus/Momentum/issues/8) · Bündel: Rollen und Berechnungsreihenfolge frei zuweisen | Rollen und Rechenreihenfolge sind getrennt wählbar. |
| [#9](https://github.com/ListeFungus/Momentum/issues/9) · Uhrzeiteingabe: Tagesbezug als Gestern, Heute und Morgen anzeigen | Tagesbezug ist auswählbar. Im Korrekturdialog wird der Bezug zum gewählten Tag als Vortag oder Folgetag angezeigt. |
| [#10](https://github.com/ListeFungus/Momentum/issues/10) · Quick Task: einmalige Aufgabe mit nur einem Titel erstellen | Name genügt. Die spätere Ergänzung mit optionaler Beschreibung, Datum, Pfeilen und Kalender ist enthalten. |
| [#11](https://github.com/ListeFungus/Momentum/issues/11) · Mess- und Aufgabendaten als lesbare Datei exportieren | Lesbare Datei unter „Import & Export“ vorhanden. |
| [#15](https://github.com/ListeFungus/Momentum/issues/15) · Mehrere Trackingwerte in einem gemeinsamen Diagramm darstellen | Messreihen lassen sich im selben Zeitraum vergleichen. |
| [#16](https://github.com/ListeFungus/Momentum/issues/16) · Projekt-Dashboards mit individuell auswählbaren Diagrammen | Projekte haben ein Dashboard mit auswählbaren Diagrammen. |
| [#17](https://github.com/ListeFungus/Momentum/issues/17) · Optionales Tageslimit für Aufgaben und geplanten Zeitaufwand | Optionale Grenzen für Aufgabenzahl und geplante Minuten sind vorhanden. |
| [#23](https://github.com/ListeFungus/Momentum/issues/23) · Vorgefertigte Aufgaben und Habits als Startvorlagen anbieten | Vorlagen für Aufgaben und Habits sind vorhanden. Das Plus-Menü aus #52 führt zur Auswahl. |
| [#24](https://github.com/ListeFungus/Momentum/issues/24) · Optionale Erinnerungen für reine Trackings ohne Pflichtlogik | Reine Trackings unterstützen freiwillige Erinnerungen ohne Pflichtfolge. |
| [#25](https://github.com/ListeFungus/Momentum/issues/25) · Aktuelle und längste Erfolgsserien für Habits auswerten | Aktuelle und längste Erfolgsserie sind in den Auswertungen enthalten. |
| [#28](https://github.com/ListeFungus/Momentum/issues/28) · Eigene Einheiten anlegen und für Trackings wiederverwenden | Eigene Einheiten lassen sich anlegen und erneut wählen. |
| [#31](https://github.com/ListeFungus/Momentum/issues/31) · Fasten-Korrektur in der Bündeldetailansicht erkennbar machen | Die Bündeldetails bieten einen Hinweis und die Korrektur der Tageszuordnung. |
| [#44](https://github.com/ListeFungus/Momentum/issues/44) · Bei neuen Aufgaben mit Rhythmus „Wöchentlich“ keine Wochentage vorauswählen | Neue Wochenrhythmen starten ohne markierte Wochentage. |
| [#45](https://github.com/ListeFungus/Momentum/issues/45) · Prozentziel für erfolgreiche Eingaben um frei wählbare Tagesanzahl erweitern | Die Zahl der Tage für das Prozentziel ist wählbar. |
| [#49](https://github.com/ListeFungus/Momentum/issues/49) · Kalender: Aufgaben ohne Startzeit per Drag-and-drop als Zeitblock einplanen | Termine ohne Uhrzeit lassen sich in die Kalenderansicht ziehen und dort einplanen. |
| [#50](https://github.com/ListeFungus/Momentum/issues/50) · Heutige Aufgaben in der Liste nach geplanter Startzeit sortieren | Die heutige Aufgabenliste sortiert nach Beginn. Einträge ohne Startzeit folgen in ihrer bisherigen Reihenfolge. |
| [#52](https://github.com/ListeFungus/Momentum/issues/52) · Habits: Über das Plus eine freie Aufgabe oder eine Vorlage für tägliches Tracking wählen | Freie Aufgabe und Habitvorlagen im Plus-Menü sowie das tägliche Tracking mit offenen Tagen sind enthalten. |
| [#54](https://github.com/ListeFungus/Momentum/issues/54) · Wiederkehrende Aufgaben: Vorarbeiten erlauben und zukünftige Termine in der Prioritätenliste filtern | [Vorarbeiten](issue_54.md) mit Prüfung, ob Termine feststehen, und Filter in der Prioritätenliste ist integriert. |

## Prüfung und Gegenkontrolle

### Fachlicher Umfang

Die Gegenprüfung fand zwei weitere Wege ohne Tagesbestätigung. Auch ein erneuter Tipp auf eine Ja/Nein-Antwort und eine überfällige Aufgabe in einem Projekt verwenden jetzt die Auswahl. Abbrechen erhält die gespeicherte Antwort. Für #57 steht die Prüfung nach einem echten Update aus.

### Standards

Die Anzeige und die Freigabekarte prüfen das Schreibrecht gemeinsam. Die Dialoge nutzen dieselbe Formatierung für Zahlen, Uhrzeiten mit Tagesversatz und den vorherigen Status. Ein automatischer Misserfolg bleibt vom neutralen Status „Kein Eintrag“ unterscheidbar. Nach einem erfolgreichen Wechsel des Antworttags wird der gesendete Messwertentwurf genau einmal verworfen.

### Testergebnisse

- Vollständiger Lauf mit 428 bestandenen Flutter-Tests. Der anschließend ergänzte Test für #33 bestand zusätzlich. Bei 360 × 800 sind beide Antworten ohne Scrollen erreichbar. Bei 320 × 720 und 150 % Schrift sind beide nach dem Scrollen zur Antwort bedienbar. Der Entwurf „07:30“ bleibt nach beiden Antworten und jeder Rücknahme erhalten.
- Zwei zusätzliche Integrationstests mit dem lokalen Firestore-Emulator im Projekt `demo-momentum` bestanden. [Gemeinsame Aufgaben und Offline-Abgleich](../../scripts/spark_drift_test.dart) und [vererbte Freigaben mit privaten Ausnahmen](../../scripts/category_sharing_test.dart) prüfen die Datenwege. Für die Tagesauswahl sind die [Widget-Tests mit simulierten Freigaben](../../test/features/account/presentation/shared_content_test.dart) maßgeblich.
- Die abschließende Auswahl mit 58 Prüfungen einschließlich der zwei Bildschirmgrößen und des zusätzlichen Listentests bestand. Sie überschneidet sich mit der Gesamtsuite. Die statische Analyse, die Formatprüfung der 17 bearbeiteten Dart-Dateien und die Diff-Prüfung waren fehlerfrei.
- Der aktuelle Stand ist lokal. Keine Veröffentlichung, keine Installation und keine Änderung der produktiven Daten oder Firebase-Regeln.
