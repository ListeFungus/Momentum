# Momentum – Wie eine Aktivität eingeordnet wird

**Fachentwurf 0.3 · Entscheidungsvorschlag für den Workout Tracker · keine Umsetzungsfreigabe**

[Begriffskatalog](klassifikationskatalog.md) · [Übungsprofile und Prüfbeispiele](klassifizierungsbeispiele.md) · [Fachquellen und App-Vergleich](fachliche_pruefung.md) · [Bisheriges Bedienkonzept](kategorien_und_filter.md)

## 1. Was der Nutzer davon hat

**Bei der Eingabe zählt die Tätigkeit. Bei der Auswertung entscheidet die Frage.** Eine Person kann ein Training dokumentieren, ohne je eine Muskelliste zu öffnen. Wer Details braucht, findet unter jeder Aussage den konkreten Abschnitt und die Herkunft der Zuordnung.

Ein Beispiel aus einem fiktiven Tagebuch. Am 2. Juni wurde die linke Wade 30 Sekunden gedehnt. Am 5. Juni folgten drei beidseitige Arbeitssätze Wadenheben. Am 8. Juni stand nur „Wade gedehnt“ im Tagebuch. Am 10. Juni wurde ein Sprungtraining protokolliert, ohne Muskelangabe.

| Frage am 11. Juni | Anzeige | Warum |
|---|---|---|
| Wann habe ich die Wade gezielt gekräftigt? | 5. Juni · vor 6 Tagen · 3 Sätze | Das Wadenheben trägt die hinterlegte Zielrolle. Die Sprünge haben keine solche Zuordnung. |
| Wann habe ich sie gedehnt? | 8. Juni · vor 3 Tagen | Die Muskelgruppe ist bekannt. |
| Und links? | 2. Juni · vor 9 Tagen · 30 s. Ein neuerer Eintrag hat keine Seitenangabe. | Die letzte sichere Seite und die Lücke sind beide sichtbar. |
| Und rechts? | Keine Dehnung mit bestätigter rechter Seite. 1 mögliche Zuordnung prüfen. | Die beidseitige Kraftarbeit sagt darüber nichts aus. |
| Wann habe ich den Soleus gedehnt? | Keine spezifische Angabe. 2 Dehnungen auf Gruppenebene. | „Wade“ ist gröber als der einzelne Muskel. |
| Habe ich seit dem 8. Juni Sprünge protokolliert? | Ja, am 10. Juni. | Diese Frage braucht keinerlei Muskeldaten. |

Der schnellste Weg zu einer besseren Antwort ist hier eine einzige freiwillige Ergänzung am 8. Juni. Die App fragt dort nach der Seite, wenn die Person ihre linke oder rechte Wade auswertet. Eine fehlende Übungsbezeichnung, Last oder Zeit wird dabei nicht nachgefordert.

**Vertiefung 0.7.** Der [Übungsbaukasten](uebungsbaukasten.md) verbindet eine geführte Beschreibung mit [typischen Muskelaufgaben](muskelaufgaben.md). Eine Hauptaufgabe kann mehrere beteiligte Muskeln haben, ohne dass bereits ein persönlicher Fokus gesetzt ist. Das [Übungsprofil](uebungsprofil.md) und die [Variantenregeln](uebungen_und_varianten.md) führen die folgenden Beziehungen fort. Für die [Muskelbeteiligung](muskelbeteiligung.md) unterscheidet die Auswahl ausdrücklich „beteiligt“ mit offenem Schwerpunkt und „nur mitbeteiligt“ mit ausdrücklich verneintem persönlichem Schwerpunkt. Der [Beispielfall Bankdrücken](bankdruecken_profil.md) zeigt den Unterschied zwischen einer allgemein bekannten Beteiligung und der belegten Aufgabe in einer bestimmten Phase.

## 2. Die wesentliche Änderung gegenüber 0.2

In der bisherigen Fassung dienten „Ziel“, „unterstützend“ und „stabilisierend“ nebeneinander als Rollen. Das scheitert an einer einfachen Frage. **Was passiert, wenn gerade die Stabilisierung mein Trainingsziel ist?** Beim gezielten Halten gegen Rotation kann der Rumpf Zielbereich sein und zugleich stabilisieren. Eine einzige Auswahlliste würde eine der beiden Aussagen verlieren.

Daher erhält eine Körperzuordnung zwei voneinander unabhängige Angaben. Für das Dehnziel kommt die Tätigkeit hinzu.

