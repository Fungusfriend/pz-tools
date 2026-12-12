# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Sync-PzOptions.ps1, from a throwaway play profile (USERPROFILE\Zomboid) to throwaway dev profiles.

. (Join-Path $PSScriptRoot 'TestLib.ps1')

function Invoke-Sync([hashtable]$Params = @{}) { Invoke-TestScript 'Sync-PzOptions.ps1' $Params }

# The play profile in the test's USERPROFILE, with options.ini from $Lines (CRLF, no final line break, as the game
# writes it).
function New-PlayProfile([string[]]$Lines) {
    $play = New-TestDir "$env:USERPROFILE\Zomboid"
    Set-TestFile "$play\options.ini" ($Lines -join "`r`n")
    $play
}

$SourceLines = @('version=5', 'fullScreen=true', 'width=1920', 'volume=3', 'mpTextColor=0.1,0.2,0.3', 'newKey=x')

Test 'options.ini: source wins, -KeepKey keys and target-only keys stay, format matches the source' {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" "version=5`nfullScreen=false`nwidth=1280`nvolume=7`nmpTextColor=9`ntargetOnly=1`n"
    $r = Invoke-Sync @{ CacheDir = $dev }
    Assert-Ok $r
    $expected = @('version=5', 'fullScreen=false', 'width=1280', 'volume=3', 'mpTextColor=9', 'newKey=x',
                  'targetOnly=1') -join "`r`n"
    Assert-Equal $expected (Get-TestFile "$dev\options.ini")
    Assert-Match $r.Text '~ volume: 7 -> 3'
    Assert-Match $r.Text '\+ newKey=x'
    Assert-NotMatch $r.Text 'width'
}

Test 'options.ini: a -KeepKey key the target lacks takes the source value' {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" "volume=3"
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev })
    Assert-Equal ($SourceLines -join "`r`n") (Get-TestFile "$dev\options.ini")
}

Test 'options.ini: a custom -KeepKey replaces the default list' {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" "fullScreen=false`r`nvolume=7"
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev; KeepKey = 'volume' })
    Assert-Match (Get-TestFile "$dev\options.ini") '(?m)^fullScreen=true\r?$'
    Assert-Match (Get-TestFile "$dev\options.ini") '(?m)^volume=7\r?$'
}

Test 'options.ini: LF and a final line break in the source carry over' {
    $play = New-TestDir "$env:USERPROFILE\Zomboid"
    Set-TestFile "$play\options.ini" "a=1`nb=2`n"
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev })
    Assert-Equal "a=1`nb=2`n" (Get-TestFile "$dev\options.ini")
}

Test 'options.ini: the first of duplicate keys wins; lines without = stay; values may hold =' {
    $play = New-TestDir "$env:USERPROFILE\Zomboid"
    Set-TestFile "$play\options.ini" "a=1`r`na=2`r`n; comment`r`nkey=v=w"
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev })
    Assert-Equal "a=1`r`n; comment`r`nkey=v=w" (Get-TestFile "$dev\options.ini")
}

Test 'backs up what it changes; a second run is up to date' {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" 'volume=7'
    Set-TestFile "$dev\Lua\keysB42.ini" 'old keys'
    Set-TestFile "$env:USERPROFILE\Zomboid\Lua\keysB42.ini" 'new keys'
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev })
    $backup = @(Get-ChildItem -LiteralPath $dev -Directory -Filter 'settings-backup-*')
    Assert-Equal 1 $backup.Count 'one backup folder'
    Assert-Equal 'volume=7' (Get-TestFile "$($backup[0].FullName)\options.ini")
    Assert-Equal 'old keys' (Get-TestFile "$($backup[0].FullName)\Lua\keysB42.ini")
    Assert-Equal 'new keys' (Get-TestFile "$dev\Lua\keysB42.ini")
    $r = Invoke-Sync @{ CacheDir = $dev }
    Assert-Ok $r
    Assert-Match $r.Text '\[PZ-Dev\] up to date'
}

Test 'the source profile is only read' {
    $play = New-PlayProfile $SourceLines
    Set-TestFile "$play\Lua\keysB42.ini" 'keys'
    # Files by name and time, folders by name only: a folder's time, as its parent's listing gives it, can lag a
    # write to a file in it, so it may change later even though the sync wrote nothing.
    $snapshot = {
        @(Get-ChildItem -LiteralPath $play -Recurse -Force | ForEach-Object {
            if ($_.PSIsContainer) { $_.FullName } else { "$($_.FullName)|$($_.LastWriteTimeUtc.Ticks)" } })
    }
    $before = & $snapshot
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" 'volume=7'
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev })
    Assert-Equal $before (& $snapshot)
}

