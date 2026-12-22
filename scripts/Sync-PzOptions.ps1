# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.1

<#
.SYNOPSIS
  Copy game options from the play profile into the dev game profiles. The play profile is only read.

.DESCRIPTION
  Syncs these files from -Source (default: the play profile, %USERPROFILE%\Zomboid) to each -CacheDir:
    options.ini          merged key by key: the source's value wins, except -KeepKey keys, which keep the
                         target's value when it has one. Keys only the target has are kept.
    Lua\keysB42.ini      key bindings (Build 42)
    Lua\keys.ini         key bindings (Build 41)
    Lua\emote.ini        emote wheel
  Optional, off by default:
    -IncludeLayout       Lua\layout.ini, Lua\entityLayout.ini: UI window positions. Off because they depend on
                         the window size, and dev clients often run in a smaller window.
    -IncludePresets      Lua\saved_outfits.txt, Lua\saved_builds.txt: character creation presets.
    -IncludeModOptions   Lua\ModOptions.ini, Lua\mods_options.ini: settings of mods.

  Before changing a file, the target's copy goes to <CacheDir>\settings-backup-<date-time>\.
  A target is skipped when it doesn't exist, when it is inside the source profile, or while a game started
  with -cachedir=<that profile> is running (the game writes options.ini when it exits).
  Server profiles aren't targets by default: a dedicated server doesn't use these options.
  Default targets are under the dev root (see PzPaths.ps1): -DevRoot, else $env:PZ_DEV_ROOT, else C:\Development.

.EXAMPLE
  .\Sync-PzOptions.ps1 -DryRun          # show what would change
  .\Sync-PzOptions.ps1                  # play profile -> PZ-Dev, PZ-Dev-NoSteam-A, -B (and -C if it exists)
  .\Sync-PzOptions.ps1 -CacheDir D:\Dev\PZ-Dev -IncludeLayout
  .\Sync-PzOptions.ps1 -KeepKey fullScreen, borderless, width, height, mpTextColor, fontSize
  .\Sync-PzOptions.ps1 -DevRoot D:\Dev -DryRun
#>
[CmdletBinding()]
param(
    # Profile to copy from. Only read, never written.
    [string]$Source = (Join-Path $env:USERPROFILE 'Zomboid'),

    # Dev game profiles to update, same values as the -cachedir launch option.
    # Default: PZ-Dev, PZ-Dev-NoSteam-A, and PZ-Dev-NoSteam-B (and PZ-Dev-NoSteam-C if it exists) under the dev root.
    [string[]]$CacheDir,

    # Folder holding the default dev profiles. Default: $env:PZ_DEV_ROOT, else C:\Development (PzPaths.ps1).
    # Ignored when -CacheDir is given.
    [string]$DevRoot,

    # options.ini keys that keep the target's value: display mode and window size by default, so a dev
    # client can stay windowed while the play profile is full screen. Also mpTextColor: the game never reads
    # it back on load (Core.loadOptions sets only the option, not Core.mpTextColor), so getMpTextColor()
    # picks a new random colour every run and saveOptions() writes it. Syncing it is noise.
    # Checked in build 26486631; drop it here if a later build fixes this.
    [string[]]$KeepKey = @('fullScreen', 'borderless', 'width', 'height', 'mpTextColor'),

    [switch]$IncludeLayout,
    [switch]$IncludePresets,
    [switch]$IncludeModOptions,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'PzPaths.ps1')

if (-not $CacheDir) {
    $root = Get-PzDevRoot $DevRoot
    $CacheDir = @(Get-PzDevPath $root Game) + @(Get-PzNoSteamClients $root)
}

function Get-NormalPath([string]$Path) {
    [IO.Path]::GetFullPath($Path).TrimEnd('\')
}

function Test-Inside([string]$Path, [string]$Root) {
    ($Path + '\').StartsWith($Root + '\', [StringComparison]::OrdinalIgnoreCase)
}

# Ordered list of @{ Key; Line } from an ini file. Lines without '=' keep Key = $null.
function Read-Ini([string]$Path) {
    $entries = New-Object System.Collections.ArrayList
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $key = $null
        $i = $line.IndexOf('=')
        if ($i -gt 0) { $key = $line.Substring(0, $i) }
        [void]$entries.Add(@{ Key = $key; Line = $line })
    }
    , $entries
}

# Copy <Target>\<Rel> into the backup folder, keeping its relative path. Nothing to do if it doesn't exist.
function Backup-TargetFile([string]$Target, [string]$BackupDir, [string]$Rel) {
    $from = Join-Path $Target $Rel
    if (-not (Test-Path -LiteralPath $from)) { return }
    $to = Join-Path $BackupDir $Rel
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $to) | Out-Null
    Copy-Item -LiteralPath $from -Destination $to
}

function Get-IniValue($Entries, [string]$Key) {
    foreach ($e in $Entries) {
        if ($e.Key -ceq $Key) { return $e.Line.Substring($Key.Length + 1) }
    }
    $null
}

$sourcePath = Get-NormalPath $Source
if (-not (Test-Path -LiteralPath (Join-Path $sourcePath 'options.ini'))) {
    throw "No options.ini in source profile '$sourcePath'."
}

$files = @('Lua\keysB42.ini', 'Lua\keys.ini', 'Lua\emote.ini')
if ($IncludeLayout)     { $files += 'Lua\layout.ini', 'Lua\entityLayout.ini' }
if ($IncludePresets)    { $files += 'Lua\saved_outfits.txt', 'Lua\saved_builds.txt' }
if ($IncludeModOptions) { $files += 'Lua\ModOptions.ini', 'Lua\mods_options.ini' }

