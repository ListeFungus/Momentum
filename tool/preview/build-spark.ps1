# Run locally from the repository root. No deployment, patches or distribution.
[CmdletBinding()]
param(
  [string]$GoogleServices = "$env:LOCALAPPDATA/Momentum/Preview/google-services.json",
  [int]$InstalledVersionCode = 0,
  [switch]$PrepareOnly,
  [ValidatePattern('^[0-9A-Fa-f]{64}$')][string]$SignPreparedHash
)
$ErrorActionPreference = 'Stop'
if ($PrepareOnly -and $SignPreparedHash) { throw 'Nur eine der beiden Optionen wählen.' }
$root = (Resolve-Path "$PSScriptRoot/../..").Path
$source = (Resolve-Path -LiteralPath $GoogleServices).Path
$config = Get-Content -Raw -LiteralPath $source | ConvertFrom-Json
$preview = @($config.client | Where-Object { $_.client_info.android_client_info.package_name -eq 'com.example.momentum.preview' })
if ($config.project_info.project_id -ne 'momentum-dev-79fbc' -or $preview.Count -ne 1 -or
    $preview[0].client_info.mobilesdk_app_id -ne '1:973952170043:android:816260b52ec40cceff441e') {
  throw 'Erwartet wird die Android-Registrierung für com.example.momentum.preview in momentum-dev-79fbc.'
}
$target = Join-Path $root 'android/app/src/release/google-services.json'
if (Test-Path -LiteralPath $target) { throw 'Die Release-Konfiguration ist bereits belegt.' }
$signer = Get-ChildItem "$env:LOCALAPPDATA/Android/Sdk/build-tools/*/apksigner.bat" | Where-Object { $_.Directory.Name -match '^\d+\.\d+\.\d+$' } | Sort-Object {[version]$_.Directory.Name} -Descending | Select-Object -First 1
if (!$signer) { throw 'Android Build Tools fehlen.' }
$envNames = 'MOMENTUM_PREVIEW','MOMENTUM_SPARK','MOMENTUM_PREPARE_UNSIGNED','PREVIEW_KEYSTORE','PREVIEW_STORE_PASSWORD','MOMENTUM_ISOLATED_ANDROID_BUILD','JAVA_HOME','Path'
$old = @{}
foreach ($key in $envNames) { $old[$key] = [Environment]::GetEnvironmentVariable($key) }
Push-Location $root
$tmpKey = Join-Path ([System.IO.Path]::GetTempPath()) ("momentum-" + [guid]::NewGuid() + ".p12")
$copied = $false
try {
  $number = [Math]::Max((100000 + [int](git rev-list --first-parent --count HEAD)), ($InstalledVersionCode + 1))
  if ($LASTEXITCODE -ne 0) { throw 'Git-Version nicht bestimmbar.' }
  $out = "build/Momentum-Preview-Spark-$number.apk"
  $prepared = "build/Momentum-Preview-Spark-$number.unsigned.apk"
  if ($PrepareOnly) { $out = $prepared }
  if (Test-Path -LiteralPath $out) { throw 'Diese Version ist schon vorhanden. Bitte die installierte Versionsnummer angeben.' }
  if ($SignPreparedHash -and (Get-FileHash -LiteralPath $prepared).Hash -ne $SignPreparedHash) {
    throw 'Die vorbereitete APK stimmt nicht mit dem geprüften Stand überein.'
  }
  $env:MOMENTUM_PREVIEW = 'true'
  $env:MOMENTUM_SPARK = 'true'
  $env:MOMENTUM_ISOLATED_ANDROID_BUILD = '0'
  if (Test-Path 'C:\Program Files\Java\jdk-17') {
    $env:JAVA_HOME = 'C:\Program Files\Java\jdk-17'
    $env:Path = "$env:JAVA_HOME\bin;$env:Path"
  }
  if ($PrepareOnly) {
    $env:MOMENTUM_PREPARE_UNSIGNED = 'true'
    $env:PREVIEW_KEYSTORE = $null
    $env:PREVIEW_STORE_PASSWORD = $null
  } else {
    $env:MOMENTUM_PREPARE_UNSIGNED = 'false'
    $env:PREVIEW_KEYSTORE = $tmpKey
    if (!$env:PREVIEW_STORE_PASSWORD) {
      $secret = Read-Host 'Passwort des bestehenden Preview-Schlüssels' -AsSecureString
      $env:PREVIEW_STORE_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
    }
    if (!$env:PREVIEW_STORE_PASSWORD) { throw 'Signierpasswort fehlt.' }
    [System.IO.File]::WriteAllBytes($tmpKey,[Convert]::FromBase64String((Get-Content -Raw tool/preview/keystore.p12.b64)))
  }
  if ($SignPreparedHash) {
    $apk = "$tmpKey.apk"
    & $signer.FullName sign --ks $tmpKey --ks-type PKCS12 --ks-key-alias momentum-preview --ks-pass env:PREVIEW_STORE_PASSWORD --key-pass env:PREVIEW_STORE_PASSWORD --v4-signing-enabled false --out $apk $prepared
    if ($LASTEXITCODE -ne 0) { throw 'Signieren fehlgeschlagen. Bitte das Passwort des Preview-Schlüssels prüfen.' }
  } else {
    New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
    [System.IO.File]::Copy($source,$target,$false)
    $copied = $true
    flutter build apk --release --no-pub --dart-define=MOMENTUM_SPARK=true --build-number=$number
    if ($LASTEXITCODE -ne 0) { throw 'Preview-Build fehlgeschlagen.' }
    $apk = 'build/app/outputs/flutter-apk/app-release.apk'
  }
  if (!$PrepareOnly) {
    & $signer.FullName verify --print-certs $apk
    if ($LASTEXITCODE -ne 0) { throw 'Die APK-Signatur ist ungültig.' }
  }
  Copy-Item -LiteralPath $apk -Destination $out
  Get-FileHash -LiteralPath $out
} finally {
  foreach ($key in $envNames) { [Environment]::SetEnvironmentVariable($key,$old[$key]) }
  if ($copied) { Remove-Item -LiteralPath $target }
  if (Test-Path -LiteralPath $tmpKey) { Remove-Item -LiteralPath $tmpKey }
  if (Test-Path -LiteralPath "$tmpKey.apk") { Remove-Item -LiteralPath "$tmpKey.apk" }
  Pop-Location
}
