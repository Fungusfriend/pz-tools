# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.2.0

<#
.SYNOPSIS
  Deploy Project Zomboid mod repos into the DEV game and dev server profiles (-cachedir), never the play profile.

.DESCRIPTION
  Each repo root must match the Workshop item layout:
    <repo>\Contents\mods\<ModId>\...
    <repo>\workshop.txt
    <repo>\preview.png
  Only Contents\, workshop.txt, and preview.png are deployed (whitelist), so .git, CI files,
  README etc. never reach the game or a Workshop upload.

  -Mod takes mod ids or repo folder names, e.g. ChatBubbleFix or chat-bubble-fix for the same repo. Mod ids are looked
  up first: the id= in the mod.info of each mod folder under a repo's Contents\mods (the folder name for one with no
  id), read from the working tree, also with -Ref. Ids match case; folder names don't. A name that is the id of one
  repo's mod and the folder of another picks the repo with the id, with a warning. A repo is deployed whole, and once,
  whichever of its ids are given.


  Each mod goes to <CacheDir>\Workshop\<repo> for every CacheDir: by default the dev game profile and the
  dev dedicated server profile. The client and a Steam-mode server both load mods from there.

  -NoSteam is for the game and server started without Steam (-nosteam, -Dzomboid.steam=0), which read
  the mod folders in <CacheDir>\mods\ and ignore the Workshop folder. Each Contents\mods\<ModId> folder is
  mirrored to <CacheDir>\mods\<ModId>; workshop.txt and preview.png are not copied. The default targets are separate
  non-Steam profiles (clients A and B, client C if its folder exists, and a server), so a profile never
  holds the same mod in both places.

  -Remove undeploys instead: it deletes what a deploy of the same mods to the same profiles would write, i.e.
  <CacheDir>\Workshop\<repo>, or with -NoSteam each <CacheDir>\mods\<ModId> the repo's working tree has under
  Contents\mods. Nothing else in the profile is touched: other mods, the game's own files, and links made by
  Link-PzWorkshopMods.ps1 stay. A ModId the repo no longer has isn't removed; delete that folder by hand.
  It refuses to remove a deployed copy whose workshop.txt has a Workshop id the repo's workshop.txt lacks.

  For each target that is a dev server profile (PZ-Dev-Server, PZ-Dev-Server-NoSteam, or PZ-Dev-Dump-NoSteam under
  the dev root; the last only when -CacheDir names it),
  the mods' ids are also added to (or with -Remove, taken out of) the Mods= line of
  <CacheDir>\Server\<ServerName>.ini. An id is the id= in the mod's mod.info (the newest version folder's,
  else common\'s, else the top-level one), which the game goes by, not the folder name. New ids go at the end;
  other entries and their order stay. Skipped, with a warning, when the ini doesn't exist yet (start the server
  once) or that server is running: a running server writes its ini from memory and would undo the change.

  For each target that is a dev client profile (PZ-Dev, or PZ-Dev-NoSteam-A, -B, or -C under the dev root), the ids
  are also turned on (or with -Remove, off) in <CacheDir>\mods\default.txt, the list of active mods that the main
  menu's Mods screen edits and new single player games start with. Same rules: new ids at the end, the rest stays.
  Skipped, with a warning, when the file doesn't exist yet (start the game once) or a game with that profile is
  running. Existing saves don't change: each has its own list (Load, pick the save, then its mods). A client that
  joins a server loads the server's mods, whatever its own list says.

  -SkipModsLine leaves both Mods= and default.txt alone.

  With a -Ref that looks like a release tag (v followed by a digit, e.g. v1.2.0), it warns when a mod's mod.info
  (the same one as for the id) at that ref has no modversion=, or one that differs from the tag without its v.
  The deploy still goes ahead.

  Default profiles are under the dev root (see PzPaths.ps1): -DevRoot, else $env:PZ_DEV_ROOT, else C:\Development.

.EXAMPLE
  .\Deploy-PzMods.ps1 MyModA                    # working tree -> dev game and dev server profiles
  .\Deploy-PzMods.ps1 MyModAId                  # the same, picked by a mod id in its mod.info
  .\Deploy-PzMods.ps1 MyModA -CacheDir D:\Dev\PZ-Dev  # one profile, any path
  .\Deploy-PzMods.ps1 MyModA -Ref v1.2.0        # committed tag/branch/commit only (git archive)
  .\Deploy-PzMods.ps1 MyModA, MyModB -DryRun    # show what would change
  .\Deploy-PzMods.ps1 MyModA -NoSteam           # -> non-Steam client A, client B, and server profiles
  .\Deploy-PzMods.ps1 MyModA -DevRoot D:\Dev    # default profiles, under another root
  .\Deploy-PzMods.ps1 MyModA -NoSteam -Remove -DryRun  # show what undeploying from the non-Steam profiles deletes
