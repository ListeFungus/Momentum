# Pläne, Verbindungen und Daten im Alltag

[Gesamtkonzept](produktkonzept.md) · Entwurf · Bereiche 5 bis 10

## Freies Training, Vorlage und Trainingsplan

| Begriff | Zweck | Was beim Ändern erhalten bleibt |
|---|---|---|
| Freies Training | Jetzt beginnen oder nachtragen | Kann nach Abschluss als Vorlage dienen. Die Originalleistung bleibt ein eigener Eintrag. |
| Vorlage | Wiederverwendbarer Ablauf mit Reihenfolge, Blöcken und Vorgaben | Neue Fassung für spätere Starts. Bereits absolvierte Einheiten bleiben lesbar. |
| Trainingsplan | Mehrere Termine oder eine Abfolge von Einheiten über Wochen, gegebenenfalls in Zyklen | Beim Wechsel sehen Nutzer, welche zukünftigen Termine betroffen wären. |
| Geplante Einheit | Konkreter Termin oder nächster Schritt aus einem Plan | Ursprüngliche Vorgabe und spätere Anpassung bleiben unterscheidbar. |
| Workout | Tatsächlich begonnene und dokumentierte Trainingseinheit | Protokolliert konkrete Abweichungen. Ein Planwechsel schreibt die Historie nicht um. |
| Kurzeintrag | Eine direkt bestätigte Aktivität außerhalb eines längeren Workouts | Kann in ein Workout übernommen werden. Die Leistung erscheint nur einmal. |

**Ein Beispiel.** Für Mittwoch sind drei Runden aus einer Zugübung und einer Druckübung geplant. Nach zwei Runden ist das Gerät belegt. Der Nutzer ersetzt die letzte Druckübung und ergänzt zwei Dehnungen. Die Einheit zeigt die beiden Originalrunden, den Ersatz, die zwei Ergänzungen und die nicht wie geplant ausgeführte Vorgabe. „Nur heute“ ist vorbelegt. „Vorlage anpassen“ und „Künftige Termine ändern“ zeigen vor dem Speichern die betroffenen Inhalte. Tagesform und private Notizen gelangen nicht in eine Vorlage.

### Wie komplex kann ein Training werden?

Ein Block enthält eine geordnete Auswahl aus Übungen und Pausen. Einzelsätze, wechselnde Supersätze, Zirkel, zeitgesteuerte Intervalle, wechselnde Stationen und Runden mit unterschiedlichen Vorgaben sind kombinierbar. Ein Block darf eine wiederholte Teilfolge enthalten. Die laufende Ansicht zeigt den aktuellen Schritt, die nächste Aufgabe und die Runde. Vollständiges Aufklappen dient der Übersicht.

- Sollbereiche wie 8–12 Wiederholungen, Dauer, Last, Zielanstrengung, Bewegungsqualität und Pause können pro Abschnitt variieren. Wiederholen kopiert die Vorgabe. Die Leistung braucht eine Bestätigung.
- Spontanes Umordnen, Auslassen, Ersetzen und Hinzufügen verändert den laufenden Ablauf. Ausgeführte Abschnitte behalten ihre Identität. Ein gestrichener Sollsatz wird nicht als null Wiederholungen gewertet.
- „Als Vorlage sichern“ bietet die Wahl zwischen geplantem und tatsächlich verwendetem Ablauf. Es übernimmt gewählte Arbeitswerte als künftige Vorgaben. Persönliche Verläufe und Verknüpfungen bleiben zurück.
- Später kann ein Plan feste Kalendertermine oder „nach Einheit A folgt B“ verwenden. Bei Ausfall entscheidet der Nutzer über Überspringen, Verschieben oder Fortsetzen. Änderungen an einem Zyklus zeigen eine Vorschau. Automatische Progression braucht eigene, geprüfte Regeln.

### Unterbrechungen und Nachbearbeitung

Jede bestätigte Eingabe soll lokal über einen Neustart hinweg erhalten bleiben. Beim Rückkehrdialog stehen „Fortsetzen“, „Bisheriges als Teiltraining sichern“ und „Verwerfen“ zur Wahl. Eine sehr lange Unterbrechung wird zur Prüfung angezeigt. Eine offene Einheit darf die schnelle Erfassung einer anderen Aktivität nicht verhindern.

