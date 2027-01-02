# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Link-PzWorkshopMods.ps1, run against a fake Steam library and throwaway profiles.

. (Join-Path $PSScriptRoot 'TestLib.ps1')

# The script finds Workshop items through Steam's libraries. The tests run a copy of the scripts whose
# Get-PzSteamLibraries returns only a fake library (PZTEST_STEAM_LIBRARY), so the real Steam folders are never read.
$StubScripts = New-TestDir (Join-Path (New-TestSandbox) 'scripts')
Copy-Item -Path (Join-Path $ScriptsDir '*.ps1') -Destination $StubScripts
Add-Content -LiteralPath (Join-Path $StubScripts 'PzPaths.ps1') -Encoding ASCII -Value @'

# Test stub (tests\test_Link-PzWorkshopMods.ps1): only the fake Steam library.
function Get-PzSteamLibraries { @($env:PZTEST_STEAM_LIBRARY) }
'@

function Invoke-Link([hashtable]$Params) {
    Invoke-TestScript (Join-Path $StubScripts 'Link-PzWorkshopMods.ps1') $Params
}

# A fresh fake Steam library for this test.
function New-FakeSteam {
    $env:PZTEST_STEAM_LIBRARY = New-TestDir (Join-Path (New-TestSandbox) 'SteamLibrary')
    $env:PZTEST_STEAM_LIBRARY
}

# A downloaded Workshop item in the fake library. $Mods maps each mod folder name to its mod.info id.
function New-FakeItem([string]$ItemId, [hashtable]$Mods) {
    $item = Join-Path $env:PZTEST_STEAM_LIBRARY "steamapps\workshop\content\108600\$ItemId"
    foreach ($folder in $Mods.Keys) { New-TestModFolder "$item\mods\$folder" $Mods[$folder] }
    $item
}

# Profiles, a fake library, and item 111 with folder TotalImmersiveChatSystem (id TICS) and Plain (id Plain).
function New-Setup {
    $s = @{ Prof = (New-TestDevProfiles); Steam = (New-FakeSteam) }
    $s.Item = New-FakeItem '111' @{ TotalImmersiveChatSystem = 'TICS'; Plain = 'Plain' }
    $s.A = $s.Prof['PZ-Dev-NoSteam-A']
    $s.Server = $s.Prof['PZ-Dev-Server-NoSteam']
    $s
}

# --- Link ----------------------------------------------------------------------------------------------

Test 'links every mod of the item into clients A, B and the non-Steam server' {
    $s = New-Setup
    New-TestServerIni $s.Server 'Existing'
    Assert-Ok (Invoke-Link @{ ItemId = '111' })
    foreach ($p in 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-Server-NoSteam') {
        foreach ($folder in 'TotalImmersiveChatSystem', 'Plain') {
            $link = "$($s.Prof[$p])\mods\$folder"
            Assert-True (Test-Junction $link) "$link is a junction"
            Assert-Equal "$($s.Item)\mods\$folder" (Get-Item -LiteralPath $link).Target
        }
    }
    Assert-Missing "$($s.Prof['PZ-Dev'])\mods"
    Assert-Missing "$($s.Prof['PZ-Dev-Server'])\mods"
    Assert-Equal 'Existing;Plain;TICS' (Get-TestModsLine $s.Server)
}

Test 'linking again: up to date, nothing added twice' {
    $s = New-Setup
    New-TestServerIni $s.Server ''
    Assert-Ok (Invoke-Link @{ ItemId = '111' })
    $r = Invoke-Link @{ ItemId = '111' }
    Assert-Ok $r
    Assert-Match $r.Text 'TotalImmersiveChatSystem \(id TICS, item 111\): linked, up to date'
    Assert-Equal 'Plain;TICS' (Get-TestModsLine $s.Server)
}

Test 'a missing profile folder is skipped with a warning' {
    $s = New-Setup
    Remove-TestTree (New-Object IO.DirectoryInfo $s.Prof['PZ-Dev-NoSteam-B'])
    $r = Invoke-Link @{ ItemId = '111' }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") "PZ-Dev-NoSteam-B' doesn't exist"
    Assert-Missing $s.Prof['PZ-Dev-NoSteam-B']
    Assert-True (Test-Junction "$($s.A)\mods\Plain")
}

Test 'client C too when its folder exists' {
    $s = New-Setup
    $c = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-C"
    Assert-Ok (Invoke-Link @{ ItemId = '111' })
    Assert-True (Test-Junction "$c\mods\Plain")
}

