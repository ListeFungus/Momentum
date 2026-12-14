# Momentum – Umsetzungsstand Firebase und gemeinsame Nutzung

Übergabe aktualisiert: 15.12.2026. **In diesem Dokumentationsstand wurde keine App-Funktion implementiert.** Die Vorprüfung vom 14.12.2026 ist in START_HERE.md dokumentiert. Die fünf Unterlagen werden auf GitHub im Zielbranch bereitgestellt. Alle nachfolgenden Umsetzungs- und Abnahmepunkte sind offen.

## Arbeitskontext

- Tatsächlicher lokaler Branch: beim Start eintragen; Ziel codex/firebase-sharing.
- Tatsächlicher Basiscommit: beim Start eintragen; geprüfte Mindestgrundlage 45cfc49c686f0b2f3b5b25f9cd367e31faf79165.
- Plattform/SDK/JDK/Node und Emulatorumgebung: beim Start eintragen.
- Aktuelle Etappe: B0.
- Nächster Schritt: lokalen Repository-/Branchstand prüfen, origin/codex/firebase-sharing holen, sicher auf den Zielbranch wechseln, Unterlagen lesen, dann B0.
- Echte Blockaden/offene Nutzerentscheidungen: keine fachliche Blockade aus dem Vorabreview; lokale Voraussetzungen noch prüfen.

## B0 und Umsetzungspakete

Statuswerte: offen / in Arbeit / implementiert / geprüft / blockiert. „Geprüft“ braucht einen konkreten Beleg. Für Teilprüfungen den offenen Rest nennen.

| Paket | Zugeordnete Prüfung | Status | Code-/Testbeleg und offener Rest |
|---|---|---|---|
| B0.1 · Ausgangsstand und isolierte Testumgebung | Branch, SDKs, keine echten Cloud-Aufrufe | offen | — |
| B0.2 · Firebase-Bereitschaft und Client-Emulatoranschluss | Lokaler Start, tatsächliche Zielumgebung, Dienstfehler ohne Cloud-Rückfall | offen | — |
| B0.3 · Migrations- und Backup-Vertrag | Bisherige Versionen einschließlich Schema 26; Export-/Restore-Grenzen | offen | — |
| P01 · Lokales Konto | K01–02 | offen | — |
| P02 · Zwei eigene Geräte | K03–04 | offen | — |
| P03 · Vollständiger privater Bestand | K05–08 | offen | — |
| P04 · Profil und Connections | K09 | offen | — |
| P05 · Erste geteilte Aufgabe | K10–13 | offen | — |
| P06 · Habits und Messwerte | K14–17 | offen | — |
| P07 · Geteiltes Projekt | K18–20 | offen | — |
| P08 · Einbringen eigener Inhalte | K21–22 | offen | — |
| P09 · Persönliche Ansichten | K23–24 | offen | — |
| P10 · Freigabeprüfung | K25–28 | offen | — |

## Fachliche Prüffälle K01–K28

Der vollständige Sollzustand steht in Abschnitt 10 des Firebase-Plans. Hier Prüfdatei/Befehl, Ergebnis und gegebenenfalls Gerätebeleg eintragen. Derselbe Test kann mehrere Kriterien nachweisen; keine unnötigen Doppeltests.

| ID | Ausgang und Aktion | Status | Nachweis/offener Rest |
|---|---|---|---|
| K01 | Bestehende Installation ohne Netz aktualisieren und ohne Konto starten. | offen | — |
| K02 | Max meldet sich mit offener Änderung ab. Anna nutzt dasselbe Gerät und exportiert. | offen | — |
| K03 | Gerät B lädt „Einkaufen“, hakt offline ab und startet neu. | offen | — |
| K04 | Die Antwort des Servers geht verloren. B sendet denselben Auftrag erneut. | offen | — |
| K05 | Zwei Bestände enthalten gleichnamige Aufgaben. Erstimport mitten in der Übertragung abbrechen und fortsetzen. | offen | — |
| K06 | Zwei Geräte erzeugen dasselbe Tagesvorkommen, verschieben eine Einmalaufgabe und behalten einen offenen Vortag. | offen | — |
| K07 | Offline wird bewusst Nein erfasst, parallel tritt eine automatische Konsequenz ein. | offen | — |
| K08 | Erst Papierkorb und Offline-Änderung, dann endgültiges Löschen und Restore einer alten Sicherung. | offen | — |
| K09 | Kontakt gefunden, Anfrage abgelehnt oder blockiert. Ein drittes Konto probiert die Einladung. | offen | — |
| K10 | Max teilt eine Aufgabe aus einem privaten Projekt. Anna nimmt die Einladung zweimal an. | offen | — |
| K11 | Anna und Max haken unabhängig denselben Termin ab. Reihenfolge beim Hochladen vertauschen. | offen | — |
| K12 | Anna ändert einen bereits von Max korrigierten Eintrag. Max versucht die frühere Rücknahme. | offen | — |
| K13 | Max entzieht den Zugriff, während Anna offline weiterarbeitet. Später erneute Einladung. | offen | — |
| K14 | Täglichen Habit und einen Rhythmus ab Abschluss teilen. Eine Person erledigt heute. | offen | — |
| K15 | Zwei verschiedene Messwerte offline eingeben, Geräteuhren verstellen, mehrfach und in umgekehrter Reihenfolge abgleichen. | offen | — |
| K16 | Historie ausschalten. Ein überfälliger offener Termin hat eine alte Notiz. | offen | — |
| K17 | Schlafdauer am Dienstag benötigt den nicht freigegebenen Montagabend. | offen | — |
| K18 | Ein gemischtes Projekt teilen. Danach legen beide neue Inhalte an. | offen | — |
| K19 | Alte Daten direkt lesbar, über das Projekt erst ab heute bearbeitbar. Einen Weg entziehen. | offen | — |
| K20 | Anna erstellt ein Tracking im Projekt und tritt aus. Max archiviert und stellt das Projekt später wieder her. | offen | — |
| K21 | Kopieren und Übertragen jeweils mit und ohne Verlauf durchspielen. | offen | — |
| K22 | Beim Übertragen fehlen Quellenrechte oder ein Gerät ändert vor Bestätigung das Original. | offen | — |
| K23 | Nach Kontakt und Projekt filtern, bei kleinem Bildschirm und großer Schrift abhaken. | offen | — |
| K24 | Anna erledigt und Max korrigiert. Beide haben eigene Erinnerungen eingerichtet. | offen | — |
| K25 | Nach widerrufener Einladung Backup importieren und direkten Datenzugriff mit dem dritten Konto prüfen. | offen | — |
| K26 | Ein Konto mit eigenen Projekten und fremden Beiträgen löschen. | offen | — |
| K27 | 1.000 Inhalte und 180 Tage Beispielverlauf laden. Zehnmal die Ansicht wechseln und einen Haken setzen. | offen | — |
| K28 | Abgleich pausieren, Netzwerk verlieren, Sitzung erneuern und nach längerer Pause fortsetzen. | offen | — |

