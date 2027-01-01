<#
.SYNOPSIS
  Install ReShade (with full add-on support), Lilium's HDR analysis shaders, and RenoDX DevKit into a game folder.

.DESCRIPTION
  Automates the per-game setup for RenoDX:
  1. Resolves the game executable and architecture (x64/x86).
  2. Downloads (if missing or -UpdateReShade is specified) the official ReShade Add-on setup executable into `bin/`.
  3. Installs or updates ReShade via the official headless CLI (never overwriting a non-ReShade loader DLL).
  4. Downloads and extracts Lilium's HDR shaders (`EndlesslyFlowering/ReShade_HDR_shaders`) into `reshade-shaders/` and configures `ReShadePreset.ini` (with `Shift+Del` hotkey for HDR/SDR analysis).
  5. Ensures `ReShade.ini` contains shader/texture search paths and `[renodx-dev]` (`ToolsPath`, `LivePath`).
  6. Links (or copies with -CopyAddon) `renodx-devkit.addon64`/`.addon32` (and optionally the game addon with -LinkGameAddon).

.PARAMETER Path
  Game folder or full path to the game executable. Optional when -Mod can resolve the install path from `metadata.json`.

.PARAMETER Mod
  Optional mod folder name under `src/games/<Mod>`. Sets default `LivePath` to `src/games/<Mod>` and reads `metadata.json` defaults.

.PARAMETER Exe
  Optional executable name or path override when -Path is a directory containing multiple executables.

.PARAMETER Api
  ReShade setup API flag. Defaults to `dxgi` (or inferred from -LoaderName / metadata).

.PARAMETER LoaderName
  Target loader DLL filename in the game folder. Defaults to `dxgi.dll`.

.PARAMETER Config
  CMake build configuration for RenoDX addons (`Release`, `Debug`, `RelWithDebInfo`). Defaults to `Release`.

.PARAMETER Build
  Always invoke `cmake --build` for the selected addon targets before linking.

.PARAMETER ReShadeVersion
  Pin a specific ReShade version (e.g. `6.9.1`). Otherwise uses the newest cached `bin/ReShade_Setup_*_Addon.exe` or fetches the latest from reshade.me.

.PARAMETER UpdateReShade
  Check reshade.me for a newer full-add-on installer even if one is already cached in `bin/`.

.PARAMETER UpdateShaders
  Re-download and overwrite Lilium's HDR shaders even if `lilium__hdr_and_sdr_analysis.fx` is already installed.

.PARAMETER LivePath
  Override `[renodx-dev] LivePath`. Defaults to `src/games/<Mod>` when -Mod points to an existing folder, otherwise `<GameDir>\renodx-dev\live`.

.PARAMETER LinkGameAddon
  Also link (or copy with -CopyAddon) `renodx-<Mod>.addon64`/`.addon32` when -Mod is provided.

.PARAMETER CopyAddon
  Copy addon files instead of creating symbolic links.

.PARAMETER SkipDevKit
  Skip installing/linking `renodx-devkit` and omit `[renodx-dev]` from `ReShade.ini`.

.EXAMPLE
  .\scripts\setup-reshade.ps1 "D:\SteamLibrary\steamapps\common\Dead Space (2023)"

.EXAMPLE
  .\scripts\setup-reshade.ps1 "D:\SteamLibrary\steamapps\common\Dead Space (2023)" -Mod deadspace -Config Release -LinkGameAddon

.EXAMPLE
  .\scripts\setup-reshade.ps1 "D:\SteamLibrary\steamapps\common\Dead Space (2023)" -SkipDevKit
#>