# Profiles of running games: -cachedir=<path> on the command line, or the default profile without one.
# The path may be quoted, -cachedir="<path>", or the whole argument, "-cachedir=<path>".
$runningProfiles = @()
$procs = Get-CimInstance Win32_Process -Filter "Name like 'ProjectZomboid%'" -ErrorAction SilentlyContinue
foreach ($p in $procs) {
    if ($p.CommandLine -match '"-cachedir=([^"]+)"|-cachedir=(?:"([^"]+)"|([^"\s]+))') {
        $dir = @($Matches[1], $Matches[2], $Matches[3]) | Where-Object { $_ } | Select-Object -First 1
        $runningProfiles += Get-NormalPath $dir
    }
    else {
        $runningProfiles += Get-NormalPath (Join-Path $env:USERPROFILE 'Zomboid')
    }
}

$sourceText = [IO.File]::ReadAllText((Join-Path $sourcePath 'options.ini'))
$newline = "`n"
if ($sourceText.Contains("`r`n")) { $newline = "`r`n" }
# Match the source: the game writes options.ini without a final line break.
$trailing = ""
if ($sourceText.EndsWith("`n")) { $trailing = $newline }
$sourceIni = Read-Ini (Join-Path $sourcePath 'options.ini')
$sourceVersion = Get-IniValue $sourceIni 'version'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$utf8 = New-Object System.Text.UTF8Encoding($false)

Write-Host "Source: $sourcePath (read only)"

foreach ($c in $CacheDir) {
    $target = Get-NormalPath $c
    $tag = "[$(Split-Path -Leaf $target)]"

    # --- Guards ------------------------------------------------------------------
    if ((Test-Inside $target $sourcePath) -or (Test-Inside $sourcePath $target)) {
        Write-Warning "$tag '$target' overlaps the source profile. Skipped."
        continue
    }
    if (-not (Test-Path -LiteralPath $target)) {
        Write-Warning "$tag '$target' doesn't exist. Skipped."
        continue
    }
    if ($runningProfiles -contains $target) {
        Write-Warning "$tag A game using this profile is running; it would overwrite options.ini on exit. Skipped."
        continue
    }

    $backupDir = Join-Path $target "settings-backup-$stamp"
    $changed = 0

    # --- options.ini: merge -------------------------------------------------------
    $targetOptions = Join-Path $target 'options.ini'
    $targetIni = New-Object System.Collections.ArrayList
    if (Test-Path -LiteralPath $targetOptions) { $targetIni = Read-Ini $targetOptions }

    $targetVersion = Get-IniValue $targetIni 'version'
    if ($targetVersion -and $sourceVersion -and $targetVersion -ne $sourceVersion) {
        Write-Warning "$tag options.ini version $targetVersion differs from the source's $sourceVersion (different game build?)."
    }

    $targetValues = @{}
    foreach ($e in $targetIni) {
        if ($e.Key -and -not $targetValues.ContainsKey($e.Key)) {
            $targetValues[$e.Key] = $e.Line.Substring($e.Key.Length + 1)
        }
    }

    $merged = New-Object System.Collections.ArrayList
    $seen = @{}
    $diffs = @()
    foreach ($e in $sourceIni) {
        if (-not $e.Key) { [void]$merged.Add($e.Line); continue }
        if ($seen.ContainsKey($e.Key)) { continue }
        $seen[$e.Key] = $true
        $srcValue = $e.Line.Substring($e.Key.Length + 1)
        $value = $srcValue
        if (($KeepKey -contains $e.Key) -and $targetValues.ContainsKey($e.Key)) {
            $value = $targetValues[$e.Key]
        }
        [void]$merged.Add("$($e.Key)=$value")
        if (-not $targetValues.ContainsKey($e.Key)) {
            $diffs += "  + $($e.Key)=$value"
        }
        elseif ($targetValues[$e.Key] -cne $value) {
            $diffs += "  ~ $($e.Key): $($targetValues[$e.Key]) -> $value"
        }
    }
    # Keys only the target has: the source has no opinion, keep them.
    foreach ($e in $targetIni) {
        if ($e.Key -and -not $seen.ContainsKey($e.Key)) {
            $seen[$e.Key] = $true
            [void]$merged.Add($e.Line)
        }
    }

    if ($diffs.Count -gt 0) {
        Write-Host "$tag options.ini: $($diffs.Count) change(s)"
        $diffs | ForEach-Object { Write-Host $_ }
        if (-not $DryRun) {
            Backup-TargetFile $target $backupDir 'options.ini'
            [IO.File]::WriteAllText($targetOptions, (($merged -join $newline) + $trailing), $utf8)
        }
        $changed++
    }

    # --- Other files: copy when different ----------------------------------------
    foreach ($rel in $files) {
        $src = Join-Path $sourcePath $rel
        if (-not (Test-Path -LiteralPath $src)) { continue }
        $dst = Join-Path $target $rel
        if ((Test-Path -LiteralPath $dst) -and
            (Get-FileHash -LiteralPath $src).Hash -eq (Get-FileHash -LiteralPath $dst).Hash) { continue }
        Write-Host "$tag ${rel}: copy"
        if (-not $DryRun) {
            Backup-TargetFile $target $backupDir $rel
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
            Copy-Item -LiteralPath $src -Destination $dst -Force
        }
        $changed++
    }

    if ($changed -eq 0) { Write-Host "$tag up to date" }
    elseif ($DryRun)    { Write-Host "$tag dry run: nothing written" }
    elseif (Test-Path -LiteralPath $backupDir) { Write-Host "$tag backup: $backupDir" }
}