Test '-ModId matches the folder name or the mod.info id' {
    $s = New-Setup
    New-TestServerIni $s.Server ''
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'TICS'; CacheDir = $s.Server })
    Assert-True (Test-Junction "$($s.Server)\mods\TotalImmersiveChatSystem")
    Assert-Missing "$($s.Server)\mods\Plain"
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.Server })
    Assert-Equal 'TICS;Plain' (Get-TestModsLine $s.Server)
    Assert-Failed (Invoke-Link @{ ItemId = '111'; ModId = 'Nope' }) 'has no mods matching -ModId'
}

Test '-ModId: an id matches only in its own case; a folder name in any case' {
    $s = New-Setup
    Assert-Failed (Invoke-Link @{ ItemId = '111'; ModId = 'tics'; CacheDir = $s.A }) 'has no mods matching -ModId'
    Assert-Missing "$($s.A)\mods\TotalImmersiveChatSystem"
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'totalimmersivechatsystem'; CacheDir = $s.A })
    Assert-True (Test-Junction "$($s.A)\mods\TotalImmersiveChatSystem")
    Assert-Missing "$($s.A)\mods\Plain"
}

Test 'item ids: digits only, and downloaded' {
    New-Setup | Out-Null
    Assert-Failed (Invoke-Link @{ ItemId = '..\111' }) "isn't a Workshop item id"
    Assert-Failed (Invoke-Link @{ ItemId = '222' }) "Workshop item 222 isn't downloaded"
    New-TestDir "$env:PZTEST_STEAM_LIBRARY\steamapps\workshop\content\108600\333\mods" | Out-Null
    Assert-Failed (Invoke-Link @{ ItemId = '333' }) 'Workshop item 333 has no mods'
}

Test '-DryRun changes nothing' {
    $s = New-Setup
    New-TestServerIni $s.Server ''
    $r = Invoke-Link @{ ItemId = '111'; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text 'Plain \(item 111\): link ->'
    Assert-Missing "$($s.A)\mods"
    Assert-Equal '' (Get-TestModsLine $s.Server)
}

Test 'refuses a target in the play profile' {
    New-Setup | Out-Null
    Assert-Failed (Invoke-Link @{ ItemId = '111'; CacheDir = "$env:USERPROFILE\Zomboid" }) 'inside the play profile'
    Assert-Failed (Invoke-Link @{ List = $true; CacheDir = "$env:USERPROFILE\Zomboid\x" }) 'inside the play profile'
}

# --- What's already there ---------------------------------------------------------------------------

Test 'a folder it did not make is left alone; -Force moves it to mods-backup-*' {
    $s = New-Setup
    New-TestServerIni $s.Server 'Plain'
    New-TestModFolder "$($s.Server)\mods\Plain" 'Plain' 'return "dev"'
    $r = Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.Server }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'Plain is a folder not made by this script. Skipped'
    Assert-False (Test-Junction "$($s.Server)\mods\Plain")

    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.Server; Force = $true })
    Assert-True (Test-Junction "$($s.Server)\mods\Plain")
    $backup = @(Get-ChildItem -LiteralPath $s.Server -Directory -Filter 'mods-backup-*')
    Assert-Equal 1 $backup.Count 'one backup folder'
    Assert-Equal 'return "dev"' (Get-TestFile "$($backup[0].FullName)\Plain\common\media\lua\shared\Test.lua")
    Assert-Equal 'Plain' (Get-TestModsLine $s.Server)
}

Test 'a link elsewhere is left alone; -Force replaces only the link' {
    $s = New-Setup
    $elsewhere = Join-Path (New-TestSandbox) 'Elsewhere'
    New-TestModFolder $elsewhere 'Plain'
    New-TestJunction "$($s.A)\mods\Plain" $elsewhere
    $r = Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A }
    Assert-Match ($r.Warnings -join "`n") 'is a link to .*Elsewhere not made by this script'
    Assert-Equal $elsewhere (Get-Item -LiteralPath "$($s.A)\mods\Plain").Target
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A; Force = $true })
    Assert-Equal "$($s.Item)\mods\Plain" (Get-Item -LiteralPath "$($s.A)\mods\Plain").Target
    Assert-Exists "$elsewhere\42\mod.info"
}

# --- -Copy ---------------------------------------------------------------------------------------------

