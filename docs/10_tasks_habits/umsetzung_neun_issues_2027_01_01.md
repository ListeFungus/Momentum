# Momentum · Die neun abgestimmten Issues im lokalen Stand

Die [ursprünglichen Anforderungen und Entscheidungen](issue_review_2027_01_01.md) bleiben als Stand vor der Umsetzung erhalten. Diese Übersicht beschreibt die Bedienung und die technischen Grenzen der ersten integrierten Fassung. Der private Test über Google Play und die Veröffentlichung der Firestore-Konfiguration sind eigene Schritte.

## #19 · Unteraufgaben, Checklisten und frei definierbare Bearbeitungsstatus

Unter **Aufgabe erstellen oder bearbeiten → Schritte, Voraussetzungen & Zeit** Schritte eintragen und übernehmen. Beim Aufklappen der Karte kann jeder Schritt eine eigene Notiz erhalten. Auf der Karte steht, wie viele Schritte bereits erledigt sind. Beim Hauptabschluss werden die offenen Schritte abgehakt. Der letzte Schritt löst den Hauptabschluss aus. Bei einer flexiblen Serie erscheint zuerst die Terminauswahl. Wird sie abgebrochen, bleibt der letzte Schritt offen.

Die Liste gehört zum konkreten Termin. Wer drei Schritte erledigt und die ganze Aufgabe abhakt, bekommt bei der Rücknahme die drei Häkchen wieder. Die nächste Wiederholung beginnt mit einer leeren Checkliste. Eigene Schritte mit getrennten Fälligkeiten sind die zurückgestellte Variante B.

Ein **neuer Status** erhält Name, Farbe und eine Entscheidung zur Frist. „Warte auf Antwort“ kann so die Restzeit einschließlich Puffer erhalten. Ein Wechsel zu einem anderen pausierenden Status verlängert sie nicht noch einmal. Ein normaler Status lässt die Frist weiterlaufen. Beides verändert den Abschluss nicht.

## #21 · Aufgabenzeit mit Timer und manuellen Zeiteinträgen erfassen

**Arbeitszeit erfassen** einschalten. In der ausgeklappten Karte lassen sich Sitzungen starten, pausieren, fortsetzen oder stoppen und Minuten manuell eintragen. Der Wechsel zu einer anderen Aufgabe bietet an, den laufenden Timer zu pausieren. Die App speichert laufende Zeiten anhand des Startzeitpunkts. Beim nächsten Öffnen bleibt die verstrichene Zeit erhalten. Das Stoppen schließt keine Aufgabe ab.

Für die Abnahme 45 Minuten planen, 20 Minuten messen und 12 Minuten ergänzen. Nach erneutem Öffnen müssen 32 Minuten erfasst sein. Den manuellen Eintrag auf 10 Minuten korrigieren, dann löschen. Die Anzeige wechselt auf 30 und anschließend auf 20 Minuten. Das Tagesbudget behält 45 Minuten.

## #29 · Aufgaben mit Abhängigkeiten verknüpfen

Unter **Voraussetzungen** einen oder mehrere konkrete Termine auswählen. Die Karte von „Regal aufbauen“ zeigt die fehlende Lieferung. Die Frist bleibt sichtbar, Erinnerungen und Überfälligkeit bleiben aktiv. Eine gesperrte Aufgabe bleibt über den Tageswechsel offen. Nach der letzten Freigabe steht mindestens der restliche Freigabetag zur Verfügung. Längere Puffer bleiben erhalten. Eine spätere Korrektur der Lieferung öffnet ein abgeschlossenes Regal nicht wieder.

Die Verknüpfungen lassen sich im Editor lösen. Die App weist Kreise auch beim Speichern zurück. Verknüpfungen ganzer Serien bleiben zurückgestellt. [Tests für Checklisten, Status, Fristen, Zeit und Verknüpfungen](../../test/features/aufgaben/data/task_work_test.dart) und [Bedienung bei wenig Platz](../../test/features/aufgaben/presentation/task_work_widget_test.dart).