[CmdletBinding()]
param(
  [Parameter(Position = 0)]
  [string]$Path,

  [string]$Mod,

  [string]$Exe,

  [ValidateSet('dxgi', 'd3d9', 'd3d10', 'd3d11', 'd3d12', 'ddraw', 'opengl', 'vulkan')]
  [string]$Api,

  [string]$LoaderName = 'dxgi.dll',

  [ValidateSet('Release', 'Debug', 'RelWithDebInfo')]
  [string]$Config = 'Release',

  [switch]$Build,

  [string]$ReShadeVersion,

  [switch]$UpdateReShade,

  [switch]$UpdateShaders,

  [string]$LivePath,

  [switch]$LinkGameAddon,

  [switch]$CopyAddon,

  [switch]$SkipDevKit
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Info([string]$Message) { Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Warn([string]$Message) { Write-Host "[WARN] $Message" -ForegroundColor Yellow }
function Write-Err([string]$Message) { Write-Host "[ERROR] $Message" -ForegroundColor Red }

$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$binDir = Join-Path $repoRoot 'bin'
$sevenZipPath = Join-Path $repoRoot 'external\reshade\tools\7za.exe'

function ConvertTo-VersionSafe([string]$Raw) {
  if ([string]::IsNullOrWhiteSpace($Raw)) { return $null }
  $match = [regex]::Match($Raw, '\d+\.\d+\.\d+(?:\.\d+)?')
  if (-not $match.Success) { return $null }
  return [version]$match.Value
}

function Test-IsReShadeFile([string]$FilePath) {
  if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) { return $false }
  $vi = (Get-Item -LiteralPath $FilePath).VersionInfo
  return ($vi.ProductName -match 'ReShade') -or ($vi.FileDescription -match 'ReShade') -or ($vi.OriginalFilename -match 'ReShade')
}

function Get-ExeArchitecture([string]$ExePath) {
  $stream = [System.IO.File]::OpenRead($ExePath)
  try {
    $reader = New-Object System.IO.BinaryReader($stream)
    if ($reader.ReadUInt16() -ne 0x5A4D) {
      throw "Not a valid PE executable (missing MZ header): $ExePath"
    }
    $stream.Seek(0x3C, [System.IO.SeekOrigin]::Begin) | Out-Null
    $peOffset = $reader.ReadInt32()
    $stream.Seek($peOffset, [System.IO.SeekOrigin]::Begin) | Out-Null
    if ($reader.ReadUInt32() -ne 0x00004550) {
      throw "Not a valid PE executable (missing PE signature): $ExePath"
    }
    $machine = $reader.ReadUInt16()
    switch ($machine) {
      0x8664 { return 'x64' }
      0x014C { return 'x86' }
      default { throw ("Unsupported PE machine type 0x{0:X4} for {1}" -f $machine, $ExePath) }
    }
  } finally {
    $stream.Dispose()
  }
}

function Resolve-SteamInstallPath([string]$AppId) {
  if ([string]::IsNullOrWhiteSpace($AppId)) { return $null }
  $steamRoots = @(
    (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name 'SteamPath' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty SteamPath -ErrorAction SilentlyContinue),
    'C:\Program Files (x86)\Steam',
    'C:\Program Files\Steam'
  ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique

  foreach ($steamRoot in $steamRoots) {
    $libraryFolders = New-Object System.Collections.Generic.List[string]
    $libraryFolders.Add([System.IO.Path]::GetFullPath($steamRoot))

    $vdfPath = Join-Path $steamRoot 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdfPath) {
      $vdfText = Get-Content -LiteralPath $vdfPath -Raw
      foreach ($m in [regex]::Matches($vdfText, '"path"\s+"([^"]+)"')) {
        $libPath = $m.Groups[1].Value -replace '\\\\', '\'
        if (Test-Path -LiteralPath $libPath) {
          $full = [System.IO.Path]::GetFullPath($libPath)
          if (-not $libraryFolders.Contains($full)) {
            $libraryFolders.Add($full)
          }
        }
      }
    }

    foreach ($lib in $libraryFolders) {
      $manifest = Join-Path $lib "steamapps\appmanifest_$AppId.acf"
      if (Test-Path -LiteralPath $manifest) {
        $acf = Get-Content -LiteralPath $manifest -Raw
        $installDirMatch = [regex]::Match($acf, '"installdir"\s+"([^"]+)"')
        if ($installDirMatch.Success) {
          $candidate = Join-Path $lib ("steamapps\common\" + $installDirMatch.Groups[1].Value)
          if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
      }
    }
  }
  return $null
}

function Find-GameExecutable([string]$Directory, [string]$PreferredExe) {
  if (-not [string]::IsNullOrWhiteSpace($PreferredExe)) {
    if ([System.IO.Path]::IsPathRooted($PreferredExe) -and (Test-Path -LiteralPath $PreferredExe -PathType Leaf)) {
      return (Get-Item -LiteralPath $PreferredExe).FullName
    }
    $direct = Join-Path $Directory $PreferredExe
    if (Test-Path -LiteralPath $direct -PathType Leaf) {
      return (Get-Item -LiteralPath $direct).FullName
    }
    $matches = @(Get-ChildItem -LiteralPath $Directory -Recurse -Filter ([System.IO.Path]::GetFileName($PreferredExe)) -File -ErrorAction SilentlyContinue)
    if ($matches.Count -eq 1) { return $matches[0].FullName }
    if ($matches.Count -gt 1) {
      throw "Multiple executables matched '$PreferredExe' under $Directory. Pass the exact .exe path or -Exe."
    }
    throw "Could not find executable '$PreferredExe' under $Directory."
  }

  $exes = @(Get-ChildItem -LiteralPath $Directory -Filter '*.exe' -File -ErrorAction SilentlyContinue)
  if ($exes.Count -eq 0) {
    throw "No .exe found directly in '$Directory'. Pass the executable path or binary subfolder."
  }
  if ($exes.Count -eq 1) {
    return $exes[0].FullName
  }

  $ignorePattern = '^(unins|crash|unitycrashhandler|vc_redist|dxsetup|ueprereq|dotnet|setup|installer|cleanup|touchup|easysetup|activationui)'
  $candidates = @($exes | Where-Object { $_.BaseName.ToLowerInvariant() -notmatch $ignorePattern })
  if ($candidates.Count -eq 0) { $candidates = $exes }
  $selected = $candidates | Sort-Object -Property Length -Descending | Select-Object -First 1
  Write-Warn "Multiple executables found in '$Directory'. Selected '$($selected.Name)' (use -Exe to override)."
  return $selected.FullName
}

function Resolve-ApiFromLoader([string]$Name) {
  switch ($Name.ToLowerInvariant()) {
    'dxgi.dll'     { return 'dxgi' }
    'd3d9.dll'     { return 'd3d9' }
    'd3d10.dll'    { return 'd3d10' }
    'd3d11.dll'    { return 'd3d11' }
    'd3d12.dll'    { return 'd3d12' }
    'ddraw.dll'    { return 'ddraw' }
    'opengl32.dll' { return 'opengl' }
    default        { return 'dxgi' }
  }
}

function Resolve-ReShadeInstaller([string]$RequestedVersion, [bool]$ForceUpdate) {
  New-Item -ItemType Directory -Force -Path $binDir | Out-Null

  $cached = @(Get-ChildItem -LiteralPath $binDir -Filter 'ReShade_Setup_*_Addon.exe' -File -ErrorAction SilentlyContinue |
    ForEach-Object {
      $m = [regex]::Match($_.Name, '^ReShade_Setup_(.+)_Addon\.exe$')
      if ($m.Success) {
        [PSCustomObject]@{
          File    = $_
          Version = ConvertTo-VersionSafe $m.Groups[1].Value
          RawVer  = $m.Groups[1].Value
        }
      }
    } | Where-Object { $null -ne $_.Version } | Sort-Object -Property Version -Descending)

  if (-not [string]::IsNullOrWhiteSpace($RequestedVersion)) {
    $targetFile = Join-Path $binDir "ReShade_Setup_${RequestedVersion}_Addon.exe"
    if (Test-Path -LiteralPath $targetFile -PathType Leaf) {
      return (Get-Item -LiteralPath $targetFile).FullName
    }
    $url = "https://reshade.me/downloads/ReShade_Setup_${RequestedVersion}_Addon.exe"
    Write-Info "Downloading ReShade $RequestedVersion (full add-on support) from $url ..."
    Invoke-WebRequest -Uri $url -OutFile $targetFile -UseBasicParsing
    return $targetFile
  }

  $latestName = $null
  if ($ForceUpdate -or $cached.Count -eq 0) {
    Write-Info 'Checking reshade.me for latest ReShade Add-on setup...'
    $html = (Invoke-WebRequest -Uri 'https://reshade.me/' -UseBasicParsing -TimeoutSec 20).Content
    $match = [regex]::Match($html, 'ReShade_Setup_(\d+\.\d+\.\d+)_Addon\.exe')
    if (-not $match.Success) {
      if ($cached.Count -gt 0) {
        Write-Warn "Could not detect latest ReShade version on reshade.me; reusing cached $($cached[0].File.Name)."
        return $cached[0].File.FullName
      }
      throw 'Could not find ReShade_Setup_*_Addon.exe download link on reshade.me.'
    }
    $latestName = $match.Value
    $targetFile = Join-Path $binDir $latestName
    if (-not (Test-Path -LiteralPath $targetFile -PathType Leaf)) {
      $url = "https://reshade.me/downloads/$latestName"
      Write-Info "Downloading $latestName ..."
      Invoke-WebRequest -Uri $url -OutFile $targetFile -UseBasicParsing
    }
    return $targetFile
  }

  return $cached[0].File.FullName
}

function Set-IniValue([string]$IniPath, [string]$Section, [string]$Key, [string]$Value) {
  $newline = "`r`n"
  if (Test-Path -LiteralPath $IniPath -PathType Leaf) {
    $raw = [System.IO.File]::ReadAllText($IniPath)
    if ($raw -notmatch "`r`n" -and $raw -match "`n") { $newline = "`n" }
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in ($raw -split "\r?\n")) {
      $lines.Add($line)
    }
    while ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -eq '') {
      $lines.RemoveAt($lines.Count - 1)
    }
  } else {
    $lines = New-Object System.Collections.Generic.List[string]
  }

  $sectionHeader = "[$Section]"
  $sectionStart = -1
  $sectionEnd = $lines.Count

  for ($i = 0; $i -lt $lines.Count; $i++) {
    $trimmed = $lines[$i].Trim()
    if ($trimmed -match '^\[.+\]$') {
      if ($sectionStart -ge 0) {
        $sectionEnd = $i
        break
      }
      if ($trimmed -ieq $sectionHeader) {
        $sectionStart = $i
      }
    }
  }

  $entry = "$Key=$Value"
  if ($sectionStart -ge 0) {
    $keyPattern = '^' + [regex]::Escape($Key) + '\s*='
    for ($i = $sectionStart + 1; $i -lt $sectionEnd; $i++) {
      if ($lines[$i].Trim() -match $keyPattern) {
        if ($lines[$i] -ceq $entry) { return }
        $lines[$i] = $entry
        [System.IO.File]::WriteAllText($IniPath, ($lines -join $newline) + $newline)
        return
      }
    }
    $insertAt = $sectionEnd
    while ($insertAt -gt ($sectionStart + 1) -and $lines[$insertAt - 1].Trim() -eq '') {
      $insertAt--
    }
    $lines.Insert($insertAt, $entry)
  } else {
    if ($lines.Count -gt 0) { $lines.Add('') }
    $lines.Add($sectionHeader)
    $lines.Add($entry)
  }

  [System.IO.File]::WriteAllText($IniPath, ($lines -join $newline) + $newline)
}

function Add-IniSearchPath([string]$IniPath, [string]$Section, [string]$Key, [string]$SearchPath) {
  $current = ''
  if (Test-Path -LiteralPath $IniPath -PathType Leaf) {
    $raw = [System.IO.File]::ReadAllText($IniPath)
    $sectionPattern = '(?ms)^\[' + [regex]::Escape($Section) + '\]\s*\r?\n(.*?)(?=^\[|\z)'
    $sm = [regex]::Match($raw, $sectionPattern)
    if ($sm.Success) {
      $km = [regex]::Match($sm.Groups[1].Value, '(?m)^' + [regex]::Escape($Key) + '\s*=\s*(.*)$')
      if ($km.Success) { $current = $km.Groups[1].Value.Trim() }
    }
  }

  $parts = @($current -split ',' | ForEach-Object {
    $trimmed = $_.Trim()
    while ($trimmed -match '\\\*\*\\\*\*$') {
      $trimmed = $trimmed -replace '\\\*\*\\\*\*$', '\**'
    }
    $trimmed
  } | Where-Object { $_ -ne '' } | Select-Object -Unique)
  if ($parts -notcontains $SearchPath) {
    $parts += $SearchPath
  }
  Set-IniValue -IniPath $IniPath -Section $Section -Key $Key -Value ($parts -join ',')
}

function Install-LiliumShaders([string]$GameDir, [bool]$ForceUpdate) {
  $shadersRoot = Join-Path $GameDir 'reshade-shaders'
  $marker = Join-Path $shadersRoot 'Shaders\lilium__hdr_and_sdr_analysis.fx'
  if (-not $ForceUpdate -and (Test-Path -LiteralPath $marker -PathType Leaf)) {
    Write-Info 'Lilium HDR shaders already present (use -UpdateShaders to refresh).'
    return
  }

  if (-not (Test-Path -LiteralPath $sevenZipPath -PathType Leaf)) {
    throw "Required archive extractor not found: $sevenZipPath"
  }

  Write-Info 'Fetching latest Lilium HDR shaders release metadata from GitHub...'
  $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/EndlesslyFlowering/ReShade_HDR_shaders/releases/latest' -UseBasicParsing -TimeoutSec 20
  $asset = $release.assets | Where-Object { $_.name -like '*.7z' } | Select-Object -First 1
  if (-not $asset) {
    throw "No .7z release asset found in EndlesslyFlowering/ReShade_HDR_shaders release '$($release.tag_name)'."
  }

  $cacheDir = Join-Path $binDir 'cache\lilium-hdr-shaders'
  New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null
  $archivePath = Join-Path $cacheDir $asset.name

  if ($ForceUpdate -or -not (Test-Path -LiteralPath $archivePath -PathType Leaf)) {
    Write-Info "Downloading Lilium HDR shaders ($($release.tag_name)): $($asset.name) ..."
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $archivePath -UseBasicParsing
  } else {
    Write-Info "Using cached Lilium HDR shaders archive: $archivePath"
  }

  New-Item -ItemType Directory -Force -Path $shadersRoot | Out-Null
  & $sevenZipPath x $archivePath "-o$shadersRoot" -y | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "Failed to extract $archivePath (7za exit code $LASTEXITCODE)."
  }
  if (-not (Test-Path -LiteralPath $marker -PathType Leaf)) {
    throw "Extraction finished, but expected shader was not found: $marker"
  }
  Write-Info "Installed Lilium HDR shaders ($($release.tag_name)) into $shadersRoot"
}

