# Aufgabe oder Habit erstellen · UX-Analyse und Umsetzungsplan

Stand: 12.12.2026 · Branch `codex/p2-momentum` · Master-Skill, autonom/gründlich, Codex sparsam. Diese Arbeit ist lokal; kein Push, Merge oder PR in diesem Auftrag.

## Ziel und Quellen

Eine einfache Aufgabe soll nach Typwahl, Name und Speichern angelegt werden können. Für Habits müssen die passenden Standardwerte erkennbar sein. Termine, Wiederholung, Ziele, Projekte und Regeln bleiben erreichbar, ohne den häufigen Weg zu überladen. Maßgeblich sind der bestehende Erstellen-Screen, der Projekt-Einstieg, `CONTEXT.md`, die bestehende [UI/UX-Überarbeitung](2026-12-10-overhaul.md) und die gerenderten Pixel-8-Ansichten bei 360 dp. Es gibt keine Änderung am Datenmodell.

Der bisherige Screen und der neue Stand sind als datenfreie Pixel-8-Screenshots dokumentiert. Die Bilder belegen nur den gezeigten Zustand, keine allgemeine Geräteabnahme.

| Vorher · erste Ansicht mit sofort geöffneter Tastatur | Nachher · vollständiger Grundweg |
| --- | --- |
| ![Bisheriges Erstellen-Formular](assets/create-before-360.png) | ![Neues Erstellen-Formular](assets/create-after-360.png) |

## Ist-Befunde

| Schwere | Beobachtung | Auswirkung |
| --- | --- | --- |
| 3 · deutlich | Der Hauptknopf öffnete „Freie Erstellung“. Die Aufgabenart folgte erst nach Name, vierzeiliger Beschreibung und Erfassungsmodus. Die Tastatur öffnete sofort. | Nutzer konnten die Wahl Aufgabe/Habit beim Einstieg übersehen; der erste Bildschirm war überwiegend Erklärung statt Handlung. |
| 3 · deutlich | Termin, Wiederholung, Missed Policy, Ziel und Projekt lagen in einem langen Formular; Speichern war erst nach langem Scrollen sichtbar. | Eine einfache Aufgabe wirkte wie eine komplexe Konfiguration. Der Abschluss war während der Eingabe kaum auffindbar. |
| 3 · deutlich | Der Projekteinstieg hieß „Aufgabe oder Habit erstellen“, übergab aber die Aufgabenvariante ohne Typwahl. | Das angekündigte Habit ließ sich auf diesem Weg nicht auswählen. |
| 2 · mittel | Der Hilfetext des Erfassungsmodus erklärte Ja/Nein auch bei „Erledigt / Offen“. Eine deaktivierte Missed Policy und ein Ziel beanspruchten Platz. | Erklärung und aktuelle Auswahl passten nicht zusammen; unwirksame Regeln lenkten ab. |
| 2 · mittel | Die Schaltfläche Speichern wurde bei einer ungültigen Kombination deaktiviert. Ein Weg zurück konnte Eingaben ohne Nachfrage verlieren. | Ursache und Korrektur waren schwer zu erkennen; Entwürfe waren gefährdet. |
| 2 · mittel | Jeder Neuaufbau des Formulars erzeugte einen neuen Stream für die Projektliste. | Zusätzliche Abfragen und instabile Aktualisierung während der Eingabe. |

## Abgewogene Wege

1. **Schrittweiser Assistent:** führt Anfänger durch Typ, Inhalt und Regeln, verlangt aber auch bei einer einfachen Aufgabe mehrere Schritte und erhöht den Aufwand für Rücksprünge.
2. **Ein Formular mit gezielt aufklappbaren Bereichen:** Typ und Name bleiben sofort sichtbar; optionale Details erscheinen bei Bedarf. Der Abschluss bleibt fest am unteren Rand. Das ist die gewählte Richtung.
3. **Bestehendes Langformular nur optisch kürzen:** geringe Codeänderung, aber weiterhin hoher Such- und Scrollaufwand.

Die gewählte Richtung hebt den Qualitätsmaßstab beim häufigen Fall, ohne Regeln zu entfernen. Sie verwendet vorhandene Material-3-Farben, Eingaben und Datenregeln. Der separate Wunsch nach einem eigenen Quick-Task-Dialog in Issue #10 wird damit nicht als erledigt betrachtet.

## Umsetzungsplan und Kriterien

