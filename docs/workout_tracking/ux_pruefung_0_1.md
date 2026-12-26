# Bedienprüfung · Workout-Tracking 0.1.0+2

**Ergebnis für den persönlichen Test** – Die eigenständige APK startet auf dem Pixel-8-Emulator. Die Frage „Was liegt lange zurück?“ steht im Mittelpunkt. Nach der ersten erfassten Einheit erscheinen echte Trainingstage. Bei leerem Verlauf bieten drei Beispiele einen direkten Einstieg. Der Zweck dieser Prüfung ist der erste Alltagstest. Ein Test durch weitere Personen steht aus.

## Umfang und Belege

Android, Pixel 8, API 36, x86-64, hochkant. Die Bilder stammen aus dem Emulator. Die Beispiele enthalten ausschließlich Testeingaben. Hell und Dunkel sowie 130 % Systemschrift wurden am Gerät geprüft. Ein zusätzlicher Widget-Test durchläuft Filter, Verlauf und Sicherung mit 320 dp Breite und 150 % Schrift.

| Situation | Sichtprüfung |
|---|---|
| Start ohne abgeschlossene Einheit | [Reguläre App](ansichten_0_1/release.png) |
| Erste Übung auswählen und eintragen | [Bibliothek](ansichten_0_1/library-final.png) · [Tastatur](ansichten_0_1/keyboard.png) |
| Nach Prozessende fortsetzen | [Entwurf](ansichten_0_1/resumed.png) |
| Nach dem Abschluss nachschlagen | [Überblick in der Test-App](ansichten_0_1/summary-final.png) |
| Große Schrift und dunkle Darstellung | [Systemschrift 130 %](ansichten_0_1/large.png) |
| Ohne Konto Daten mitnehmen | [Datensicherung](ansichten_0_1/backup.png) |

## Befunde

Schweregrad 0 bis 4, von keiner Beeinträchtigung bis zum blockierten Kernablauf. Es gab zwei korrigierte Befunde der Stufe 2 und einen offenen Orientierungspunkt der Stufe 1. In den gezeigten Abläufen ist keine Blockade offen.

| ID | Schwere | Beobachtung und Auswirkung | Handlung und Kontrolle |
|---|---|---|---|
| A1 | 2 | [Vorher](ansichten_0_1/start.png) waren die Symbole der Systemleiste im hellen Modus schwach zu erkennen. | Symbolhelligkeit dem Systemtheme anpassen. Im [Update](ansichten_0_1/release.png) sind Zeit und Status wieder lesbar. Behoben. |
| A2 | 2 | Die letzte Kategorie lag [vorher](ansichten_0_1/summary.png) teilweise außerhalb der sichtbaren Zeile. Die Auswertung nach Trainingsart war dadurch leicht zu übersehen. | Auswahl umbrechen und Erklärung der Markierungen ergänzen. [Alle vier Ansichten](ansichten_0_1/summary-final.png) sind erreichbar. Behoben. |
| A3 | 1 | Das [Ordnersymbol](ansichten_0_1/release.png) oben rechts ist ohne sichtbaren Text mehrdeutig. Die Datensicherung könnte beim ersten Wechsel übersehen werden. | Der Hinweis beim langen Drücken und die [Anleitung](../../apps/tracking_app/README.md) nennen „Datensicherung“. Im Alltagstest prüfen, ob der Nutzer die Sicherung ohne Anleitung findet. Bei Bedarf nach dem ersten Abschluss einen einmaligen Texthinweis ergänzen. |

## Prüfraster

| Aspekt | Beurteilung |
|---|---|
| Gebrauchstauglichkeit | Der Startknopf wechselt bei einem Entwurf auf „Training fortsetzen“. |
| Zugänglichkeit | Alter als Text, große Systemschrift und Kontrast der Systemleiste geprüft. TalkBack und vollständige Kontrastmessung bleiben offen. |
| Visuelle Ordnung | Violett kennzeichnet Auswahl und Aktion. Der Tagesstreifen bleibt der Zeitangabe untergeordnet. |
| Sprache | Deutsche Bezeichnungen, Dezimalkomma im Eingabetest. Den Dateidialog übersetzt Android nach Systemsprache. |
| Zustände | Leere Historie, Entwurf, Abschluss und gefilterte Treffer geprüft. Schreibfehler und defekte Sicherung werden automatisiert getestet. |
| Bildschirmgrößen | Die vier Perspektiven können umbrechen. Bei größerer Schrift bleibt der Inhalt scrollbar. |
| Navigation | Überblick, Übungen und Verlauf haben eigene beschriftete Ziele. Sicherung siehe A3. |
| Interaktion | Die Zahlentastatur lässt die Eingabe zu. Die vorherige Leistung kann erneut übernommen werden. |
| Gesamtablauf | Auswahl, Eintrag, Prozessende, erneuter Start, Fortsetzung, Abschluss und Überblick im Emulator geprüft. |
| Einstieg | Name und eine einfache Durchführung reichen. Jede zusätzliche Zuordnung erweitert die auswertbaren Angaben. |
| Vertrauen | Die Sicherungsseite nennt lokale Speicherung und unverschlüsseltes Format. Fehlende Angaben erzeugen keine Belastungswerte. |
| Fehlerkorrektur | Über den Verlauf korrigieren. Vor dem Dateiimport Bestände vergleichen und das Ersetzen bestätigen. Ein Rücksprung ist möglich. |
| Reaktionsverhalten | Signierter Kaltstart mit Androids Startmessung einmal bei rund 2,7 s. Ein Debug-Start meldete unter parallelem Build ein Zeitlimit, der anschließende Bildschirm war bedienbar. Keine Messreihe auf realer Hardware. |

## Technische Kontrolle

- Android-Update per `install -r` auf dem Testgerät. Die getrennte Debug-Installation enthielt danach weiterhin den Testeintrag. Die signierte App startet neben Momentum. Paket-ID `de.upgear.tracking_app`, Version 0.1.0, Build 2.
- Im Debug-Test Bankdrücken mit 45 kg und acht Wiederholungen eingetragen, den Entwurf nach Prozessende erneut geöffnet und abgeschlossen. Die Android-Dateiauswahl hat die lokale JSON-Datei gespeichert und wieder eingelesen. Im Dialog standen auf beiden Seiten eine Einheit und 25 Übungen. Nach Bestätigung wurde der vorherige Stand als Rücksprung angeboten.
- Analyse und Tests im Tracking-Worktree bestanden. 270 Tests für den übernommenen Momentum-Stand, fünf für das Modul und fünf für die Einzel-App. Die letzten Änderungen der Trefferanzeige wurden erneut mit Paket- und App-Tests geprüft. Die parallelen, uncommitteten Änderungen anderer Worktrees sind davon ausgenommen.
- Vor einer breiteren Verteilung auf einem echten ARM-Gerät mit mehreren eigenen Einheiten testen. Ein Gerätewechsel mit getrennten Beständen, ein sehr großer Verlauf und eine Cloud-Übernahme sind noch nicht abgenommen.