#>
[CmdletBinding()]
param(
    # Mod ids (mod.info id=) or repo folder names; ids are looked up first.
    [Parameter(Mandatory, Position = 0)]
    [string[]]$Mod,

    # Git ref to deploy. Omit to deploy the working tree (including uncommitted edits).
    # With -Ref every file is copied again, also unchanged ones: git archive gives each file the commit time, so
    # robocopy can't tell files apart by size and time.
    [string]$Ref,

    # Folder containing the mod repos. Default: parent of the pz-tools folder this script lives in (it's in
    # pz-tools\scripts), so mod repos sit next to pz-tools (e.g. project-zomboid\MyModA). (Set below, not here:
    # run with powershell -File, Windows PowerShell 5.1 has no $PSScriptRoot yet while it fills in parameter
    # defaults.)
    [string]$ReposRoot,

    # Dev profiles, same values as the -cachedir launch option. Avoid spaces.
    # Default: the game and the dedicated server; with -NoSteam, the non-Steam clients A, B (C if its folder
    # exists), and server.
    [string[]]$CacheDir,

    # Deploy to <CacheDir>\mods\<ModId> for the game and server started without Steam.
    [switch]$NoSteam,

    # Folder holding the default dev profiles. Default: $env:PZ_DEV_ROOT, else C:\Development (PzPaths.ps1).
    # With -CacheDir, used only to tell which targets are the dev server profiles (for Mods=) or dev client
    # profiles (for their active mods).
    [string]$DevRoot,

    # Undeploy: delete the mods' deployed copies from the profiles instead of copying them.
    [switch]$Remove,

    # Server name (the -servername launch option) whose <ServerName>.ini gets the Mods= change.
    [string]$ServerName = 'servertest',

    # Don't change Mods= in the dev server profiles' ini, nor the dev client profiles' active mods.
    [switch]$SkipModsLine,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'PzPaths.ps1')
. (Join-Path $PSScriptRoot 'PzServerIni.ps1')
. (Join-Path $PSScriptRoot 'PzClientMods.ps1')

if ($Remove -and $Ref) { throw "-Ref has no effect with -Remove. Leave it out." }

if (-not $ReposRoot) { $ReposRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }

# A -Mod is a mod id or a repo folder name. The repo folder name is used in target paths (Workshop\<repo>): '..' or
# a path would point the mirror, or -Remove, at another folder.
foreach ($m in $Mod) {
    if ($m -notmatch '^[^\\/:*?"<>|]+$' -or $m -match '^\.+$') {
        throw "'$m' isn't a mod id or a repo folder name. Give a mod.info id or the name of a folder next to " +
              "pz-tools, e.g. MyModA."
    }
}

# --- Resolve each -Mod to a repo folder ---------------------------------------
# Mod ids first: the id= in the mod.info of each folder under a repo's Contents\mods (the folder name when it has
# none, as Mods= gets), read from the working tree, matching case. Then repo folder names, which, like any Windows
# folder name, ignore case. A repo is deployed whole, whichever of its ids is given, and once, however many of
# them are.
function Get-RepoModIds {
    $map = New-Object Collections.Hashtable   # id -> repo folder names; keys match case, unlike @{}
    if (-not (Test-Path -LiteralPath $ReposRoot -PathType Container)) { return $map }
    foreach ($repo in Get-ChildItem -LiteralPath $ReposRoot -Directory) {
        $mods = Join-Path $repo.FullName 'Contents\mods'
        if (-not (Test-Path -LiteralPath $mods -PathType Container)) { continue }
        foreach ($d in Get-ChildItem -LiteralPath $mods -Directory) {
            $id = Get-PzModInfoId $d.FullName
            if (-not $id) { $id = $d.Name }
            if (-not $map.ContainsKey($id)) { $map[$id] = @() }
            if ($map[$id] -notcontains $repo.Name) { $map[$id] += $repo.Name }
        }
    }
    $map
}

function Test-ModRepo([string]$Name) { Test-Path -LiteralPath (Join-Path $ReposRoot "$Name\Contents\mods") }