## UI-Prüffälle UI01–UI12

Der vollständige UI-Vertrag steht in Abschnitt 9 des UI-Handoffs. Die Browser-Demo ist kein Nachweis der nativen Umsetzung.

| ID | Erwartetes Verhalten | Status | Nachweis/offener Rest |
|---|---|---|---|
| UI01 | Alle Inhaltstypen funktionieren im gemeinsamen Tagesfeed. Projekt- und Personenfilter sind kombinierbar und erzeugen keine Duplikate. | offen | — |
| UI02 | Einzelfreigabe und Projektfreigabe zeigen ihren Umfang vor Bestätigung. Abbrechen verändert nichts. | offen | — |
| UI03 | Ausstehend, angenommen, abgelehnt und zurückgezogen sind unterscheidbar. Ausstehende Einladungen gewähren keinen Inhaltszugriff. | offen | — |
| UI04 | Historie bleibt pro Person erhalten. Verborgene Werte erscheinen weder direkt noch in abgeleiteten Anzeigen. | offen | — |
| UI05 | Fehlende Rechte verhindern Erfassung, Korrektur und Verwaltung mit nachvollziehbarer Rückmeldung. Wiedererteilte Rechte wirken konsistent. | offen | — |
| UI06 | Alle vier Kombinationen aus Kopieren oder Übertragen und mit oder ohne Verlauf bewahren Eigentum und Daten wie beschrieben. | offen | — |
| UI07 | Gemeinsame Erfassung, Ja/Nein, Werteingabe und Rücknahme beziehen sich auf dasselbe Vorkommen und halten den Akteur fest. | offen | — |
| UI08 | Austritt und Entfernen erhalten Projektinhalte. Fortbestehende andere Freigaben werden erklärt. | offen | — |
| UI09 | Offline-Erfassung, ausstehender Abgleich und Ablehnung nach Zugriffsentzug sind erkennbar. | offen | — |
| UI10 | Hell und Dunkel funktionieren mit langen Namen und fehlenden Profilbildern. Status ist zusätzlich zur Farbe bezeichnet. | offen | — |
| UI11 | Bei 320 und 390 Pixel Breite sowie großer Schrift bleiben Inhalte und Dialogaktionen ohne Überlagerung erreichbar. | offen | — |
| UI12 | Touch, Tastatur, sichtbarer Fokus, Dialogfokus, Escape und Fokus-Rückgabe funktionieren. Symbolaktionen sind verständlich beschriftet. | offen | — |

## Entscheidungen und Wiederaufnahme

Nur neue, umsetzungsrelevante Entscheidungen knapp ergänzen. Bestätigte Produktoptionen nicht neu verhandeln. Bei Kontextwechsel hier den tatsächlichen Stand, letzten relevanten Test und nächsten konkreten Schritt festhalten.

| Zeitpunkt/Etappe | Entscheidung oder Blockade | Begründung und betroffene Pfade | Nächster Schritt |
|---|---|---|---|
| — | — | — | — |

## Abschlussnachweise

- Lokale Implementierung des gesamten Umfangs: offen.
- Analyse / vollständiger Flutter-Testlauf / Android-Build: offen.
- Backend-, Rules- und Storage-Prüfungen im Emulator: offen.
- Native UI-Screenshots und Geräteprüfungen: offen.
- K27: 1.000 Inhalte, 180 Tage Verlauf, gemessene Zeiten/Aufrufe/Volumen: offen.
- Reproduzierbare lokale Start- und Testbefehle: offen.
- Für späteren Livebetrieb erforderliche Konsolen-, Tarif-, Regionen-, Berechtigungs- und Geräteprüfung: ausstehend; kein Deployment in diesem Auftrag.
- Verbleibende Risiken/Abweichungen: nur mit konkret betroffenem Kriterium und Ursache eintragen.