function Configure-LiliumPreset([string]$GameDir) {
  $presetPath = Join-Path $GameDir 'ReShadePreset.ini'
  $defaultPreset = @'
Keylilium__hdr_and_sdr_analysis@lilium__hdr_and_sdr_analysis.fx=46,0,1,0
Techniques=

[lilium__hdr_and_sdr_analysis.fx]
ABOVE_NITS_AS_BLACK=10000.000000
ACTIVE_AREA_CROP_BOTTOM=0.000000
ACTIVE_AREA_CROP_LEFT=0.000000
ACTIVE_AREA_CROP_RIGHT=0.000000
ACTIVE_AREA_CROP_TOP=0.000000
ACTIVE_AREA_ENABLE=0
BELOW_NITS_AS_BLACK=10000.000000
CIE_DIAGRAM_BRIGHTNESS=80.000000
CIE_DIAGRAM_CROSSHAIR_SHOW=1
CIE_DIAGRAM_GAMUT_OUTLINE_BT2020_SHOW=1
CIE_DIAGRAM_GAMUT_OUTLINE_BT709_SHOW=1
CIE_DIAGRAM_GAMUT_OUTLINE_DCIP3_SHOW=1
CIE_DIAGRAM_GAMUT_OUTLINE_POINTERS_SHOW=0
CIE_DIAGRAM_SHOW=1
CIE_DIAGRAM_SIZE=70.312500
CIE_DIAGRAM_TYPE=0
DRAW_ABOVE_NITS_AS_BLACK=0
DRAW_BELOW_NITS_AS_BLACK=0
GAMUTS_SHOW=1
GAMUT_FROM_CURSOR_SHOW=1
GAMUT_MAP_SHOW=0
HEATMAP_BRIGHTNESS=80.000000
HEATMAP_CUTOFF_POINT=0
HEATMAP_SHOW=0
HIGHLIGHT_NIT_RANGE=0
HIGHLIGHT_NIT_RANGE_BRIGHTNESS=80.000000
HIGHLIGHT_NIT_RANGE_END_POINT=0.000000
HIGHLIGHT_NIT_RANGE_START_POINT=0.000000
NIT_VALUES_FROM_CURSOR_SHOW=1
NIT_VALUES_SHOW=1
SHOW_RGB_OR_CLL=0
TEXT_BG_OPACITY=75.000000
TEXT_BRIGHTNESS=140.000000
TEXT_POSITION=0
TEXT_SIZE=100.000000
VALUES_UPDATE_RATE=500.000000
WAVEFORM_BRIGHTNESS=200.000000
WAVEFORM_CUTOFF_POINT=0
WAVEFORM_LUMINANCE_MODE_USE_HEATMAP_COLOURS=0
WAVEFORM_MAX_NITS_LINE_SHOW=1
WAVEFORM_MIN_NITS_LINE_SHOW=1
WAVEFORM_MODE=0
WAVEFORM_OPACITY=75.000000
WAVEFORM_PER_COLUMN_MAX_MIN_BRIGHTNESS_PERCENTAGE=50.000000
WAVEFORM_PER_COLUMN_MAX_MIN_SHOW=1
WAVEFORM_SCALE_BRIGHTNESS=80.000000
WAVEFORM_SHOW=1
WAVEFORM_SIZE=70.000000,50.000000
WAVEFORM_TEXT_SIZE_ADJUST=100.000000
'@

  $isMissingOrEmpty = (-not (Test-Path -LiteralPath $presetPath -PathType Leaf)) -or ((Get-Item -LiteralPath $presetPath).Length -eq 0)
  if ($isMissingOrEmpty) {
    [System.IO.File]::WriteAllText($presetPath, ($defaultPreset -replace "\r?\n", "`r`n") + "`r`n")
    Write-Info "Wrote default Lilium HDR analysis preset (Shift+Del) to $presetPath"
    return
  }

  $raw = [System.IO.File]::ReadAllText($presetPath)
  $keyName = 'Keylilium__hdr_and_sdr_analysis@lilium__hdr_and_sdr_analysis.fx'
  $changed = $false
  if ($raw -notmatch ('(?m)^' + [regex]::Escape($keyName) + '\s*=')) {
    $raw = "$keyName=46,0,1,0`r`n" + $raw
    $changed = $true
  }
  if ($raw -notmatch '(?m)^\[lilium__hdr_and_sdr_analysis\.fx\]\s*$') {
    $sectionMatch = [regex]::Match($defaultPreset, '(?ms)^\[lilium__hdr_and_sdr_analysis\.fx\].*$')
    if ($sectionMatch.Success) {
      $raw = $raw.TrimEnd("`r", "`n") + "`r`n`r`n" + ($sectionMatch.Value -replace "\r?\n", "`r`n") + "`r`n"
      $changed = $true
    }
  }
  if ($changed) {
    [System.IO.File]::WriteAllText($presetPath, $raw)
    Write-Info "Updated $presetPath with Lilium HDR analysis hotkey (Shift+Del) / defaults."
  } else {
    Write-Info "Lilium HDR analysis preset already configured in $presetPath."
  }
}

