# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Deploy-PzMods.ps1, run against throwaway repos and profiles.

. (Join-Path $PSScriptRoot 'TestLib.ps1')

function Invoke-Deploy([hashtable]$Params) { Invoke-TestScript 'Deploy-PzMods.ps1' $Params }

function New-TestRepos { New-TestDir (Join-Path (New-TestSandbox) 'repos') }

# A repos folder with MyRepo (mod folder FolderA, mod.info id IdA), committed.
function New-StandardRepo {
    $repos = New-TestRepos
    New-TestModRepo $repos 'MyRepo' @{ FolderA = 'IdA' } -Git | Out-Null
    $repos
}

# --- Deploy (Steam) --------------------------------------------------------------------------------

Test 'deploys Contents, workshop.txt and preview.png to the dev game and server profiles' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos }
    Assert-Ok $r
    foreach ($p in 'PZ-Dev', 'PZ-Dev-Server') {
        $dst = "$($prof[$p])\Workshop\MyRepo"
        Assert-Exists "$dst\Contents\mods\FolderA\42\mod.info"
        Assert-Exists "$dst\Contents\mods\FolderA\common\media\lua\shared\Test.lua"
        Assert-Exists "$dst\workshop.txt"
        Assert-Exists "$dst\preview.png"
        Assert-Missing "$dst\README.md"
        Assert-Missing "$dst\.git"
    }
    Assert-Missing "$($prof['PZ-Dev-NoSteam-A'])\mods"
    Assert-Missing "$($prof['PZ-Dev-Server-NoSteam'])\mods"
}

Test 'adds the mod.info id to the dev server Mods=, not to a client profile ini' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] 'Existing'
    New-TestServerIni $prof['PZ-Dev'] 'Existing'   # a client that hosted a game has one too
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    Assert-Equal 'Existing;IdA' (Get-TestModsLine $prof['PZ-Dev-Server'])
    Assert-Equal 'Existing' (Get-TestModsLine $prof['PZ-Dev'])
}

Test 'several repos and mod folders: every id goes in Mods=, in order' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    $repos = New-TestRepos
    New-TestModRepo $repos 'RepoOne' @{ One = 'IdOne' } -Git | Out-Null
    New-TestModRepo $repos 'RepoTwo' @{ TwoA = 'IdTwoA'; TwoB = 'IdTwoB' } -Git | Out-Null
    Assert-Ok (Invoke-Deploy @{ Mod = 'RepoOne', 'RepoTwo'; ReposRoot = $repos })
    Assert-Equal 'IdOne;IdTwoA;IdTwoB' (Get-TestModsLine $prof['PZ-Dev-Server'])
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\RepoTwo\Contents\mods\TwoB"
}

Test 'a mod folder without a mod.info id: warning, folder name in Mods=' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    $repos = New-TestRepos
    New-TestModRepo $repos 'MyRepo' @{ NoIdFolder = '' } -Git | Out-Null
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") "No id in a mod.info.*'NoIdFolder'"
    Assert-Equal 'NoIdFolder' (Get-TestModsLine $prof['PZ-Dev-Server'])
}

Test 'a redeploy mirrors: removed files go, changed files update' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    Set-TestFile "$repos\MyRepo\Contents\mods\FolderA\common\media\lua\shared\Extra.lua" 'x'
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    $dst = "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents\mods\FolderA\common\media\lua\shared"
    Assert-Exists "$dst\Extra.lua"
    Remove-Item -LiteralPath "$repos\MyRepo\Contents\mods\FolderA\common\media\lua\shared\Extra.lua"
    Set-TestFile "$repos\MyRepo\Contents\mods\FolderA\common\media\lua\shared\Test.lua" 'return 2'
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'uncommitted changes'
    Assert-Missing "$dst\Extra.lua"
    Assert-Equal 'return 2' (Get-TestFile "$dst\Test.lua")
}