## #13 · Nächsten Wiederholungstermin beim Erledigen einer Aufgabe festlegen

Für eine Aufgabe zum Abhaken **Beim Abhaken wählen** einstellen. Der erste Termin folgt dem Startdatum. Beim Abschluss einen Abstand oder ein konkretes Datum wählen. Uhrzeit und Dauer lassen sich ergänzen. Bei einem Nachtrag zählt der bestätigte Durchführungstag. Über **Bearbeiten → Offenen Termin verschieben** kann der Folgetermin geändert werden.

**Abbrechen** verwirft den Abschluss. **Ohne Folgetermin abschließen** beendet die Folge. Der Abschluss und der gewählte Nachfolger werden zusammen gespeichert. **Rückgängig** entfernt einen unberührten Nachfolger. Eigene Eingaben, Arbeitszeiten und Abhängigkeiten schützen einen Nachfolger vor dem automatischen Löschen. Dann zuerst den Folgetermin und seine Verknüpfungen prüfen. [Wiederholung, Nachtrag und Rücknahme](../../test/features/aufgaben/data/flexible_series_test.dart).

## #48 · Bestehende Aufgaben vollständig über „Bearbeiten“ ändern und bisherige Historie erhalten

Erfassung, Rhythmus, Ziele, Schritte, Zeiten und weitere Einstellungen können direkt im Formular geändert werden. **Ab jetzt** übernimmt die Änderung für unbegonnene Termine. Der heutige abgeschlossene Termin bleibt erhalten. Bei einer begonnenen Wiederholung ist die neue Fassung ab dem nächsten Termin wirksam. Bei einer begonnenen einmaligen Aufgabe werden Ergänzungen direkt übernommen. Die App erhält vorhandene Häkchen und Notizen.

**Abgeleitete Schutzregeln.** Einen unberührten ersten Termin kann man ab heute neu planen. Ein historischer Serienbeginn bleibt erhalten. Reine Messreihen haben weiterhin ihre eigene Prüfung für den Beginn erwarteter Eingaben. Ein Erfassungswechsel, der bereits bearbeitete Schritte einer einmaligen Aufgabe entfernen würde, bleibt gesperrt. Bei Werten aus einem aktiven Bündel muss zunächst die Verknüpfung gelöst werden. Ein Wechsel der Aufgabenart erfolgt über **Art ändern**. Eine einmalige Aufgabe wird gemäß der vereinbarten Ausnahme nicht in ein Habit umgewandelt. [Tests für Fassungen und den ersten Termin](../../test/features/aufgaben/data/edit_from_now_test.dart).

## #12 · Kategorien von abschließbaren Projekten und Zielen trennen

Dauerhafte Kategorien bleiben bestehen. Für abschließbare Projekte stehen Durchläufe, Phasen, Abbruch, Wiederöffnung und Neustart aus der gemeinsamen Abstimmung mit #20 zur Verfügung. [Anleitung zu Projektverlauf und Auswertung](issue_12_20_56_projektverlauf.md).

Über **Auszeit planen** in der Tagesansicht oder im Kalender eine Vorlage anlegen, etwa „Urlaub“. Kategorie „Haushalt“ oder ein Projekt auswählen und einzelne Routinen abwählen. Die Vorlage lässt sich für andere Reisen kopieren oder ändern. **Nur diesmal** ändert die Auswahl für den aktuellen Zeitraum. Bei neuen Routinen zeigt **Aussetzen bei** die zugehörigen Vorlagen. Neu angelegte Routinen folgen den gespeicherten Gruppenregeln ab ihrer Aufnahme. Vorlagenänderungen schreiben frühere Reisen nicht um.

Der erste und letzte Tag gehören zur Auszeit. Die Tagesansicht fasst die betroffenen Termine unter **Heute ohne Wertung** zusammen. Eine freiwillige Eingabe bleibt sichtbar. **Diesen Termin wieder werten** hebt eine einzelne persönliche Ausnahme auf. Bei einer gemeinsamen oder überlappenden Auszeit zeigt die App den Grund an. **Ab heute zurück** erhält frühere Tage. Eine geplante Auszeit lässt sich absagen, eine laufende verlängern. Feste Fristen, begonnene und verknüpfte Termine bleiben geschützt. Eine Projektlaufzeit verschiebt sich nur nach gesonderter Auswahl für ein geeignetes Dauerziel. Vorher sind beide Enddaten sichtbar.

