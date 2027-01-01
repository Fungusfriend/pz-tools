# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\PzServerIni.ps1: dev server targets, mod.info ids, and the Mods= line.

. (Join-Path $PSScriptRoot 'TestLib.ps1')
. (Join-Path $ScriptsDir 'PzPaths.ps1')
. (Join-Path $ScriptsDir 'PzServerIni.ps1')

# --- Get-PzServerTargets ---------------------------------------------------------------------

Test 'Get-PzServerTargets: only the dev server profiles, ignoring case' {
    $root = $env:PZ_DEV_ROOT
    $targets = @("$root\PZ-Dev", "$root\pz-dev-server", "$root\PZ-Dev-NoSteam-A", "$root\PZ-Dev-Server-NoSteam",
                 "$root\PZ-Dev-Dump-NoSteam", 'X:\Elsewhere\PZ-Dev-Server')
    Assert-Equal @("$root\pz-dev-server", "$root\PZ-Dev-Server-NoSteam", "$root\PZ-Dev-Dump-NoSteam") `
        (Get-PzServerTargets $targets '' 'servertest')
}

Test 'Get-PzServerTargets: -DevRoot picks the root' {
    $other = New-TestDir (Join-Path (New-TestSandbox) 'other')
    $targets = @("$env:PZ_DEV_ROOT\PZ-Dev-Server", "$other\PZ-Dev-Server")
    Assert-Equal @("$other\PZ-Dev-Server") (Get-PzServerTargets $targets $other 'servertest')
}

Test 'Get-PzServerTargets: none when the dev root is missing' {
    $missing = Join-Path (New-TestSandbox) 'gone'
    Assert-Equal 0 @(Get-PzServerTargets @("$missing\PZ-Dev-Server") $missing 'servertest').Count
}

Test 'Get-PzServerTargets: a server name that is a path is an error' {
    foreach ($bad in '..', '.', '..\x', 'a/b', 'C:x', '') {
        Assert-Throws { Get-PzServerTargets @() '' $bad } "isn't a server name"
    }
}

# --- Get-PzModInfoId -----------------------------------------------------------------------------

Test 'Get-PzModInfoId: the newest version folder wins' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\41\mod.info" "id=Old`r`n"
    Set-TestFile "$mod\42\mod.info" "id=FortyTwo`r`n"
    Set-TestFile "$mod\42.13\mod.info" "id=Newest`r`n"
    Set-TestFile "$mod\common\mod.info" "id=Common`r`n"
    Set-TestFile "$mod\mod.info" "id=Top`r`n"
    Assert-Equal 'Newest' (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: minor versions compare as numbers' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\42.9\mod.info" "id=Nine`r`n"
    Set-TestFile "$mod\42.13\mod.info" "id=Thirteen`r`n"
    Set-TestFile "$mod\media\mod.info" "id=NotAVersion`r`n"
    Assert-Equal 'Thirteen' (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: common\ when no version folder' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\common\mod.info" "id=Common`r`n"
    Set-TestFile "$mod\mod.info" "id=Top`r`n"
    Assert-Equal 'Common' (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: the top-level mod.info last' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\mod.info" "name=x`nid=Top`n"
    Assert-Equal 'Top' (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: a version folder without mod.info falls back to common\' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    New-TestDir "$mod\42\media" | Out-Null
    Set-TestFile "$mod\common\mod.info" "id=Common`r`n"
    Assert-Equal 'Common' (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: trimmed, a later id= wins, only lines starting with id=' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\42\mod.info" "id=First`r`n id=Indented`r`nmodid=Other`r`nid=  Second  `r`nid=`r`n"
    Assert-Equal 'Second' (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: reads UTF-8' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\42\mod.info" ("id=Caf" + [char]0xE9 + "`r`n")
    Assert-Equal ("Caf" + [char]0xE9) (Get-PzModInfoId $mod)
}

Test 'Get-PzModInfoId: $null with no id, no mod.info, no folder, or a broken link' {
    $sb = New-TestSandbox
    Set-TestFile "$sb\NoId\42\mod.info" "name=x`r`n"
    New-TestDir "$sb\Empty" | Out-Null
    New-TestModFolder "$sb\Target" 'T'
    New-TestJunction "$sb\Broken" "$sb\Target"
    Remove-TestTree (New-Object IO.DirectoryInfo "$sb\Target")
    Assert-Equal $null (Get-PzModInfoId "$sb\NoId")
    Assert-Equal $null (Get-PzModInfoId "$sb\Empty")
    Assert-Equal $null (Get-PzModInfoId "$sb\Missing")
    Assert-Equal $null (Get-PzModInfoId "$sb\Broken")
}

Test 'Get-PzModInfoId: through a junction' {
    $sb = New-TestSandbox
    New-TestModFolder "$sb\Target" 'Linked'
    New-TestJunction "$sb\Link" "$sb\Target"
    Assert-Equal 'Linked' (Get-PzModInfoId "$sb\Link")
}

# --- Get-PzModVersion -------------------------------------------------------------------------------

Test 'Get-PzModVersion: from the same mod.info as the id' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\42\mod.info" "id=FortyTwo`r`nmodversion=1.0.0`r`n"
    Set-TestFile "$mod\42.13\mod.info" "id=Newest`r`nmodversion=1.2.0`r`n"
    Set-TestFile "$mod\common\mod.info" "id=Common`r`nmodversion=0.1.0`r`n"
    Assert-Equal '1.2.0' (Get-PzModVersion $mod)
}

Test 'Get-PzModVersion: trimmed, a later line wins, leading spaces allowed' {
    $mod = Join-Path (New-TestSandbox) 'Mod'
    Set-TestFile "$mod\42\mod.info" "modversion=0.1.0`r`n  modversion= 0.2.0  `r`nid=X`r`n"
    Assert-Equal '0.2.0' (Get-PzModVersion $mod)
}

Test 'Get-PzModVersion: $null with no modversion=, no mod.info, or no folder' {
    $sb = New-TestSandbox
    New-TestModFolder "$sb\NoVersion" 'Id'
    New-TestDir "$sb\Empty" | Out-Null
    Assert-Equal $null (Get-PzModVersion "$sb\NoVersion")
    Assert-Equal $null (Get-PzModVersion "$sb\Empty")
    Assert-Equal $null (Get-PzModVersion "$sb\Missing")
}

Test 'Resolve-PzModId: the mod.info id, else the folder name with a warning' {
    $sb = New-TestSandbox
    New-TestModFolder "$sb\Folder" 'RealId'
    New-TestModFolder "$sb\NoId" ''
    Assert-Equal 'RealId' (Resolve-PzModId "$sb\Folder" '[t]')
    $out = @(Resolve-PzModId "$sb\NoId" '[t]' 3>&1)
    Assert-Equal 'NoId' ($out | Where-Object { $_ -is [string] })
    Assert-Match ($out -join "`n") "\[t\] No id in a mod.info.*'NoId'"
}

