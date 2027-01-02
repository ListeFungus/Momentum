# Körperkompass · Sportansicht 0.18

**Nutzerentscheidung.** Ohne vorherige Auswahl von Favoriten starten. Die App soll durch Oberkörper, Unterkörper, Ganzkörper und Core führen. Nach Oberkörper sollen direkt Brust, Trizeps, Schultern und weitere Bereiche auftauchen. Eingelenkig und mehrgelenkig sowie Isolation und Verbund müssen in der Auswertung und Auswahl erreichbar sein. Ziel ist eine breite Orientierung auf Dauer bei wenigen Tipps. Die frühere Idee eines Rings mit fünf selbst gewählten Muskeln entfällt.

**Stand.** Konzept mit separater Klickvorschau. In der Flutter-App 0.2.1 sind 16 grobe Muskel- und Bereichsangaben hinterlegt. Die vier Einstiege und die folgenden Bedienregeln sind noch keine implementierte App-Funktion. Die [Bewegungshierarchie](bewegungshierarchie.md) bleibt ein eigener Einstieg. Die folgenden Einzelheiten sind ein Gestaltungsvorschlag.

## Was die Person sieht

| Einstieg | Nach einem Tipp |
|---|---|
| Oberkörper | Brust, Schultern, Rücken, Bizeps, Trizeps, Unterarme, Nacken |
| Unterkörper | Gesäß, Oberschenkel vorn und hinten, Adduktoren, Hüfte, Waden, Schienbein, Füße |
| Core | Bauch, seitliche Bauchmuskeln, tiefe Rumpfmuskulatur, unterer Rücken, Beckenboden. Die erfassten Rumpfaufgaben stehen separat darunter. |
| Ganzkörper | Gemeinsamer Überblick über die 16 bisherigen Bereiche einschließlich fehlender Angaben. Die Zahl „mit Eintrag“ beschreibt den Datenbestand. Sie ist kein Maß für Trainingsqualität. |

**Annahme zu Ganzkörper.** Hier dient das Feld als Überblick. Eine explizite Ganzkörperübung und eine Einheit mit Ober- und Unterkörpertraining sind zwei eigene Suchfragen. Ein Satz Bankdrücken erhält durch die Anzeige im Überblick kein weiteres Kennzeichen.

**Bestätigte Bedienung.** Die drei Reiter Bewegung, Muskeln und Trainingsart bleiben direkt erreichbar. Die vier Körperbereiche sind der Einstieg unter Muskeln. Jedes Feld mit Untergruppen öffnet wieder einen Kompass. Auch bei sieben oder acht Muskelgruppen bleibt der Ring erhalten. Die Mitte führt eine Ebene zurück. Wer ein Ziel kennt, soll ohne Umweg zu den Übungen kommen.

**Historischer Vorschlag 0.18.** In der [gemeinsamen Vorschau 0.19](kompassstruktur.md) öffnet Dehnen alle Körperbereiche einschließlich derjenigen ohne Einträge. In 0.18 galt folgende Auswahl. Die Trainingsart ist ein optionaler Filter. Dehnen öffnet direkt den Muskelkompass mit den in den Beispieldaten erfassten Gruppen. „Alle Muskelgruppen im Kompass“ führt auch zu Bereichen ohne dokumentierte Dehnung. Kraft öffnet zunächst Bewegung. Ein Tipp auf Muskeln wechselt die Ansicht und behält Kraft bei. Der sichtbare Filter lässt sich über das Kreuz entfernen. Die Wahl zwischen Zuletzt und Häufigkeit bleibt beim Weitergehen bestehen.

**Abkürzungen.** Unter dem Ring stehen direkte Zugänge zu den passenden Übungen. Beim Erkunden sind sie spätestens am Ende des Pfads auch oben erreichbar. Der direkte und der schrittweise Weg sollen dieselben Übungen liefern, etwa bei Dehnen → Waden und Kraft → Muskeln → Oberkörper → Trizeps → Isolation. Die Suche springt unmittelbar zu Namen aus dem [Muskelkatalog](muskeln.md). Die [fünf anatomischen Bereiche und 21 Regionen](koerperregionen.md) bleiben als Nachschlageweg erhalten.

## Wie die App auf wenig beachtete Bereiche hinweist

