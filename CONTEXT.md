# Momentum – Fachbegriffe

Dieses Glossar enthält stabile Fachbegriffe der App. Es ist kein Arbeitsplan
und keine technische Spezifikation.

Ausführliche Aufgaben-, Habit-, Instanz- und Auswertungsbegriffe stehen in
`docs/10_tasks_habits/task_glossary.md`.

## Aufgabe

Eine Aufgabe ist die fachliche Definition dessen, was angezeigt, beantwortet und
später ausgewertet wird. Habits verwenden dieselbe Grundstruktur.

## Anzeigegruppe

Eine Anzeigegruppe ordnet eigenständige Aufgaben/Habits im Gruppentab. Sie ist
weder Projekt noch Wertebündel. Ihre Vollständigkeit folgt den sichtbaren
Einzelvorkommen; bewusstes Nein zählt als bearbeitet, nicht automatisch erfolgreich.
Zuordnungen ändern die aktuelle Darstellung, nicht die Messhistorie. Gemeinsames
Abschließen erfindet keine Werte; eine Teilaktion erfordert eine eigene Auswahl.

## Instanz

Eine Instanz ist ein einzelner geplanter Eintrag einer Aufgabe für einen
bestimmten Tag.

## Kategorie

Eine Kategorie ist ein dauerhafter Bereich, etwa Gesundheit. Sie kann Aufgaben,
Habits, Wertebündel und Projekte enthalten. Ihre Freigabe gilt auch für neue
Inhalte. Ein Schloss kennzeichnet eine private Ausnahme.

## Projekt

Ein Projekt ist ein abschließbares Vorhaben mit optionalen Zielen. Es kann
einer Kategorie angehören oder eigenständig bleiben. Eine Aufgabe hat eine
direkte Zuordnung und kann zugleich mehreren Zielen als Quelle dienen.

## Projektziel

Ein Projektziel beschreibt einen gewünschten Messwert, die Erledigung von
Aufgaben, eine Regelmäßigkeit oder einen Zeitraum. Dieselbe Eingabe kann
mehrere Projektziele auswerten, ohne mehrfach erfasst zu werden.
In geteilten Projekten gehören die Zielmesswerte zur Projektfreigabe.

## Pflichtziel und optionales Ziel

Pflichtziele fließen in die gewählte Erfolgsregel des Projekts ein.
Optionale Ziele zeigen ihren eigenen Fortschritt unabhängig vom Gesamterfolg.

## Erfolgsregel

Die Erfolgsregel bestimmt, ob alle, mindestens ein oder eine festgelegte Anzahl
der Pflichtziele für den Projekterfolg ausreichen. Bei manueller Bewertung
entscheidet die Person selbst über den Erfolg.
Der Projektabschluss erfolgt immer von Hand. Bis dahin fließen neue
Aufgaben in ein Ziel für alle Projektaufgaben ein. Der Abschluss hält den
erreichten Stand fest. Beim Wiederöffnen gilt wieder der aktuelle Stand.

## Kalendervorkommen und Planungszeit

Ein Kalendervorkommen ist entweder eine gespeicherte Instanz oder eine rein
lesend berechnete Vorschau. Vorschauen erzeugen keine Instanzen und lösen keine
Missed-Konsequenzen aus. Ein unbestimmter Folgetermin ist kein festes Vorkommen;
eine +1?-Markierung benennt höchstens dessen frühesten begründbaren Tag.

Planungszeit bezeichnet optionale lokale Startminute und Dauer, getrennt von
gemessenen Werten und tatsächlichem Abschluss. Im Kalender V1 ist der Planungstag
zugleich der Fälligkeitstag; eine unabhängige zusätzliche Deadline gibt es nicht.

## Pending

`pending` bedeutet: Die Instanz ist noch offen und hat noch keinen
abschließenden Status.

## Erfolg

Ein Erfolg ist eine positive, wertende Antwort oder ein erfolgreicher Abschluss.

## Misserfolg

Ein Misserfolg ist eine negative, wertende Antwort oder eine entsprechende
automatische Konsequenz.

## Kein Eintrag

`no_entry` bedeutet: Die Instanz ist abgeschlossen, aber ohne wertende
Ja-/Nein-Antwort. Sie zählt nicht als Erfolg und nicht als aktive Antwort.

## Puffer

Ein Puffer ist eine Kulanzzeit nach dem regulären Fälligkeitstag einer Instanz.
Während des Puffers bleibt die Instanz offen, gilt aber für die
Rechtzeitigkeitsauswertung noch nicht als verspätet.

## Carryover

Carryover bedeutet, dass eine nicht abgeschlossene kalendergebundene Instanz
offen bleibt, während neue Instanzen derselben Aufgabe entstehen können.

## BÃ¼ndel

Ein BÃ¼ndel verbindet zwei eigenstÃ¤ndige Wert-Trackings zu einer gemeinsamen
Anzeige und einem abgeleiteten Wert. Die Rohwerte bleiben in den Teil-Trackings;
das BÃ¼ndel speichert keine eigenen EintrÃ¤ge.

## Strenge Erfolgsquote

Die strenge Erfolgsquote (`strictSuccessRate`) beschreibt, welcher Anteil der
bereits fälligen abgeschlossenen Instanzen erfolgreich war.

## Completion Rate

Die Completion Rate beschreibt, welcher Anteil aller Instanzen eines gewählten
Zeitraums bereits verarbeitet oder abgeschlossen ist.