Test '-DryRun writes nothing' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] 'Existing'
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; DryRun = $true }
    Assert-Ok $r
    Assert-Missing "$($prof['PZ-Dev'])\Workshop"
    Assert-Missing "$($prof['PZ-Dev-Server'])\Workshop"
    Assert-Equal 'Existing' (Get-TestModsLine $prof['PZ-Dev-Server'])
    Assert-Match $r.Text 'Would change .*Mods=Existing -> Mods=Existing;IdA'
}

Test '-SkipModsLine leaves Mods= alone' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] 'Existing'
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; SkipModsLine = $true })
    Assert-Equal 'Existing' (Get-TestModsLine $prof['PZ-Dev-Server'])
    Assert-Exists "$($prof['PZ-Dev-Server'])\Workshop\MyRepo"
}

# --- Active mods of the dev client profiles -------------------------------------------------------------

Test 'turns the mod on in the dev game profile, and -Remove turns it off' {
    $prof = New-TestDevProfiles
    New-TestDefaultMods $prof['PZ-Dev'] 'Existing'
    New-TestDefaultMods $prof['PZ-Dev-Server'] 'Existing'
    $save = "$($prof['PZ-Dev'])\Saves\Sandbox\One\mods.txt"
    Set-TestFile $save "VERSION = 1,`r`n`r`nmods`r`n{`r`n}`r`n"
    $before = Get-TestFile $save
    $repos = New-TestRepos
    New-TestModRepo $repos 'MyRepo' @{ FolderA = 'IdA'; FolderB = 'IdB' } -Git | Out-Null
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    Assert-Equal 'Existing;IdA;IdB' (Get-TestDefaultMods $prof['PZ-Dev'])
    Assert-Equal 'Existing' (Get-TestDefaultMods $prof['PZ-Dev-Server']) 'server profile'
    Assert-Equal $before (Get-TestFile $save) 'save'
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true })
    Assert-Equal 'Existing' (Get-TestDefaultMods $prof['PZ-Dev'])
}

Test '-DryRun and -SkipModsLine leave the active mods alone, also with -Remove' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    foreach ($switch in 'DryRun', 'SkipModsLine') {
        New-TestDefaultMods $prof['PZ-Dev'] 'Existing'
        Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; $switch = $true })
        Assert-Equal 'Existing' (Get-TestDefaultMods $prof['PZ-Dev']) $switch
        New-TestDefaultMods $prof['PZ-Dev'] 'IdA'
        Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; $switch = $true; Remove = $true })
        Assert-Equal 'IdA' (Get-TestDefaultMods $prof['PZ-Dev']) "$switch -Remove"
    }
}

Test '-NoSteam: turns the mod on in clients A, B, and C, and -Remove turns it off' {
    $prof = New-TestDevProfiles -NoSteamC
    $clients = 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-NoSteam-C'
    $others = 'PZ-Dev', 'PZ-Dev-Server-NoSteam'
    foreach ($p in $clients + $others) { New-TestDefaultMods $prof[$p] 'Existing' }
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true })
    foreach ($p in $clients) { Assert-Equal 'Existing;IdA' (Get-TestDefaultMods $prof[$p]) $p }
    foreach ($p in $others) { Assert-Equal 'Existing' (Get-TestDefaultMods $prof[$p]) $p }
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true; Remove = $true })
    foreach ($p in $clients) { Assert-Equal 'Existing' (Get-TestDefaultMods $prof[$p]) "$p -Remove" }
}

Test 'active mods do not change in a -CacheDir that is no dev client profile' {
    New-TestDevProfiles | Out-Null
    $custom = New-TestDir (Join-Path (New-TestSandbox) 'Custom')
    New-TestDefaultMods $custom 'Existing'
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $custom })
    Assert-Equal 'Existing' (Get-TestDefaultMods $custom)
}