function Ensure-BuiltAddon([string]$TargetName, [string]$Arch, [string]$BuildConfig, [bool]$ForceBuild) {
  $buildFolder = if ($Arch -eq 'x86') { 'build32' } else { 'build' }
  $ext = if ($Arch -eq 'x86') { 'addon32' } else { 'addon64' }
  $artifact = Join-Path $repoRoot "$buildFolder\$BuildConfig\renodx-$TargetName.$ext"

  if ($ForceBuild -or -not (Test-Path -LiteralPath $artifact -PathType Leaf)) {
    if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) {
      throw "CMake is required to build '$TargetName' ($artifact is missing)."
    }
    $buildPreset = "clang-$Arch-$($BuildConfig.ToLowerInvariant())"
    Write-Info "Building target '$TargetName' with preset '$buildPreset'..."
    & cmake --build --preset $buildPreset --target $TargetName
    if ($LASTEXITCODE -ne 0) {
      throw "Failed to build target '$TargetName' with preset '$buildPreset'."
    }
  }

  if (-not (Test-Path -LiteralPath $artifact -PathType Leaf)) {
    throw "Expected addon artifact not found after build: $artifact"
  }
  return $artifact
}

function Install-Addon([string]$SourceFile, [string]$DestDir, [bool]$CopyInsteadOfLink) {
  $destPath = Join-Path $DestDir ([System.IO.Path]::GetFileName($SourceFile))

  if ($CopyInsteadOfLink) {
    if (Test-Path -LiteralPath $destPath) {
      $existing = Get-Item -LiteralPath $destPath -Force
      if ($existing.LinkType) { Remove-Item -LiteralPath $destPath -Force }
    }
    Copy-Item -LiteralPath $SourceFile -Destination $destPath -Force
    Write-Info "Copied $(Split-Path -Leaf $SourceFile) -> $destPath"
    return
  }

  if (Test-Path -LiteralPath $destPath) {
    $existing = Get-Item -LiteralPath $destPath -Force
    if ($existing.LinkType -eq 'SymbolicLink') {
      $currentTarget = @($existing.Target)[0]
      if ($currentTarget -and [System.IO.Path]::GetFullPath($currentTarget) -ieq [System.IO.Path]::GetFullPath($SourceFile)) {
        Write-Info "Symlink already points to target: $destPath -> $SourceFile"
        return
      }
      Remove-Item -LiteralPath $destPath -Force
    } else {
      throw "Existing non-symlink file blocks addon link: $destPath (remove it manually or pass -CopyAddon)."
    }
  }

  try {
    $link = New-Item -ItemType SymbolicLink -Path $destPath -Target $SourceFile -ErrorAction Stop
    $verifiedTarget = @($link.Target)[0]
    if (-not $verifiedTarget -or [System.IO.Path]::GetFullPath($verifiedTarget) -ine [System.IO.Path]::GetFullPath($SourceFile)) {
      throw "Created symlink target mismatch: expected '$SourceFile', got '$verifiedTarget'."
    }
    Write-Info "Linked $destPath -> $SourceFile"
  } catch {
    throw "Failed to create symlink '$destPath' -> '$SourceFile': $($_.Exception.Message). Enable Developer Mode / run elevated, or explicitly pass -CopyAddon."
  }
}

