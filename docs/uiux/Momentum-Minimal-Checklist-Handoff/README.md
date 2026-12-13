# Momentum – Minimal Checklist 2.0

**Stand:** 13.12.2026 · Master Skill, Paket E → C (Übergabe, Codex sparsam)  
**Projekt:** `ListeFungus/Momentum`, Flutter/Dart, Drift/SQLite.  
**Ziel:** Die in ChatGPT gewählte Variante B und ihre anschließend bestätigte Ausarbeitung in der echten App umsetzen. Keine neue Designfindung.  
**Status:** Zur lokalen Umsetzung vorbereitet; keine Flutter-Implementierung oder Produktabnahme in diesem Paket.

## Einstieg für Codex

1. [Spezifikation und Abnahmematrix](SPEZIFIKATION.md) lesen.
2. Die drei Originalbilder öffnen (nicht nur anhand der Dateinamen oder Beschreibung implementieren):
   - [IMG-001 – Dark Mode, kompakt](references/momentum-minimal-checklist.png)
   - [IMG-002 – Light Mode, kompakt](references/momentum-minimal-checklist-light.png)
   - [IMG-003 – Dark Mode, Details ausgeklappt](references/momentum-minimal-checklist-details.png)
3. [PROTO-001 – HTML-Original](prototypes/momentum-minimal-checklist.html) als Quelle für Maße, visuelle Tokens und Bedienung nutzen. Es ist **kein Produktionscode**.
4. [Codex-Auftrag](CODEX-PROMPT.md) ausführen. [Manifest](manifest.json) enthält Quellen, SHA-256 und Abnahmekriterien.

## Umfang und Grenzen

Gemeinsame Listen-/Zeilenkomponente für Habits, Aufgaben, Tracker. Übertragen auf die bestehenden operativen Listen, soweit sie dieselbe Komponente verwenden. Gruppen, Bündel, Dringlichkeit, Kalender, Projektzuordnung, Datumsauswahl und existierende Routen/Detailseiten dürfen keine Funktion verlieren. Keine allgemeine Neugestaltung der restlichen App, keine neue Fachlogik, kein Ersatz der nativen Flutter-App durch HTML, kein Push/PR/Merge/Deployment. Keine neuen Issues beauftragt.

## Quellenstatus

- DEC-001: Nutzer wünscht wesentlich kleinere Karten, weniger Überschriften, Projektfarbmarkierung, kompakte Ja/Nein-Aktion, Ausklappen, sieben Tage Historie (13.12.2026).
- DEC-002: Nutzer wählt ausdrücklich Variante B – Minimal Checklist (13.12.2026).
- DEC-003: Nutzer bestätigt die ausgearbeitete Minimal Checklist 2.0 und beauftragt deren Dokumentation plus kontingentsparenden Codex-Auftrag (13.12.2026). Damit ist die Gestaltungsrichtung einschließlich der im vorherigen Entwurf erläuterten Zustände freigegeben, nicht eine Pixelidentität aller App-Bereiche.
- IMG-001/002/003 und PROTO-001: unveränderte Originaldateien aus dem bestätigten Entwurf; PNG jeweils 780 × 1688 px, Referenzviewport laut vorangegangener Prüfung 390 × 844 CSS-px bei 2× Skalierung. IMG-003 zeigt eine gescrollte Detailansicht, nicht einen fehlenden Header. Alle vier Dateien lokal archiviert und gegen bereitgestellte Originale gehasht.
- DOC-001: Codebefund aus GitHub `main` bei der Planung; genaue Pfade siehe Spezifikation, keine Garantie über den lokalen Codex-Branch. Codex muss den tatsächlichen Stand prüfen.
- A, C, D und E waren diskutierte Alternativen, wurden nicht ausgewählt und sind kein Implementierungsauftrag.

## Prüfstatus und offene Punkte

Originale visuell geöffnet, HTML-Quelle gelesen, relative Paketpfade und SHA-256 geprüft, Abnahmekriterien gegen Quellen abgeglichen (eigene Empfänger-Selbstprüfung, kein unabhängiger Agent). Das externe Skill-Validierungsskript wurde nicht ausgeführt; lokale Struktur-/Hashprüfung ersetzt nicht die spätere Produktabnahme. Die frühere Browserdemo wurde im vorherigen Arbeitsschritt getestet; diese Übergabe wiederholt diese Tests nicht. Kein Flutter-Test in ChatGPT, kein echter Gerätevergleich. Die Referenzen sind Designentwürfe mit Beispieldaten, keine Screenshots der produktiven App.

Nicht blockierende technische Auslegung: bestehende Navigation/Branding und globales Theme integrieren; echte Schriften, Safe Areas, Textskalierung und Gerätebreite können optische Anpassungen erfordern. Referenzmaße sind Zielwerte, keine festen Höhen für lange Namen, Warnungen und komplexe Eingaben. Sonderfälle (historische no_entry, zukünftige Ansichten, Zielblock) sind in der Spezifikation als fachlogiktreue Ableitungen gekennzeichnet. Die HTML-Demo implementiert nicht alle App-Funktionen; sie darf niemals fachliche Wahrheit ersetzen. Freigabe zur Umsetzung, tatsächliche Abnahme nach Codex.