Test '-ServerName picks the ini' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    Set-TestFile "$($prof['PZ-Dev-Server'])\Server\other.ini" "Mods=`r`n"
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; ServerName = 'other' })
    Assert-Equal "Mods=IdA`r`n" (Get-TestFile "$($prof['PZ-Dev-Server'])\Server\other.ini")
    Assert-Equal '' (Get-TestModsLine $prof['PZ-Dev-Server'])
    Assert-Failed (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; ServerName = '..\x' }) "isn't a server name"
}

Test '-CacheDir: only those profiles; Mods= only where one is a dev server profile' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    $custom = New-TestDir (Join-Path (New-TestSandbox) 'Custom')
    New-TestServerIni $custom ''
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $custom, "$($prof['PZ-Dev-Server'])\" })
    Assert-Exists "$custom\Workshop\MyRepo\workshop.txt"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop"
    Assert-Equal '' (Get-TestModsLine $custom)
    Assert-Equal 'IdA' (Get-TestModsLine $prof['PZ-Dev-Server'])
}

Test 'run with powershell -File, it finds the repos next to pz-tools' {
    # A copy of pz-tools in a sandbox, with a mod repo beside it, so the default -ReposRoot points into the sandbox.
    # -DryRun and -CacheDir keep the run inside the sandbox.
    $root = New-TestSandbox
    $tools = New-TestDir (Join-Path $root 'pz-tools')
    Copy-Item -Recurse -LiteralPath $ScriptsDir -Destination $tools
    [void](New-TestModRepo $root 'MyRepo' @{ FolderA = 'IdA' })
    $custom = New-TestDir (Join-Path $root 'Custom')
    $shell = (Get-Process -Id $PID).Path
    $ErrorActionPreference = 'Continue'
    $out = & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass `
        -File (Join-Path $tools 'scripts\Deploy-PzMods.ps1') 'MyRepo' -CacheDir $custom -DryRun 2>&1 | Out-String
    Assert-Equal 0 $LASTEXITCODE "exit code; output: $out"
    Assert-Match $out ([regex]::Escape("$custom\Workshop\MyRepo"))
    Assert-Missing "$custom\Workshop"
}

Test '-DevRoot: default profiles under another root' {
    $other = New-TestDir (Join-Path (New-TestSandbox) 'OtherRoot')
    New-TestDir "$other\PZ-Dev-Server" | Out-Null
    New-TestServerIni "$other\PZ-Dev-Server" ''
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; DevRoot = $other })
    Assert-Exists "$other\PZ-Dev\Workshop\MyRepo"
    Assert-Equal 'IdA' (Get-TestModsLine "$other\PZ-Dev-Server")
    Assert-Missing "$env:PZ_DEV_ROOT\PZ-Dev"
}

Test 'warns when the profile also has the mod in mods\' {
    $prof = New-TestDevProfiles
    New-TestDir "$($prof['PZ-Dev'])\mods\FolderA" | Out-Null
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'mods\\FolderA also exists: the profile has mod FolderA twice'
}

# --- Deploy -NoSteam ----------------------------------------------------------------------------------

Test '-NoSteam: each mod folder to mods\ of clients A, B and the non-Steam server' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server-NoSteam'] 'Existing'
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true })
    foreach ($p in 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-Server-NoSteam') {
        Assert-Exists "$($prof[$p])\mods\FolderA\42\mod.info"
        Assert-Missing "$($prof[$p])\mods\workshop.txt"
        Assert-Missing "$($prof[$p])\Workshop"
    }
    Assert-Missing "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-C"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop"
    Assert-Equal 'Existing;IdA' (Get-TestModsLine $prof['PZ-Dev-Server-NoSteam'])
}

Test '-NoSteam: client C too when its folder exists' {
    $prof = New-TestDevProfiles -NoSteamC
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true })
    Assert-Exists "$($prof['PZ-Dev-NoSteam-C'])\mods\FolderA\42\mod.info"
}

Test '-NoSteam: other mods in mods\ are left alone' {
    $prof = New-TestDevProfiles
    $a = $prof['PZ-Dev-NoSteam-A']
    New-TestModFolder "$a\mods\SomeoneElse" 'Else'
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true })
    Assert-Exists "$a\mods\SomeoneElse\42\mod.info"
}

Test '-NoSteam: warns when the profile also has Workshop\<repo>' {
    $prof = New-TestDevProfiles
    New-TestDir "$($prof['PZ-Dev-NoSteam-A'])\Workshop\MyRepo" | Out-Null
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'Workshop\\MyRepo also exists'
}

# --- -Ref ------------------------------------------------------------------------------------------------

Test '-Ref deploys the commit, not the working tree' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $lua = "$repos\MyRepo\Contents\mods\FolderA\common\media\lua\shared\Test.lua"
    Invoke-TestGit "$repos\MyRepo" tag v1 | Out-Null
    Set-TestFile $lua 'return 22'
    Invoke-TestGit "$repos\MyRepo" commit -q -am 'Second' | Out-Null
    Set-TestFile $lua 'return 3'   # uncommitted
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'v1'; CacheDir = $prof['PZ-Dev'] }
    Assert-Ok $r
    Assert-Match $r.Text "Deploying ref 'v1'"
    $dst = "$($prof['PZ-Dev'])\Workshop\MyRepo"
    Assert-Equal 'return 1' (Get-TestFile "$dst\Contents\mods\FolderA\common\media\lua\shared\Test.lua")
    Assert-Missing "$dst\README.md"
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'HEAD'; CacheDir = $prof['PZ-Dev'] })
    Assert-Equal 'return 22' (Get-TestFile "$dst\Contents\mods\FolderA\common\media\lua\shared\Test.lua")
}

# git archive stamps every file with the commit time, and robocopy skips a file whose size and time match: two
# commits with the same commit time (common after a rebase) and a same-size edit.
Test '-Ref: a same-size edit committed in the same second is deployed' {
    $prof = New-TestDevProfiles
    $saved = $env:GIT_COMMITTER_DATE
    $env:GIT_COMMITTER_DATE = '2026-12-01T12:00:00Z'
    try {
        $repos = New-StandardRepo
        $lua = "$repos\MyRepo\Contents\mods\FolderA\common\media\lua\shared\Test.lua"
        Invoke-TestGit "$repos\MyRepo" tag v1 | Out-Null
        Set-TestFile $lua 'return 2'
        Invoke-TestGit "$repos\MyRepo" commit -q -am 'Second' | Out-Null
    }
    finally { $env:GIT_COMMITTER_DATE = $saved }
    $dst = "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents\mods\FolderA\common\media\lua\shared\Test.lua"
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'v1'; CacheDir = $prof['PZ-Dev'] })
    Assert-Equal 'return 1' (Get-TestFile $dst) 'after v1'
    $head = @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'HEAD'; CacheDir = $prof['PZ-Dev'] }
    Assert-Ok (Invoke-Deploy ($head + @{ DryRun = $true }))
    Assert-Equal 'return 1' (Get-TestFile $dst) 'after HEAD -DryRun'
    Assert-Ok (Invoke-Deploy $head)
    Assert-Equal 'return 2' (Get-TestFile $dst) 'after HEAD'
}

# MyRepo whose FolderA mod.info has modversion=$Version, committed and tagged $Tag (annotated).
function New-VersionedRepo([string]$Version, [string]$Tag) {
    $repos = New-StandardRepo
    Set-TestFile "$repos\MyRepo\Contents\mods\FolderA\42\mod.info" "name=Test mod`r`nid=IdA`r`nmodversion=$Version`r`n"
    Invoke-TestGit "$repos\MyRepo" commit -q -am 'Version' | Out-Null
    Invoke-TestGit "$repos\MyRepo" tag -a $Tag -m $Tag | Out-Null
    $repos
}

function Get-VersionWarnings($Result) { @($Result.Warnings | Where-Object { $_ -match 'modversion=' }) }

Test '-Ref: a release tag that matches modversion= deploys without a warning' {
    $prof = New-TestDevProfiles
    $repos = New-VersionedRepo '1.2.0' 'v1.2.0'
    foreach ($ref in 'v1.2.0', 'refs/tags/v1.2.0') {
        $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = $ref; CacheDir = $prof['PZ-Dev'] }
        Assert-Ok $r
        Assert-Equal 0 (Get-VersionWarnings $r).Count "warnings for $ref`: $($r.Text)"
    }
}