**Freigaben.** „Nur für mich“ ist der Standard. Eigentümer können für eigene freigegebene Routinen weitere Beteiligte ausdrücklich einbeziehen. Dazu werden die aktuellen Freigaben geprüft. Der Name der persönlichen Auszeit bleibt privat. Bei empfangenen Freigaben stehen die geladenen Routinen zur persönlichen Auswahl. Erinnerungen für empfangene Inhalte werden beim nächsten Abruf der Tages- oder Detailansicht abgeglichen. Gemeinsame Änderungen für vergangene Tage und persönliche Verschiebungen gemeinsamer Projektlaufzeiten sind gesperrt.

[Auszeitregeln und Vorlagen](../../test/features/aufgaben/data/time_off_test.dart) · [Serien, Fristen und Wertung](../../test/features/aufgaben/data/task_work_time_off_test.dart) · [Tagesansicht und Zeitauswahl](../../test/features/aufgaben/presentation/time_off_and_repeat_test.dart)

## #22 · Externe Kalender in Momentum anzeigen oder synchronisieren

**Kalender → Kalenderfilter → Gerätekalender** zeigt ausgewählte Android-Kalender lesend an. Die Termine bleiben auf dem Gerät. Antippen öffnet die Kalender-App. Der Schreibzugriff ist die zurückgestellte Variante B. [Gerätetest einschließlich Berechtigungsentzug](issue_22_26.md).

## #26 · Mehrere aktive Ziele für eine Aufgabe oder ein Habit ermöglichen

Bei wiederkehrenden Aufgaben und Habits über **Weiteres Ziel** eine zweite Auswertung konfigurieren. Der Stern wählt die Kennzahl auf der kompakten Karte. Aufgeklappt erscheinen die getrennten Ergebnisse. Pausieren und Archivieren erhalten die früheren Bewertungen. [Beispiele und Zielzeiträume](issue_22_26.md).

## #56 · Gemeinsame Projekte, Erledigungen pro Person, Projektquote und Tagesdurchschnitt

**Projekte → Gesamtstatistik** oder **Analyse → Erledigungen und Beiträge** öffnen. Bei einer am 31. Juli fälligen Aufgabe, die am 2. August erledigt wird, verbessert sich die Juliquote. Die Erledigung zählt zum Augustbeitrag. Tage ohne Aktivität zählen beim Tagesdurchschnitt mit. [Personenzuordnung, Freigaben und Tests](issue_12_20_56_projektverlauf.md).

## Integration und offene Abnahmen

- Die [Migration auf Schema 30](../../test/core/database/feature_records_test.dart) ergänzt die bestehende Datenbank um getrennt adressierbare Datensätze für die neuen Funktionen. Die Sicherung und der Kontoabgleich verwenden dieselbe Tabelle. Für den Wechsel auf einem Testgerät zuvor eine aktuelle Sicherung aufbewahren.
- Die lokale Freigabeprüfung verwendet einen isolierten Firestore-Emulator. Vor einem Update für alle Tester sind der [neue Index](../../firestore.indexes.json) und die [Regeln](../../firestore.rules) im Liveprojekt erforderlich. Nach dem Aufbau des Index die Statistik mit zwei Testkonten prüfen. Checklisten, die Wahl des nächsten Termins, zusätzliche Zielregeln und der persönliche Projektverlauf bleiben beim Eigentümer.
- Mit einem echten Android-Kalender, einem geplanten Benachrichtigungstermin und einem zweiten Konto die Betriebssystem- und Kontoübergänge prüfen. Dafür ist wegen der zusätzlichen Android-Anbindung ein neuer App-Start mit neu kompiliertem Android-Teil nötig.