# --- Main flow ---

$modDir = $null
$metadata = $null
if (-not [string]::IsNullOrWhiteSpace($Mod)) {
  $candidateModDir = Join-Path $repoRoot "src\games\$Mod"
  if (Test-Path -LiteralPath $candidateModDir -PathType Container) {
    $modDir = $candidateModDir
    $metadataPath = Join-Path $modDir 'metadata.json'
    if (Test-Path -LiteralPath $metadataPath -PathType Leaf) {
      $metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
      if ($metadata.PSObject.Properties['deploy'] -and $metadata.deploy) {
        $deploy = $metadata.deploy
        if (-not $PSBoundParameters.ContainsKey('LoaderName') -and $deploy.PSObject.Properties['reshade_preferred_name'] -and $deploy.reshade_preferred_name) {
          $LoaderName = [string]$deploy.reshade_preferred_name
        }
        if (-not $Exe -and $deploy.PSObject.Properties['game_exe'] -and $deploy.game_exe) {
          $Exe = [string]$deploy.game_exe
        }
      }
    }
  } else {
    Write-Warn "Mod folder not found: $candidateModDir"
  }
}

if ([string]::IsNullOrWhiteSpace($Path) -and $metadata -and $metadata.PSObject.Properties['deploy'] -and $metadata.deploy) {
  $deploy = $metadata.deploy
  if ($deploy.PSObject.Properties['detection'] -and $deploy.detection -and $deploy.detection.PSObject.Properties['default_install_paths'] -and $deploy.detection.default_install_paths) {
    foreach ($p in $deploy.detection.default_install_paths) {
      if ($p -and (Test-Path -LiteralPath $p)) {
        $Path = [string]$p
        break
      }
    }
  }
  if ([string]::IsNullOrWhiteSpace($Path) -and $deploy.PSObject.Properties['steam_appid'] -and $deploy.steam_appid) {
    $Path = Resolve-SteamInstallPath ([string]$deploy.steam_appid)
  }
}