Test '-Ref: a release tag that differs from modversion= warns, and still deploys' {
    $prof = New-TestDevProfiles
    $repos = New-VersionedRepo '1.0.0' 'v1.1.0'
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'v1.1.0'; CacheDir = $prof['PZ-Dev'] }
    Assert-Ok $r
    Assert-Match ((Get-VersionWarnings $r) -join "`n") `
        "\[MyRepo\] Ref 'v1\.1\.0' is release 1\.1\.0, but Contents\\mods\\FolderA has modversion=1\.0\.0"
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents\mods\FolderA\42\mod.info"
}

Test '-Ref: a release tag with no modversion= warns, with -DryRun too' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    Invoke-TestGit "$repos\MyRepo" tag v1.0.0 | Out-Null
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'v1.0.0'; CacheDir = $prof['PZ-Dev']
                          DryRun = $true }
    Assert-Ok $r
    Assert-Match ((Get-VersionWarnings $r) -join "`n") 'FolderA has no modversion='
}

Test '-Ref: no version check for a ref that is not a release tag, or without -Ref' {
    $prof = New-TestDevProfiles
    $repos = New-VersionedRepo '1.0.0' 'v1.1.0'
    Invoke-TestGit "$repos\MyRepo" branch version-two | Out-Null
    foreach ($ref in 'HEAD', 'version-two') {
        $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = $ref; CacheDir = $prof['PZ-Dev'] }
        Assert-Ok $r
        Assert-Equal 0 (Get-VersionWarnings $r).Count "warnings for $ref`: $($r.Text)"
    }
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }
    Assert-Ok $r
    Assert-Equal 0 (Get-VersionWarnings $r).Count
}

