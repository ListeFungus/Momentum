# Gelenkpositionen im Workout Tracker

**Fachentwurf 0.12 · Schritt 5**

[Bewegungsrichtungen](gelenke.md) · [Stellungen nach Körperabschnitt](gelenkpositionen_katalog.md) · [Winkel, Messungen und Prüffälle](gelenkpositionen_pruefung.md) · [Spätere Fachansicht](gelenke_fachansicht.md)

**„Wann habe ich zuletzt meine Wade mit gebeugtem Knie trainiert?“** Dafür reichen die Angaben „Wade gezielt gekräftigt“ und „Knie dabei gebeugt“. Eine Person, die nur „Wade“ dokumentiert, findet ihre Übung weiterhin über die Muskulatur. Für die engere Frage bleibt die Kniestellung offen.

**Vorgabe aus der Produktplanung.** Die Eingabetiefe bleibt frei. Die Sportansicht soll schnell sein und zugleich bis zu einzelnen Strukturen reichen. Wer eine genaue Stellung, einen Winkel oder mehrere zusammengehörende Gelenke kennt, kann das vermerken. Die spätere Fachansicht arbeitet mit denselben Angaben.

**Vorschlag für Momentum.** Eine Stellung ist eine optionale Bedingung für eine Handlung, eine Beobachtung oder einen Test. Sie lässt sich direkt auswählen. Die Oberfläche zeigt zunächst nur das, was die Person festhalten will. Alle folgenden Eingabebeispiele sind Vorschläge für diesen Entwurf.

## 1. Was man tatsächlich eingibt

Beispiel einer eigenen Übung. Die Person tippt „Wadenheben“, wählt „Wade“ als Ziel und kann die Übung sofort speichern. Wenn sie zwei Varianten unterscheiden will, öffnet sie **Stellung hinzufügen** oder sucht unmittelbar nach „Knie gebeugt“.

| Mögliche Eingabe | Vorschau für die Person |
|---|---|
| „Knie gebeugt“ | Knie gebeugt · Seite und Zeitpunkt offen |
| „Knie dabei durchgehend gebeugt“ | Knie während der Ausführung gebeugt · genauer Winkel offen |
| „Rechts etwa rechtwinklig“ beim gewählten Knie | Rechtes Knie ungefähr rechtwinklig gebeugt · eigene Einschätzung |
| „Rechts 85° Beugung gemessen, unten“ | Rechtes Knie am unteren Umkehrpunkt · 85° Beugung · Messung |
| „Links gestreckt, rechts gebeugt“ | Linkes Knie gestreckt · rechtes Knie gebeugt |
| „Nur beim letzten Durchgang anders“ | Die Abweichung gilt für den gewählten Durchgang. Die Vorlage bleibt gleich. |

Die Beispiele zeigen getrennte Möglichkeiten. Die Vorschau liest sich wie ein kurzer Satz. **Knie · gebeugt · beim Anheben** ist bereits eine vollständige Angabe. „Seite ergänzen“, „Winkel ergänzen“ und „Weiteres Gelenk“ sind jederzeit erreichbar. Offene Angaben erscheinen erst dort als Hinweis, wo sie für eine konkrete Frage fehlen.

**Wie wenig Aufwand ist bei Wiederholung nötig?** Die Person kann „Knie durchgehend gebeugt“ einmal in der Variante hinterlegen. „Wie beschrieben ausgeführt“ bestätigt die passende Variante. Bei einer Abweichung sind „heute gestreckt“, „wechselnd“ oder „heute unbekannt“ möglich. „Heute unbekannt“ hebt für diese Durchführung die geerbte Angabe auf. Bei einem ausgelassenen Bewegungsabschnitt entfallen auch die nur dafür hinterlegten Stellungen. Die Bestätigung einer Vorgabe erzeugt keine neue Messung.

**Keine Variantenflut.** Eine Person kann aus „Wadenheben“ die beiden gespeicherten Varianten „mit gebeugtem Knie“ und „mit gestrecktem Knie“ machen. Eine einmalige Abweichung oder ein anderer Messwert erfordert keine neue Übung. Das [Übungsprofil](uebungsprofil.md) und die tatsächlich bestätigte Ausführung bleiben unterscheidbar.

## 2. Was eine Position bedeutet