| Schritt | Änderung | Prüfkriterium |
| --- | --- | --- |
| 1 · Einstieg | Im gemeinsamen Erstellen-Screen Aufgabe/Habit vor den Eingaben wählen. Beim Typwechsel nur unberührte Standardwerte anpassen; bestehende Kopiervorlagen behalten ihre Werte. | K1: Neue Aufgabe startet einmalig mit Abhaken; neues Habit täglich mit Ja/Nein. Eine bewusst gewählte Erfassung bleibt nach Typwechsel erhalten. |
| 2 · Grundweg | Name und Erfassung zuerst, kurze passende Erklärung; keine automatisch geöffnete Tastatur. | K2: Bei 360 dp ist der Typ verständlich und eine einfache Aufgabe mit Namen speicherbar, ohne zum unteren Formularende zu scrollen. |
| 3 · Vertiefung | Zeit/Wiederholung, Beschreibung/Ziel/Projekt und Ausbleibe-Regeln getrennt aufklappen. Aktuelle Termin- und Projektwahl in der geschlossenen Übersicht zeigen. Verborgene Eingaben beim Auf- und Zuklappen behalten. | K3: Alle bisherigen Optionen bleiben erreichbar und speichern unverändert; Projektkontext ist erkennbar. |
| 4 · Abschluss | Speichern fest am unteren Rand; Validierung beim Tippen auf Speichern verständlich anzeigen und betroffenen Bereich öffnen. Vor dem Verlassen eines geänderten Entwurfs nachfragen. | K4: Speichern ist auch mit Tastatur und großer Schrift erreichbar; Zurück bietet Weiterbearbeiten oder Verwerfen. |
| 5 · Integration | Projekteinstieg nutzt dieselbe Typwahl. Projektliste nur einmal abonnieren. | K5: Aus einem Projekt kann auch ein Habit erstellt werden; Eingaben lösen keinen neuen Projekt-Stream aus. |
| 6 · Nachtest | Widgettests, Analyse, Build und Emulator auf normaler sowie schmaler/großer Ansicht. | K6: Keine Überläufe, vorhandene Navigation bleibt intakt, Datenbestand vor und nach dem Gerätetest identisch. |

## Zusätzliche Qualitätsarbeit nach diesem lokalen Durchlauf

- Alle Hilfen zu Versäumnisregeln und Zielen anhand realer Kombinationen in einfache Sprache übertragen; Fachbegriffe im Datenmodell bleiben bestehen. Die seltenen Regeln sollen erklärbar sein, ohne die Grundeingabe zu verlängern.
- Screenreader-Reihenfolge, angesagte Abschnittszustände, externe Tastatur, 200 % Schrift und Querformat auf einem Gerät prüfen. Der Widgettest bei 320 dp/150 % ist ein erster technischer Nachweis.
- Drei praktische Abläufe mit Personen prüfen: einfache Aufgabe, tägliches Ja/Nein-Habit, komplexe wiederkehrende Aufgabe mit Ziel. Beobachtbar sind Fehlwahl, Scrollaufwand, Abbruch und Zeit bis Speichern. Eine tatsächliche Nutzerstudie ist hier nicht durchgeführt.

## Nachweise und Grenzen

Acht gezielte Widgettests prüfen Grundeingabe, Standardwechsel, Erhalt einer bewussten Auswahl, Entwurfsschutz, 320 dp/150 % einschließlich Tastatur-Inset, den stabilen Projekt-Stream, den Erhalt eines eingeklappten Beschreibungstexts und die Erstellung eines Habits aus einem Projekt. Die gesamte Suite bestand mit 266 Tests; `flutter analyze --no-pub` war ohne Befund. Der Debug-APK wurde gebaut; die Installation auf dem Pixel-8-Emulator war wegen `INSTALL_FAILED_INSUFFICIENT_STORAGE` nicht möglich. Stattdessen wurde die bereits installierte Debug-App mit dem aktuellen Dart-Stand per Flutter Hot Reload/Hot Restart geprüft: Aufgabe, Habit, aufklappbare Angaben, Speichern mit und ohne Tastatur. Damit ist die Dart-Oberfläche, aber kein frisch installiertes APK auf diesem Gerät nachgewiesen. Die Datenbank hatte vor und nach dem visuellen Test denselben SHA-256 `dd604c5e5d52f826455e0e3a9f89938adef4c9408e05ca4cb2cdf1adedc8188a`. Eine vollständige manuelle Screenreader- und Querformatabnahme steht aus.
