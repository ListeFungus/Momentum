# Gerätekalender und parallele Ziele

Die [abgestimmten Anforderungen für #22 und #26](issue_review_2027_01_01.md)
bleiben Grundlage der Umsetzung. Die folgenden Details beschreiben den lokalen
Stand und die noch ausstehende Geräteabnahme.

## #22 · Externe Kalender in Momentum anzeigen oder synchronisieren

**Variante A.** Unter Kalender → Kalenderfilter → Gerätekalender lassen sich
die auf Android vorhandenen Kalender einzeln auswählen. Erst beim Öffnen dieser
Auswahl wird der Lesezugriff angefragt. Ein Kalendersymbol und die Kalenderfarbe
kennzeichnen externe Termine. Antippen übergibt die konkrete Termininstanz
an die Kalender-App. Nach der Rückkehr lädt Momentum die Termine neu.

**Technische Abgrenzung.** Nur die ausgewählten Kalender-IDs werden auf dem
Gerät im jeweiligen Profil gespeichert. Externe Termine bleiben im Arbeitsspeicher.
Sie erzeugen keine Aufgaben und zählen weder im Tagesbudget noch in der
Statistik. Sie werden weder gesichert noch an Firebase oder Projektmitglieder
übertragen. Bei entzogenem Zugriff bleiben die Momentum-Einträge verfügbar.
Die Kalenderauswahl bietet dann Geräteeinstellungen und das Ausblenden an.
Variante B mit Schreibzugriff und beidseitiger Synchronisierung bleibt offen.

**Auf einem Android-Gerät zu prüfen**

1. Zwei Kalender mit verschiedenen Farben einrichten und nur einen auswählen.
   Einmaligen Termin, Serientermin, ganztägigen Termin und einen Termin über
   Mitternacht in den Kalenderansichten prüfen.
2. Den Serientermin antippen und die richtige Wiederholung in der Kalender-App
   öffnen. Dort die Uhrzeit ändern. Nach der Rückkehr die neue Zeit prüfen.
3. Den Zugriff in Android entziehen. Eigene Aufgaben müssen weiterhin sichtbar
   und bearbeitbar sein. Die Rückkehr darf keine neue Berechtigungsabfrage
   auslösen. Über die Kalenderauswahl den Zugriff erneut erlauben oder die
   Auswahl leeren.

Die [Flutter-Tests](../../test/features/calendar/device_calendar_test.dart)
ersetzen den Android-Kanal durch Testdaten. Die Kotlin-Anbindung wurde
kompiliert. Das Verhalten des konkreten Kalenderanbieters bleibt am Gerät
zu prüfen.

## #26 · Mehrere aktive Ziele für eine Aufgabe oder ein Habit ermöglichen

Bei einer wiederkehrenden Aufgabe oder einem Habit im Erstell- oder
Bearbeitungsformular das erste Ziel einstellen. Unter „Weiteres Ziel“ ein
weiteres Zeitfenster und eine Zählweise oder Messwertregel wählen. Der Stern
bestimmt das Hauptziel auf der kompakten Karte. Aufgeklappt erscheinen die
einzelnen Ergebnisse und pausierte Ziele. Über das Menü je Ziel lassen sich
Ziele pausieren, archivieren und wieder aktivieren. Archivierte Ziele bleiben
im Bearbeitungsformular auffindbar.

**Technische Entscheidungen.** Das erste Ziel behält die bisherige Definition
und Zeitraumberechnung. Zusatzregeln und die Stern-Auswahl werden in datierten
Fassungen gespeichert. Ein zusätzliches Prozentziel über eine feste Anzahl von
Tagen kann täglich zurückblicken oder feste Abschnitte ab Startdatum verwenden.
Die Wahl des Hauptziels verändert keine Antworten. Auszeiten kennzeichnen
betroffene Zielfenster als „Ohne Wertung“. Unabhängige Zeitfenster ohne
Überschneidung bleiben auswertbar. Für empfangene Freigaben ohne vollständige
Historie wird keine eigene Zielquote berechnet. Zusätzliche Ziele legt der
Eigentümer an.

**Beispiel für die Abnahme.** Lesen an fünf der letzten sieben Tage und an
21 der letzten 30 Tage ergibt „5 von 5“ und „70 %“ beim Ziel von 80 %.
Auf den nächsten Tag wechseln und prüfen, dass der früheste Tag aus beiden
rollierenden Fenstern fällt. Ein Ziel pausieren, das andere zum Hauptziel
machen und danach die frühere Karte prüfen. Für eine Strecke zusätzlich
Summe und Durchschnitt aus derselben Messung prüfen.

[Auswertung, Historie und Auszeiten](../../test/features/aufgaben/data/parallel_goals_test.dart)
und [Bedienung bei 320 Pixeln Breite](../../test/features/aufgaben/presentation/parallel_goal_field_test.dart)
sind durch Flutter-Tests abgedeckt.