# --- Update-PzModsLine ------------------------------------------------------------------------------

# Runs Update-PzModsLine, returning its Write-Host and warning output as text.
function Update-Mods([string]$ProfileDir, [string[]]$Ids, [bool]$Add, [bool]$DryRun = $false) {
    (Update-PzModsLine $ProfileDir 'servertest' $Ids $Add '[t]' $DryRun *>&1 | ForEach-Object { "$_" }) -join "`n"
}

Test 'Update-PzModsLine: new ids go at the end, others keep order and form' {
    $p = New-TestSandbox
    New-TestServerIni $p '\B42Style; Other ;'
    $out = Update-Mods $p @('ModA', 'ModB') $true
    Assert-Equal '\B42Style;Other;ModA;ModB' (Get-TestModsLine $p)
    Assert-Match $out 'Mods=\\B42Style;Other;ModA;ModB'
}

Test 'Update-PzModsLine: an id already there, with or without \, is not added again' {
    $p = New-TestSandbox
    New-TestServerIni $p '\ModA;ModB'
    $out = Update-Mods $p @('ModA', 'ModB') $true
    Assert-Equal '\ModA;ModB' (Get-TestModsLine $p)
    Assert-Match $out 'already up to date'
}

# The game looks Mods= ids up in a HashMap (ChooseGameInfo.getModDetails, build 26486631): 'modb' isn't 'ModB'.
Test 'Update-PzModsLine: an id in another case is another mod, and is added' {
    $p = New-TestSandbox
    New-TestServerIni $p '\moda;modb'
    Update-Mods $p @('ModA', 'ModB') $true | Out-Null
    Assert-Equal '\moda;modb;ModA;ModB' (Get-TestModsLine $p)
}

Test 'Update-PzModsLine: adds to an empty Mods=' {
    $p = New-TestSandbox
    New-TestServerIni $p ''
    Update-Mods $p @('ModA') $true | Out-Null
    Assert-Equal 'ModA' (Get-TestModsLine $p)
}

Test 'Update-PzModsLine: removes ids, with or without \, only in their own case' {
    $p = New-TestSandbox
    New-TestServerIni $p 'Keep;\ModA;ModB;MODB;Last'
    Update-Mods $p @('ModA', 'ModB') $false | Out-Null
    Assert-Equal 'Keep;MODB;Last' (Get-TestModsLine $p)
}

