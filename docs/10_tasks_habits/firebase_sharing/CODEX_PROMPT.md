# Codex-Auftrag: Firebase und gemeinsame Nutzung

Stand: 15. Dezember 2026. Alle fünf Planungsdokumente werden direkt im GitHub-Branch codex/firebase-sharing unter docs/10_tasks_habits/firebase_sharing/ bereitgestellt. Codex holt diesen Branch und liest die Dateien dort. Max muss keine Dateien verschieben oder entpacken. Der folgende Auftrag ersetzt den früheren ZIP-Startprompt.

```text
Setze im Repository ListeFungus/Momentum die freigegebene Firebase-
Integration und gemeinsame Nutzung vollständig um: P01–P10, K01–K28 und
UI01–UI12. Arbeite weitestgehend autonom und kontingentsparend. Nach jeder
bestandenen Etappe weiterarbeiten; nicht nach dem ersten Teilversuch enden.
KEIN PUSH, KEIN MERGE-COMMIT, kein Rebase, PR, Deployment oder echter
Cloud-Upload. Zum Herunterladen ist ausschließlich die Fast-forward-
Aktualisierung des vorbereiteten Zielbranches erlaubt.

1. Arbeitsort und Branch zuerst sichern
Prüfe Git-Wurzel, origin, aktuellen Branch, vorhandene Änderungen und lokale
Commits. Der aktuell ausgecheckte Branch ist unbekannt; stelle ihn fest.
Ziel ist ListeFungus/Momentum. Fremde Änderungen weder überschreiben noch
automatisch stashen/zurücksetzen. Lies AGENTS.md vor dem Arbeiten.

Führe zuerst git fetch origin aus. Prüfe origin/codex/firebase-sharing und
die Firebase-Grundlage 45cfc49c686f0b2f3b5b25f9cd367e31faf79165. Der Zielbranch
ist bereits auf GitHub mit den Unterlagen vorbereitet. Lege ihn nicht von
origin/main neu an, sonst fehlen die Dokumente.

Fehlt der lokale Zielbranch, wechsle VOR Dateiänderungen mit:
git switch --track -c codex/firebase-sharing origin/codex/firebase-sharing
Existiert er lokal bereits, prüfe seine lokalen/entfernten Commits und
wechsle sicher mit: git switch codex/firebase-sharing
Aktualisiere nur diesen Zielbranch bei Bedarf per Fast-forward. Verhindere
dabei auch durch lokale Git-Konfiguration aktivierte Auto-Stashes/Rebases:
git -c pull.rebase=false -c merge.autoStash=false pull --ff-only origin codex/firebase-sharing
Lokale vorausliegende Arbeit erhalten. Bei Divergenz oder unvereinbaren
Änderungen keine automatische Zusammenführung, keinen Reset und keinen
neuen Ersatzbranch; die konkrete Blockade klären. Uncommittete Änderungen
eines anderen Themas nicht unbemerkt auf den Zielbranch mitnehmen.

Prüfe danach Branch, Zielstand und die fünf Dokumente. Vergleiche spätere
origin/main-Änderungen gezielt, aber integriere sie nicht automatisch.
Nicht auf main oder codex/firebase-integration implementieren. Kein weiterer
Checkout/Worktree, sofern im vorhandenen Repository sicher gearbeitet werden kann.

2. Lokalen Auftrag laden
Die Dateien liegen nach dem Branchwechsel bereits unter
docs/10_tasks_habits/firebase_sharing/. Keine ZIP und kein manuelles Kopieren
vom Nutzer verlangen. Prüfe, dass alle fünf Dateien vorhanden sind;
CODEX_PROMPT.md enthält diesen vollständigen Auftrag.

Lies aus diesem Ordner einmal vollständig:
- START_HERE.md: aktueller Review, B0, Umfang und Vorrang gegenüber alten
  Statusangaben/Startprompts;
- Momentum-Firebase-Plan.md: verbindliche Fachgrundlage samt P01–P10/K01–K28;
- Momentum-Gemeinsam-UI-Handoff.md: akzeptierte Bedienung und UI01–UI12;
- IMPLEMENTATION_STATUS.md: laufender Stand und Nachweise.
Beachte außerdem CONTEXT.md, docs/agents/domain.md, einschlägige vorhandene
ADRs, docs/firebase_setup.md und die Phase-19-Unterlagen unter
docs/10_tasks_habits/phase_19_sync_preparation/.
Nutze den verfügbaren Master-Skill und nur für den jeweiligen Schritt
relevante Skills. Beginne keine neue Interview- oder Designrunde. Der Auftrag
ist in den lokalen Dateien vollständig beschrieben; alte Chats, Drive-Zugriff
und der private Browser-Prototyp sind keine Ausführungsvoraussetzung.

3. Voraussetzungen und Ausführung
Auch die noch offenen Firebase-Anschlussarbeiten sind Teil deines Auftrags.
Prüfe den tatsächlichen Code gegen den dokumentierten Stand. B0 zuerst:
Firebase-Bereitschaft abwartbar machen, ohne lokalen Start zu blockieren;
Flutter und alle verwendeten Dienste ausdrücklich auf demo-momentum und die
Emulatoren ausrichten, ohne Rückfall auf echte Dienste. Geeignete lokale
Hosts/Ports und Entwicklungs-Netzwerkkonfiguration prüfen. Vorhandene JDK-
Trennung für Android-Build und Emulatoren beachten.

Vor Konto-/Synchronisierungsmigrationen den Backup-Vertrag absichern:
Schema-26-Sicherungen müssen nach einer Schemaerhöhung weiter importierbar
bleiben. Export/Restore auf erlaubte eigene Fachdaten begrenzen; fremde
Inhalte, Freigaben und technische Warteschlangen nicht blind exportieren
oder wiederherstellen. Bestehende Benutzerdaten schützen.

Danach P01–P03 (Konten und vollständiger privater Abgleich), P04 (Profile und
Connections), P05–P09 (gemeinsame Inhalte/Projekte und UI), P10 (Gesamtprüfung).
P04 darf nach P01 parallel entstehen, wenn das tatsächlich Zeit spart und
keine konkurrierenden Schema-/Repositoryänderungen erzeugt.

Erhalte Drift als lokale Arbeitsgrundlage und vorhandene Fachlogik. Baue
dauerhafte Outbox, serverseitige Autorisierung, berechtigte Teilabrufe und
idempotente Verarbeitung an die echten Schreibwege an. Keine zweite
Aufgabenlogik nur für gemeinsame Inhalte. Kontobereiche, stabile Identitäten,
Historiegrenzen, Quellenrechte, Konflikte, Löschmarker und Wiederanlauf gemäß
Plan durchziehen. Neue kompatible Pakete gezielt ergänzen, keine pauschalen
Framework-Upgrades oder Nebenrefactorings.

Der Umfang umfasst einzelne Inhalte UND Projekte, alle vorhandenen Typen
einschließlich Habits, Werte und Bündel, gemeinsame Ergebnisse pro Vorkommen,
optionale Historie, individuelle Rechte, alle vier Kopier-/Übertragungswege,
Austritt, Entzug, Kontowechsel und persönliche Ansichten. Bestehende Karten,
Navigation und Eingabekomponenten nach UI-Handoff erweitern. Demo-Grenzen
nicht als Produktbeschränkung übernehmen.

4. Klarheit und sparsames Arbeiten
Klare Lücken zuerst anhand der Grundlagen prüfen. Technische Details und
sinnvolle Standardwerte selbst entscheiden und knapp festhalten. Nur bei
einem ungelösten fachlichen Widerspruch, unklarer Eigentums-/Datenverlustfolge
oder zwingend fehlendem Zugang gezielt fragen. Den betroffenen Teil bis zur
Klärung nicht erraten; unabhängige Arbeit fortsetzen. Keine Fragen, die bereits
entschiedene Optionen erneut eröffnen, und keine stillen Umfangskürzungen.

Suche gezielt, lies große Dateien ausschnittsweise und verwende vorhandene
Komponenten/Tests. Keine wiederholten Vollanalysen oder unnötigen parallelen
Agenten. Halte in IMPLEMENTATION_STATUS.md pro Etappe geänderte Pfade,
Entscheidungen, ausgeführte Prüfungen und den nächsten Schritt fest. Nach
Kontextwechsel dort fortsetzen. Keine weiteren redundanten Planungsdateien.

5. Umsetzung belegen und lokal übergeben
Prüfe geänderte Fachregeln gezielt. Nutze isolierte Datenbanken/Emulatoren mit
zwei Geräten desselben Kontos, einer zweiten Person und einem unbeteiligten
Konto. Teste tatsächliche Backend-Aufrufe, erlaubte/verweigerte Zugriffe,
Migration/Backup, Historie/Bündelquellen, Offline-Neustart, Doppelübertragung,
vertauschte Reihenfolge, Entzug/Wiedereintritt und die vier Übernahmevarianten.
Verknüpfe jeden K- und UI-Prüffall mit seinem tatsächlichen Nachweis.

Am Ende Analyse, erforderlichen vollständigen Flutter-Testlauf, betroffenen
Android-Build und Backend-/Rules-Tests ausführen. Native UI gemäß Handoff bei
320/390 logischen Pixeln, großer Schrift sowie Hell/Dunkel prüfen; geeignete
Screenshots lokal ablegen. K27 messen. Prüfungen nur bei relevanten Änderungen
oder konkretem Restfehler wiederholen. Keine bestehenden Gerätebestände löschen.

Wenn ein Nachweis mangels Gerät/Umgebung nicht möglich ist, genau dokumentieren;
nichts als bestanden behaupten. Lokale Umsetzbarkeit und spätere Live-Freigabe
getrennt ausweisen. Keine Firebase-Konsole/Tarif-/Produktivänderungen vornehmen.

Abschluss kurz: tatsächlicher Branch/Basisstand, umgesetzte P-Pakete,
Prüfergebnisse mit Belegen, offene Punkte, Start-/Testbefehle und Screenshots.
Code und Dokumentation im lokalen Branch zur Prüfung belassen. Kein Push,
kein Merge, kein PR und kein Deployment.
```