Test '-Copy: a marked copy; a later run mirrors Steam''s changes' {
    $s = New-Setup
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A; Copy = $true })
    $dst = "$($s.A)\mods\Plain"
    Assert-False (Test-Junction $dst)
    Assert-Equal '111' (Get-TestFile "$dst\.pz-tools-workshop-item")
    Assert-Exists "$dst\42\mod.info"
    Set-TestFile "$($s.Item)\mods\Plain\common\media\lua\shared\Test.lua" 'return "updated"'
    Set-TestFile "$($s.Item)\mods\Plain\common\New.lua" 'x'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A; Copy = $true })
    Assert-Equal 'return "updated"' (Get-TestFile "$dst\common\media\lua\shared\Test.lua")
    Assert-Exists "$dst\common\New.lua"
    Assert-Equal '111' (Get-TestFile "$dst\.pz-tools-workshop-item")
    Assert-Missing "$($s.Item)\mods\Plain\.pz-tools-workshop-item"
}

Test 'switching between link and copy replaces what it made, never Steam''s files' {
    $s = New-Setup
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A })
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A; Copy = $true })
    Assert-False (Test-Junction "$($s.A)\mods\Plain")
    Assert-Exists "$($s.Item)\mods\Plain\42\mod.info"
    Assert-Missing "$($s.Item)\mods\Plain\.pz-tools-workshop-item"
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A })
    Assert-True (Test-Junction "$($s.A)\mods\Plain")
    Assert-Exists "$($s.Item)\mods\Plain\42\mod.info"
    Assert-Equal 0 @(Get-ChildItem -LiteralPath $s.A -Filter 'mods-backup-*').Count 'no backup'
}

# --- -Remove -------------------------------------------------------------------------------------------

Test '-Remove: takes out the links and their ids, keeps Steam''s files and other entries' {
    $s = New-Setup
    New-TestServerIni $s.Server 'Before'
    Assert-Ok (Invoke-Link @{ ItemId = '111' })
    New-TestModFolder "$($s.Server)\mods\Other" 'Other'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; Remove = $true })
    foreach ($p in 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-Server-NoSteam') {
        Assert-Missing "$($s.Prof[$p])\mods\Plain"
        Assert-Missing "$($s.Prof[$p])\mods\TotalImmersiveChatSystem"
    }
    Assert-Exists "$($s.Item)\mods\Plain\42\mod.info"
    Assert-Exists "$($s.Server)\mods\Other\42\mod.info"
    Assert-Equal 'Before' (Get-TestModsLine $s.Server)
}

Test '-Remove: takes out copies too' {
    $s = New-Setup
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A; Copy = $true })
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A; Remove = $true })
    Assert-Missing "$($s.A)\mods\Plain"
    Assert-Missing "$($s.A)\mods\TotalImmersiveChatSystem"
}

Test '-Remove: an id that a folder still there has stays in Mods=' {
    $s = New-Setup
    New-TestServerIni $s.Server ''
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server })
    New-TestModFolder "$($s.Server)\mods\PlainDev" 'Plain'   # a dev copy with the same id
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server; Remove = $true })
    Assert-Equal 'Plain' (Get-TestModsLine $s.Server)
}

Test '-Remove: a folder still there whose id differs only in case doesn''t keep the id in Mods=' {
    $s = New-Setup
    New-TestServerIni $s.Server ''
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server })
    New-TestModFolder "$($s.Server)\mods\PlainDev" 'plain'   # another mod to the game
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server; Remove = $true })
    Assert-Equal '' (Get-TestModsLine $s.Server)
}

Test '-Remove: a folder it did not make stays; -Force -ModId moves it to mods-backup-*' {
    $s = New-Setup
    New-TestModFolder "$($s.A)\mods\Plain" 'Plain'
    $r = Invoke-Link @{ ItemId = '111'; CacheDir = $s.A; Remove = $true }
    Assert-Ok $r
    Assert-Match $r.Text 'nothing from item 111'
    Assert-Exists "$($s.A)\mods\Plain\42\mod.info"
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A; Remove = $true; Force = $true })
    Assert-Missing "$($s.A)\mods\Plain"
    Assert-Equal 1 @(Get-ChildItem -LiteralPath $s.A -Directory -Filter 'mods-backup-*').Count 'one backup folder'
}

Test '-Remove: takes a stale id out of Mods= when the item has no folder there' {
    $s = New-Setup
    New-TestServerIni $s.Server 'TICS;Keep'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server; Remove = $true })
    Assert-Equal 'Keep' (Get-TestModsLine $s.Server)
}