Test '-Ref: an unknown ref is an error' {
    New-TestDevProfiles | Out-Null
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Ref = 'no-such-ref' }
    Assert-Failed $r "Ref 'no-such-ref' not found"
}

# --- Guards -----------------------------------------------------------------------------------------------

Test 'refuses a target in the play profile, before writing anywhere' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    foreach ($bad in "$env:USERPROFILE\Zomboid", "$env:USERPROFILE\zomboid\Sub", "$env:USERPROFILE\Zomboid\") {
        $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'], $bad }
        Assert-Failed $r 'inside the play profile'
        Assert-Missing "$($prof['PZ-Dev'])\Workshop"
    }
    Assert-Missing "$env:USERPROFILE\Zomboid"
}

Test 'a profile next to the play profile is fine' {
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = "$env:USERPROFILE\Zomboid-Dev" })
    Assert-Exists "$env:USERPROFILE\Zomboid-Dev\Workshop\MyRepo"
}

Test 'refuses a mod name that is a path' {
    New-TestDevProfiles | Out-Null
    $repos = New-StandardRepo
    foreach ($bad in '..', '.', 'MyRepo\..', '..\MyRepo', 'C:MyRepo') {
        Assert-Failed (Invoke-Deploy @{ Mod = $bad; ReposRoot = $repos }) "isn't a mod id or a repo folder name"
    }
}

# --- -Mod by mod id ---------------------------------------------------------------------------------------

Test 'a mod id picks its repo' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'IdA'; ReposRoot = $repos; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text "\[MyRepo\] Mod id 'IdA' is in repo MyRepo"
    Assert-Match $r.Text ([regex]::Escape("$($prof['PZ-Dev'])\Workshop\MyRepo"))
    Assert-Ok (Invoke-Deploy @{ Mod = 'IdA'; ReposRoot = $repos })
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents\mods\FolderA\42\mod.info"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop\IdA"
    Assert-Equal 'IdA' (Get-TestModsLine $prof['PZ-Dev-Server'])
}

