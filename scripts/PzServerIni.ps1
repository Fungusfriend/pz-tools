# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# Mods= line of the dev servers' ini, shared by Deploy-PzMods.ps1 and Link-PzWorkshopMods.ps1.
# Dot-source it after PzPaths.ps1: . (Join-Path $PSScriptRoot 'PzServerIni.ps1')

# The targets that are dev server profiles (PZ-Dev-Server, PZ-Dev-Server-NoSteam under the dev root). Only their
# ini gets the Mods= change: a client profile gets a Server\ folder too when it hosts a game. $Targets are full paths
# without a trailing '\'. Empty when there is no dev root (a custom -CacheDir may not need one).
function Get-PzServerTargets([string[]]$Targets, [string]$DevRoot, [string]$ServerName) {
    if ($ServerName -notmatch '^[^\\/:*?"<>|]+$' -or $ServerName -match '^\.+$') {
        throw "'$ServerName' isn't a server name."
    }
    $root = $null
    try { $root = Get-PzDevRoot $DevRoot } catch { }
    if (-not $root) { return @() }
    $serverPaths = @(foreach ($n in 'Server', 'NoSteamServer') {
        [IO.Path]::GetFullPath((Get-PzDevPath $root $n)).TrimEnd('\')
    })
    @($Targets | Where-Object { $serverPaths -contains $_ })   # -contains ignores case
}

# A server started with -cachedir=<profile>: its command line names the profile.
function Test-PzServerRunning([string]$ProfileDir) {
    $pattern = '(?i)zombie\.network\.GameServer\b.*-cachedir="?' + [regex]::Escape($ProfileDir) + '\\?"?(\s|$)'
    @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match $pattern }).Count -gt 0
}

# Adds the ModIds to, or takes them out of, the Mods= line of a server profile's <ServerName>.ini. New ids go at the
# end; other entries keep their order and form. The game strips '\' from Mods= entries (the Build 42 '\ModId'
# form), so entries are compared without it, ignoring case. Left alone, with a warning, when the ini doesn't exist
# or has no single Mods= line, or the server is running (it writes its ini from memory and would undo the change).
# $Tag prefixes each message, e.g. '[MyModA]'.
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
        foreach ($id in $Ids) { if ($keys -notcontains $id) { $entries += $id; $keys += $id } }
    }
    else {
        $entries = @($entries | Where-Object { $Ids -notcontains $_.TrimStart('\') })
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