| Frage | Auswahl | Beispiel |
|---|---|---|
| Welchen Bereich wollte ich hier ansprechen? | gezielt, nur mitbeteiligt, Schwerpunkt offen | Rumpf gezielt |
| Welche Aufgabe hatte der Bereich laut Beschreibung? | bewegend, bremsend, haltend oder stabilisierend, unterstützend ohne genauere Funktion, Funktion offen | Rumpf stabilisiert gegen Rotation |
| Bei welcher Tätigkeit und gegebenenfalls welcher Bewegung? | Bezug auf genau diese Handlung oder ihren Abschnitt | Kraftarbeit gegen Rotation |

„Gezielt“ bezeichnet den dokumentierten Schwerpunkt dieser Ausführung. Das langfristige Ziel „mehr Rumpfkraft“ ist davon unabhängig. Eine Person kann eine andere Priorität als das Ausgangsprofil wählen. Die Suche „gezielt“ bezieht sich auf den bestätigten Schwerpunkt der Ausführung. Der Zusatz „selbst gewählt“ beschränkt die Suche auf persönlich gesetzte Schwerpunkte. Früher ausdrücklich übernommene Profilangaben bleiben mit ihrer Herkunft sichtbar. Die neuen Standardvorlagen schlagen Aufgaben und typische Beteiligungen vor. Der persönliche Fokus bleibt bis zur eigenen Wahl offen. Eine Stabilisierung allein beweist weder einen persönlichen Schwerpunkt noch eine bestimmte Muskelspannung.

**Kurzbefehle bleiben einfach.** „Wade gedehnt“ setzt eine Dehnung mit der Wade als Zielbereich. „Wade gezielt gekräftigt“ setzt Kraftarbeit mit Zielbereich. „Wade beteiligt“ lässt die Tätigkeit und den Schwerpunkt offen. „Bizeps unterstützt beim Ziehen“ erfasst eine Beteiligung an der konkreten Zughandlung und lässt den Fokus offen. Wer die Funktion nicht kennt, kann sie offenlassen.

## 3. Worauf eine Angabe sich bezieht

| Ebene | Was dort hingehört | Was dort nicht entsteht |
|---|---|---|
| Übungsfamilie | Gemeinsames Wiederfinden verwandter Übungen | Keine Gleichsetzung ihrer Messwerte oder Muskelrollen |
| Übung und Variante | Wiederverwendbare Beschreibung, mögliche Handlungen, bestätigbare Voreinstellungen und Messfelder | Kein Trainingstag und keine erbrachte Leistung |
| Workout oder Kurzeintrag | Tatsächlicher Anlass mit Datum, Status und optionalem Kontext | Keine erfundenen Arbeitssätze aus der Gesamtdauer |
| Block und Übungsausführung | Zusammengehörige Reihenfolge, Wiederholungsform, heute gewählte Variante | Keine automatische Übertragung eines Blockmerkmals auf alle Körperbereiche |
| Satz, Versuch oder Intervall | Was einzeln gezählt, wiederholt, korrigiert oder gemessen wurde | Kein zusätzlicher Satz je Muskel, Seite oder Teilbewegung |
| Handlung | Ein inhaltlich eigenständiger Teil, etwa Umsetzen oder Drücken | Kein Anlass, jede Wiederholung einzeln einzutragen |
| Phase | Teil der Handlung, etwa Anheben, Halten, Absenken | Kein automatischer Rückschluss auf die Arbeitsform einzelner Muskeln |
| Zuordnung oder Messwert | Ziel, Rolle, Seite, Wert, Einheit, Bezug und Herkunft | Keine ungeprüfte Übertragung auf benachbarte Teile |

**Nur bei einem Unterschied aufteilen.** Ein 10er-Satz bleibt eine Zeile. „8 normal, 2 mit Hilfe“ kann innerhalb desselben Satzes zwei Abschnitte haben. „6-mal Umsetzen und jeweils Drücken“ besteht aus sechs Wiederholungen einer Folge. „6-mal Umsetzen, danach 6-mal Drücken“ besteht aus zwei aufeinanderfolgenden Teilen. Es sind jeweils sechs Umsetz- und sechs Druckhandlungen. Die Aussage „nach jedem Umsetzen gedrückt“ gilt nur im ersten Fall. „Je Wiederholung“ und „als getrennte Serien“ unterscheiden die Folgen. Ob zwei Handlungen direkt ineinander übergingen, wird am Übergang separat festgehalten. Ein gekoppeltes Paar allein belegt keine Pausenfreiheit.

