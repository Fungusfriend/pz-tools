# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.1.0

# Mods= line of the dev servers' ini, shared by Deploy-PzMods.ps1 and Link-PzWorkshopMods.ps1.
# Dot-source it after PzPaths.ps1: . (Join-Path $PSScriptRoot 'PzServerIni.ps1')

# The targets that are dev server profiles (PZ-Dev-Server, PZ-Dev-Server-NoSteam, and PZ-Dev-Dump-NoSteam under the
# dev root). Only their ini gets the Mods= change: a client profile gets a Server\ folder too when it hosts a game.
# $Targets are full paths without a trailing '\'. Empty when there is no dev root (a custom -CacheDir may not need
# one).
function Get-PzServerTargets([string[]]$Targets, [string]$DevRoot, [string]$ServerName) {
    if ($ServerName -notmatch '^[^\\/:*?"<>|]+$' -or $ServerName -match '^\.+$') {
        throw "'$ServerName' isn't a server name."
    }
    $root = $null
    try { $root = Get-PzDevRoot $DevRoot } catch { }
    if (-not $root) { return @() }
    $serverPaths = @(foreach ($n in 'Server', 'NoSteamServer', 'NoSteamDump') {
        [IO.Path]::GetFullPath((Get-PzDevPath $root $n)).TrimEnd('\')
    })
    @($Targets | Where-Object { $serverPaths -contains $_ })   # -contains ignores case
}

# The id a mod folder has in its mod.info, which is what Mods= takes: the game maps each Mods= entry to a folder by
# that id, so a folder name that differs from it doesn't load (ZomboidFileSystem.searchForModInfo,
# ChooseGameInfo.readModInfoAux, build 26486631). The game reads mod.info from the newest version folder (42, 42.13)
# not newer than itself, else from common\. This reads the newest version folder's, since it can't know the game
# version, else common\'s, else the top-level one (Build 41 layout, which Build 42 ignores). Ids in these normally
# match. Like the game, a line starting with 'id=' sets the id, trimmed, and a later one wins. $null when there is
# no mod.info or no id in it, or $ModDir is a link whose target is gone.
function Get-PzModInfoId([string]$ModDir) {
    $f = Get-PzModInfoFile $ModDir
    if (-not $f) { return $null }
    $id = $null
    foreach ($line in [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8)) {
        if ($line.StartsWith('id=')) {
            $v = $line.Substring(3).Trim()
            if ($v) { $id = $v }
        }
    }
    $id
}

# The mod's own version: the modversion= value in the same mod.info as Get-PzModInfoId reads, trimmed, a later line
# winning. The game (ChooseGameInfo.readModInfoAux, build 26486631) takes any line containing 'modversion=' that no
# key it checks earlier matches; this takes lines starting with it, after leading spaces. $null when there's no
# mod.info or no modversion= in it.
function Get-PzModVersion([string]$ModDir) {
    $f = Get-PzModInfoFile $ModDir
    if (-not $f) { return $null }
    $version = $null
    foreach ($line in [IO.File]::ReadAllLines($f, [Text.Encoding]::UTF8)) {
        $t = $line.Trim()
        if ($t.StartsWith('modversion=')) { $version = $t.Substring(11).Trim() }
    }
    $version
}

# The mod.info Get-PzModInfoId and Get-PzModVersion read (see Get-PzModInfoId), or $null.
function Get-PzModInfoFile([string]$ModDir) {
    if (-not (Test-Path -LiteralPath $ModDir -PathType Container)) { return $null }
    # Test-Path says $true for a link whose target is gone; listing it fails.
    try { $subdirs = @(Get-ChildItem -LiteralPath $ModDir -Directory -Force -ErrorAction Stop) }
    catch { return $null }
    $best = $null
    $bestVersion = -1
    foreach ($d in $subdirs) {
        if ($d.Name -notmatch '^(\d+)(?:\.(\d+))?$') { continue }
        $minor = 0
        if ($Matches[2]) { $minor = [Math]::Min([int]$Matches[2], 999) }
        $version = [int]$Matches[1] * 1000 + $minor   # as ZomboidFileSystem.getGameVersionIntFromName
        if ($version -gt $bestVersion) { $best = $d.FullName; $bestVersion = $version }
    }
    $candidates = @()
    if ($best) { $candidates += Join-Path $best 'mod.info' }
    $candidates += (Join-Path $ModDir 'common\mod.info'), (Join-Path $ModDir 'mod.info')
    foreach ($f in $candidates) {
        if (Test-Path -LiteralPath $f -PathType Leaf) { return $f }
    }
    $null
}

# The id to put in Mods= for a mod folder: its mod.info id, else (with a warning) the folder name.
function Resolve-PzModId([string]$ModDir, [string]$Tag) {
    $id = Get-PzModInfoId $ModDir
    if ($id) { return $id }
    $name = Split-Path -Leaf $ModDir
    Write-Warning "$Tag No id in a mod.info in $ModDir. The game won't load it; using the folder name '$name' for Mods=."
    $name
}

# A server started with -cachedir=<profile>: its command line names the profile.
function Test-PzServerRunning([string]$ProfileDir) {
    $pattern = '(?i)zombie\.network\.GameServer\b.*-cachedir="?' + [regex]::Escape($ProfileDir) + '\\?"?(\s|$)'
    @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match $pattern }).Count -gt 0
}