Test 'a mod id matches case; a repo folder name doesn''t' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'ida'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }
    Assert-Failed $r "\[ida\] No mod with that id .*Mod ids match case: did you mean IdA\?"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop"
    Assert-Ok (Invoke-Deploy @{ Mod = 'myrepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] })
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\workshop.txt"
}

Test 'ids that differ only in case pick different repos' {
    $prof = New-TestDevProfiles
    $repos = New-TestRepos
    New-TestModRepo $repos 'RepoOne' @{ One = 'Twin' } -Git | Out-Null
    New-TestModRepo $repos 'RepoTwo' @{ Two = 'twin' } -Git | Out-Null
    Assert-Ok (Invoke-Deploy @{ Mod = 'twin'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] })
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\RepoTwo"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop\RepoOne"
}

Test 'a mod folder without a mod.info id is picked by its folder name' {
    $prof = New-TestDevProfiles
    $repos = New-TestRepos
    New-TestModRepo $repos 'MyRepo' @{ NoIdFolder = '' } -Git | Out-Null
    Assert-Ok (Invoke-Deploy @{ Mod = 'NoIdFolder'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] })
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents\mods\NoIdFolder"
}

Test 'a repo given by its folder and by its ids deploys once' {
    $prof = New-TestDevProfiles
    $repos = New-TestRepos
    New-TestModRepo $repos 'MyRepo' @{ FolderA = 'IdA'; FolderB = 'IdB' } -Git | Out-Null
    $r = Invoke-Deploy @{ Mod = 'MyRepo', 'IdA', 'IdB'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }
    Assert-Ok $r
    Assert-Equal 1 ([regex]::Matches($r.Text, 'Deploying working tree')).Count "output: $($r.Text)"
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents\mods\FolderB"
}

Test 'a mod id goes before another repo''s folder name, with a warning' {
    $prof = New-TestDevProfiles
    $repos = New-TestRepos
    New-TestModRepo $repos 'Shadow' @{ ShadowMod = 'ShadowId' } -Git | Out-Null
    New-TestModRepo $repos 'Other' @{ OtherMod = 'Shadow' } -Git | Out-Null
    $r = Invoke-Deploy @{ Mod = 'Shadow'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") `
        "'Shadow' is also the folder of repo Shadow\. Mod ids go first: deploying Other"
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\Other"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop\Shadow"
    Assert-Ok (Invoke-Deploy @{ Mod = 'ShadowId'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] })
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\Shadow"
}

Test 'a mod id in two repos is an error, unless one of them has that folder name' {
    $prof = New-TestDevProfiles
    $repos = New-TestRepos
    New-TestModRepo $repos 'RepoOne' @{ One = 'Twin' } -Git | Out-Null
    New-TestModRepo $repos 'RepoTwo' @{ Two = 'Twin' } -Git | Out-Null
    $r = Invoke-Deploy @{ Mod = 'Twin'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }
    Assert-Failed $r "Mod id 'Twin' is in more than one repo: RepoOne, RepoTwo"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop"

    New-TestModRepo $repos 'Twin' @{ Three = 'Twin' } -Git | Out-Null
    Assert-Ok (Invoke-Deploy @{ Mod = 'Twin'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] })
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\Twin"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop\RepoOne"
}

Test 'an unknown name is checked before any repo deploys' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'IdA', 'NoSuchMod'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }
    Assert-Failed $r "\[NoSuchMod\] No mod with that id in a repo under"
    Assert-Missing "$($prof['PZ-Dev'])\Workshop"
}

Test '-Remove: a mod id picks its repo' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    Assert-Ok (Invoke-Deploy @{ Mod = 'IdA'; ReposRoot = $repos; Remove = $true })
    Assert-Missing "$($prof['PZ-Dev'])\Workshop\MyRepo"
    Assert-Missing "$($prof['PZ-Dev-Server'])\Workshop\MyRepo"
    Assert-Equal '' (Get-TestModsLine $prof['PZ-Dev-Server'])
}