**Gleichzeitig und nacheinander.** Ein 30-sekündiges einseitiges Tragen kann gleichzeitig Griffarbeit und Stabilisierung des Rumpfs enthalten. Beides ist suchbar. Die verstrichene Zeit bleibt 30 Sekunden. Sind nur überlappende Teilzeiten bekannt, bleibt die Gesamtzeit offen, bis der Ablauf geklärt ist.

## 4. Die Regel für Verbindungen

Eine fachliche Aussage braucht einen eindeutigen Bezug. Gleichzeitige Anwesenheit in derselben Einheit genügt nur für eine Frage nach der Einheit.

| Beleg | Zulässige Aussage | Grenze |
|---|---|---|
| „Kraft · Ziehen“ | Eine Zughandlung in einer Kraftübung | Kein bestimmter Muskel belegt |
| „Kraft · Bizeps gezielt“ | Gezielte Kraftarbeit am Bizeps | Kein bestimmtes Bewegungsmuster belegt |
| Beides separat am selben Übungsabschnitt | Diese Ausführung enthält beide Merkmale | Die Rolle des Bizeps speziell beim Ziehen ist offen |
| „Ziehen → Bizeps → mitbeteiligt“ | Bizeps bei dieser Zughandlung beteiligt | Kein Beleg für die Zielrolle |
| „Absenken → Kniebeugung“ plus „Quadrizeps → bremsend“ in dieser Phase | Gemeinsame Phase mit diesen beiden Aussagen | Keine automatisch gemessene exzentrische Muskelarbeit |

**Direkte Auswahl erspart Nachfragen.** Im Detail einer Bewegung hinzugefügte Bereiche gehören zu dieser Bewegung. Umgekehrt erzeugt „Bizeps → unterstützt bei → Ziehen“ dieselbe Verbindung. Eine freie Mehrfachauswahl an der gesamten Übung verknüpft nicht alle ausgewählten Muskeln mit allen Bewegungen. Nur wer eine engere Aussage benötigt, muss sie präzisieren.

Die bestätigte Variante bestimmt die anfänglichen Zuordnungen. Eine nur für den heutigen Satz geänderte Angabe ersetzt die betroffene Vorbelegung. Nicht mehr passende Verbindungen entfallen, unsichere bleiben zur Prüfung offen. Wird die Druckphase einer Kombiübung ausgelassen, übernimmt der Satz keine allein dort vermerkte Trizepsrolle. Frühere Sätze bleiben unverändert.

### Drei Regeln, die bei einfachen Übungen unsichtbar bleiben

**Wer handelt und wessen Körper ist gemeint?** Bei einer eigenen Einzelübung ist bei beiden Angaben „ich“ vorbelegt. Bei Partnerarbeit trennt man die ausführende oder helfende Person vom betroffenen Körper. Wenn Tom mein Bein in der Dehnposition hält, dokumentiere ich meine Dehnung mit externer Hilfe. Tom leistet die Haltehilfe. Daraus entsteht für mich kein aktives Kraft-Halten. Wenn ich eine andere Person dehne, entsteht bei mir keine eigene Dehnung. Eine ausdrücklich dokumentierte eigene Halteaufgabe kann separat erfasst werden.

**Welche Tätigkeit gehört zu welchem Ziel?** Beim Ausfallschritt kann in demselben Versuch der linke vordere Oberschenkel gezielt gekräftigt und der rechte Hüftbeuger bewusst gedehnt werden. Zwei gleichzeitig geltende Aussagen hängen am gleichen Versuch. Jede benennt ihre Tätigkeit, Struktur und Seite. „Linken Oberschenkel gedehnt“ und „rechten Hüftbeuger gekräftigt“ folgen daraus nicht. Wer nur „Kraft und Dehnen“ allgemein einträgt, darf die Zielbereiche offenlassen. Bei mehr als einer Tätigkeit bleibt ein allgemein erfasster Bereich ohne eindeutigen Tätigkeitsbezug, bis die Person eine Zuordnung bestätigt.

**Wann ist ein ganzer Satz gezielt?** Ein bestätigter Arbeitssatz mit einheitlichem Schwerpunkt für alle ausgeführten Wiederholungen zählt als ein direkter Arbeitssatz für diesen Bereich. Eine Zielrolle in einer bestimmten Phase jeder Wiederholung reicht dafür aus. Ändert sich der Schwerpunkt innerhalb des Satzes, gilt die genauere Auswertung.

