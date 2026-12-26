# Momentum Preview mit Firebase Spark

Stand 25.12.2026 auf `codex/firebase-spark`. [Prüfstand und offene Abnahme](10_tasks_habits/firebase_sharing/IMPLEMENTATION_STATUS.md).
Die Preview verwendet E-Mail und Passwort, zwei Firestore-Listener pro Sitzung
(Kontosignal und eigene Freigaben) und [REST mit Firebase-ID-Token](https://firebase.google.com/docs/firestore/use-rest-api).
Das lokale Journal bleibt in Drift. Beim Start ohne Konto stehen lokale Daten zur Verfügung.
Die Demo läuft getrennt. Für die Preview werden weder Functions noch Storage bereitgestellt.

## Echte Einrichtung und lokale Signatur

Für das am 25.12.2026 freigegebene Projekt sind Registrierung und Bereitstellung erfolgt. Die Schritte 1–3 dienen der Nachvollziehbarkeit und müssen für den Build nicht wiederholt werden. Die Preview-Konfiguration liegt lokal in `%LOCALAPPDATA%\Momentum\Preview\google-services.json`. Sie enthält die Android-App-ID `1:973952170043:android:816260b52ec40cceff441e`. Das Buildskript prüft Projekt, Paket und App-ID.

1. In `momentum-dev-79fbc` erneut Spark, E-Mail/Passwort, Android-Apps, aktive Rules und Indizes der Datenbank `(default)` in `europe-west3` prüfen. Bei Abweichungen zum Prüfstand stoppen und die Änderungen abgleichen. Die bisherige Rules-Version zur Wiederherstellung festhalten.
2. Zusätzlich `com.example.momentum.preview` als Android-App „Momentum Preview“ registrieren und ihre `google-services.json` außerhalb des Repositories ablegen. Die normale App behält ihre eigene Registrierung.
3. Nur nach Freigabe der Regeln und des Indexes im Projektstamm `firebase deploy --config firebase.spark.json --only "firestore:rules,firestore:indexes" --project momentum-dev-79fbc` ausführen. Keine Löschung fremder Indizes bestätigen. Der Regelsatz ersetzt die bisherige Komplettsperre. Nur die ausdrücklich genannten Spark-Pfade erhalten Rechte. Den Status READY des Indexes für `sparkEvents` abwarten. Bei einem Zugriffsfehler zuerst Daten und Regeln prüfen, bei ungewolltem Zugriff den vorherigen Regelsatz wiederherstellen.
4. Vorhandene Preview sichern und auf beiden Handys den höchsten installierten versionCode ermitteln, z. B. mit `adb -s <Gerät> shell dumpsys package com.example.momentum.preview`. In PowerShell aus dem Projektstamm `./tool/preview/build-spark.ps1` ausführen. Liegt der höchste Code bereits bei 100038 oder höher, `-InstalledVersionCode <höchster Code>` ergänzen. Das Passwort des vorhandenen Preview-Schlüssels nur lokal verdeckt eingeben. Der Build prüft die APK-Signatur und erzeugt `build/Momentum-Preview-Spark-<Code>.apk`. Die Option `-PrepareOnly` dient der technischen Prüfung und erzeugt ein nicht installierbares Zwischenprodukt mit der Endung `.unsigned.apk`. Vor Update Zertifikat mit bisheriger Preview vergleichen. Bei Abweichungen abbrechen und die Installation erhalten.
5. Dieselbe APK auf beiden Geräten als Update bzw. Neuinstallation installieren. Kein automatischer Upload. Emulatoren und PC ausschalten. In zwei Netzen zuerst ein Konto auf beiden Geräten prüfen, dann mit getrennten bestätigten Konten die [Abnahme](10_tasks_habits/firebase_sharing/CODEX_PROMPT.md) durchspielen. Vorhandene lokale Daten nur mit Vorschau, Sicherung und Zustimmung übernehmen. Version, Geräte, Ergebnisse und [Firestore-Verbrauch](https://firebase.google.com/docs/firestore/quotas) protokollieren.

## Lokale Spark-Prüfung

Für den Android-Emulator `firebase emulators:start --only auth,firestore --project demo-momentum --config firebase.spark.json` starten. Mit JDK 17, `MOMENTUM_ISOLATED_ANDROID_BUILD=1` und `flutter build apk --debug --no-pub --dart-define=MOMENTUM_FIREBASE_EMULATORS=true` entsteht die getrennte Test-App `com.example.momentum.sharingtest`. Diese nutzt 10.0.2.2 und die Ports 9099 und 8080.

Die drei Prüfskripte erwarten einen separaten Firestore-Emulator auf 127.0.0.1:8188 mit Projekt `demo-momentum` und `firestore.rules`. Dazu in einer lokalen Kopie der Spark-Konfiguration im Projektstamm den Firestore-Port auf 8188 setzen und nur Firestore mit dieser Kopie starten. Die Skripte verwenden lokale Testidentitäten. Die Lastmessung schreibt einige Tausend synthetische Dokumente.

```powershell
dart scripts/spark_smoke.dart
flutter test --no-pub scripts/spark_drift_test.dart
dart scripts/spark_measure.dart
```

---

# Historischer Testaufbau vor dem Spark-Umbau

Die folgenden Angaben gelten ausschließlich für den früheren Functions-Stand. Sie sind keine Anleitung für die aktuelle Preview.

## Entwicklungsumgebung

Die Android-Registrierung in `lib/firebase_options.dart` und
`android/app/google-services.json` gehört zum bestehenden Projekt
`momentum-dev-79fbc`. Die Konto- und Freigabeentwicklung verwendet eine
benannte Firebase-App im isolierten Projekt `demo-momentum`. Der Client
bindet alle vier Emulatoren vor dem ersten Cloud-Zugriff ein. SQLite und
die lokale Oberfläche starten unabhängig davon.

Der lokale Android-Build sendet Functions-Aufrufe über das Callable-Protokoll
mit der Firebase-Auth-Sitzung an Port 5001. Das Android-SDK lehnt beim
Aufbereiten des Aufrufkontexts den Platzhalterschlüssel des Demo-Projekts ab.
Der lokale Transport folgt weder HTTP-Weiterleitungen noch System-Proxys.
[Firebase-Dokumentation zum Callable-Protokoll](https://firebase.google.com/docs/functions/callable-reference)

Der Backend-Code prüft das lokale Demo-Projekt vor der Verarbeitung.
Direkte Firestore-Zugriffe auf Fachdaten und direkte Storage-Zugriffe
sind durch die Regeln gesperrt. Bestätigte Konten dürfen ihr eigenes
Änderungssignal lesen. Die serverseitigen Funktionen prüfen den Zugriff
auf Inhalte und Profilbilder. Den tatsächlichen Abnahmestand dokumentiert
[`IMPLEMENTATION_STATUS.md`](10_tasks_habits/firebase_sharing/IMPLEMENTATION_STATUS.md).

- Firebase CLI 15.36.0 und Node 24 für Functions.
- JDK 25 für die Firebase-Emulatoren. JDK 17 für Gradle 8.10.2 und den Android-Build.
- Android mindestens API 23. `firebase_core`, `firebase_auth` und
  `cloud_firestore` behalten die vorhandenen Versionsbindungen.

## Firebase Suite starten

PowerShell in der Repository-Wurzel.

```powershell
npm ci --prefix functions --ignore-scripts --no-audit --no-fund
$env:JAVA_HOME = 'C:\Program Files\Microsoft\jdk-25.0.5.103-hotspot'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:FIREBASE_CLI_DISABLE_UPDATE_CHECK = '1'
$env:XDG_CONFIG_HOME = Join-Path $PWD '.firebase-cli-config'
firebase emulators:start --project demo-momentum --only auth,firestore,functions,storage
```

Der Windows-Host bindet die Emulatoren an `127.0.0.1`. Auth nutzt Port 9099,
Firestore 8080, Functions 5001, Storage 9199 und die Emulator-Oberfläche 4000.
Das Android-AVD erreicht den Host standardmäßig über `10.0.2.2`. Für andere
Entwicklungsumgebungen lässt sich die Adresse per
`--dart-define=MOMENTUM_FIREBASE_HOST=<Host>` setzen. Die Auth-Emulatorausgabe
enthält die Links zur E-Mail-Bestätigung und Passwort-Zurücksetzung. Ohne
ausdrücklichen Export ist der Emulatorbestand flüchtig.

## App und Backend prüfen

Für Android im Build-Fenster auf JDK 17 wechseln. Die Variable für das
isolierte APK aktiviert die Paketkennung `com.example.momentum.sharingtest`.
Das Paket kann neben der installierten App `com.example.momentum` auf dem
AVD liegen.

```powershell
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-17'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:MOMENTUM_ISOLATED_ANDROID_BUILD = '1'
flutter build apk --debug --dart-define=MOMENTUM_FIREBASE_EMULATORS=true
flutter analyze --no-pub
flutter test --no-pub -j 1
```

Bei gestoppter Firebase Suite lässt sich die Backend-Prüfung mit JDK 25
ausführen. Der Befehl startet und beendet die lokalen Dienste selbst.

```powershell
firebase emulators:exec --project demo-momentum --only auth,firestore,functions,storage 'node scripts/firebase_emulator_smoke.mjs'
```

Ein zusätzliches `--measure` am Node-Befehl aktiviert die Messung mit
synthetischen Inhalten. Die gemessenen HTTP-Zeiten und JSON-Datenmengen
beschreiben den lokalen Emulatorbetrieb.

Persönliche Erinnerungen werden auf Android pro Kontobereich und Vorkommen
auf dem Gerät gespeichert. Sie verwenden lokale, ungenaue Alarme. Auf dem
Sperrbildschirm erscheint eine allgemeine Benachrichtigung ohne Titel oder
Messwerte. [Android-Dokumentation zu geplanten Alarmen](https://developer.android.com/develop/background-work/services/alarms)
