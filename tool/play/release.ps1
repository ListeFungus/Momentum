param(
  [ValidateSet('Status', 'InitializeKey', 'Bundle', 'Publish')]
  [string]$Action = 'Status',
  [string]$ExpectedPackage,
  [switch]$GeneratePassword
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
. "$PSScriptRoot/native-symbols.ps1"
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$homeDir = Join-Path $env:LOCALAPPDATA 'Momentum/Play'
$key = Join-Path $homeDir 'upload.p12'
$password = Join-Path $homeDir 'password.xml'
$firebase = Join-Path $homeDir 'google-services.json'
$publisher = Join-Path $homeDir 'publisher.json'
$target = Get-Content -Raw -LiteralPath "$PSScriptRoot/target.json" | ConvertFrom-Json
$package = $target.packageName
$aliasName = 'momentum-upload'
$java = if (Test-Path 'C:/Program Files/Java/jdk-17/bin/jarsigner.exe') {
  'C:/Program Files/Java/jdk-17'
} else { $env:JAVA_HOME }

function Assert-Success([string]$step) {
  if ($LASTEXITCODE -ne 0) { throw "$step fehlgeschlagen (Code $LASTEXITCODE)." }
}

function Test-Firebase {
  if (!$package -or !(Test-Path -LiteralPath $firebase)) { return $false }
  try {
    $json = Get-Content -Raw -LiteralPath $firebase | ConvertFrom-Json
    $matchesId = @($json.client | Where-Object { $_.client_info.android_client_info.package_name -ceq $package })
    return $json.project_info.project_id -ceq 'momentum-dev-79fbc' -and $matchesId.Count -eq 1 -and
      $matchesId[0].client_info.mobilesdk_app_id -ceq $target.firebaseAppId -and
      [bool]$matchesId[0].api_key[0].current_key
  } catch { return $false }
}

function Test-Setup {
  $steps = [ordered]@{
    'Android-Kennung in tool/play/target.json' = ($package -cmatch '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$' -and $package -notlike 'com.example.*')
    'Firebase fuer diese Kennung im Momentum-Projekt' = (Test-Firebase)
    'Upload-Schluessel und lokales Passwort' = ((Test-Path -LiteralPath $key) -and (Test-Path -LiteralPath $password))
    'Java mit jarsigner' = (Test-Path "$java/bin/jarsigner.exe")
    'Flutter' = [bool](Get-Command flutter.bat -ErrorAction SilentlyContinue)
  }
  $online = [ordered]@{
    'Node.js ab Version 22' = [bool]((Get-Command node.exe -ErrorAction SilentlyContinue) -and [int](node.exe -p "process.versions.node.split('.')[0]") -ge 22)
    'Google-Login-Bibliothek' = (Test-Path "$PSScriptRoot/node_modules/google-auth-library/package.json")
    'Lokales Play-Profil publisher.json' = (Test-Path -LiteralPath $publisher)
  }
  if (Test-Path -LiteralPath $publisher) {
    try {
      $profileInfo = Get-Content -LiteralPath $publisher -Raw -Encoding UTF8 | ConvertFrom-Json
      if ($profileInfo.type -eq 'firebase_cli_impersonation') {
        $online['Momentum-Dienstkonto ohne privaten Play-Schluessel'] = ($profileInfo.serviceAccount -ceq 'momentum-play-internal@momentum-dev-79fbc.iam.gserviceaccount.com')
        $online['Firebase-CLI im Windows-Profil'] = (Test-Path -LiteralPath "$env:APPDATA/npm/node_modules/firebase-tools/lib/apiv2.js")
      } else {
        $online['Vorhandenes Dienstkonto-Profil'] = ($profileInfo.type -eq 'service_account' -and [bool]$profileInfo.client_email -and [bool]$profileInfo.private_key)
      }
    } catch { $online['Play-Profil lesbar'] = $false }
  }
  Write-Host "Lokale Einrichtung fuer Google Play / Interner Test"
  Write-Host "Ordner: $homeDir"
  foreach ($group in @($steps, $online)) {
    if ($group -eq $online) { Write-Host 'Zusaetzlich fuer Folge-Uploads:' }
    foreach ($item in $group.GetEnumerator()) {
      if ($item.Value) { Write-Host ('  [OK]     ' + $item.Key) }
      else { Write-Host ('  [offen]  ' + $item.Key) }
    }
  }
  Write-Host 'Anleitung: docs/play-intern.md. Zugang und Testversion werden vor jedem Upload bei Google Play geprueft.'
  if ($Action -eq 'Status') { Write-Host 'Rein lokale Pruefung. Kein Zugriff auf das Play-Konto.'; return }
  if ($steps.Values -contains $false -or ($Action -eq 'Publish' -and $online.Values -contains $false)) {
    throw 'Bitte zuerst die offenen Voraussetzungen erfuellen.'
  }
  if (($ExpectedPackage -and $ExpectedPackage -cne $package) -or ($Action -eq 'Publish' -and !$ExpectedPackage)) {
    throw 'Android-Kennung fehlt oder hat sich geaendert. Bitte Ziel erneut pruefen.'
  }
}

function Initialize-UploadKey {
  if ((Test-Path -LiteralPath $key) -or (Test-Path -LiteralPath $password)) {
    throw 'Es existiert bereits ein Schluessel oder Passwort. Nichts wird ersetzt.'
  }
  if (!$package -or ($ExpectedPackage -and $ExpectedPackage -cne $package) -or !(Test-Firebase)) {
    throw 'Bitte zuerst die dauerhafte Android-Kennung und die Firebase-Registrierung pruefen.'
  }
  if (!(Test-Path "$java/bin/keytool.exe")) { throw 'JDK 17 fehlt.' }
  if ($GeneratePassword) {
    $random = [Security.Cryptography.RandomNumberGenerator]::Create()
    $bytes = New-Object byte[] 32
    try {
      $random.GetBytes($bytes)
      $secret = ConvertTo-SecureString ([Convert]::ToBase64String($bytes)) -AsPlainText -Force
    } finally {
      [Array]::Clear($bytes, 0, $bytes.Length)
      $random.Dispose()
    }
  } else {
    $secret = Read-Host 'Neues Upload-Passwort aus dem Passwortmanager (mind. 16 Zeichen)' -AsSecureString
  }
  if ($secret.Length -lt 16) { throw 'Bitte mindestens 16 Zeichen verwenden.' }
  New-Item -ItemType Directory -Force -Path $homeDir | Out-Null
  try {
    $env:MOMENTUM_UPLOAD_PASS = [Net.NetworkCredential]::new('', $secret).Password
    $secret | Export-Clixml -LiteralPath $password -NoClobber
    & "$java/bin/keytool.exe" -genkeypair -alias $aliasName -keystore $key -storetype PKCS12 -storepass:env MOMENTUM_UPLOAD_PASS -keyalg RSA -keysize 3072 -validity 10000 -dname 'CN=Momentum Upload'
    Assert-Success 'Schluesselgenerierung'
    & "$java/bin/keytool.exe" -list -alias $aliasName -keystore $key -storetype PKCS12 -storepass:env MOMENTUM_UPLOAD_PASS | Out-Null
    Assert-Success 'Schluesselpruefung'
  } finally {
    $env:MOMENTUM_UPLOAD_PASS = $null
    $secret.Dispose()
  }
  Write-Host 'Upload-Schluessel erstellt. Eine transportable Sicherung ist in docs/play-intern.md beschrieben.'
}

function Get-SourceState {
  $paths = @('lib','assets','test','android/app/src/main','android/app/build.gradle.kts',
    'android/build.gradle.kts','android/settings.gradle.kts','pubspec.yaml','pubspec.lock',
      'tool/play/target.json','tool/play/play.mjs','tool/play/play-auth.mjs',
      'tool/play/native-symbols.ps1','tool/play/release.ps1',$firebase)
  if ($Action -eq 'Publish') { $paths += $publisher }
  foreach ($path in $paths) {
    if (!(Test-Path -LiteralPath $path)) { continue }
    Get-ChildItem -LiteralPath $path -File -Recurse | Sort-Object FullName |
      Get-FileHash -Algorithm SHA256 | ForEach-Object { $_.Path + ':' + $_.Hash }
  }
}

function Assert-BundleTarget([int]$version) {
  # Verify the generated bundle manifest, independent of Flutter's build arguments.
  $path = Join-Path $root 'build/app/intermediates/bundle_manifest/release/processApplicationManifestReleaseForBundle/AndroidManifest.xml'
  [xml]$document = Get-Content -LiteralPath $path -Raw -Encoding UTF8
  $manifest = $document.DocumentElement
  $android = 'http://schemas.android.com/apk/res/android'
  if ([int]$manifest.'uses-sdk'.GetAttribute('minSdkVersion', $android) -lt 24) {
    throw 'Der automatische Schutz von Google Play erfordert minSdkVersion 24 oder hoeher.'
  }
  if ($manifest.GetAttribute('package') -cne $package -or
      $manifest.GetAttribute('versionCode', $android) -cne [string]$version -or
      $manifest.application.GetAttribute('debuggable', $android) -eq 'true' -or
      [int]$manifest.'uses-sdk'.GetAttribute('targetSdkVersion', $android) -lt 36) {
    throw 'Android-Kennung, Version oder Release-Einstellungen im Bundle stimmen nicht.'
  }
  [xml]$services = Get-Content -LiteralPath "$root/build/app/generated/res/processReleaseGoogleServices/values/values.xml" -Raw -Encoding UTF8
  if ($services.SelectSingleNode('/resources/string[@name="google_app_id"]').InnerText -cne $target.firebaseAppId -or
      $services.SelectSingleNode('/resources/string[@name="project_id"]').InnerText -cne 'momentum-dev-79fbc') {
    throw 'Die Firebase-Registrierung des Builds stimmt nicht mit dem Play-Ziel ueberein.'
  }
}

function New-SignedBundle([int]$version, [string]$outputFile) {
  $sourceState = (Get-SourceState) -join '|'
  flutter.bat analyze --no-pub
  Assert-Success 'Flutter-Analyse'
  flutter.bat test --no-pub --reporter=expanded --concurrency=4 --timeout=120s --dart-define=CARD_CAPTURE=build/issue-checks/cards --dart-define=GOAL_CAPTURE=build/issue-checks/goals
  Assert-Success 'Flutter-Tests'
  $env:MOMENTUM_PLAY_ID = $package
  $env:MOMENTUM_PLAY_FIREBASE = $firebase
  $env:MOMENTUM_PLAY_SYMBOLS = Initialize-PlaySymbols
  # Let AGP extract the symbols before stripping libapp.so for the device.
  flutter.bat build appbundle --release --no-pub "--build-number=$version" --dart-define=MOMENTUM_PLAY=true --extra-gen-snapshot-options=--no-strip
  Assert-Success 'App Bundle'
  Assert-BundleTarget $version
  if ($sourceState -cne ((Get-SourceState) -join '|')) {
    throw 'Waehrend der Pruefung wurden Quelldateien geaendert. Bitte neu starten.'
  }
  $raw = Join-Path $root 'build/app/outputs/bundle/release/app-release.aab'
  Assert-PlaySymbols $raw
  Protect-Bundle $raw $outputFile
}

function Protect-Bundle([string]$raw, [string]$outputFile) {
  if (!(Test-Path -LiteralPath $raw)) { throw 'App Bundle nicht gefunden.' }
  if (Test-Path -LiteralPath $outputFile) { throw 'Diese lokale Version existiert bereits.' }
  $secret = Import-Clixml -LiteralPath $password
  try {
    $env:MOMENTUM_UPLOAD_PASS = [Net.NetworkCredential]::new('', $secret).Password
    $options = @('-keystore', $key, '-storetype', 'PKCS12', '-storepass:env', 'MOMENTUM_UPLOAD_PASS')
    & "$java/bin/jarsigner.exe" @options -signedjar $outputFile $raw $aliasName
    Assert-Success 'Signieren'
    & "$java/bin/jarsigner.exe" -verify -strict @options $outputFile $aliasName
    Assert-Success 'Signaturpruefung'
  } finally {
    $env:MOMENTUM_UPLOAD_PASS = $null
    $secret.Dispose()
  }
}

if ($Action -eq 'Status') { Test-Setup; return }
$mutex = [Threading.Mutex]::new($false, 'Local\MomentumInternalPlay')
$locked = $false
$prior = @{}
foreach ($name in 'Path','JAVA_HOME','MOMENTUM_PLAY_ID','MOMENTUM_PLAY_FIREBASE','MOMENTUM_PLAY_SYMBOLS','MOMENTUM_UPLOAD_PASS') {
  $prior[$name] = [Environment]::GetEnvironmentVariable($name)
}
Push-Location $root
try {
  $locked = $mutex.WaitOne(0)
  if (!$locked) { throw 'Eine Play-Aufgabe laeuft bereits.' }
  if ($Action -eq 'InitializeKey') { Initialize-UploadKey; return }
  Test-Setup
  $env:JAVA_HOME = $java
  $env:Path = "$java/bin;$env:Path"
  $state = Join-Path $homeDir "$package.last-code"
  $last = 8
  if (Test-Path -LiteralPath $state) { $last = [Math]::Max($last, [int](Get-Content -Raw -LiteralPath $state)) }
  if ($Action -eq 'Publish') {
    $info = node.exe "$PSScriptRoot/play.mjs" inspect $package
    Assert-Success 'Pruefung des internen Tests'
    $remote = $info | ConvertFrom-Json
    $last = [Math]::Max($last, [int]$remote.highest)
  }
  $versionLine = (Select-String '^version:\s*[^+]+\+(\d+)' pubspec.yaml).Matches[0]
  $version = [Math]::Max([int]$versionLine.Groups[1].Value, $last + 1)
  $dir = New-Item -ItemType Directory -Path 'build/play' -Force
  while (Test-Path -LiteralPath "$dir/Momentum-$version.aab") { $version++ }
  if ($version -gt 2100000000) { throw 'Versionsnummer zu gross.' }
  $outputFile = Join-Path $dir.FullName "Momentum-$version.aab"
  Write-Host "Baue $package, Version $version, aus dem lokalen Arbeitsordner."
  flutter.bat pub get --enforce-lockfile --offline
  Assert-Success 'Flutter-Pakete (bei Bedarf vorher flutter pub get ausfuehren)'
  New-SignedBundle $version $outputFile
  Set-Content -LiteralPath $state -Value $version -Encoding ascii
  Write-Host "Signiertes Bundle: $outputFile"
  if ($Action -eq 'Bundle') { Write-Host 'Kein Upload.'; return }
  $digest = (Get-FileHash -LiteralPath $outputFile -Algorithm SHA256).Hash.ToLowerInvariant()
  node.exe "$PSScriptRoot/play.mjs" publish $package $outputFile $version $remote.previous $digest
  Assert-Success 'Interner Release'
  Write-Host "Google Play hat Version $version fuer den internen Test angenommen."
} finally {
  foreach ($entry in $prior.GetEnumerator()) { [Environment]::SetEnvironmentVariable($entry.Key, $entry.Value) }
  Pop-Location
  if ($locked) { $mutex.ReleaseMutex() }
  $mutex.Dispose()
}