Test '-Remove: a broken link of an item Steam no longer has' {
    $s = New-Setup
    New-TestServerIni $s.Server 'Keep'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.Server })
    Assert-Equal 'Keep;Plain' (Get-TestModsLine $s.Server)
    Remove-TestTree (New-Object IO.DirectoryInfo $s.Item)   # unsubscribed
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server; Remove = $true })
    Assert-Missing "$($s.Server)\mods\Plain"
    Assert-Equal 'Keep' (Get-TestModsLine $s.Server)
}

Test '-Remove -ModId: a broken link whose folder name isn''t its id' {
    $s = New-Setup
    New-TestServerIni $s.Server 'Keep'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'TICS'; CacheDir = $s.Server })
    Assert-Equal 'Keep;TICS' (Get-TestModsLine $s.Server)
    Remove-TestTree (New-Object IO.DirectoryInfo $s.Item)   # unsubscribed
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'TICS'; CacheDir = $s.Server; Remove = $true })
    Assert-Equal 'Keep' (Get-TestModsLine $s.Server)
    Assert-Missing "$($s.Server)\mods\TotalImmersiveChatSystem"
}

Test '-Remove -ModId: a broken link goes, but a dev folder with that id keeps it in Mods=' {
    $s = New-Setup
    New-TestServerIni $s.Server 'Keep'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'TICS'; CacheDir = $s.Server })
    New-TestModFolder "$($s.Server)\mods\TICSDev" 'TICS'
    Remove-TestTree (New-Object IO.DirectoryInfo $s.Item)   # unsubscribed
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'TICS'; CacheDir = $s.Server; Remove = $true })
    Assert-Missing "$($s.Server)\mods\TotalImmersiveChatSystem"
    Assert-Exists "$($s.Server)\mods\TICSDev\42\mod.info"
    Assert-Equal 'Keep;TICS' (Get-TestModsLine $s.Server)
}

Test '-Remove -DryRun changes nothing' {
    $s = New-Setup
    New-TestServerIni $s.Server ''
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server })
    $r = Invoke-Link @{ ItemId = '111'; CacheDir = $s.Server; Remove = $true; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text 'remove link'
    Assert-True (Test-Junction "$($s.Server)\mods\Plain")
    Assert-Equal 'Plain;TICS' (Get-TestModsLine $s.Server)
}

# --- -List ---------------------------------------------------------------------------------------------

# --- Active mods of the dev client profiles ---------------------------------------------------------------

Test 'turns the mods on in clients A, B, and C, and -Remove turns them off' {
    $s = New-Setup
    $c = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-C"
    $clients = $s.A, $s.Prof['PZ-Dev-NoSteam-B'], $c
    foreach ($p in $clients + $s.Server) { New-TestDefaultMods $p 'Existing' }
    Assert-Ok (Invoke-Link @{ ItemId = '111' })
    Assert-Ok (Invoke-Link @{ ItemId = '111' })   # again: nothing added twice
    foreach ($p in $clients) { Assert-Equal 'Existing;Plain;TICS' (Get-TestDefaultMods $p) $p }
    Assert-Equal 'Existing' (Get-TestDefaultMods $s.Server) 'server profile'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; Remove = $true; ModId = 'TICS' })
    foreach ($p in $clients) { Assert-Equal 'Existing;Plain' (Get-TestDefaultMods $p) "$p -Remove -ModId" }
    Assert-Ok (Invoke-Link @{ ItemId = '111'; Remove = $true })
    foreach ($p in $clients) { Assert-Equal 'Existing' (Get-TestDefaultMods $p) "$p -Remove" }
}

Test 'active mods: PZ-Dev when -CacheDir names it; no other folder' {
    $s = New-Setup
    $custom = New-TestDir (Join-Path (New-TestSandbox) 'Custom')
    foreach ($p in $s.Prof['PZ-Dev'], $custom) { New-TestDefaultMods $p }
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.Prof['PZ-Dev'], $custom; Copy = $true })
    Assert-Equal 'Plain;TICS' (Get-TestDefaultMods $s.Prof['PZ-Dev'])
    Assert-Equal '' (Get-TestDefaultMods $custom)
}