Test '-NoSteam: a mod id picks its repo' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'IdA'; ReposRoot = $repos; NoSteam = $true })
    Assert-Exists "$($prof['PZ-Dev-NoSteam-A'])\mods\FolderA\42\mod.info"
}

Test 'a repo without Contents\mods, or with no mod folders, is an error' {
    New-TestDevProfiles | Out-Null
    $repos = New-TestRepos
    New-TestDir "$repos\NotAMod" | Out-Null
    Assert-Failed (Invoke-Deploy @{ Mod = 'NotAMod'; ReposRoot = $repos }) 'has no Contents\\mods folder'
    Assert-Failed (Invoke-Deploy @{ Mod = 'Missing'; ReposRoot = $repos }) 'has no Contents\\mods folder'
    New-TestDir "$repos\NotAMod\Contents\mods" | Out-Null
    Invoke-TestGit "$repos\NotAMod" init -q | Out-Null
    Assert-Failed (Invoke-Deploy @{ Mod = 'NotAMod'; ReposRoot = $repos }) 'has no mod folders'
}

Test 'refuses to drop the Workshop id from a deployed workshop.txt' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $deployed = "$($prof['PZ-Dev'])\Workshop\MyRepo\workshop.txt"
    Set-TestFile $deployed "id=123456`r`nversion=1`r`n"
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos }
    Assert-Failed $r 'has a Workshop id but the source'
    Assert-Match (Get-TestFile $deployed) 'id=123456'
    Assert-Missing "$($prof['PZ-Dev'])\Workshop\MyRepo\Contents"
}

Test 'deploys over a Workshop id when the repo has one too' {
    $prof = New-TestDevProfiles
    $repos = New-TestRepos
    New-TestModRepo $repos 'MyRepo' @{ FolderA = 'IdA' } -WorkshopId '123456' -Git | Out-Null
    Set-TestFile "$($prof['PZ-Dev'])\Workshop\MyRepo\workshop.txt" "id=123456`r`nold=1`r`n"
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    Assert-NotMatch (Get-TestFile "$($prof['PZ-Dev'])\Workshop\MyRepo\workshop.txt") 'old=1'
}

Test 'refuses to write through a link at Workshop\<repo> or its Contents' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $elsewhere = Join-Path (New-TestSandbox) 'Elsewhere'
    Set-TestFile "$elsewhere\keep.txt" 'keep'
    New-TestJunction "$($prof['PZ-Dev'])\Workshop\MyRepo" $elsewhere
    Assert-Failed (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] }) 'is a link'
    Assert-Exists "$elsewhere\keep.txt"
    Assert-Missing "$elsewhere\Contents"

    New-TestJunction "$($prof['PZ-Dev-Server'])\Workshop\MyRepo\Contents" $elsewhere
    Assert-Failed (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev-Server'] }) 'is a link'
    Assert-Exists "$elsewhere\keep.txt"
}

Test '-NoSteam: refuses to write through a link at mods\<ModId>' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $steam = Join-Path (New-TestSandbox) 'SteamCopy'
    Set-TestFile "$steam\keep.txt" 'keep'
    New-TestJunction "$($prof['PZ-Dev-NoSteam-A'])\mods\FolderA" $steam
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true }
    Assert-Failed $r 'is a link'
    Assert-Exists "$steam\keep.txt"
    Assert-Missing "$steam\42"
}

# --- -Remove ---------------------------------------------------------------------------------------------

Test '-Remove: deletes Workshop\<repo> and takes the id out of Mods=' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] 'Before'
    $repos = New-StandardRepo
    New-TestModRepo $repos 'OtherRepo' @{ Other = 'IdOther' } -Git | Out-Null
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo', 'OtherRepo'; ReposRoot = $repos })
    Assert-Equal 'Before;IdA;IdOther' (Get-TestModsLine $prof['PZ-Dev-Server'])
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true })
    foreach ($p in 'PZ-Dev', 'PZ-Dev-Server') {
        Assert-Missing "$($prof[$p])\Workshop\MyRepo"
        Assert-Exists "$($prof[$p])\Workshop\OtherRepo\workshop.txt"
    }
    Assert-Equal 'Before;IdOther' (Get-TestModsLine $prof['PZ-Dev-Server'])
}