1. **Alle berücksichtigen.** Innerhalb jedes Bereichs die Muskelgruppe mit dem längsten dokumentierten Abstand oder der kleinsten bekannten Satzsumme der letzten 30 Kalendertage zeigen. Name und Wert stehen zusammen. Beispiel „Unterkörper · Waden · 17 Tage“. Andere Beinübungen können gestern stattgefunden haben. Der Gruppenname allein mit der Zahl 17 wäre irreführend.
2. **Lücken im Protokoll sichtbar lassen.** Bereiche ohne Zuordnung separat unter „Offen“ anbieten. Einträge ohne Satzangabe zählen für „Zuletzt“. Liegen im Zeitraum nur solche Einträge vor, bleiben sie aus der Rangfolge nach Satzanzahl heraus. Für dieselbe Gruppe zählt jeder Satz nur einmal. Die Summen mehrerer Muskelgruppen können sich überschneiden.
3. **Verschiedene Fragen stellen.** Neben dem Ring körperbereichsübergreifend kurze Direktzugriffe anbieten. Beispiel „Brust · Dehnen“ bleibt sichtbar, obwohl gestern Bankdrücken erfasst wurde. Nur passende Tätigkeiten vergleichen. Ein Satz im Verbund belegt keine isolierte Arbeit. Die Teilnahme an einer Übung belegt keine konkrete Belastungshöhe.
4. **Praktische Grenze.** Die Rohwerte sind ein Rückblick. Eine lange Pause bei einer einzigen seltenen Zusatzübung soll später nicht dauerhaft die nächste Übung bestimmen. Für eine geführte Auswahl zunächst die großen Bewegungsfamilien und zusammengehörige Bereiche prüfen, höchstens einen Direktvorschlag je Bereich anzeigen und bei Gleichstand die Reihenfolge wechseln. Bisher nicht erfasste Grundmuster in der Übersicht kenntlich machen. Kleine Unterstrukturen erst nach Verfeinerung vergleichen. Gleiche Satzzahlen für alle Muskeln oder eine Pflicht zur Isolation wären aus diesen Daten nicht ableitbar. Eine solche längerfristige Trainingssteuerung ist in der Vorschau noch nicht enthalten.

## Zwei Filter, keine zusätzliche Navigationsstufe

| Merkmal | Werte | Regel |
|---|---|---|
| Übungsart | Isolation, Verbund, offen | Am Profil oder an der konkreten Handlung. „Trizeps isoliert trainiert“ erfordert zusätzlich den Trizeps als bestätigtes Ziel derselben Kraftaufgabe. |
| Absichtlich bewegte Gelenkbereiche | Eingelenkig, mehrgelenkig, reine Halteaufgabe, offen | Gleichartige Bewegung beider Seiten zählt einmal. Halten wird getrennt gezeigt. Eine lückenhafte Beschreibung eines Gelenks belegt keine eingelenkige Übung. |

Beide Angaben kommen nach Möglichkeit aus einem bestätigten Übungsprofil. Sie sind freiwillig und einzeln oder kombiniert filterbar. Die Person muss beim Training nichts neu einordnen. Eine Übung mit Schwerpunkt Trizeps kann eine Verbundübung bleiben. Für die spätere App die Regeln aus [Übungsprofil](uebungsprofil.md), [Muskelbeteiligung](muskelbeteiligung.md) und [kombinierten Filtern](kategorien_und_filter.md) verwenden. Alte Einträge behalten ihre damalige Genauigkeit.

## Prüffälle aus der Vorschau

- Die 42 Demotrainings am Stichtag 29.12.2026 enthalten 12 der 16 bisherigen Bereiche. Vier bleiben offen. Der zusätzliche persönliche Eintrag ist ausgeklammert.
- Unterarme haben einen Farmer’s Walk mit Zeit und Strecke vor zwölf Tagen, aber im Zeitraum keine Satzangabe. Der Kompass hebt sie nicht wegen null Sätzen hervor.
- Trizeps erscheint bei 44 Sätzen. Für die Vorschau wurden beispielhafte Profile ergänzt. 4 Sätze Trizepsstrecken sind hier Isolation, 40 Sätze mit Druckübungen sind Verbund. Die zweite Vergleichsachse zeigt dieselben 44 Sätze erneut. Die Summe bleibt 44. Die Zuordnungen sind keine nachträgliche Änderung der Historie.
- „Wade“ lässt den Soleus offen. „Bauch“ bestätigt keine Beteiligung der schrägen Bauchmuskeln. Die Suche darf verwandte Strukturen anzeigen, ohne sie als trainiert zu zählen.