$idMap = Get-RepoModIds
$repoNames = @()
foreach ($m in $Mod) {
    $byId = @(if ($idMap.ContainsKey($m)) { $idMap[$m] })
    if ($byId.Count -eq 1) {
        $r = $byId[0]
        if ($r -ne $m) {
            Write-Host "[$r] Mod id '$m' is in repo $r"
            if (Test-ModRepo $m) {
                Write-Warning ("[$r] '$m' is also the folder of repo $m. Mod ids go first: deploying $r. " +
                               "Give $m's id to pick it.")
            }
        }
    }
    elseif ($byId.Count -gt 1 -and $byId -contains $m) { $r = $m }   # an id in several repos, one of them named so
    elseif ($byId.Count -gt 1) {
        throw "Mod id '$m' is in more than one repo: $($byId -join ', '). Give the repo folder name instead."
    }
    else {
        $r = $m
        if (-not (Test-ModRepo $r)) {
            $hint = @($idMap.Keys | Where-Object { $_ -eq $m } | Sort-Object)   # -eq ignores case
            $hint = if ($hint) { " Mod ids match case: did you mean $($hint -join ' or ')?" }
                    else { ' Wrong name or layout?' }
            throw "[$m] No mod with that id in a repo under $ReposRoot, and '$(Join-Path $ReposRoot $r)' has no " +
                  "Contents\mods folder.$hint"
        }
    }
    if ($repoNames -notcontains $r) { $repoNames += $r }   # -notcontains ignores case
}
$Mod = $repoNames

if (-not $CacheDir) {
    $root = Get-PzDevRoot $DevRoot
    if ($NoSteam) {
        $CacheDir = @(Get-PzNoSteamClients $root) + @(Get-PzDevPath $root NoSteamServer)
    }
    else {
        $CacheDir = @((Get-PzDevPath $root Game), (Get-PzDevPath $root Server))
    }
}