Test 'other files: the default set, and the -Include switches' {
    $play = New-PlayProfile $SourceLines
    $all = 'keysB42.ini', 'keys.ini', 'emote.ini', 'layout.ini', 'entityLayout.ini', 'saved_outfits.txt',
           'saved_builds.txt', 'ModOptions.ini', 'mods_options.ini'
    foreach ($f in $all) { Set-TestFile "$play\Lua\$f" $f }
    Set-TestFile "$play\Lua\other.ini" 'never'
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev })
    $copied = @(Get-ChildItem -LiteralPath "$dev\Lua" | Sort-Object Name | ForEach-Object Name)
    Assert-Equal @('emote.ini', 'keys.ini', 'keysB42.ini') $copied
    Assert-Ok (Invoke-Sync @{ CacheDir = $dev; IncludeLayout = $true; IncludePresets = $true;
                              IncludeModOptions = $true })
    foreach ($f in $all) { Assert-Equal $f (Get-TestFile "$dev\Lua\$f") }
    Assert-Missing "$dev\Lua\other.ini"
}

Test '-DryRun writes nothing' {
    New-PlayProfile $SourceLines | Out-Null
    Set-TestFile "$env:USERPROFILE\Zomboid\Lua\keys.ini" 'keys'
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" 'volume=7'
    $r = Invoke-Sync @{ CacheDir = $dev; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text 'dry run: nothing written'
    Assert-Equal 'volume=7' (Get-TestFile "$dev\options.ini")
    Assert-Missing "$dev\Lua"
    Assert-Equal 0 @(Get-ChildItem -LiteralPath $dev -Filter 'settings-backup-*').Count 'no backup'
}

Test 'default targets: PZ-Dev and clients A and B, C if it exists, never the servers' {
    New-PlayProfile $SourceLines | Out-Null
    $prof = New-TestDevProfiles -NoSteamC
    Assert-Ok (Invoke-Sync)
    foreach ($p in 'PZ-Dev', 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-NoSteam-C') {
        Assert-Exists "$($prof[$p])\options.ini"
    }
    Assert-Missing "$($prof['PZ-Dev-Server'])\options.ini"
    Assert-Missing "$($prof['PZ-Dev-Server-NoSteam'])\options.ini"
}

Test 'a missing target is skipped, not created' {
    New-PlayProfile $SourceLines | Out-Null
    $r = Invoke-Sync @{ CacheDir = "$env:PZ_DEV_ROOT\Nope" }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") "Nope' doesn't exist. Skipped"
    Assert-Missing "$env:PZ_DEV_ROOT\Nope"
}

Test 'a target inside, or holding, the source profile is skipped' {
    $play = New-PlayProfile $SourceLines
    $inside = New-TestDir "$play\Sub"
    $r = Invoke-Sync @{ CacheDir = $inside, $play, $env:USERPROFILE }
    Assert-Ok $r
    Assert-Equal 3 @($r.Warnings | Where-Object { $_ -match 'overlaps the source profile' }).Count 'three skipped'
    Assert-Missing "$inside\options.ini"
}

# The forms that work; for "-cachedir=<path>" quoted whole, see the -KnownBug test below.
Test 'a profile whose game is running is skipped' {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    $quoted = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-A"
    Start-TestProcess 'ProjectZomboid64.exe' "-debug -cachedir=$dev\" | Out-Null
    Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=`"$quoted`" -nosteam" | Out-Null
    $r = Invoke-Sync @{ CacheDir = $dev, $quoted }
    Assert-Ok $r
    Assert-Equal 2 @($r.Warnings | Where-Object { $_ -match 'A game using this profile is running' }).Count
    Assert-Missing "$dev\options.ini"
    Assert-Missing "$quoted\options.ini"
}

# Known bug: with the whole argument quoted, "-cachedir=<path>", the running-game regex (-cachedir=("..."|\S+))
# takes the closing quote into the path, and GetFullPath throws "Illegal characters in path": the sync stops.
Test 'a running game with the whole -cachedir argument quoted is skipped' -KnownBug {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Start-TestProcess 'ProjectZomboid64.exe' "-debug `"-cachedir=$dev`"" | Out-Null
    $r = Invoke-Sync @{ CacheDir = $dev }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'A game using this profile is running'
    Assert-Missing "$dev\options.ini"
}

Test 'warns when the options.ini versions differ' {
    New-PlayProfile $SourceLines | Out-Null
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    Set-TestFile "$dev\options.ini" 'version=4'
    $r = Invoke-Sync @{ CacheDir = $dev }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'version 4 differs from the source''s 5'
}

Test 'a source without options.ini is an error' {
    New-TestDir "$env:USERPROFILE\Zomboid" | Out-Null
    Assert-Failed (Invoke-Sync @{ CacheDir = "$env:PZ_DEV_ROOT" }) 'No options.ini in source profile'
    $other = New-TestDir (Join-Path (New-TestSandbox) 'OtherSource')
    Assert-Failed (Invoke-Sync @{ Source = $other; CacheDir = "$env:PZ_DEV_ROOT" }) 'No options.ini in source profile'
}

Complete-Tests