| Aussage | Was feststeht | Was offen bleibt |
|---|---|---|
| „Ich sitze“ | Körperhaltung | Genaue Hüft- und Kniewinkel |
| „Das Knie ist gebeugt“ | Stellung in einer bestimmten Richtung | Bewegung dorthin, Winkel und aktive Haltearbeit |
| „Das Knie beugt sich“ | Änderung in Beugerichtung | Endstellung, Antrieb und beteiligte Muskeln |
| „Ich halte das Knie bei etwa 60° Beugung“ | Beschriebene Halteaufgabe bei einer geschätzten Stellung | Richtung der Störung und Verhalten einzelner Muskelfasern |
| „Ich verhindere weitere Kniebeugung“ | Gegen welche Richtung gearbeitet wird | Exakter Winkel und ein möglicherweise dennoch beobachtetes Nachgeben |
| „Ich strecke aus 90° bis 30° Kniebeugung“ | Angegebene Bewegung in Streckrichtung. Beide Endpunkte liegen in Beugung. | Ob eine Streckung bis zum Referenznullpunkt möglich wäre |
| „Ich erreiche beim Test maximal 90° Kniebeugung“ | Testendpunkt unter den jeweiligen Bedingungen | Genutzter Weg im gewöhnlichen Training |

### Grobe und genaue Angaben

- **Stellung in Worten.** „Gebeugt“, „gestreckt“, „abgespreizt“, „nach rechts gedreht“ oder „Knie etwa rechtwinklig“. Sie bleiben auch ohne Zahlen durchsuchbar.
- **Persönliche Abstufung.** „Leicht gebeugt“, „tief“ oder „nahe meiner Endstellung“ sind mögliche zusätzliche Bezeichnungen. „Leicht gebeugt“ ist unter „gebeugt“ auffindbar. „Tief“ allein kann sich auf die Übung insgesamt beziehen. Es gibt keine pauschalen Gradgrenzen für solche Wörter.
- **Winkel.** „Rechtes Knie, 30° Beugung ab gerader Streckstellung“. Geschätzt, gemessen und als Ziel vorgegeben bleiben unterscheidbar. Bei einem bloßen Zahlenwert darf die Herkunft offenbleiben. Die Eingabe „30°“ wird dadurch keine bestätigte Messung.
- **Bereich oder Wechsel.** „Blieb während des Anhebens zwischen 20° und 30° gebeugt“, „bewegte sich von 20° auf 30° Beugung“ und „vermutlich etwa 20° bis 30° gebeugt“ beschreiben unterschiedliche Sachverhalte. Im ersten Fall ist ein Bereich eingehalten, im zweiten ein Verlauf angegeben, im dritten die Schätzung ungenau.
- **Offen.** „Wechselnd“ setzt voraus, dass eine Änderung bekannt ist. „Unbekannt“ lässt auch das offen. Ein fehlender Winkel entspricht keinem Zahlenwert. Eine unpassende Richtung, etwa die Stellung eines Daumenmittelgelenks, wird gar nicht angeboten.

**Neutral braucht einen Bezug.** Die Person kann eine neutrale Stellung beschreiben, eine persönliche Ausgangslage meinen oder einen definierten Nullpunkt verwenden. „Gerade“, „neutral“, „voll gestreckt“ und „0° gemessen“ dürfen sich im Einzelfall decken. Die ursprüngliche Bedeutung bleibt erhalten. Bei „Hüfte in Rotation neutral“ können Beugung und Abspreizung trotzdem vorliegen. Eine Angabe gilt immer nur für die beschriebene Richtung.

## 3. Wann und für welche Seite gilt die Stellung?

| Zeitlicher Bezug | Beispiel | Zulässige Auswertung |
|---|---|---|
| Unbestimmt | „Knie gebeugt“ ohne zeitlichen Zusatz | Stellung an der Ausführung vermerkt. Kein bestimmter Zeitpunkt belegt. |
| Anfang oder Ende | „Hüfte zu Beginn gebeugt“ | Anfangsstellung. Bei wiederholten Bewegungen muss der Anfang der betreffenden Phase eindeutig sein. |
| Bestimmter Moment | „Am tiefsten Punkt rechts 85° Kniebeugung“ | Stellung an genau diesem Ereignis. Der tiefste Punkt des Körpers muss nicht die größte Kniebeugung sein. |
| Während eines Teils | „Zwischendurch Knie gebeugt“ | Mindestens zeitweise in diesem Abschnitt. Welcher Teil genau, bleibt offen. |
| Während einer ganzen Phase | „Knie während des Anhebens immer gebeugt“ | Durchgehend gebeugt in dieser Phase. Der Winkel kann dabei schwanken. |
| Ganze Handlung | „Knie durchgehend gebeugt“ | Gilt auch in enthaltenen Phasen, soweit keine Abweichung dokumentiert ist. |
| Verlauf | „Beim Absenken erst gebeugt, danach weiter gebeugt“ | Geordnete Beobachtung. Ein Minimum oder Maximum braucht eine eigene Angabe. |