if ([string]::IsNullOrWhiteSpace($Path)) {
  throw 'Game path not provided (and could not be inferred from -Mod metadata). Pass -Path <game-folder-or-exe>.'
}

if (-not (Test-Path -LiteralPath $Path)) {
  throw "Path does not exist: $Path"
}

$resolvedInput = (Get-Item -LiteralPath $Path).FullName
if (Test-Path -LiteralPath $resolvedInput -PathType Leaf) {
  if ([System.IO.Path]::GetExtension($resolvedInput) -ine '.exe') {
    throw "Expected a game directory or .exe file: $resolvedInput"
  }
  $gameExe = $resolvedInput
  $gameDir = Split-Path -Parent $gameExe
} else {
  $gameDir = $resolvedInput
  $gameExe = Find-GameExecutable -Directory $gameDir -PreferredExe $Exe
}

$arch = Get-ExeArchitecture $gameExe
if (-not $Api) {
  $Api = Resolve-ApiFromLoader $LoaderName
}

Write-Info "Game exe:    $gameExe ($arch)"
Write-Info "Game folder: $gameDir"
Write-Info "Loader/API:  $LoaderName (--api $Api)"

# 1. Install/update ReShade
$installerPath = Resolve-ReShadeInstaller -RequestedVersion $ReShadeVersion -ForceUpdate ([bool]$UpdateReShade)
$installerVersion = ConvertTo-VersionSafe (Get-Item -LiteralPath $installerPath).VersionInfo.ProductVersion
$loaderPath = Join-Path $gameDir $LoaderName
$setupArgs = $null