# --- Guard: never deploy into the play profile -------------------------------
# Every target is checked before anything is copied.
$playProfile = [IO.Path]::GetFullPath((Join-Path $env:USERPROFILE 'Zomboid')).TrimEnd('\')
$targets = @(foreach ($c in $CacheDir) {
    $t = [IO.Path]::GetFullPath($c).TrimEnd('\')
    if (($t + '\').StartsWith($playProfile + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "CacheDir '$t' is inside the play profile '$playProfile'. Refusing."
    }
    $t
})

# --- Dev profiles whose mod list changes: the servers' Mods=, the clients' active mods -----------
$serverTargets = @()
$clientTargets = @()
if (-not $SkipModsLine) {
    $serverTargets = @(Get-PzServerTargets $targets $DevRoot $ServerName)
    $clientTargets = @(Get-PzClientTargets $targets $DevRoot)
}

# A mirror into a junction or symbolic link would write into its target (e.g. Steam's Workshop download made
# available by Link-PzWorkshopMods.ps1) and /MIR would delete files there.
function Assert-NotLink([string]$Path, [string]$Name) {
    if (Test-PzReparsePoint $Path) {
        throw "[$Name] $Path is a link (to $(Get-PzLinkTarget $Path)). Refusing to write through it. " +
              "Remove it first, e.g. .\Link-PzWorkshopMods.ps1 <item id> -Remove."
    }
}

function Test-WorkshopId([string]$Path) {
    (Test-Path -LiteralPath $Path) -and
        (Select-String -LiteralPath $Path -Pattern '^\s*id\s*=\s*\d+' -Quiet)
}

# Deletes a folder tree. A junction or symbolic link inside it is removed as a link, never followed, so what
# it points to is kept. Remove-Item -Recurse (Windows PowerShell) can follow a junction, and .NET Framework's
# Directory.Delete(path, true) stops with "Access denied" at one, half done.
function Remove-PzTree([IO.DirectoryInfo]$Dir) {
    foreach ($e in $Dir.GetFileSystemInfos()) {
        $isLink = ($e.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
        $isDir  = ($e.Attributes -band [IO.FileAttributes]::Directory) -ne 0
        if ($isDir -and -not $isLink) { Remove-PzTree $e; continue }
        if ($isDir) { [IO.Directory]::Delete($e.FullName, $false); continue }   # the link only
        if ($e.Attributes -band [IO.FileAttributes]::ReadOnly) { $e.Attributes = 'Normal' }
        $e.Delete()
    }
    $Dir.Attributes = 'Directory'   # clears ReadOnly
    $Dir.Delete()
}

function Remove-Deployed([string]$Path, [string]$Name) {
    if (-not (Test-Path -LiteralPath $Path)) { Write-Host "[$Name] Not deployed: $Path"; return }
    if ($DryRun) { Write-Host "[$Name] Would remove $Path"; return }
    Write-Host "[$Name] Removing $Path"
    Remove-PzTree (New-Object IO.DirectoryInfo $Path)
}

if ($Remove) {
    # --- Undeploy --------------------------------------------------------------------
    # Check every mod and profile first, so a refusal leaves nothing half removed.
    $doomed = @()
    $undeployed = @()
    foreach ($m in $Mod) {
        $src = Join-Path $ReposRoot $m
        # ModIds come from the working tree, the same folders a deploy without -Ref writes.
        $modIds = @(Get-ChildItem -LiteralPath (Join-Path $src 'Contents\mods') -Directory |
                    Select-Object -ExpandProperty Name)
        if ($modIds.Count -eq 0) { throw "[$m] Contents\mods has no mod folders." }
        # Mods= takes the ids in their mod.info, which can differ from the folder names.
        $infoIds = @(foreach ($id in $modIds) { Resolve-PzModId (Join-Path $src "Contents\mods\$id") "[$m]" })
        $undeployed += @{ Name = $m; Ids = $infoIds }

        foreach ($target in $targets) {
            if ($NoSteam) {
                foreach ($id in $modIds) {
                    $dst = Join-Path $target "mods\$id"
                    Assert-NotLink $dst $m
                    $doomed += @{ Name = $m; Path = $dst }
                }
                continue
            }

            $dst = Join-Path $target "Workshop\$m"
            Assert-NotLink $dst $m
            Assert-NotLink (Join-Path $dst 'Contents') $m
            # The deployed workshop.txt may be the only copy of the Workshop item id (see the deploy guard).
            if ((Test-WorkshopId (Join-Path $dst 'workshop.txt')) -and
                -not (Test-WorkshopId (Join-Path $src 'workshop.txt'))) {
                throw "[$m] $dst\workshop.txt has a Workshop id but the repo's doesn't. " +
                      "Copy the id= line into the repo's workshop.txt and commit it, then remove."
            }
            $doomed += @{ Name = $m; Path = $dst }
        }
    }
    foreach ($d in $doomed) { Remove-Deployed $d.Path $d.Name }
    foreach ($u in $undeployed) {
        foreach ($s in $serverTargets) { Update-PzModsLine $s $ServerName $u.Ids $false "[$($u.Name)]" $DryRun }
        foreach ($c in $clientTargets) { Update-PzDefaultMods $c $u.Ids $false "[$($u.Name)]" $DryRun }
    }
    exit 0
}

foreach ($m in $Mod) {
    $src = Join-Path $ReposRoot $m
    $tmp = $null
    try {
        # --- Pick source: committed ref or working tree ----------------------
        if ($Ref) {
            git -C $src rev-parse --verify --quiet "$Ref^{commit}" | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "[$m] Ref '$Ref' not found." }

            $tmp = Join-Path ([IO.Path]::GetTempPath()) ("pzdeploy-" + [guid]::NewGuid())
            $zip = "$tmp.zip"
            git -C $src archive --format=zip -o $zip $Ref
            if ($LASTEXITCODE -ne 0) { throw "[$m] git archive failed." }
            Expand-Archive -LiteralPath $zip -DestinationPath $tmp
            Remove-Item -LiteralPath $zip
            $from = $tmp
            Write-Host "[$m] Deploying ref '$Ref'"
        }
        else {
            $from = $src
            $dirty = git -C $src status --porcelain
            if ($dirty) { Write-Warning "[$m] Working tree has uncommitted changes; deploying them." }
            Write-Host "[$m] Deploying working tree"
        }

        $rcArgs = @('/MIR', '/XD', '.git', '.vscode', '.idea', '/XF', 'Thumbs.db', 'desktop.ini',
                    '/NJH', '/NP', '/NDL')
        # git archive stamps every file with the commit time, so two commits made in the same second can hold a
        # same-size file with the same time, which /MIR alone skips. -Ref copies even files that look the same:
        # /IS same, /IT same but other attributes, /IM same but another change time (robocopy calls it Modified).
        if ($Ref) { $rcArgs += '/IS', '/IT', '/IM' }
        if ($DryRun) { $rcArgs += '/L' }

        $modIds = @(Get-ChildItem -LiteralPath (Join-Path $from 'Contents\mods') -Directory |
                    Select-Object -ExpandProperty Name)
        if ($modIds.Count -eq 0) { throw "[$m] Contents\mods has no mod folders." }
        # Mods= takes the ids in their mod.info, which can differ from the folder names.
        $infoIds = @(foreach ($id in $modIds) { Resolve-PzModId (Join-Path $from "Contents\mods\$id") "[$m]" })

        # --- Release tag vs modversion= ------------------------------------
        # A release tag vX.Y.Z should carry modversion=X.Y.Z, or the upload shows the wrong version. Only warns:
        # the deploy goes ahead.
        if ($Ref -and $Ref -match '^(?:refs/tags/)?v(\d.*)$') {
            $tagVersion = $Matches[1]
            foreach ($id in $modIds) {
                $modVersion = Get-PzModVersion (Join-Path $from "Contents\mods\$id")
                if (-not $modVersion) {
                    Write-Warning ("[$m] Ref '$Ref' looks like release $tagVersion, but Contents\mods\$id has no " +
                                   "modversion= in its mod.info.")
                }
                elseif ($modVersion -ne $tagVersion) {
                    Write-Warning ("[$m] Ref '$Ref' is release $tagVersion, but Contents\mods\$id has " +
                                   "modversion=$modVersion.")
                }
            }
        }

        foreach ($target in $targets) {
            if ($NoSteam) {
                # --- Non-Steam: Contents\mods\<ModId> -> <CacheDir>\mods\<ModId> -------
                # Mirror each mod folder on its own, so other mods in <CacheDir>\mods are left alone.
                if (Test-Path -LiteralPath (Join-Path $target "Workshop\$m")) {
                    Write-Warning "[$m] $target\Workshop\$m also exists: the profile has this mod twice in Steam mode."
                }
                foreach ($id in $modIds) {
                    $dst = Join-Path $target "mods\$id"
                    Write-Host "[$m] -> $dst"
                    Assert-NotLink $dst $m
                    robocopy (Join-Path $from "Contents\mods\$id") $dst @rcArgs
                    if ($LASTEXITCODE -ge 8) { throw "[$m] robocopy failed (exit $LASTEXITCODE)." }
                }
                continue
            }

            foreach ($id in $modIds) {
                if (Test-Path -LiteralPath (Join-Path $target "mods\$id")) {
                    Write-Warning "[$m] $target\mods\$id also exists: the profile has mod $id twice."
                }
            }

            $dst = Join-Path $target "Workshop\$m"
            Write-Host "[$m] -> $dst"
            Assert-NotLink $dst $m
            Assert-NotLink (Join-Path $dst 'Contents') $m

            # --- Guard: don't drop the Workshop item id -----------------------
            # After the first upload the game writes id=<n> into the deployed workshop.txt.
            # Overwriting it with an id-less copy makes the next upload create a NEW Workshop item.
            if ((Test-WorkshopId (Join-Path $dst 'workshop.txt')) -and
                -not (Test-WorkshopId (Join-Path $from 'workshop.txt'))) {
                throw "[$m] $dst\workshop.txt has a Workshop id but the source doesn't. " +
                      "Copy the id= line into the repo's workshop.txt and commit it, then redeploy."
            }

            # --- Mirror Contents\ --------------------------------------------
            robocopy (Join-Path $from 'Contents') (Join-Path $dst 'Contents') @rcArgs
            if ($LASTEXITCODE -ge 8) { throw "[$m] robocopy failed (exit $LASTEXITCODE)." }

            # --- Top-level Workshop files ------------------------------------
            foreach ($f in 'workshop.txt', 'preview.png') {
                $p = Join-Path $from $f
                if (-not (Test-Path -LiteralPath $p)) { Write-Warning "[$m] Missing $f"; continue }
                if ($DryRun) { Write-Host "[$m] Would copy $f" }
                else         { Copy-Item -LiteralPath $p -Destination $dst -Force }
            }
        }

        # --- Server and client mod lists ---------------------------------------
        foreach ($s in $serverTargets) { Update-PzModsLine $s $ServerName $infoIds $true "[$m]" $DryRun }
        foreach ($c in $clientTargets) { Update-PzDefaultMods $c $infoIds $true "[$m]" $DryRun }
    }
    finally {
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}

exit 0   # don't leak robocopy's non-zero "files copied" codes