**„Dabei“ und „durchgehend“ sind verschieden.** „Bei gebeugtem Knie“ verbindet die Stellung ausdrücklich mit der benannten Aufgabe. Für „durchgehend“ braucht es zusätzlich eine Aussage über den ganzen betrachteten Abschnitt. Zwei identische Messwerte am Anfang und Ende reichen dafür nicht. Eine Übung darf kürzere benannte Abschnitte haben, ohne dass jemand Sekunden eingeben muss.

**Links und rechts.** Die Seite gehört zum Gelenk oder Körperteil. Eine Drehung nach links beschreibt die Richtung. Der rechte Arm kann zur linken Seite weisen. „Beidbeinig“ beschreibt die Ausführung und legt keine identischen Winkel fest. Eine ausdrücklich beidseitige Stellung darf für beide Seiten gefunden werden. Nacheinander ausgeführte Seiten belegen keine gleichzeitige Stellung.

**Korrekturen.** Eine Angabe für eine einzelne Seite oder Phase präzisiert eine allgemeinere Angabe nur dort, wo sie gilt. Wird „beide Knie durchgehend gebeugt“ für das rechte Knie beim Absenken zu „gestreckt“ korrigiert, bleibt links die ganze Handlung gültig. Rechts gilt die frühere Angabe nur noch für die unveränderten Abschnitte. Der Treffer „durchgehend beide gebeugt“ entfällt. Unvereinbare Beobachtungen aus mehreren Quellen bleiben als solche kenntlich. [Umgang mit Konflikten](gelenkpositionen_pruefung.md#4-wenn-angaben-fehlen-oder-widersprechen)

## 4. Mehrere Gelenke und Richtungen gemeinsam

### Beispiel Hüftrotation

Als Einstieg genügt **„Hüfte links nach innen gedreht“**. Eine Person will zusätzlich wissen, ob sie diese Bewegung im Sitzen bei gebeugter Hüfte und gebeugtem Knie geübt hat. Die folgenden Angaben gehören zu einer fiktiven Ausführung.

| Bezug | Beim Einwärtsdrehen links | Beim Zurückführen |
|---|---|---|
| Körperhaltung | Sitzend | Sitzend |
| Linke Hüfte, Beugung | Durchgehend gebeugt, eigene Schätzung etwa 90° | Ebenfalls gebeugt |
| Linke Hüfte, Rotation | Aus neutraler Rotationsstellung nach innen gedreht | Zur neutralen Rotationsstellung zurückgeführt |
| Linke Hüfte, Abspreizung | Offen | Offen |
| Linkes Knie | Während des Einwärtsdrehens gebeugt | Stellung unklar |
| Becken | Angabe „abgestützt“ | Angabe „abgestützt“ |

Die Suche „aktive linke Hüftinnenrotation bei gebeugter Hüfte und gebeugtem Knie“ setzt zusätzlich einen aktiven Beitrag voraus. Die Auswahl „selbst eingedreht“ würde ihn bestätigen. Eine Suche nach Drehung während einer Beugestellung ist von der Suche nach gleichzeitiger Dreh- und Beugebewegung zu unterscheiden. Für „genau 90° gemessen“ fehlt ein Beleg. Für die Rückbewegung darf die linke Kniestellung offenbleiben. Eine Stütze beweist keine unbewegliche Beckenstellung. Die [spätere Suche nach Muskelfunktionen](gelenke_fachansicht.md) kann dieses Beispiel verwenden, ohne daraus eine bestimmte Muskelaktivität abzuleiten.

### Beispiel Wadenheben

**Was die Person wählen kann.** „Wade rechts · gezielt gekräftigt · Knie dabei gebeugt“ genügt. Die Stellung des Knies ist eine Bedingung. Die Bewegung kann bei bekannter Ausführung am rechten oberen Sprunggelenk beschrieben werden. Das Knie erhält durch die Angabe keine zusätzliche dynamische Beugung. Die Auswahl „Soleus als Ziel“ bleibt freiwillig.

**Was als nächstes hilfreich wäre.** Nur wenn die Person Varianten vergleichen möchte, kann sie die Stellung des Sprunggelenks am Umkehrpunkt ergänzen. Ein Abstand der Ferse zum Boden, die Höhe einer Stufe und ein Winkel am Sprunggelenk bleiben verschiedene Angaben. Der [Vergleich der Wadenmuskeln](wade_muskeln.md) erweitert das [anatomische Wadenbeispiel](anatomie_fachpruefung.md). Er erklärt, weshalb der Kniebezug relevant sein kann und die Stellung allein keinen selektiven Muskelreiz beweist.

### Weitere häufige Kombinationen

| Kurzbeschreibung | Sinnvolle optionale Ergänzung | Unzulässiger Schluss |
|---|---|---|
| Außenrotation Schulter rechts | Arm am Körper oder seitlich angehoben, Ebene, Ellenbogenstellung, Schulterblattbezug | Aus 90° Ellenbogenbeugung 90° Armhebung ableiten |
| BWS über einer Rolle gestreckt gelagert | Lage der BWS, Beckenstütze, LWS-Stellung getrennt | Aktive BWS-Streckung oder LWS-Stabilisierung voraussetzen |
| Einbeinige Standübung | Standseite, Stellung des Standknies, Hüfte des anderen Beins und Beckenseite | Das freie Bein und das Standbein zusammenfassen |
| Dehnung der Oberschenkelrückseite | Hüftstellung und Knie derselben Seite, gegebenenfalls Rumpf | Aus der Tiefe der Vorbeuge den Hüftwinkel bestimmen |
| Finger an einer Kletterleiste | Hand, Finger, Mittel- und Endgelenk, optional Handgelenk | Aus „Griff gehalten“ die Stellung jedes Fingers ableiten |

## 5. Was die Frage „Zuletzt“ wirklich beantworten kann

**Fiktiver Verlauf bis zum 28. Juni.** Bei allen Trainingseinträgen ist die rechte Wade ausdrücklich Ziel der Kraftarbeit. Die Frage bezieht sich jeweils auf das rechte Knie.

| Tag | Eintrag |
|---|---|
| 3. Juni | Wadenheben, rechtes Knie während der gesamten Handlung gebeugt |
| 12. Juni | Wadenheben, rechtes Knie nur am unteren Umkehrpunkt als gebeugt dokumentiert |
| 16. Juni | Wadenheben, beim Anheben nur links eine Kniewinkelangabe |
| 21. Juni | Wadenheben, rechtes Knie durchgehend gestreckt |
| 25. Juni | Wadenheben, Stellung des rechten Knies ausdrücklich unbekannt |
| 27. Juni | Getrennte Beweglichkeitsmessung des rechten Knies |
| 28. Juni | Neue Übung mit gebeugtem Knie entworfen |

| Meine Frage | Letzter eindeutiger Treffer | Warum |
|---|---|---|
| Wann habe ich die rechte Wade gezielt gekräftigt? | 25. Juni · vor 3 Tagen | Die offene Kniestellung stört diese Frage nicht. |
| Wann dabei mit gestrecktem rechtem Knie? | 21. Juni · vor 7 Tagen | Der 25. Juni ist ungeklärt. |
| Wann dabei zumindest zeitweise mit gebeugtem rechtem Knie? | 12. Juni · vor 16 Tagen | Der ausdrücklich beschriebene Umkehrpunkt reicht aus. |
| Wann durchgehend mit gebeugtem rechtem Knie? | 3. Juni · vor 25 Tagen | Für den 12. Juni ist nur ein Moment gesichert. Am 16. und 25. Juni fehlen passende Angaben. |
| Wann mit gemessenen 90° Beugung rechts? | Kein eindeutiger Trainingseintrag | Messung und Übungsentwurf am 27. und 28. Juni sind getrennte Vorgänge. |

In der Sportansicht reicht die Zeile **„Zuletzt durchgehend mit gebeugtem Knie vor 25 Tagen · 3 jüngere Einträge ungeklärt“**. Beim Öffnen lassen sich die drei Einträge ansehen und bei Bedarf berichtigen. Ein ausdrücklich anders dokumentierter Durchgang zählt für diese Frage als ausgeschlossen. Offene Einträge gelten weder als Treffer noch als Beweis einer Trainingspause. Ein Eintrag kann für „Wade trainiert“ eindeutig und für „mit gebeugtem Knie“ ungeklärt sein.

## 6. Übergang zum nächsten Schritt

Die [regionale Auswahl](gelenkpositionen_katalog.md) beschreibt, welche Stellungsangaben zu welchem Bezug passen. Die [fachlichen Gegenproben](gelenkpositionen_pruefung.md) legen fest, welche Vergleiche mit diesen Angaben tragfähig sind.

Für die anschließende Arbeit an **positionsabhängigen Muskelfunktionen** steht damit eine nachvollziehbare Frage bereit. Welche Funktion könnte ein bestimmter Anteil unter den tatsächlich beschriebenen Bedingungen unterstützen? Bei fehlender Stellung bleibt die allgemeinere Suche erhalten. Mögliche Funktionen, gemessene Aktivität und nachgewiesene Trainingswirkung werden getrennt beurteilt. [Schritt 6](hueftfunktionen.md) führt den Vergleich für die Hüfte durch und zeigt, welche [Bedingungen für eine Aussage](hueftfunktionen_pruefung.md) wichtig sind.