if (Test-Path -LiteralPath $loaderPath) {
  $loaderItem = Get-Item -LiteralPath $loaderPath -Force
  if ($loaderItem.LinkType) {
    if (Test-IsReShadeFile $loaderPath) {
      Write-Warn "Removing legacy ReShade symlink '$loaderPath' to replace with official installation."
      Remove-Item -LiteralPath $loaderPath -Force
      $setupArgs = "`"$gameExe`" --headless --api $Api"
    } else {
      throw "Conflicting non-ReShade symlink already exists at '$loaderPath'. Resolve it manually."
    }
  } elseif (-not (Test-IsReShadeFile $loaderPath)) {
    throw "Conflicting non-ReShade loader DLL already exists at '$loaderPath'. Leaving it untouched."
  } else {
    $installedVersion = ConvertTo-VersionSafe $loaderItem.VersionInfo.ProductVersion
    $exactVersionRequested = -not [string]::IsNullOrWhiteSpace($ReShadeVersion)
    if ($installerVersion -and $installedVersion -and (($exactVersionRequested -and $installedVersion -eq $installerVersion) -or (-not $exactVersionRequested -and $installedVersion -ge $installerVersion))) {
      Write-Info "ReShade $installedVersion is already installed at $loaderPath."
    } elseif ($exactVersionRequested -and $installedVersion -and $installedVersion -gt $installerVersion) {
      Write-Info "Switching ReShade ($installedVersion -> $installerVersion) at $loaderPath..."
      $setupArgs = "`"$gameExe`" --headless --api $Api --state update"
    } else {
      Write-Info "Updating ReShade ($installedVersion -> $installerVersion) at $loaderPath..."
      $setupArgs = "`"$gameExe`" --headless --api $Api --state update"
    }
  }
} else {
  Write-Info "Installing ReShade ($installerVersion) via $installerPath..."
  $setupArgs = "`"$gameExe`" --headless --api $Api"
}

if ($setupArgs) {
  $proc = Start-Process -FilePath $installerPath -ArgumentList $setupArgs -Wait -PassThru -NoNewWindow
  if ($proc.ExitCode -ne 0) {
    throw "ReShade setup failed with exit code $($proc.ExitCode)."
  }
  if (-not (Test-IsReShadeFile $loaderPath)) {
    throw "ReShade setup exited cleanly, but '$loaderPath' was not found or is not ReShade."
  }
  Write-Info "ReShade installed: $loaderPath ($((Get-Item -LiteralPath $loaderPath).VersionInfo.FileVersion))"
}

# 2. Ensure ReShade.ini exists and configure search paths + [renodx-dev]
$iniPath = Join-Path $gameDir 'ReShade.ini'
if (-not (Test-Path -LiteralPath $iniPath -PathType Leaf)) {
  $globalIni = Join-Path $env:ProgramData 'ReShade\ReShade.ini'
  if (Test-Path -LiteralPath $globalIni -PathType Leaf) {
    Copy-Item -LiteralPath $globalIni -Destination $iniPath -Force
  }
}

Add-IniSearchPath -IniPath $iniPath -Section 'GENERAL' -Key 'EffectSearchPaths' -SearchPath '.\reshade-shaders\Shaders\**'
Add-IniSearchPath -IniPath $iniPath -Section 'GENERAL' -Key 'TextureSearchPaths' -SearchPath '.\reshade-shaders\Textures\**'

if (-not $SkipDevKit) {
  if ([string]::IsNullOrWhiteSpace($LivePath)) {
    if ($modDir) {
      $LivePath = $modDir
    } else {
      $LivePath = Join-Path $gameDir 'renodx-dev\live'
    }
  }

  Set-IniValue -IniPath $iniPath -Section 'renodx-dev' -Key 'ToolsPath' -Value $binDir
  Set-IniValue -IniPath $iniPath -Section 'renodx-dev' -Key 'LivePath' -Value $LivePath
  Write-Info "Configured $iniPath (search paths, ToolsPath=$binDir, LivePath=$LivePath)"
} else {
  Write-Info "Configured $iniPath (search paths only; -SkipDevKit omitted [renodx-dev])"
}

# 3. Always install Lilium's HDR analysis shaders and preset (Shift+Del)
Install-LiliumShaders -GameDir $gameDir -ForceUpdate ([bool]$UpdateShaders)
Set-IniValue -IniPath $iniPath -Section 'GENERAL' -Key 'PresetPath' -Value '.\ReShadePreset.ini'
Configure-LiliumPreset -GameDir $gameDir

# 4. Build (if needed) and link/copy DevKit addon
if (-not $SkipDevKit) {
  $devkitArtifact = Ensure-BuiltAddon -TargetName 'devkit' -Arch $arch -BuildConfig $Config -ForceBuild ([bool]$Build)
  Install-Addon -SourceFile $devkitArtifact -DestDir $gameDir -CopyInsteadOfLink ([bool]$CopyAddon)
}

# 5. Optionally build and link/copy the game addon
if ($LinkGameAddon) {
  if ([string]::IsNullOrWhiteSpace($Mod)) {
    throw '-LinkGameAddon requires -Mod <mod-folder-name>.'
  }
  $gameArtifact = Ensure-BuiltAddon -TargetName $Mod -Arch $arch -BuildConfig $Config -ForceBuild ([bool]$Build)
  Install-Addon -SourceFile $gameArtifact -DestDir $gameDir -CopyInsteadOfLink ([bool]$CopyAddon)
}

Write-Info 'Done.'
