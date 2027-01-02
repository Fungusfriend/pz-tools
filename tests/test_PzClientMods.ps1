# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\PzClientMods.ps1: the dev client profiles and their active mods in mods\default.txt.

. (Join-Path $PSScriptRoot 'TestLib.ps1')
. (Join-Path $ScriptsDir 'PzPaths.ps1')
. (Join-Path $ScriptsDir 'PzClientMods.ps1')

# Runs Update-PzDefaultMods, returning its Write-Host and warning output as text.
function Update-Active([string]$ProfileDir, [string[]]$Ids, [bool]$Add, [bool]$DryRun = $false) {
    (Update-PzDefaultMods $ProfileDir $Ids $Add '[t]' $DryRun *>&1 | ForEach-Object { "$_" }) -join "`n"
}

Test 'Get-PzClientTargets: only the dev client profiles, ignoring case' {
    $root = $env:PZ_DEV_ROOT
    $clients = @("$root\pz-dev", "$root\PZ-Dev-NoSteam-A", "$root\PZ-Dev-NoSteam-B", "$root\PZ-Dev-NoSteam-C")
    $others = @("$root\PZ-Dev-Server", "$root\PZ-Dev-Server-NoSteam", "$root\PZ-Dev-Dump-NoSteam",
                'X:\Elsewhere\PZ-Dev')
    Assert-Equal $clients (Get-PzClientTargets ($clients + $others) '')
    $missing = Join-Path (New-TestSandbox) 'gone'
    Assert-Equal 0 @(Get-PzClientTargets @("$missing\PZ-Dev") $missing).Count 'missing root'
}

Test 'Update-PzDefaultMods: writes the file as the game does, keeping LF or CRLF' {
    foreach ($eol in "`r`n", "`n") {
        $p = New-TestSandbox
        New-TestDefaultMods $p -Newline $eol
        Update-Active $p @('ModA', 'ModB') $true | Out-Null
        $want = @('VERSION = 1,', '', 'mods', '{', '    mod = ModA,', '    mod = ModB,', '}', '', 'maps', '{', '}', '')
        Assert-Equal ($want -join $eol) (Get-TestFile "$p\mods\default.txt")
        Update-Active $p @('ModA', 'ModB') $false | Out-Null
        Assert-Equal (($want | Where-Object { $_ -notlike '*mod = *' }) -join $eol) (Get-TestFile "$p\mods\default.txt")
    }
}

Test 'Update-PzDefaultMods: new ids go at the end, others and the maps stay' {
    $p = New-TestSandbox
    Set-TestFile "$p\mods\default.txt" ("VERSION = 1,`nmods`n{`n mod = \Z,`n mod = A,`n}`n" +
        "maps`n{`n    map = Town, KY,`n}`n")
    $out = Update-Active $p @('Z', 'New') $true
    Assert-Equal '\Z;A;New' (Get-TestDefaultMods $p)
    Assert-Match (Get-TestFile "$p\mods\default.txt") 'maps\n\{\n    map = Town, KY,\n\}\n$'
    Assert-Match $out 'active mods \(Z, A, New\)'
}

Test 'Update-PzDefaultMods: ids match case' {
    $p = New-TestSandbox
    New-TestDefaultMods $p 'moda'
    Update-Active $p @('ModA') $true | Out-Null
    Assert-Equal 'moda;ModA' (Get-TestDefaultMods $p)
    Update-Active $p @('ModA') $false | Out-Null
    Assert-Equal 'moda' (Get-TestDefaultMods $p)
}

Test 'Update-PzDefaultMods: nothing to change, or -DryRun, writes nothing' {
    $p = New-TestSandbox
    New-TestDefaultMods $p 'A'
    $before = Get-TestFile "$p\mods\default.txt"
    Assert-Match (Update-Active $p @('A') $true) 'already up to date'
    Assert-Match (Update-Active $p @('Gone') $false) 'already up to date'
    Assert-Match (Update-Active $p @('B') $true $true) 'Would change .*active mods \(A\) -> \(A, B\)'
    Assert-Equal $before (Get-TestFile "$p\mods\default.txt")
}

Test 'Update-PzDefaultMods: no file is a warning, and none is made' {
    $p = New-TestSandbox
    Assert-Match (Update-Active $p @('A') $true) 'start the game once to create it.*enable A'
    Assert-Missing "$p\mods\default.txt"
}

Test 'Update-PzDefaultMods: a file in another format is a warning and no change' {
    $p = New-TestSandbox
    foreach ($text in '', "VERSION = 2,`nmods`n{`n}`n", "VERSION = 1,`nmaps`n{`n}`n",
                      "VERSION = 1,`nmods`n{`n/* A */`n}`n") {
        Set-TestFile "$p\mods\default.txt" $text
        Assert-Match (Update-Active $p @('A') $true) "isn't in the format"
        Assert-Equal $text (Get-TestFile "$p\mods\default.txt")
    }
}

Test 'Update-PzDefaultMods: a running game keeps its file as it is; another profile''s game doesn''t matter' {
    $p = New-TestSandbox
    New-TestDefaultMods $p 'A'
    Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=$p-2 -debug" | Out-Null
    Update-Active $p @('B') $true | Out-Null
    Assert-Equal 'A;B' (Get-TestDefaultMods $p)
    Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=$p -debug" | Out-Null
    Assert-Match (Update-Active $p @('C') $true) 'is running and could overwrite'
    Assert-Equal 'A;B' (Get-TestDefaultMods $p)
}

Complete-Tests
