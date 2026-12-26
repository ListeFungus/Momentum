# Gemeinsames Design – Vorschlag zur Abstimmung

## Wie ändere ich später etwas?

Ein Auftrag wie „Mach die Eingabefelder beider Apps runder und lass den
Workout-Akzent lila“ reicht in jedem Chat mit dem aktuellen Repository.
Ein eigener Design-Chat kann die Arbeit bündeln. Er besitzt keinen besonderen
Zugriff. Verbindlich sind der Code und die dokumentierten Entscheidungen.

Heute legt [MomentumTheme](../../lib/core/theme/momentum_theme.dart)
für Eingabefelder in Hell und Dunkel einen Radius von 12 fest.
Nach einer Auslagerung könnte ein gemeinsamer Radius im Package z. B. auf 16
gesetzt werden. Beide Apps beziehen ihr Theme per lokaler Pfadabhängigkeit
aus `packages/shared_design`. Alle Felder, die dieses Theme nutzen, übernehmen
den Wert beim Neuaufbau. Lokale Überschreibungen bleiben bestehen. Separate
Worktrees sehen den Stand nach Übernahme des Commits. Bereits installierte
Apps brauchen ein Update. Eine Änderung wird nicht über Firebase verteilt.

## Was wird gemeinsam?

| Ort | Verantwortung |
|---|---|
| Später `packages/shared_design` | Theme für Hell/Dunkel, Roboto, Farben, Abstände, Eingabefelder, Buttons, bei Bedarf neutrale Komponenten |
| Momentum | Navigation, gespeicherte Theme-Auswahl, Aufgaben- und Habit-Karten mit Fachlogik |
| Tracking-App | Eigener Start, Systemhelligkeit und lila Akzent |
| Workout-Package | Layout und Verhalten der Trainingsansichten, Farben und Typografie über `Theme.of(context)` |

## Schrittweise Umstellung nach Freigabe

1. `MomentumTheme` und `MomentumSpacing` aus der bestehenden Datei zunächst
   optisch unverändert verschieben. Am alten Importpfad einen Dart-Export
   stehen lassen. Die bisherigen Screens können ihre Imports behalten.
2. Beide Apps an das lokale Package anbinden. Bestehende Momentum-Farben als
   Standard erhalten. Den Workout-Akzent über eine Theme-Variante anbieten,
   bei Einbettung per lokalem `Theme` nur um den Workout-Bereich.
3. Jeweils nur tatsächlich gemeinsam genutzte Bausteine herauslösen.
   Explizite Farb- oder Größenangaben einzeln prüfen. Helles und dunkles
   Design, schmale Displays und große Schrift in beiden Apps testen.

Bis dahin bleibt die zentrale Momentum-Datei unverändert. Die Einzel-App
verwendet ihr [lokales Material-Theme](../../apps/tracking_app/DESIGN.md).
Die Widget-Tests belegen, dass die
Einbettung Farbe und Schriftgröße vorgibt und die App dem Systemmodus folgt.
