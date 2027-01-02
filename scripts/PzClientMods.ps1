# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.0

# Active mods of the dev client profiles (mods\default.txt), shared by Deploy-PzMods.ps1 and Link-PzWorkshopMods.ps1.
# Dot-source it after PzPaths.ps1: . (Join-Path $PSScriptRoot 'PzClientMods.ps1')

# The targets that are dev client profiles (PZ-Dev and PZ-Dev-NoSteam-A, -B, and -C under the dev root). Their list
# counts in the main menu and in new single player games; a client that joins a server loads the server's mods instead
# (ZomboidFileSystem.loadMods, build 27379912). $Targets are full paths without a trailing '\'. Empty when there is no
# dev root (a custom -CacheDir may not need one).
function Get-PzClientTargets([string[]]$Targets, [string]$DevRoot) {
    $root = $null
    try { $root = Get-PzDevRoot $DevRoot } catch { }
    if (-not $root) { return @() }
    $clientPaths = @(foreach ($n in 'Game', 'NoSteamA', 'NoSteamB', 'NoSteamC') {
        [IO.Path]::GetFullPath((Get-PzDevPath $root $n)).TrimEnd('\')
    })
    @($Targets | Where-Object { $clientPaths -contains $_ })   # -contains ignores case
}

# A game started with -cachedir=<profile>: its command line names the profile.
function Test-PzClientRunning([string]$ProfileDir) {
    $pattern = '(?i)-cachedir="?' + [regex]::Escape($ProfileDir) + '\\?"?(\s|$)'
    @(Get-CimInstance Win32_Process -Filter "Name = 'ProjectZomboid64.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match $pattern }).Count -gt 0
}

# Adds the mod ids to, or takes them out of, the mods block of <profile>\mods\default.txt, the list that the main
# menu's Mods screen edits and new single player games start with:
#
#   VERSION = 1,
#   mods
#   {
#       mod = MyModA,
#   }
#   maps
#   {
#   }
#
# New ids go at the end; other entries keep their order, and the rest of the file stays as it is. As in the game
# (ActiveModsFile.fromString, build 27379912), '\' in an id is ignored. Ids match case, like in Mods= (see
# Update-PzModsLine). Saves aren't touched: each has its own list in its mods.txt. Left alone, with a warning, when the
# file doesn't exist or isn't laid out as above, or the game is running (it keeps the list in memory, and accepting its
# Mods screen would undo the change). $Tag prefixes each message, e.g. '[MyModA]'.
function Update-PzDefaultMods([string]$ProfileDir, [string[]]$Ids, [bool]$Add, [string]$Tag, [bool]$DryRun) {
    $file = Join-Path $ProfileDir 'mods\default.txt'
    $verb = if ($Add) { 'enable' } else { 'disable' }
    $byHand = "Active mods not changed: $verb $($Ids -join ', ') in the game's Mods screen."
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Warning "$Tag No $file (start the game once to create it). $byHand"
        return
    }
    $bytes = [IO.File]::ReadAllBytes($file)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $skip = if ($bom) { 3 } else { 0 }
    $text = (New-Object Text.UTF8Encoding $false).GetString($bytes, $skip, $bytes.Length - $skip)
    $found = [regex]::Matches($text, '(?m)^[ \t]*mods\s*\{([^{}]*)\}')
    # The game never writes comments; one could hide an entry or a brace.
    if ($found.Count -ne 1 -or $text -notmatch '(?m)^\s*VERSION\s*=\s*1\s*,' -or $text.Contains('/*')) {
        Write-Warning "$Tag $file isn't in the format this script knows. $byHand"
        return
    }
    $body = $found[0].Groups[1]
    $entries = @($body.Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $getId = { param($entry) ($entry -replace '^mod\s*=\s*', '').Replace('\', '') }
    $keys = @($entries | ForEach-Object { & $getId $_ })
    if ($Add) {
        $new = $entries
        foreach ($id in $Ids) { if ($keys -cnotcontains $id) { $new += "mod = $id"; $keys += $id } }
    }
    else {
        $new = @($entries | Where-Object { $Ids -cnotcontains (& $getId $_) })
    }
    if ($new.Count -eq $entries.Count) { Write-Host "$Tag Active mods already up to date in $file"; return }

    if (Test-PzClientRunning $ProfileDir) {
        Write-Warning ("$Tag The game for $ProfileDir is running and could overwrite $file. Active mods not changed. " +
                       "Close it and run this again, or $verb $($Ids -join ', ') in its Mods screen.")
        return
    }
    $list = @($new | ForEach-Object { & $getId $_ }) -join ', '
    if ($DryRun) {
        $old = @($entries | ForEach-Object { & $getId $_ }) -join ', '
        Write-Host "$Tag Would change $file`: active mods ($old) -> ($list)"
        return
    }
    $eol = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $block = $eol + (@($new | ForEach-Object { "    $_,$eol" }) -join '')
    $text = $text.Substring(0, $body.Index) + $block + $text.Substring($body.Index + $body.Length)
    [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding $bom))
    Write-Host "$Tag $file`: active mods ($list)"
}
