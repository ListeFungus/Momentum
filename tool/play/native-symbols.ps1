# Windows Play builds. Engine symbols come from the exact Flutter SDK revision.
# https://github.com/flutter/flutter/blob/master/docs/engine/Crashes.md
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-MomentumNdkBin {
  $sdk = (Select-String '^sdk\.dir=(.+)$' 'android/local.properties').Matches[0].Groups[1].Value
  $ndk = (Select-String '^\s*ndkVersion\s*=\s*"([\d.]+)"' 'android/app/build.gradle.kts').Matches[0].Groups[1].Value
  return Join-Path $sdk.Replace('\\', '\').Replace('\:', ':') "ndk/$ndk/toolchains/llvm/prebuilt/windows-x86_64/bin"
}

function Initialize-PlaySymbols {
  $bin = Get-MomentumNdkBin
  $flutterBin = Split-Path (Get-Command flutter.bat).Source
  $engine = (Get-Content -LiteralPath "$flutterBin/cache/flutter.version.json" -Raw | ConvertFrom-Json).engineRevision
  if ($engine -cnotmatch '^[a-f0-9]{40}$') { throw 'Unbekannte Flutter-Engine-Version.' }
  $cache = (New-Item -ItemType Directory -Force -Path "build/play/flutter-symbols/$engine").FullName
  $architectures = [ordered]@{'arm64-v8a' = 'arm64'; 'armeabi-v7a' = 'arm'; 'x86_64' = 'x64'}
  $ProgressPreference = 'SilentlyContinue'
  foreach ($abi in $architectures.Keys) {
    $platform = 'android-' + $architectures[$abi] + '-release'
    $dest = (New-Item -ItemType Directory -Force -Path "$cache/$abi").FullName
    $table = Join-Path $dest 'libflutter.so.sym'
    if (Test-Path -LiteralPath $table -PathType Leaf) { continue }

    $zip = Join-Path $cache "$platform/symbols.zip"
    if (!(Test-Path -LiteralPath $zip -PathType Leaf)) {
      Write-Host "Lade offizielle Flutter-Symbole fuer $abi ($engine)."
      New-Item -ItemType Directory -Force -Path "$cache/$platform" | Out-Null
      $url = "https://storage.googleapis.com/flutter_infra_release/flutter/$engine/$platform/symbols.zip"
      Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile "$zip.part" -MaximumRedirection 0 -TimeoutSec 300
      Move-Item -LiteralPath "$zip.part" -Destination $zip
    }
    $source = Join-Path $dest ([guid]::NewGuid().ToString() + '.so')
    try {
      $archive = [IO.Compression.ZipFile]::OpenRead($zip)
      try {
        $entry = $archive.GetEntry('libflutter.so')
        if (!$entry -or $entry.Length -gt 1GB) { throw "Unerwartetes Flutter-Symbolarchiv: $zip" }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $source)
      } finally { $archive.Dispose() }
      & "$bin/llvm-objcopy.exe" --strip-debug $source "$table.part"
      if ($LASTEXITCODE -ne 0) { throw "Keine Engine-Symbole fuer $abi." }
      Move-Item -LiteralPath "$table.part" -Destination $table
    } finally {
      if (Test-Path -LiteralPath $source) { Remove-Item -LiteralPath $source }
    }
  }
  return $cache
}

function Read-PlayElf($entry, [string]$bin) {
  if (!$entry) { throw 'Ein erwarteter Bibliotheks- oder Symboleintrag fehlt im Play-Bundle.' }
  $file = Join-Path (Resolve-Path 'build/play').Path ([guid]::NewGuid().ToString() + '.elf')
  try {
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $file)
    $report = & "$bin/llvm-readelf.exe" --wide --section-headers --hex-dump=.note.gnu.build-id $file
    if ($LASTEXITCODE -ne 0) { throw "Ungueltige ELF-Datei: $($entry.FullName)" }
    # Compare the complete GNU note, excluding the file offsets and ASCII column.
    $note = ($report | Where-Object { $_ -match '^0x[0-9a-f]+ ' } | ForEach-Object {
      ($_.Substring($_.IndexOf(' ') + 1, 35) -replace ' ', '')
    }) -join ''
    if ($note -notmatch '^04000000[0-9a-f]{8}03000000474e5500[0-9a-f]{32,}$') {
      throw "Fehlende native Build-ID: $($entry.FullName)"
    }
    $symbols = 0
    if (($report -join ' ') -match '\.symtab\s+SYMTAB\s+\w+\s+\w+\s+(\w+)\s+(\w+)') {
      $symbols = [Convert]::ToInt64($Matches[1],16) / [Convert]::ToInt32($Matches[2],16)
    }
    return @{ Id = $note.Substring(32); Symbols = $symbols; Debug = [bool]($report -match '\.debug_info\s') }
  } finally {
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
  }
}

function Assert-PlaySymbols([string]$bundle) {
  $bin = Get-MomentumNdkBin
  $zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $bundle).Path)
  try {
    foreach ($abi in 'arm64-v8a','armeabi-v7a','x86_64') {
      foreach ($name in 'libapp.so','libflutter.so') {
        $library = Read-PlayElf ($zip.GetEntry("base/lib/$abi/$name")) $bin
        $metadata = Read-PlayElf ($zip.GetEntry("BUNDLE-METADATA/com.android.tools.build.debugsymbols/$abi/$name.sym")) $bin
        if ($library.Id -cne $metadata.Id -or $metadata.Symbols -le 1) {
          throw "Fehlende oder unpassende Symbole fuer $abi/$name."
        }
        if ($library.Debug -or $library.Symbols) { throw "Debugdaten im installierten Code: $abi/$name" }
        Write-Host "[OK] $abi/$name - $($metadata.Symbols) Symbole, Build-ID $($library.Id)"
      }
    }
  } finally { $zip.Dispose() }
}