Test 'active mods follow the folder there: one it did not make isn''t turned on, nor off' {
    $s = New-Setup
    New-TestModFolder "$($s.A)\mods\Plain" 'Plain'
    New-TestDefaultMods $s.A
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A })
    Assert-Equal 'TICS' (Get-TestDefaultMods $s.A)
    New-TestDefaultMods $s.A 'Plain', 'TICS'
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A; Remove = $true })
    Assert-Equal 'Plain' (Get-TestDefaultMods $s.A)
}

Test '-Remove: in the Steam profiles, an id that a mod in Workshop\ has stays on' {
    $s = New-Setup
    $game = $s.Prof['PZ-Dev']
    $server = $s.Prof['PZ-Dev-Server']
    New-TestDefaultMods $game 'Keep'
    New-TestServerIni $server 'Keep'
    foreach ($p in $game, $server) { New-TestModFolder "$p\Workshop\my-repo\Contents\mods\DevFolder" 'Plain' }
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $game, $server })
    Assert-Equal 'Keep;Plain;TICS' (Get-TestDefaultMods $game)
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $game, $server; Remove = $true })
    foreach ($p in $game, $server) {
        Assert-Missing "$p\mods\Plain"
        Assert-Exists "$p\Workshop\my-repo\Contents\mods\DevFolder\42\mod.info"
    }
    Assert-Equal 'Keep;Plain' (Get-TestDefaultMods $game)
    Assert-Equal 'Keep;Plain' (Get-TestModsLine $server)
}

Test '-Remove: in the non-Steam profiles, a mod in Workshop\ doesn''t keep its id on' {
    $s = New-Setup
    New-TestDefaultMods $s.A
    New-TestServerIni $s.Server ''
    foreach ($p in $s.A, $s.Server) { New-TestModFolder "$p\Workshop\my-repo\Contents\mods\Plain" 'Plain' }
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A, $s.Server })
    Assert-Equal 'Plain;TICS' (Get-TestDefaultMods $s.A)
    Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A, $s.Server; Remove = $true })
    Assert-Equal '' (Get-TestDefaultMods $s.A)
    Assert-Equal '' (Get-TestModsLine $s.Server)
}

Test '-DryRun and -SkipModsLine leave the active mods alone, also with -Remove' {
    $s = New-Setup
    foreach ($switch in 'DryRun', 'SkipModsLine') {
        New-TestDefaultMods $s.A 'Existing'
        Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A; $switch = $true })
        Assert-Equal 'Existing' (Get-TestDefaultMods $s.A) $switch
        New-TestDefaultMods $s.A 'TICS'
        Assert-Ok (Invoke-Link @{ ItemId = '111'; CacheDir = $s.A; $switch = $true; Remove = $true })
        Assert-Equal 'TICS' (Get-TestDefaultMods $s.A) "$switch -Remove"
    }
}

Test '-List: each entry''s folder, mod.info id and what it is' {
    $s = New-Setup
    New-FakeItem '222' @{ Gone = 'GoneId' } | Out-Null
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'TICS'; CacheDir = $s.A })
    Assert-Ok (Invoke-Link @{ ItemId = '222'; CacheDir = $s.A })
    Assert-Ok (Invoke-Link @{ ItemId = '111'; ModId = 'Plain'; CacheDir = $s.A; Copy = $true })
    Remove-TestTree (New-Object IO.DirectoryInfo "$env:PZTEST_STEAM_LIBRARY\steamapps\workshop\content\108600\222")
    New-TestModFolder "$($s.A)\mods\DevMod" 'DevModId'
    Set-TestFile "$($s.A)\mods\default.txt" 'mods'
    New-TestDir "$($s.Server)\mods" | Out-Null
    $r = Invoke-Link @{ List = $true }
    Assert-Ok $r
    $t = $r.Text
    Assert-Match $t 'Target\s+ModId\s+What'
    Assert-Match $t 'TotalImmersiveChatSystem\s+TICS\s+link -> .*\\108600\\111\\mods\\TotalImmersiveChatSystem'
    Assert-Match $t 'Gone\s+-\s+BROKEN link -> .*\\108600\\222\\mods\\Gone'
    Assert-Match $t 'Plain\s+Plain\s+copy of Workshop item 111'
    Assert-Match $t 'DevMod\s+DevModId\s+folder'
    Assert-Match $t 'default\.txt\s+-\s+not a mod'
    Assert-Match $t 'PZ-Dev-NoSteam-B\\mods\n\s+\(no mods folder\)'
    Assert-Match $t 'PZ-Dev-Server-NoSteam\\mods\n\s+\(empty\)'
}

Complete-Tests