# Adds the ModIds to, or takes them out of, the Mods= line of a server profile's <ServerName>.ini. New ids go at the
# end; other entries keep their order and form. The game strips '\' from Mods= entries (the Build 42 '\ModId' form), so
# entries are compared without it. Case matters: the game looks each id up in a HashMap of mod.info ids
# (ChooseGameInfo.getModDetails, ZomboidFileSystem.getModDir, and searchForModInfo, build 26486631), so 'MyMod' and
# 'mymod' are different mods, and an entry whose case differs from the mod.info id doesn't load. Left alone, with a
# warning, when the ini doesn't exist or has no single Mods= line, or the server is running (it writes its ini from
# memory and would undo the change). $Tag prefixes each message, e.g. '[MyModA]'.
function Update-PzModsLine([string]$ProfileDir, [string]$ServerName, [string[]]$Ids, [bool]$Add, [string]$Tag,
                           [bool]$DryRun) {
    $ini = Join-Path $ProfileDir "Server\$ServerName.ini"
    $verb = if ($Add) { 'add' } else { 'remove' }
    if (-not (Test-Path -LiteralPath $ini)) {
        Write-Warning "$Tag No $ini (start the server once to create it). Mods= not changed: $verb $($Ids -join ';') by hand."
        return
    }
    $bytes = [IO.File]::ReadAllBytes($ini)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $skip = if ($bom) { 3 } else { 0 }
    $text = (New-Object Text.UTF8Encoding $false).GetString($bytes, $skip, $bytes.Length - $skip)
    $found = [regex]::Matches($text, '(?m)^Mods=([^\r\n]*)')
    if ($found.Count -ne 1) {
        Write-Warning "$Tag $ini has $($found.Count) Mods= lines, expected 1. Mods= not changed: $verb $($Ids -join ';') by hand."
        return
    }
    $value = $found[0].Groups[1]
    $entries = @($value.Value -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $keys = @($entries | ForEach-Object { $_.TrimStart('\') })
    if ($Add) {
        foreach ($id in $Ids) { if ($keys -cnotcontains $id) { $entries += $id; $keys += $id } }
    }
    else {
        $entries = @($entries | Where-Object { $Ids -cnotcontains $_.TrimStart('\') })
    }
    $new = $entries -join ';'
    if ($new -eq $value.Value) { Write-Host "$Tag Mods= already up to date in $ini"; return }

    if (Test-PzServerRunning $ProfileDir) {
        Write-Warning ("$Tag The server for $ProfileDir is running and would overwrite its ini. Mods= not changed. " +
                       "Stop it, then set: Mods=$new")
        return
    }
    if ($DryRun) { Write-Host "$Tag Would change $ini`: Mods=$($value.Value) -> Mods=$new"; return }
    $text = $text.Substring(0, $value.Index) + $new + $text.Substring($value.Index + $value.Length)
    [IO.File]::WriteAllText($ini, $text, (New-Object Text.UTF8Encoding $bom))
    Write-Host "$Tag $ini`: Mods=$new"
}
