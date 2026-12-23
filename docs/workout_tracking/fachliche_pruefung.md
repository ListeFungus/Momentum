# Welche Einordnungen sind fachlich tragfähig?

[Grundprinzip](klassifizierung.md) · [Katalog](klassifikationskatalog.md) · [Prüfbeispiele](klassifizierungsbeispiele.md)

**Recherche zum Entwurf 0.3.** Die folgenden Quellen begründen Unterscheidungen, keine persönliche Trainingssteuerung. Die letzte Spalte enthält Entscheidungen für Momentum. Die Produktbeispiele beruhen auf öffentlich einsehbaren Hilfeseiten, Dokumentationen und Quelltexten. Es wurde kein Funktionsvergleich mit installierten Konkurrenz-Apps durchgeführt.

## 1. Was es bereits gibt

| Produkt oder Standard | Überprüfter Befund | Entscheidung für Momentum |
|---|---|---|
| Hevy | In der [Statistik pro Muskelgruppe](https://help.hevyapp.com/hc/en-us/articles/45003437872151-How-Does-Sets-per-Muscle-Group-Work) zählen abgeschlossene Sätze für einen Hauptmuskel ganz und für einen Nebenmuskel halb. Die Hilfe schließt Aufwärmsätze ein. | Die Statistik muss ihre Zählweise erklären. Für vier Sätze mit dem Trizeps als Unterstützer zeigen wir vier unterstützende Beteiligungen. Die Zahl der gezielten Arbeitssätze bleibt davon getrennt. |
| StrengthLog | Die [Übungssuche](https://help.strengthlog.com/help-article/finding-the-right-excercises/) verbindet Trainingsart, Körperkarte und Geräteauswahl. Bei [eigenen Übungen](https://help.strengthlog.com/help-article/adding-a-new-exercise/) sind Messfelder, Haupt- und Nebenmuskeln sowie Einseitigkeit vorgesehen. Für den Typ Kraft verlangt die dokumentierte Anlage das Gewichtsfeld. | Die Suche soll auch ohne Anatomiewissen über den Körper funktionieren. Die Wahl der Messfelder bleibt von der Trainingsart trennbar. Eine Kraft-Halteaufgabe braucht kein fiktives Gewicht. |
| wger | Die öffentlich einsehbaren [Übungsfilter](https://github.com/wger-project/wger/blob/master/wger/exercises/api/filtersets.py) unterscheiden Haupt- und Nebenmuskeln und fehlende Beziehungen, auch für Ausstattung. | „Ohne Zuordnung“ wird zu einem Filter für die Datenpflege. Der Nutzer kann so lückenhafte Übungen ergänzen. Ein fehlender Gerätebezug belegt keine gerätefreie Ausführung. |
| Free Exercise DB | Das [öffentliche Schema](https://github.com/yuhonas/free-exercise-db/blob/main/schema.json) trennt unter anderem Kraftrichtung, Übungscharakter, Gerät und Muskelangaben. | Ein Import muss jedes Feld einzeln auf seine Bedeutung prüfen. Ein pauschales „pull“ bleibt zunächst ein Quellbegriff. Es wird nicht automatisch als horizontales Ziehen mit den Armen übernommen. |
| Garmin FIT | [Geplante Schritte](https://developer.garmin.com/fit/articles/file-types/workout.html) enthalten unter anderem Dauer, Zielvorgaben und Wiederholungsblöcke. Eine [aufgezeichnete Aktivität](https://developer.garmin.com/fit/articles/file-types/activity.html) kann mehrere Sportabschnitte sowie Übergänge enthalten. | Den Ablauf und die Leistung trennen. Aus sechs geplanten und fünf tatsächlich absolvierten 30-m-Sprints werden bei bestätigten Einzelstrecken 150 Sprintmeter. Die Reihenfolge und die ausgelassene Vorgabe bleiben nachvollziehbar. |

### Drei konkrete Übernahmeproben

**Bankdrücken.** [StrengthLog](https://www.strengthlog.com/bench-press/) nennt Brust und vorderen Deltamuskel als primär, Trizeps als sekundär. Das sind externe Rollenangaben. Beim Import bleibt diese Bezeichnung als Quellenangabe erhalten. Der [Baukasten](muskelaufgaben.md) ordnet Beiträge anhand der beschriebenen Aufgabe zu. Aus „primär“ oder „sekundär“ entsteht keine automatische persönliche Fokusangabe. Es folgt daraus keine Aussage darüber, was die betreffende Person beabsichtigt hat. Wenn sie ausdrücklich den Trizeps als Schwerpunkt wählt, bleiben Quelle und persönliche Zuordnung unterscheidbar.

**Wadenheben im Sitzen.** Die [Übungsseite von StrengthLog](https://www.strengthlog.com/seated-calf-raise/) verwendet auf oberster Ebene die Wade. Die [wissenschaftliche Beispielklassifikation in Tabelle 1](https://www.frontiersin.org/journals/clinical-diabetes-and-healthcare/articles/10.3389/fcdhc.2024.1447595/full) nennt mehrere beteiligte Muskeln und ordnet die Bewegung als vertikales Drücken ein. Würden wir nur „push“ übernehmen, würde eine Person auf der Suche nach Arm-Druckübungen Wadenheben finden. Deshalb behält der Import die ursprüngliche Beschreibung. Im Momentum-Katalog ist die konkrete Sprunggelenkaktion separat auffindbar.

**Beinpresse.** [StrengthLog](https://www.strengthlog.com/leg-press/) nennt mehrere primäre Muskelgruppen. Ein importierter Satz bleibt ein Satz, auch wenn ihn die Suche über Quadrizeps, Gesäß und Adduktoren findet. Keiner dieser Einträge bestätigt eine freie Kniebeuge. Das eigene Muster „Beinpressen“ und einzelne Gelenkaktionen erlauben den Vergleich auf unterschiedlichen Ebenen.

## 2. Wo die Fachliteratur den Entwurf verändert

### Begriffe und Bewegungsmuster

Bei der [Untersuchung zur Benennung von Kraftübungen](https://pubmed.ncbi.nlm.nih.gov/23439332/) verwendeten Fachpersonen uneinheitliche Bezeichnungen. Eine [Analyse von 57 Übungsnamen](https://pubmed.ncbi.nlm.nih.gov/25853912/) zeigt, dass unter anderem Aktion, Gerät und Körperposition im Namen stecken können. Für Momentum werden sie einzeln beschreibbar. Ein Alias erleichtert das Finden. Für gemeinsame Bestleistungen müssen die tatsächlich verglichenen Bedingungen zueinander passen.

[Die Arbeit zu Bewegungskategorien](https://www.frontiersin.org/journals/clinical-diabetes-and-healthcare/articles/10.3389/fcdhc.2024.1447595/full) arbeitet mit ausgewählten Kraftübungen in einem bestimmten Gesundheitskontext. Sie diskutiert konkurrierende Systeme und die Schwierigkeiten bei mehrgelenkigen Übungen. Das begründet, weshalb Momentum seine Zuordnungen operationalisieren muss. Die Entscheidung, Arm-Drücken und Arm-Ziehen relativ zum Rumpf zu benennen und Beinpressen getrennt zu führen, ist eine Produktkonvention.

Die [Terminologia Anatomica, zweite Auflage](https://cdn.dal.ca/content/dam/dalhousie/pdf/library/FIPAT/TA2/FIPAT-TA2-Part-2.pdf) bietet einen Bezug für anatomische Benennungen. Die [W3C-SKOS-Referenz](https://www.w3.org/TR/skos-reference/) hilft, gleichbedeutende Namen, übergeordnete Begriffe und bloße Beziehungen auseinanderzuhalten. Die Auswahlliste und die erlaubten Sucherweiterungen in Momentum bleiben redaktionelle Entscheidungen.

### Wie viel Muskelarbeit lässt sich aus einem Satz ableiten?

Der stärkste Einwand gegen eine rein getrennte Zählung kommt aus der [Meta-Regression von Pelland und Kollegen](https://pubmed.ncbi.nlm.nih.gov/41343037/). In der untersuchten Modellierung von Kraft- und Muskelzuwächsen fand eine anteilige Berücksichtigung indirekter Sätze die stärkste relative Unterstützung. Die Einstufung bezog sich auf die jeweilige untersuchte Zielgröße. Das ist ein sinnvoller Forschungsansatz für diese Fragestellung.

Der Nutzer möchte in Momentum dagegen nachvollziehen, **in welchem Zusammenhang** ein Muskel vorkam. Das lässt sich mit dem belegten Satz, seiner Rolle und seinem Übungscharakter unmittelbar beantworten. Ein als indirekt eingestufter Satz liefert keine individuell gemessene Zahl für den Anteil eines Muskels. Deshalb werden hier keine festen Satzbruchteile, Belastungsprozente oder „effektiven Sätze“ ausgewiesen.

Auch der Vergleich elektrischer Signale liefert keine einfache Abkürzung. Die [methodische Übersicht von Vigotsky und Kollegen](https://www.frontiersin.org/journals/physiology/articles/10.3389/fphys.2017.00985/full) erläutert Grenzen von Rückschlüssen aus Oberflächen-EMG. Das System trennt beobachtete oder gemessene Signale, fachliche Zuordnung, Trainingsabsicht und längerfristigen Verlauf.

**Warum die Variante erhalten bleiben muss.** [Kinoshita und Kollegen](https://www.frontiersin.org/journals/physiology/articles/10.3389/fphys.2023.1272106/full) verglichen Wadenheben im Stehen und Sitzen und fanden je nach betrachteter Struktur unterschiedliche Ergebnisse. Diese konkrete Studie rechtfertigt, die Ausführungsvariante und die Knieposition prüfbar zu halten. Sie erlaubt keine individuelle Vorhersage aus dem Namen „Wadenheben“.

### Gelenk, Muskel und Phase

[Fukunaga und Kollegen](https://pmc.ncbi.nlm.nih.gov/articles/PMC1088596/) beobachteten beim Gehen unterschiedliche Längenverläufe von Muskelfaserbündeln, Sehne und Muskel-Sehnen-Komplex. Das ist ein konkretes Gegenbeispiel zur pauschalen Übertragung einer äußeren Bewegung auf jede beteiligte Muskelstruktur. Eine kontrollierte Abwärtsphase kann Momentum sicher als Phase erfassen. Wer eine Muskelaktion zuordnet, benennt Struktur und Phase sowie die Grundlage der Zuordnung.

Die Diskussion um [ein- und mehrgelenkige Übungssätze](https://pubmed.ncbi.nlm.nih.gov/31336594/) motiviert getrennte Angaben für Übungscharakter und Beteiligung. Die Zählung nach absichtlich bewegten Gelenkbereichen ohne Seitenverdopplung ist die Momentum-Konvention. Sie ist keine anatomische Gesamtzählung aller beteiligten Gelenke.

### Dehnen, Agilität und Reaktivität

Der [Delphi-Konsens zu Dehnmethoden](https://pmc.ncbi.nlm.nih.gov/articles/PMC12305623/) unterscheidet statisches, dynamisches und PNF-Dehnen. Für einen allgemeinen Eintrag „gedehnt“ braucht die Person diese Terminologie nicht. Das genauere Methodenetikett wird nur bei passender Beschreibung vergeben. Eine Haltezeit allein genügt weder für Dehnen noch für eine isometrische Kraftaufgabe.

[Sheppard und Young](https://pubmed.ncbi.nlm.nih.gov/16882626/) beziehen den Reiz in die Definition von Agilität ein. Die [Arbeit von Dos’Santos und Kollegen](https://pubmed.ncbi.nlm.nih.gov/30094799/) betrachtet Winkel und Geschwindigkeit beim Richtungswechsel. Für die App werden daher Richtung, Winkel, Anlauf und Zeitpunkt der Entscheidungsinformation getrennt angeboten. Ein Startsignal, eine unerwartete Richtungswahl und ein schneller Wiederabsprung stehen für verschiedene Dinge.

Die [UKSCA-Darstellung zur Plyometrie](https://uksca.org.uk/blog/55/understanding-plyometrics-a-coachs-guide) beschreibt den raschen Dehnungs-Verkürzungs-Zyklus. Eine [Studie zu unterschiedlichen Aufgabenhinweisen beim Sprung](https://pubmed.ncbi.nlm.nih.gov/26839620/) illustriert die Bedeutung der Aufgabenstellung. Deshalb unterscheiden wir Sprung, Landung, raschen Übergang, Ziel des Versuchs, gemessene Kontaktzeit und die Fähigkeit Reaktivkraft.

## 3. Bewusste Grenzen und Prüfauftrag

**Zielhöhe.** Zuerst eine beliebige Tätigkeit erfassen, dann verlorene Unterschiede zwischen ähnlichen Einträgen schützen, schließlich für die nächste persönliche Entscheidung einen überprüfbaren Beleg finden.

**Tiefe.** Eine gute Fachredaktion würde unterschiedliche Personen dasselbe Rohprotokoll unabhängig zuordnen lassen. Die Rohdaten bestehen hier aus kurzen Beschreibungen, absichtlich ähnlichen Paaren und unvollständigen Gegenproben. Geprüft wird auf verlorene Unterschiede, erfundene Details und Doppelzählung.

**Weitere Perspektiven.** Sportwissenschaft prüft die Grenzen der Aussagen, Informationsordnung die Begriffsbeziehungen, Produktvergleich die Bedienwege, unabhängige Leser die Reproduzierbarkeit. Die schnelle Erstellung weiterer Kategorien hat keine eigene Priorität.

**Prüfmittel.** Verfügbar sind das bisherige Konzept, die oben verlinkten Quellen, öffentliche Produktdokumentation und unabhängige Modellprüfungen. Nicht vorhanden sind die freigegebenen Trainingstagebücher des Testkreises, eine praktisch getestete Eingabe und eine fachliche Doppelprüfung der einzelnen Bibliothekseinträge durch Menschen. Ein Vergleich mit einem veröffentlichten Schema ist keine klinische Validierung.

### Wiederverwendbarer Prüfauftrag

```text
Prüfe das Klassifizierungssystem für Momentum an kurzen Trainingsprotokollen.
Beschreibe für jedes Paar die kleinste Eingabe, die den Unterschied erhält.
Trenne tatsächliche Handlung, Ziel, Beteiligung, Phase, Seite und Messbezug.
Prüfe auch, ob eine grobe Angabe zu einer unbegründeten Detailaussage führt.
Lass zwei unabhängige Leser ohne Lösungsschlüssel die Fragen beantworten.
Erst danach gleiche die Antworten mit vorab festgelegten Sollwerten ab.
Das Ziel sind acht von acht unterscheidbare Paare und vier von vier
unbelegten Aussagen ohne falschen Treffer. Ein Ergebnis zählt nur,
wenn der Katalog den Unterschied auch festhalten kann.
```

Der [Prüfbericht](klassifizierungsbeispiele.md) trennt erste Ergebnisse, Korrekturen und erneute Prüfung. Vor einer Freigabe müssen reale Anwender und fachlich qualifizierte Prüfer die noch offenen Annahmen überprüfen.