Test '-Remove: a link inside the deployed copy goes, its target stays; read-only files go' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev'] })
    $dst = "$($prof['PZ-Dev'])\Workshop\MyRepo"
    $outside = Join-Path (New-TestSandbox) 'Outside'
    Set-TestFile "$outside\keep.txt" 'keep'
    New-TestJunction "$dst\Contents\mods\FolderA\linked" $outside
    (Get-Item -LiteralPath "$dst\workshop.txt").Attributes = 'ReadOnly'
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; CacheDir = $prof['PZ-Dev']; Remove = $true })
    Assert-Missing $dst
    Assert-Exists "$outside\keep.txt"
}

Test '-Remove -NoSteam: deletes only mods\<ModId> of the repo' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server-NoSteam'] 'Linked'
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true })
    $a = $prof['PZ-Dev-NoSteam-A']
    $steamItem = Join-Path (New-TestSandbox) 'SteamItem'
    New-TestModFolder $steamItem 'Linked'
    New-TestJunction "$a\mods\Linked" $steamItem
    New-TestModFolder "$a\mods\Manual" 'Manual'
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; NoSteam = $true; Remove = $true })
    foreach ($p in 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-Server-NoSteam') {
        Assert-Missing "$($prof[$p])\mods\FolderA"
    }
    Assert-True (Test-Junction "$a\mods\Linked")
    Assert-Exists "$steamItem\42\mod.info"
    Assert-Exists "$a\mods\Manual\42\mod.info"
    Assert-Equal 'Linked' (Get-TestModsLine $prof['PZ-Dev-Server-NoSteam'])
}

Test '-Remove: refuses when a deployed workshop.txt has a Workshop id the repo lacks, before removing any' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    Set-TestFile "$($prof['PZ-Dev-Server'])\Workshop\MyRepo\workshop.txt" "id=99`r`n"
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true }
    Assert-Failed $r 'has a Workshop id but the repo'
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\workshop.txt"
    Assert-Exists "$($prof['PZ-Dev-Server'])\Workshop\MyRepo\workshop.txt"
}

Test '-Remove: refuses to delete through a link' {
    $prof = New-TestDevProfiles
    $repos = New-StandardRepo
    $elsewhere = Join-Path (New-TestSandbox) 'Elsewhere'
    Set-TestFile "$elsewhere\keep.txt" 'keep'
    New-TestJunction "$($prof['PZ-Dev'])\Workshop\MyRepo" $elsewhere
    Assert-Failed (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true }) 'is a link'
    Assert-Exists "$elsewhere\keep.txt"
}

Test '-Remove -DryRun deletes nothing' {
    $prof = New-TestDevProfiles
    New-TestServerIni $prof['PZ-Dev-Server'] ''
    $repos = New-StandardRepo
    Assert-Ok (Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos })
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text 'Would remove'
    Assert-Exists "$($prof['PZ-Dev'])\Workshop\MyRepo\workshop.txt"
    Assert-Equal 'IdA' (Get-TestModsLine $prof['PZ-Dev-Server'])
}

Test '-Remove: says so when nothing is deployed' {
    New-TestDevProfiles | Out-Null
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true }
    Assert-Ok $r
    Assert-Match $r.Text 'Not deployed'
}

Test '-Remove with -Ref is an error' {
    New-TestDevProfiles | Out-Null
    $repos = New-StandardRepo
    $r = Invoke-Deploy @{ Mod = 'MyRepo'; ReposRoot = $repos; Remove = $true; Ref = 'HEAD' }
    Assert-Failed $r '-Ref has no effect'
}

Complete-Tests
