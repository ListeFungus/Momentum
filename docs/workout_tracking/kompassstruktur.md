# Trainingskompass

## Aktueller Stand der Tracking-App

Für die Tracking-App ist Variante A „Pfad“ gewählt. Bewegung, Muskeln und Trainingsart behalten beim Wechsel jeweils den eigenen Pfad. Die Reihenfolge ist frei. Kraft öffnet die Kraftziele, Ausdauer die Ausdauerformen. Für den Vergleich nach Bewegung oder Körperbereich wählt man die entsprechende Zeile. Die Mitte führt innerhalb des aktuellen Pfads zurück. Das Kreuz entfernt nur den jeweiligen Filter. Die Schnelleinstiege setzen die Auswahl neu. Der vollständige Ablauf steht im [App-Handbuch](../../apps/tracking_app/README.md#kompass).

Die Analyse bildet die Schnittmenge auf Ebene der Ausführung. Ein einzelner Satz kann zu mehreren Gruppen passen und zählt innerhalb jeder Gruppe nur einmal. Untergruppen dürfen sich überschneiden. Weder ein fehlendes Kraftziel noch eine unbekannte Ausdauerform wird aus dem Übungsnamen abgeleitet. Unvollständige Einträge bleiben im übergeordneten Wert und im Verlauf sichtbar. Bestehende Kennungen bleiben erhalten. Die Beispielzahlen der Vorschau werden nicht in die Datenbank übernommen.

Die sichtbaren Pfade sind direkt bedienbar. Die Überschrift am Ring benennt jeweils die verglichene Ebene. Ein reiner Hinweis ändert keine Filter. Bei fehlenden Werten erklärt die Detailzeile den Befund ohne Alternativvorschläge. Die Zahl der Übungen im Verlauf und die Trefferzahl der Bibliothek haben getrennte Bedienelemente.

Bei 21 geteilten Unterpunkten von Mobility, Sprint, Sprung, Agilität, Gleichgewicht und Koordination folgt die Suche der aktuell gewählten Trainingsart, falls sie zum Merkmal passt. Ohne diese Auswahl erzwingt sie keine Trainingsart. Die Tests in `compass_paths_test.dart` prüfen beide Einstiegsfolgen.

Der Katalog entsteht im Tracking-Worktree über `node docs/workout_tracking/kompass_vorschau/katalog.cjs docs/workout_tracking --flutter`. Die Tests unter `apps/tracking_app/test` prüfen unter anderem die sechs Reihenfolgen, den Ringwechsel, die Suche und den Kaltstart.

## Historische Klickvorschau 0.19

**Vereinbart.** Die drei direkten Einstiege Bewegung, Muskeln und Trainingsart bleiben. Ein Segment mit Untergruppen öffnet den nächsten Kompass. Die Mitte führt zurück. Alle Ebenen dürfen ohne Auswahl von Favoriten erkundet werden. Das älteste bekannte Ergebnis wird dezent hervorgehoben. „Übungen anzeigen“ ist vor und nach der letzten Verfeinerung erreichbar.

**Stand.** Eigenständige, offline ausführbare Vorschau im Tracking-Worktree. Die App, die Datenbank, die Sicherung und die bisherigen Profile bleiben unberührt. Die folgenden Zuordnungen der ersten Vergleiche, Ringbeschriftungen und Abkürzungen sind ein Bedienvorschlag. Sie präzisieren die Entwürfe [Bewegung 0.17](bewegungshierarchie.md) und [Körper 0.18](koerperkompass.md). Bei Unterschieden zur früheren Klickvorschau gilt für diesen Prototyp die hier beschriebene Navigation.

## 1. Auswahl und Vergleich

Ein Ring zeigt eine Frage. Der aktive Pfad gibt an, welche Durchführungen verglichen werden. Erst die Wahl eines Segments grenzt ein. Ein Wechsel zu einem weiteren Merkmal behält passende Kriterien. Ein Wechsel der Unterteilung derselben Eigenschaft öffnet die zugehörige Auswahl neu. Ein Tipp auf den letzten ausgewählten Sektor oder auf die Mitte führt zurück. Die vollständigen Namen stehen unter dem Ring oder in den Details.

- Die drei Reiter starten in der jeweiligen Übersicht. Ein gewählter Trainingsartfilter bleibt beim Umschalten zwischen Bewegung und Muskeln stehen. Das Kreuz entfernt ihn. Für eine Kombination innerhalb des aktuellen Pfads dient „Filter“.
- Die Suche springt zum Zielbegriff, auch über deutsche Namen, Fachwörter, Kennungen und Verweise in Funktionsprofilen. Der Sprung beginnt einen neuen Pfad und übernimmt die aktive Trainingsart. Der vorherige Weg bleibt über die Mitte erreichbar.
- „Direkt zu Übungen“ überspringt Zwischenschritte. Die Vorschläge richten sich nach dem Verlauf. Der Katalog selbst hängt nicht von den Treffern ab. „Weitere Bewegungen“, „Weitere Trainingsarten“ und „Alle Filter“ öffnen die übrigen Vergleiche.
- Am Ende bleibt der letzte Ring mit markierter Auswahl sichtbar. Bei einem Begriff ohne Detailangaben ist keine feinere Zuordnung belegt. „Ohne genauere Zuordnung“ zeigt die betreffenden Durchführungen, soweit der gewählte Vergleich solche enthält.

## 2. Bewegung

Die [22 Bewegungen](klassifikationskatalog.md#3-bewegungen-und-stabilisierung) sind thematisch gruppiert. Die Navigation ist keine zusätzliche Bewegungsklassifikation. Ausführung, Körperseite und Muskelarbeit bleiben eigene Merkmale.

| Ring | Unterteilung | Anschließende oder optionale Vergleiche |
|---|---|---|
| Drücken B01 und Ziehen B02 | Vertikal, schräg, horizontal | Armzahl direkt oder nach der Richtung. Bei vertikal zusätzlich Druck- bzw. Zugrichtung. Kraftaufgabe ist separat erreichbar. |
| Heben B04 | Direkt nach Beinaufgabe | Einbeinig weiter nach Unterstützung. Ein bestätigter Hüftknick ist gesondert filterbar. |
| Beugen B03, B05, B06 | Kniebeuge, Ausfallschritt, Stufe | Beinaufgabe, Schritt oder Split Squat, Aufsteigen oder Absteigen |
| Core B10, B11 | Bewegen oder stabilisieren | Beugung, Streckung, Seitneigung, Rotation bzw. Widerstand dagegen. HWS, BWS und LWS vor oder nach der Richtung. |
| Weitere Beinübungen B07, B21 | Hüftstoß, Beinpresse | Beckenheben und Hip Thrust getrennt von Heben |
| Transport B08 und Kontakt B09 | Last tragen, Objekt schieben oder ziehen sowie Greifen, Hängen, Stützen | Seite, Lastlage, gleichseitige oder gegengleiche Stütze |
| Fortbewegen B12 | Gehen, Laufen, Krabbeln, Klettern, Schwimmen, Rollen, Radfahren, Gleiten, eigene Form | Rollen und Gleiten teilen einen Zugang. |
| Tempo und Sprung B13–B17 | Beschleunigen, Abbremsen, Richtungswechsel, Abspringen, Landen | Richtung, Reiz, Zeitpunkt, Beine und Kopplung |
| Abgeben und Fangen B18, B19 | Werfen, Schlagen, Stoßen, Treten, Fangen, Annehmen, Abfangen | Arme und Richtung nach Bedarf |
| Lokal B20 | Abschnitt, Gelenk oder funktioneller Bezug | Passende Aktion, Beschreibung und Stellungsbezug. Rein begleitende Strukturen erhalten keine erfundene Trainingsrichtung. |
| Eigene Bewegung B22 | Technik, Übergang oder Folge | Im Prototyp nur Vergleich, keine Eingabe |

Der [Kraftkurs](bewegungsmuster_kraftkurs.md) hat einen separaten Einstieg mit allen 20 Gruppen. Die Originalstufen und die Einordnung sind als Details hinterlegt. „Passende Bewegungen“ springt in die allgemeine Vergleichsansicht. Ein Treffer dort belegt keine Teilnahme am Kurs.

## 3. Muskeln und Körper

| Einstieg | Unmittelbar erreichbare Gruppen |
|---|---|
| Oberkörper | Unterarme, Schultern, Brust, Bizeps, Trizeps, Rücken, Nacken |
| Unterkörper | Adduktoren, Gesäß, Oberschenkel vorn, Waden, Schienbein, Füße, Oberschenkel hinten, Hüfte |
| Core | Beckenboden, Bauch, seitlicher Bauch, tiefer Rumpf, unterer Rücken. Zur Bewegungsfrage wechseln über „Rumpfaufgabe“. |
| Ganzkörper | Überblick über die drei Bereiche. Diese Ansicht erzeugt keine eigenen Sätze. |

**Anatomische Vertiefung.** Waden → Wadentrizeps → Gastrocnemius → innerer oder äußerer Kopf. Soleus liegt neben dem Gastrocnemius. Plantaris liegt neben dem Wadentrizeps. Der Sportzugang überspringt Zwischengruppen. Ort, beteiligter Muskel und Gelenkaktion sind getrennte Aussagen. Ein Ortswechsel über einen verwandten Begriff dient der Navigation.

- [Körperregionen](koerperregionen.md) bieten fünf Bereiche, 21 Regionen und die Unterregionen. Die 16 K-Zugänge im Klassifikationskatalog sind Suchverweise. Sie sind von den 16 historischen App-Angaben zu unterscheiden.
- [Muskelverzeichnis](muskeln.md) und [Prüfung](muskeln_pruefung.md) umfassen 408 ausgewählte TA2-Referenzen sowie 22 Orientierungsverweise. Ein gemeinsamer Tabellenbeleg kann mehrere Anteile beschreiben. Die Kurzbezeichnung im Ring wird durch die Tabellenangabe im Detail ergänzt.
- [Funktionsprofile](muskelfunktionen_pruefung.md) sind über Kennung und Anatomiedetail zugänglich. Die 238 Profile beschreiben mögliche Beiträge und Grenzen. H23 hat keine erfundene TA2-Nummer. Profile sind keine Zuordnung einer tatsächlich trainierten Struktur.
- [Gelenke](gelenke.md) und [Gelenkstellungen](gelenkpositionen_katalog.md) beschreiben 98 Bezüge in den Bereichen R, A, L und F. Der Infoknopf zeigt auch die 52 teilweise gemeinsamen Stellungstexte. Einzelne Winkel und anatomische Varianten sind fachliche Angaben, keine auswählbaren Trainingsziele. Für HWS, BWS und LWS wird dieselbe Richtungsstruktur verwendet.

## 4. Trainingsarten

| Trainingsart | Erster Vergleich | Weitere Wege |
|---|---|---|
| T01 Kraft | Bewegung | Muskeln, Kraftaufgabe, Isolation/Verbund, Zahl bewegter Gelenkbereiche |
| T02 Ausdauer | Fortbewegung | Ziel, Richtung |
| T03 Dehnen | Körperkompass mit allen Bereichen | Statisch, dynamisch, PNF, andere Methode. Region, Seite und Eigenaktivität separat. |
| T04 Mobility | Gelenke und Abschnitte | Körper, Bewegungsweg |
| T05 Sprint | Laufabschnitt | Tempo, Richtung, Entscheidung |
| T06 Sprung und Landung | Abspringen oder landen | Kopplung, Beine |
| T07 Agilität | Beschleunigen, Abbremsen, Richtung wechseln | Reizentscheidung und Zeitpunkt |
| T08 Stabilität | Widerstandsrichtung | Muskeln, Wirbelsäule |
| T09 Gleichgewicht | Stand | Unterstützung, Körper |
| T10 Koordination und Technik | Bewegung | Zusammenspiel und Ziel |
| T11 Sport und Alltag | Bewegung | Körper und Ziel |
| T12 Eigene Art | Bewegung | Körper und eigene Folge |

**Getrennte Achsen.** Die [Detailstufen](klassifikationstiefen.md) und [Filterregeln](kategorien_und_filter.md) führen zu eigenständigen Vergleichen für Kraftaufgabe, Muskelarbeit, Beteiligung und Ziel, Körperposition, Kontakt, Lastverteilung, Gerät, Griff, Bewegungsweg, Phase und Messbezug. Bei Isometrie trennt der Ring Position halten von festem Widerstand. Erst bei festem Widerstand folgt Drücken oder Ziehen. Isometrische Kraftaufgabe und Muskelarbeitsform sind unabhängig. Eine isolierte Übung und eine eingelenkige Übung werden getrennt ausgewertet.

## 5. Daten und Prüfung

Die [Vorschauquellen](kompass_vorschau/) arbeiten ausschließlich mit 205 Beispieldurchführungen aus 42 Demotrainings zum 29.12.2026. Zuordnungen etwa zu Übungsart, Kraftaufgabe, Gelenkaktion oder Gelenkzahl sind explizite Beispiele. Die Zuordnungen gelten ausschließlich für diese Demonstration. Es werden weder Übungen geschrieben noch Konten oder persönliche Daten geladen.

„Zuletzt“ beginnt mit dem Gesamtverlauf. „Häufigkeit“ beginnt mit 30 Kalendertagen einschließlich Stichtag. Beide Zeiträume sind unabhängig. Ein Satz zählt je Vergleich höchstens einmal. Ohne Satzangabe bleibt die Durchführung für „Zuletzt“ erhalten. Null Sätze setzt in der Vorschau einen früheren Satzbeleg voraus. Ein Strich bezeichnet fehlende Angaben. Der Rand vergleicht bekannte Werte ohne Bewertung der Trainingsqualität. Körperfelder zeigen die genannte Gruppe mit dem längsten Abstand oder den wenigsten Sätzen. Bei Gleichstand gibt es keinen willkürlichen Gewinner.

| Kontrollweg | Erwartung |
|---|---|
| Ziehen → Vertikal → Einarmig oder Ziehen → Arme → Einarmig → Vertikal | 4 Sätze in 30 Tagen, zuletzt vor 19 Tagen. In 7 Tagen 0 Sätze. |
| Kraft → Muskeln → Oberkörper → Trizeps | 44 Sätze, davon 4 Isolation und 40 Verbund. Wechsel zum Gelenkvergleich ohne zusätzliche Sätze. |
| Dehnen → Unterkörper → Waden | Wadendehnung, kein Wadenheben. Beim Soleus bleibt die Beteiligung offen. |
| Core → Bewegen → Streckung → BWS oder Mobility → Kopf & Rumpf → Wirbelsäule → BWS → Bewegen → Streckung | Dieselben Durchführungen vor 12 und 26 Tagen im 30-Tage-Fenster. Gegen Streckung ist ein anderer Vergleich. |
| Kraftkurs → Ziehen → Gruppe 10 → Passende Bewegungen | Einarmiger vertikaler Zug. Der Kurs selbst hat keine protokollierte Teilnahme. |

**Erneut erzeugen.** Im Ordner `docs/workout_tracking/kompass_vorschau` mit Node.js `node katalog.cjs` ausführen und die erzeugte `Momentum-Trainingskompass.html` lokal öffnen. Ohne Netz und ohne Flutter. Der Generator prüft Referenzmengen, Ziele, Profile, die maximale Zahl an Segmenten und zyklische Pfade. Er liest die Tabellen der Fachkapitel. Ringreihenfolge, Kurztexte und Zuordnungen sind redaktionell im Generator festgelegt und bei fachlichen Änderungen gemeinsam zu prüfen. Der optionale Browsertest `node pruefen.cjs` benötigt lokal verfügbares Playwright und Chromium. Die Umgebungsvariable `BROWSER_EXE` kann auf Edge oder Chromium zeigen.

**Grenze des Prototyps.** Die Trefferliste zeigt die Übungen des Demoverlaufs einschließlich früherer Treffer außerhalb des Zeitfensters. Sie ist keine vollständige Übungsbibliothek. Leere Zweige bleiben durchsuchbar. Die Vorschau veranschaulicht Kataloge und Einzelvergleiche. Freie Eingaben, Mehrfachauswahl mit ODER, numerische Winkelbereiche, Diagnose, Trainingsvorgaben und die spätere Produktintegration sind nicht Bestandteil dieser Vorschau.