| Dokumentierte Ausführung | „Zuletzt gezielt“ | Ergebnis für direkte Arbeitssätze |
|---|---|---|
| Alle zehn Wiederholungen mit passendem Ziel | Ja | 1 direkter Satz |
| Acht nur mitbeteiligt, zwei gezielt | Ja | 1 gemischter Satz, davon 2 gezielte Wiederholungen. Kein vollständig direkter Satz. |
| Zwei gezielt, Rest unbekannt | Ja | 1 Satz mit unklarem Gesamtstatus. 2 gezielte Wiederholungen gesichert. |
| Zehn nur mitbeteiligt | Nein | 1 nur mitbeteiligter Satz |
| Ziel für den gesamten Arbeitssatz bestätigt, Zahl der Wiederholungen fehlt | Ja | 1 direkter Satz, Wiederholungszahl offen |
| Gezielte Kraftarbeit ohne Satzangabe | Ja | Kein Satz belegt, Umfang offen |

Für ein Wochenziel „vollständig direkte Arbeitssätze“ werden nur vollständig belegte Sätze addiert. Ein gemischter Satz erhöht den gesonderten Wert „Sätze mit gezieltem Anteil“ um eins. Er wird nie als 0,2 Sätze umgerechnet. Kann ein unklarer Satz die Zielerreichung ändern, bleibt die Bewertung offen. Jede Auswertung nennt ihre Zählweise. Diese konservative Produktregel ist ein Vorschlag. Bei normalen, einheitlichen Sätzen wird kein Wiederholungsprotokoll verlangt.

## 5. Welche Fragen die App während der Eingabe stellen darf

1. **Bekannte Übung.** Im Vordergrund stehen die zuletzt genutzten Messfelder und die Bestätigung. „So wird gezählt“ öffnet die hinterlegten Zusammenhänge. Keine Auswahl von Kategorien pro Satz.
2. **Neue Aktivität.** Name oder grobe Durchführung genügt. Optional „Was möchtest du messen?“ mit passenden Vorschlägen. Auf Wunsch folgt die Auswahl „Wofür soll das zählen?“
3. **Zielrelevante Lücke.** Ist die Seite für eine gespeicherte Frage entscheidend, steht direkt am Eintrag „Links · rechts · beide · offen“. Ohne Antwort bleibt die Eingabe gültig. Gibt es mehrere Lücken, erscheint höchstens eine kurze Rückfrage, der Rest in den Details.
4. **Zuordnung verbessern.** „Nur hier“, „ab jetzt in dieser Einheit“ und „für künftige Ausführungen“ unterscheiden. Ein bestehender Eintrag darf detaillierter werden, ohne eine zweite Durchführung zu erzeugen.

### So sieht ein einfaches Profil aus

> **Rudern am Kabel**
>
> Arbeitssatz · 10 Wiederholungen · 40 kg Geräteeinstellung
>
> **So wird gezählt** · Kraft · Ziehen horizontal · oberer Rücken als Schwerpunkt
>
> Weitere Beteiligung · Bizeps unterstützt die Zugbewegung
>
> Änderung für diesen Satz · Als Variante sichern

Die vierte Zeile ist eine aufklappbare Erklärung, keine zusätzliche Eingabe. „40 kg Geräteeinstellung“ ist an das gewählte Gerät gebunden. Ein anderes Seilzugsystem erhält nicht allein wegen der gleichen Beschriftung einen gemeinsamen Rekord.

## 6. Was aus einer Eingabe werden darf

### Vier getrennte Arten von Aussage

- **Protokolliert.** Die Person hat die Handlung, eine Rolle oder einen Wert selbst eingetragen oder eine sichtbare Vorbelegung bestätigt. Eine aus der Vorlage stammende Zuordnung ist als solche markiert.
- **Übernommen.** Verknüpfungen aus einer fremden Bibliothek gelten erst nach bewusster Übernahme der betreffenden Fassung. Rohmessungen eines Geräts behalten ihren Messbezug und ihre Quelle.
- **Abgeleitet.** Eine festgelegte Regel verdichtet vorhandene Angaben. Aus einer spezifischen Zuordnung zum Soleus kann die Ansicht „Wade“ einen Treffer beziehen. 2 × 30 s nacheinander ergeben 60 s. Jeder solche Wert ist auf seine Grundlage zurückführbar.
- **Vermutet.** Aus einem Namen, Tag, Freitext oder einem ähnlichen Profil vorgeschlagene Merkmale stehen zur Auswahl. Sie bewirken keinen fachlichen Treffer vor der Bestätigung.