Teiltraining enthält die tatsächlich erledigten Abschnitte. Ob es ein Habit-Ziel erfüllt, hängt von der Verknüpfungsregel ab. Wenn ein Kurzeintrag in eine Einheit übernommen wird, ändert sich nur seine Zuordnung. Vor einer Zusammenfassung werden Auswirkungen auf Anzahl, Datum und Ziele sichtbar. Bei versehentlicher Doppelanlage hilft eine Vorschau. Zeitnähe allein führt nie zur automatischen Verschmelzung.

## Verbindung mit Momentum

**Zuständigkeiten aus M-005.** Der Tracker kennt die Trainingsleistung. Aufgaben und Habits kennen ihre Planung, Antwort und Bewertung. Kalender und Projekte zeigen Verweise. Ein allgemeiner Check-in kann im Monitoring verbleiben. Der Tracker darf ihn mit Einwilligung anzeigen, ohne ihn erneut als eigene Messung anzulegen. Das passt zu den [Ideen #A01 und #A02](../00_overview/app_concept_ideas_2026_10.md), deren Navigation noch offen ist.

### Beispiel „Zweimal pro Woche trainieren“

Vor der Verknüpfung zeigt Momentum die genaue Bedeutung des Ziels. Drei unterschiedliche Wünsche werden nicht stillschweigend gleichgesetzt.

| Wunsch | Beispiel mit Montag morgens und Montag abends |
|---|---|
| Zwei **Workouts** in dieser Kalenderwoche | Zwei abgeschlossene passende Einheiten, also 2 von 2 |
| Zwei **Trainingstage** in dieser Kalenderwoche | Ein unterschiedlicher Tag, also 1 von 2 |
| Zwei **Habit-Erfolge** in einem bestehenden Siebentageziel | Bei derselben Instanz ein Erfolg. Maßgeblich sind die hinterlegte Habit-Regel, der Planungstag und das betrachtete Fenster. |

**Ist-Befund bei der Konzeptprüfung.** Auf dem geprüften Momentum-Stand gibt es je Aufgabe und Planungstag [höchstens einen Eintrag](../../lib/features/aufgaben/data/task_entries_tabelle.dart). Der [Aufgabenbereich](../../lib/features/aufgaben/data/aufgaben_repository.dart) bestimmt die laufende Zielanzeige rückblickend bis zum aktuellen Tag. Die Zielhistorie betrachtet abgeschlossene Blöcke ab Start. Beim Abschluss kann der tatsächliche Durchführungstag separat angegeben werden. Diese Fenster sind nicht generell identisch mit Montag bis Sonntag. Vor der Integration den dann aktuellen Stand prüfen.

**Vorgeschlagener Ablauf.** Beim Verknüpfen legt der Nutzer fest, welche abgeschlossenen Workouts passen, etwa alle vollständigen Einheiten, ein bestimmter Plan oder eine bestätigte Aktivität mit mindestens gewählter Dauer. Die Regel benennt, ob Kurzeinträge und Teiltrainings zählen. Ohne individuelle Erweiterung zählen für „Workout abgeschlossen“ nur bewusst abgeschlossene Workouts mit mindestens einer bestätigten Handlung. Für „Dehnen“ kann ausdrücklich ein Kurzeintrag reichen.

1. Beim Abschluss prüft Momentum die Regel und eine zulässige, eindeutige offene Instanz. Ein passender Treffer aktualisiert den Fortschritt automatisch. Ein nicht verknüpftes Training erzeugt keine beliebige Aufgabe.
2. Ein manuell abgehakter Termin bleibt gültig. Eine zusätzliche Zuordnung kann ihn belegen, zählt aber kein zweites Mal. Umgekehrt erzeugt ein Häkchen keine Trainingsdaten.
3. Gibt es mehrere plausible Termine, wird das Workout sofort gesichert und die Auswahl angeboten. Bei vorliegendem Nein, „Kein Eintrag“, Pause oder gesperrtem Termin erfolgt keine automatische Überschreibung.
4. Eine Einheit kann mehrere ausdrücklich verschiedene Ziele erfüllen. Zwei passende Einheiten können denselben Erfolg stützen. Wird eine davon entfernt, bleibt der Erfolg mit weiterhin gültigem Beleg erhalten.
5. Änderungen am Datum, Löschen einer Leistung und Korrekturen an relevanten Werten prüfen die Regel erneut. Falls der letzte Beleg wegfällt, wird eine zulässige Korrektur des automatisch erzeugten Erfolgs angeboten. Bis zur Klärung wird die Abweichung kenntlich gemacht. Ein manueller Entscheid bleibt erhalten. Eine irrelevante Notizänderung beeinflusst den Erfolg nicht.

**Wichtig für das vollständige Zielbild.** Wer zwei Einheiten am selben Tag zählen will, braucht einen nach Einheiten zählenden Fortschritt aus dem Tracker. In Momentum sollte dieser später als eigener verknüpfter Zielwert angeboten werden. Die heutige Ein-Antwort-je-Planungstag-Logik kann das nicht durch zwei Häkchen auf derselben Instanz darstellen. Bis zur passenden Integration bleibt die Einheitenzahl im Tracker sichtbar.

**Kalender und Projekte.** Ein geplanter Termin kann das vorgesehene Workout öffnen. Ein abgeschlossenes Workout lässt sich dem Termin zuordnen. Sollzeit, Durchführung und Dauer bleiben getrennt. Wird ein Projekt entfernt, soll die Trainingshistorie standardmäßig bestehen bleiben. Auswirkungen auf verknüpfte Aufgaben und Habits sind vor dem Löschen sichtbar. Ein persönliches Ziel kann auf eine gespeicherte Trainingsfrage verweisen, ohne eine zweite Kopie der Messungen anzulegen.

## Offline, Konto und Wechsel zwischen Apps

Der erste private Einsatz soll ohne Login und ohne Verbindung möglich sein. Die Einzel-App und Momentum sind heute getrennte Installationen. Das gemeinsame Package allein verschafft keiner App Zugriff auf die Daten der anderen.

| Situation | Erwartetes Verhalten |
|---|---|
| Offline, App beendet oder Akku leer | Bestätigte Eingaben lokal erhalten. Beim nächsten Start Fortsetzung anbieten. Ausstehende Übertragung erkennbar lassen. |
| Speichern scheitert, etwa wegen Speichermangel | „Noch nicht gespeichert“ anzeigen. Eingabe zur Wiederholung erhalten, solange die App läuft. Kein erfolgreicher Abschluss und kein Habit-Erfolg vor gesicherter Leistung. |
| Erste Anmeldung oder Wechsel des Kontos | Lokalen Bestand getrennt zeigen. Übernahme nur nach Vorschau und Bestätigung. Keine stillschweigende Zuordnung zu einem fremden Konto. |
| Sicherung und Wiederherstellung | Vollständige Sicherung mit Übungen, Fassungen, Einheiten, eigenen Begriffen, Messskalen, Plänen, Zielen, Verbindungen und relevanten Korrekturen. Vorschau, Lesbarkeitsprüfung und Rückweg vor Ersetzen. Lesbarer Export zusätzlich. |
| Gerätewechsel oder spätere Integration | Herkunft und stabile Identitäten mitnehmen. Erneutes Einlesen derselben Sicherung erzeugt keine weitere Leistung. Ohne passenden Habit bleibt die Verbindung offen und zuordenbar. |
| Beide Apps schreiben offline | Dieselbe Änderung nur einmal übernehmen. Unterschiedliche Bearbeitungen desselben Werts mit beiden Fassungen zur Auswahl stellen. Keine Doppelsumme und kein stiller Verlust. |
| Löschung, Papierkorb und Wiederherstellung | Gelöschtes ist aus aktiven Auswertungen entfernt. Wiederherstellung zählt einmal. Alte Synchronisationsstände dürfen Gelöschtes nicht unbemerkt zurückbringen. Dauerhafte Löschung getrennt bestätigen. |

Für die lokale Erstversion genügt eine geprüfte Übernahme mit Sicherung. Ein **laufender gemeinsamer Datenstand** beider Apps ist ein späteres Ziel mit ausdrücklicher Verbindung und erkennbarer Aktualität. Die automatische Habit-Aktualisierung ist bei gemeinsamer Einbettung unmittelbar möglich, bei getrennten Datenbeständen erst nach Eingang der Leistung. Bis dahin steht „Verknüpfung ausstehend“. Konto, Cloud, Berechtigungen und Konfliktregeln brauchen vor Aktivierung eine gesonderte Abnahme. Siehe [Firebase-Stand](../firebase_setup.md) und [Sync-Vorbereitung](../10_tasks_habits/phase_19_sync_preparation/sync_preparation_plan.md).

### Vorläufige Grenzen und sichere Auswege

Diese Grenzen gelten in der Oberfläche und bei jeder Speicherung, Übernahme und Synchronisierung. Eine unklare Zusatzaktion darf einen gültigen lokalen Eintrag nicht verhindern.

| Fall und Grund | Nutzerhinweis und Ausweg |
|---|---|
| Unvollständige Zeiten oder unbekannte Einheiten machen einen Vergleich unzuverlässig | „Für den Vergleich fehlen Angaben.“ Rohdaten ansehen oder ergänzen. |
| Importierte Skala hat eine andere Bedeutung | „Skala separat übernommen.“ Zuordnung prüfen, keine automatische Umrechnung. |
| Beschädigte oder inkompatible Sicherung könnte Daten überschreiben | „Sicherung konnte nicht geprüft werden. Deine Daten bleiben erhalten.“ Andere Sicherung wählen. |
| Gesperrte oder mehrdeutige Habit-Zuordnung | „Training gespeichert. Termin bitte prüfen.“ Einen zulässigen Termin oder die vorhandene Korrektur wählen. |
| Widerspruch zwischen Löschung und Bearbeitung | „Zwei unterschiedliche Stände.“ Änderungen ansehen und bewusst wiederherstellen oder verwerfen. |
| Quelle nicht vertrauenswürdig oder Zugriff fehlt | „Inhalt nicht freigegeben.“ Eigene Kopie oder lokalen Eintrag weiter nutzen, fremde Daten nicht einlesen. |

## Community, Trainer und Marketplace

Die persönliche Bibliothek bleibt privat. Der Nutzer wählt für die Veröffentlichung eine Übung, Variante, ein thematisches Paket oder einen Plan mit den benötigten Übungen. Eine Vorschau zeigt enthaltene Beschreibungen, Quellen, Versionen, Rechte und Abhängigkeiten. Trainingstagebuch, Gewichte aus der Historie, Kontodaten, Schmerzen, Notizen und Verknüpfungen sind standardmäßig ausgeschlossen. Freitext wird vor Veröffentlichung ausdrücklich geprüft.

Die Suche kann Autor, Sportart, Material, Ziele, Sprache und erforderliche Fähigkeiten einbeziehen. Sterne und Kommentare spiegeln Nutzermeinungen. Ein fachlicher Prüfvermerk nennt Prüfgegenstand, Fassung, Prüfer und Zeitpunkt. Eine geänderte Fassung erbt den Vermerk nicht automatisch. Meldung fehlerhafter Inhalte, Rückzug, Moderation und Herkunft sind vor öffentlicher Freigabe zu klären. Bezahlte Inhalte sind eine mögliche spätere Erweiterung nach Klärung von Nutzungsrechten, Erstattungen und Zugriff nach Rückzug.

Trainer erhalten ausschließlich gezielt freigegebene Zeiträume und Inhalte. Leserecht, Bearbeitungsrecht und Vorschlag eines Plans sind getrennte Entscheidungen. Ein Entzug stoppt künftigen Zugriff. Sensible Angaben bleiben in Benachrichtigungen verborgen. Export und Löschen eigener Daten gehören zum Zielbild.

## Was heute schon anschlussfähig sein muss

- **Sensoren, Wearables, Velocity Based Training.** Quelle, Gerät, Einheit, Messzeit und Gültigkeit müssen nachvollziehbar sein. Messreihen können zu einzelnen Wiederholungen gehören. Manuell protokollierter und importierter Lauf dürfen nicht automatisch zwei Läufe ergeben.
- **Diagnostik und Monitoring.** Tests, Fragebögen, Tagesform und Regeneration bekommen ihre eigene fachliche Bedeutung. Ergebnisse können mit einer Einheit verglichen werden, ohne sie als Trainingsleistung umzudeuten.
- **Steuerung.** Zyklen, Progression, Belastung, Ermüdung, passende Übungen und spätere intelligente Plananpassungen benötigen verlässliche Historie, nachvollziehbare Regeln und Zustimmung. Nutzer können Vorschläge prüfen, verändern oder verwerfen. Keine stille Planänderung.
