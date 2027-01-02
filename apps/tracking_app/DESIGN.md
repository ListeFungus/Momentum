---
name: Workout-Tracking
description: Ein deutsches, offline nutzbares Trainingstagebuch für Android.
colors:
  primary: "#5430AD"
  surface: "#F8F8FC"
  primary-dark: "#C7B5FF"
  surface-dark: "#17171E"
---

# Gestaltung der Einzel-App

## Blick und Bedienung

Die erste Ansicht beantwortet „Was liegt lange zurück?“. Der dunkle Kompass verwendet einen fast schwarzen Hintergrund (#111413), helle Schrift (#F3F5EF), sekundären Text (#B1B8B2) und Limette (#CEFC55). Die Winkellage und die Größe der Segmente bleiben beim Wechsel der Kennzahl gleich. Nur die Länge der Striche außerhalb der Felder stellt die Unterschiede dar. Gleichstände an der Spitze und fehlende Werte führen zu keiner automatischen Hervorhebung.

Für den Kompass gilt Variante A „Pfad“. Die drei Zeilen zeigen gleichzeitig die gewählten Ebenen. Ein Punkt kennzeichnet die aktive Zeile. Links wird der Blickwinkel gewechselt, über den Pfad direkt zur entsprechenden Ebene gesprungen. Einzelne Kreuze entfernen jeweils nur diese Zeile. Die Lupe ermöglicht den Direkteinstieg. Auch bei großer Schrift bleiben die Pfade durch Umbruch und Scrollen erreichbar.

Am Ring stehen die aktuelle Vergleichsebene und die Listenansicht. Eine Kontur zeigt den Hinweis, eine gefüllte Fläche mit Haken die bestätigte Auswahl. Die Mitte öffnet auf der ersten Ebene den Hinweis oder die Liste und führt sonst zurück. Fehlen Angaben für die Unterteilung vollständig, zeigt sie den benannten Wert der Obergruppe. Die Erklärung darunter unterscheidet fehlende Angaben von fehlenden Treffern. Der Übergang funktioniert auch bei reduzierter Bewegung.

„Zuletzt“ öffnet den gesamten Verlauf. „Sätze“ zeigt standardmäßig die letzten 30 Tage. Der Zeitraum bleibt je Ansicht getrennt. Der Hauptbutton zählt die unterschiedlichen Übungen im passenden Verlauf über alle Zeiträume. Als Ergänzung zum Entwurf erhält die gefilterte Bibliothek einen eigenen Hantelbutton mit der Zahl der aktuellen Vorlagen. „Weitere Auswertungen“ bleibt über das Diagramm oder bei gesetzten Filtern unterhalb des Rings erreichbar.

In der Übungsliste und im Training bleiben Suchfeld und Filter der erste Zugang. Die zusätzliche Bildauswahl erklärt die Bewegungen. Die schnelle Satzerfassung ergänzt die detaillierte Eingabemaske.

## Bausteine

- Im Kompass stehen [Barlow Condensed Bold](https://github.com/google/fonts/tree/main/ofl/barlowcondensed) für Titel, Ring und große Zahlen und [Manrope](https://github.com/google/fonts/tree/main/ofl/manrope) für den übrigen Text. Beide Schriftarten und ihre OFL-Lizenzen liegen lokal in [assets/fonts](../../packages/workout_tracking/assets/fonts). Es gibt keinen Schriftabruf zur Laufzeit.
- Außerhalb des Kompasses gelten Material 3 und Roboto, linksbündige Überschriften, betonte Titel mit Schriftgewichten 600 bis 800. Konkrete Werte in [workoutTheme](lib/main.dart).
- Hell auf nahezu weißem Hintergrund mit weißen Eingabefeldern. Dunkel auf Anthrazit mit hellvioletten Aktionen. Tagesmarken ergänzen die lesbare Zeitangabe. Systemleisten müssen in beiden Modi erkennbar bleiben.
- Maximal 680 dp Inhaltsbreite, regulär 20 dp Seitenabstand. Auswahlfelder umbrechen lassen. Die Haupthandlung hat mindestens 54 dp Höhe und 16 dp Eckenradius. Eingabefelder haben 12 dp Radius. Die untere Navigation ist 68 dp hoch.
- Außerhalb des Kompasses bezieht das Package Farben und Schriften aus dem umgebenden Theme. Änderungen für beide Apps folgen dem [Vorschlag zur gemeinsamen Gestaltung](../../docs/workout_tracking/design.md). Eine Änderung am lokalen Host-Theme wirkt derzeit nur in der Einzel-App.

## Bewegungsauswahl ab 0.1.1

Die fünf Hauptgruppen stehen im ersten Blickfeld. „Weitere“ öffnet die übrigen Gruppen an Ort und Stelle. Beim Antippen tritt die gewählte Bewegung an die Stelle der Gruppenliste. Jeweils nur die passenden Unterteilungen werden eingeblendet. „Alle“ weitet die Suche auf die ganze Gruppe aus. In der Erstellung bleibt auch eine reine Obergruppe möglich. Die Detailauswahl verwendet denselben Wortlaut in Bibliothek, Training und Verlauf.

Bei eingegebenem Suchtext und geöffneter Tastatur haben die Treffer Vorrang. Die aktuelle Einschränkung bleibt in einer kompakten Zeile sichtbar. Antippen schließt die Tastatur und bringt die vollständigen Filter zurück.

## Gegenprobe bei Änderungen

Leere und befüllte Ansicht, Entwurf, Korrektur, Tastatur, Hell und Dunkel sowie 320 dp mit 150 % Schrift prüfen. Auch den Weg von einem gefilterten Eintrag bis zur vollständigen Einheit testen.
