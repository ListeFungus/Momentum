# Firebase-Grundintegration (Android)

## Stand und Grenze

Die Android-App ist im Firebase-Projekt `momentum-dev-79fbc` (Spark)
registriert. Firestore wurde laut Projektvorgabe als Standard Edition in
`europe-west3` angelegt; Authentication verwendet E-Mail/Passwort. Die
FlutterFire-Konfiguration liegt in `lib/firebase_options.dart` und
`android/app/google-services.json`. Beim App-Start wird Firebase unabhängig von
der Oberfläche initialisiert; ein Initialisierungsfehler verhindert den lokalen
Start nicht. Aufgaben, Habits, Projekte und Sicherungen bleiben in der
vorhandenen lokalen SQLite-Datenbank. Es gibt derzeit keine Anmeldung, keine
Firestore-Zugriffe, keine Cloud Functions und keinen Upload von App-Daten.

`firestore.rules` verweigert alle Dokumentzugriffe, auch für angemeldete
Konten. Die lokale Regeldatei wird ohne Deployment **nicht** auf das echte
Projekt übertragen. Vor einer späteren Freigabe müssen Cloud-Datenmodell,
Eigentümerschaft, Erstabgleich, Konflikte und Löschungen gemäß
`docs/10_tasks_habits/phase_19_sync_preparation/sync_preparation_plan.md`
ausgearbeitet und die Regeln für jeden Pfad getestet werden.

## Werkzeuge und JDKs

- FlutterFire CLI: 1.5.0; Firebase CLI: 15.36.0.
- Die Firebase CLI benötigt für die Emulatoren Java 21 oder neuer. Hier wird
  JDK 25 verwendet.
- Gradle 8.10.2 mit dem vorhandenen Android-Setup baut unter JDK 25 nicht
  (`25.0.5.1` beim Konfigurieren). Für Android-Builds JDK 17 verwenden.
- Die zusammengehörigen Versionen `firebase_core 4.15.2`, `firebase_auth
  6.7.1` und `cloud_firestore 6.10.0` verlangen Android API 23. Die
  App-Mindestversion wurde deshalb von 21 auf 23 angehoben; Geräte mit
  Android API 21–22 können diesen Build nicht installieren. Die
  Auth-Buildskripte und Android-Bibliotheken erfordern zudem Kotlin Gradle
  2.3.0.
- Der Functions-Emulator verwendet Node.js 24. Das Verzeichnis `functions/`
  enthält nur ein leeres Modul als Emulator-Platzhalter; es werden keine
  Funktionen bereitgestellt.

## Emulatoren starten (PowerShell, Repository-Wurzel)

```powershell
npm ci --prefix functions --ignore-scripts --no-audit --no-fund
$env:JAVA_HOME = 'C:\Program Files\Microsoft\jdk-25.0.5.103-hotspot'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:FIREBASE_CLI_DISABLE_UPDATE_CHECK = '1'
$env:XDG_CONFIG_HOME = Join-Path $PWD '.firebase-cli-config'
firebase emulators:start --project demo-momentum --only auth,firestore,functions
```

Die Emulatoren laufen auf `127.0.0.1`: Authentication 9099, Firestore 8080,
Functions 5001 und Emulator UI 4000. `.firebaserc` setzt `demo-momentum` als
Standard. Die explizite Projektangabe in den Befehlen ist eine zweite
Sicherung: `demo-*` ist ein isoliertes, rein lokales Projekt und hat keinen
Zugriff auf echte Cloud-Daten. Emulator-Daten werden ohne Export nicht dauerhaft
gespeichert. Die Android-App ist derzeit nicht an die Emulatoren angebunden,
weil sie noch keine Cloud-Datenpfade besitzt.

## Sicherheits-Smoke-Test

Bei gestoppten Emulatoren im selben PowerShell-Fenster:

```powershell
firebase emulators:exec --project demo-momentum --only auth,firestore,functions 'node scripts/firebase_emulator_smoke.mjs'
```

Der Test erstellt nur im Auth-Emulator ein Testkonto, prüft die Ablehnung von
Firestore-Lese- und Schreibzugriffen mit dessen Token und bestätigt, dass alle
drei Emulatoren laufen. `emulators:exec` beendet sie anschließend automatisch.

## Android prüfen

```powershell
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-17'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
flutter analyze
flutter test -j 1
flutter build apk --debug
```

Die App braucht für ihre lokalen Funktionen weder einen Firebase-Emulator noch
Internet oder ein Benutzerkonto. Ein manueller Offline-Start des neuen APKs
bleibt als Geräteabnahme offen: Auf dem erreichbaren Emulator war Momentum
bereits installiert; dessen vorhandene App-Daten wurden nicht überschrieben.
