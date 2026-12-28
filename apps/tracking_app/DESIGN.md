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

Die erste Ansicht beantwortet „Was liegt lange zurück?“. Der Kompass verwendet einen dunklen Hintergrund (#191925) und hebt die Auswahl in Limette (#D7FD67) hervor. Die Mitte führt eine Ebene zurück. Ring und Liste zeigen dieselben Kategorien, die ausgewählte Untergruppe führt über „Übungen anzeigen“ direkt zu den Treffern.

„Zuletzt“ öffnet den gesamten Verlauf. „Häufigkeit“ zeigt standardmäßig Sätze der letzten 30 Tage. Der Zeitraum bleibt je Ansicht getrennt. Unbekannte Merkmale bleiben offen. Die bisherige Liste ist unter „Weitere Auswertungen“ erreichbar.

In der Übungsliste und im Training bleiben Suchfeld und Filter der erste Zugang. Die zusätzliche Bildauswahl erklärt die Bewegungen. Die schnelle Satzerfassung ergänzt die detaillierte Eingabemaske.

## Bausteine

- Material 3 und Roboto, linksbündige Überschriften, betonte Titel mit Schriftgewichten 600 bis 800. Konkrete Werte in [workoutTheme](lib/main.dart).
- Hell auf nahezu weißem Hintergrund mit weißen Eingabefeldern. Dunkel auf Anthrazit mit hellvioletten Aktionen. Tagesmarken ergänzen die lesbare Zeitangabe. Systemleisten müssen in beiden Modi erkennbar bleiben.
- Maximal 680 dp Inhaltsbreite, regulär 20 dp Seitenabstand. Auswahlfelder umbrechen lassen. Die Haupthandlung hat mindestens 54 dp Höhe und 16 dp Eckenradius. Eingabefelder haben 12 dp Radius. Die untere Navigation ist 72 dp hoch.
- Außerhalb des Kompasses bezieht das Package Farben und Schriften aus dem umgebenden Theme. Änderungen für beide Apps folgen dem [Vorschlag zur gemeinsamen Gestaltung](../../docs/workout_tracking/design.md). Eine Änderung am lokalen Host-Theme wirkt derzeit nur in der Einzel-App.

## Bewegungsauswahl ab 0.1.1

Die fünf Hauptgruppen stehen im ersten Blickfeld. „Weitere“ öffnet die übrigen Gruppen an Ort und Stelle. Beim Antippen tritt die gewählte Bewegung an die Stelle der Gruppenliste. Jeweils nur die passenden Unterteilungen werden eingeblendet. „Alle“ weitet die Suche auf die ganze Gruppe aus. In der Erstellung bleibt auch eine reine Obergruppe möglich. Die Detailauswahl verwendet denselben Wortlaut in Bibliothek, Training und Verlauf.

Bei eingegebenem Suchtext und geöffneter Tastatur haben die Treffer Vorrang. Die aktuelle Einschränkung bleibt in einer kompakten Zeile sichtbar. Antippen schließt die Tastatur und bringt die vollständigen Filter zurück.

## Gegenprobe bei Änderungen

Leere und befüllte Ansicht, Entwurf, Korrektur, Tastatur, Hell und Dunkel sowie 320 dp mit 150 % Schrift prüfen. Auch den Weg von einem gefilterten Eintrag bis zur vollständigen Einheit testen.