**Nicht angegeben, ausgeschlossen, nicht anwendbar, widersprüchlich.** Bei einer Notiz „nur links“ ist rechts für dieselbe einseitige Handlung ausgeschlossen. Ein fehlender Seitenwert schließt nichts aus. Für eine allgemeine Gesamtdauer ist die Seite oft nicht anwendbar. Stehen „nur links“ und „nur rechts“ am selben unverteilten Versuch, wird eine Aufteilung oder Korrektur angeboten. Bis dahin bleibt der Versuch als Ganzes erhalten, die Seite unklar. Fehlende Zuordnungen sind kein Beleg für fehlende körperliche Beanspruchung.

### Ein gemeinsamer Maßstab für „zuletzt“, „wie oft“ und „wie viel“

**Erst die Frage festlegen, dann passende Handlungen auswählen, dann zählen.** Für „Zuletzt“ gilt der letzte passende Durchführungstag. Für „Wie oft“ gilt die angezeigte Einheit, beispielsweise Tage, Workouts, Arbeitssätze, Wiederholungen oder Versuche. „Wie viel“ verlangt eine passende Messgröße mit bekanntem Bezug. Drei Rollen in einem Satz ergeben drei mögliche Filtertreffer, aber nur einen Satz im Gesamtergebnis.

| Gewählte Frage | Genügender Beleg | Unzureichend |
|---|---|---|
| Wann habe ich Kraftarbeit für die Brust dokumentiert? | Kraft und Brust als Ziel derselben Handlung oder Ausführung | Nur ein Plan oder die Bezeichnung „Brusttag“ |
| Wann habe ich gezielt stabilisiert? | Zielbereich mit stabilisierender Aufgabe an derselben Handlung, bei Bedarf Gegenrichtung | Ein allgemeines „Core“-Tag oder bloße Mitbeteiligung |
| Wann habe ich die Hüfte mobilisiert? | Bestätigte Mobility-Handlung mit Hüftbezug | Hüftbewegung in einer beliebigen Kraftübung |
| Wie viele vollständig direkte Trizeps-Arbeitssätze? | Bestätigte Kraft-Arbeitssätze mit durchgängiger Zielzuordnung zum Trizeps | Gemischter Satz, allgemeiner Kontakt, Hilfe, Aufwärmsatz oder fehlende Satzart |
| Wann habe ich den Trizeps isoliert trainiert? | Gezielte Kraftarbeit und ausdrücklich als Isolation eingeordnete Übung | Die Nennung nur eines Muskels |
| Wann habe ich exzentrisch betont trainiert? | Entsprechender bestätigter methodischer Schwerpunkt | Eine Absenkphase ohne Schwerpunkt |
| Wann habe ich gegen Rotation gearbeitet? | Ausdrücklicher Widerstand gegen Rotation | Ein Rumpftraining ohne Richtungsangabe oder eine aktive Drehung |
| Welche Übungen habe ich lange ausgelassen? | Gewählte persönliche Auswahl, jüngster belegter Kontakt je Übung | Ein neuer Bibliothekseintrag ohne bisherige Durchführung |

Der Nutzer kann bewusst eine gröbere Frage stellen. „Workout mit Drücken und Trizepsarbeit“ findet auch getrennte Abschnitte. „Trizeps beim Drücken“ verlangt die direkte Verbindung. Eine gespeicherte Frage hält diese Reichweite, die Ergebnisgröße und die verwendete Gruppenauswahl fest. Weitere Beispiele stehen im [Bedienkonzept](kategorien_und_filter.md) und in der [Zeit- und Zielauswertung](trainingsanalyse.md).

## 7. Wo das System bewusst sparsam bleibt

Keine pauschalen Belastungsprozente oder „effektiven Sätze“. Kein Pflichtfeld für Gewicht, Seite oder Einzelmuskeln. Eine grobe Gruppenangabe belegt keine vollständige Abdeckung. Keine Gleichsetzung von fehlendem Eintrag und ausgefallenem Training. Keine ableitbare Eignung für Beschwerden aus einer Übungskategorie. Nutzer können direkt sehen, welche Aussage eine fehlende Angabe verhindern würde.

Diese Fassung beschreibt die fachlichen Regeln und einen begrenzten, erweiterbaren [Startkatalog](klassifikationskatalog.md). Eine komplette redaktionell geprüfte Übungsbibliothek, ein Datenbankschema, die Oberfläche und die automatische Auswertung sind eigene spätere Arbeiten.