Test 'Update-PzModsLine: removing an id that is not there changes nothing' {
    $p = New-TestSandbox
    New-TestServerIni $p 'Keep'
    $before = Get-TestFile "$p\Server\servertest.ini"
    $out = Update-Mods $p @('Gone') $false
    Assert-Equal $before (Get-TestFile "$p\Server\servertest.ini")
    Assert-Match $out 'already up to date'
}

Test 'Update-PzModsLine: only the Mods= line changes; BOM and CRLF kept' {
    $p = New-TestSandbox
    New-TestServerIni $p 'A' -Bom
    Update-Mods $p @('B') $true | Out-Null
    $bytes = [IO.File]::ReadAllBytes("$p\Server\servertest.ini")
    Assert-Equal @(0xEF, 0xBB, 0xBF) @($bytes[0..2]) 'BOM'
    $text = [Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
    Assert-Equal "PVP=true`r`nMods=A;B`r`nMap=Muldraugh, KY`r`nWorkshopItems=`r`n" $text
}

Test 'Update-PzModsLine: no BOM stays no BOM; LF stays LF' {
    $p = New-TestSandbox
    New-TestServerIni $p 'A' -Newline "`n"
    Update-Mods $p @('B') $true | Out-Null
    $bytes = [IO.File]::ReadAllBytes("$p\Server\servertest.ini")
    Assert-Equal "PVP=true`nMods=A;B`nMap=Muldraugh, KY`nWorkshopItems=`n" ([Text.Encoding]::UTF8.GetString($bytes))
}

Test 'Update-PzModsLine: -DryRun writes nothing' {
    $p = New-TestSandbox
    New-TestServerIni $p 'A'
    $before = Get-TestFile "$p\Server\servertest.ini"
    $out = Update-Mods $p @('B') $true $true
    Assert-Equal $before (Get-TestFile "$p\Server\servertest.ini")
    Assert-Match $out 'Would change .*Mods=A -> Mods=A;B'
}

Test 'Update-PzModsLine: no ini is a warning' {
    $p = New-TestSandbox
    $out = Update-Mods $p @('A') $true
    Assert-Match $out 'No .*servertest\.ini \(start the server once'
    Assert-Missing "$p\Server\servertest.ini"
}

Test 'Update-PzModsLine: two Mods= lines, or none, is a warning and no change' {
    $p = New-TestSandbox
    Set-TestFile "$p\Server\servertest.ini" "Mods=A`r`nMods=B`r`n"
    $out = Update-Mods $p @('C') $true
    Assert-Match $out 'has 2 Mods= lines, expected 1'
    Assert-Equal "Mods=A`r`nMods=B`r`n" (Get-TestFile "$p\Server\servertest.ini")
    Set-TestFile "$p\Server\servertest.ini" "PVP=true`r`n ModsX=`r`n"
    Assert-Match (Update-Mods $p @('C') $true) 'has 0 Mods= lines'
}

Test 'Update-PzModsLine: ignores WorkshopItems= and indented Mods=' {
    $p = New-TestSandbox
    Set-TestFile "$p\Server\servertest.ini" "WorkshopItems=1`r`n  Mods=X`r`nMods=A`r`n"
    Update-Mods $p @('B') $true | Out-Null
    Assert-Equal "WorkshopItems=1`r`n  Mods=X`r`nMods=A;B`r`n" (Get-TestFile "$p\Server\servertest.ini")
}

Test 'Update-PzModsLine: a running server keeps its ini as it is' {
    $p = New-TestSandbox
    New-TestServerIni $p 'A'
    Start-TestProcess 'java.exe' "-Ddebug zombie.network.GameServer -cachedir=$p\ -servername servertest" | Out-Null
    $out = Update-Mods $p @('B') $true
    Assert-Equal 'A' (Get-TestModsLine $p)
    Assert-Match $out 'is running and would overwrite its ini.*Mods=A;B'
}

Test 'Test-PzServerRunning: matches the profile on the command line, quoted or not' {
    $p = New-TestSandbox
    Assert-False (Test-PzServerRunning $p) 'no server yet'
    Start-TestProcess 'java.exe' "zombie.network.GameServer `"-cachedir=$p`"" | Out-Null
    Assert-True (Test-PzServerRunning $p) 'quoted'
    Assert-True (Test-PzServerRunning $p.ToUpperInvariant()) 'case'
    Assert-False (Test-PzServerRunning "$p-other") 'another profile'
}

Test 'Test-PzServerRunning: not a client, nor a profile whose name only starts the same' {
    $p = New-TestSandbox
    Start-TestProcess 'java.exe' "zombie.gameStates.MainScreenState -cachedir=$p" | Out-Null
    Start-TestProcess 'java.exe' "zombie.network.GameServer -cachedir=$p-2" | Out-Null
    Assert-False (Test-PzServerRunning $p)
}

Complete-Tests
