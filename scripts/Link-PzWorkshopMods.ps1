# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.2.0

<#
.SYNOPSIS
  Make Steam Workshop mods available to the non-Steam dev profiles, by directory junction (default) or copy.

.DESCRIPTION
  A game or server started without Steam can't download Workshop items and loads mods only from folders in
  <profile>\mods\. This puts each mod folder of the given Workshop items there, under the same folder name:

    <Steam library>\steamapps\workshop\content\108600\<ItemId>\mods\<Folder>  ->  <profile>\mods\<Folder>

  A mod's folder name and its id (the id= line in its mod.info, which Mods= takes) can differ, e.g. folder
  TotalImmersiveChatSystem holds id TICS. The id comes from the mod.info the game reads: the newest version
  folder's (42, 42.13, ...), else common\'s, else the top-level one. -ModId matches either: an id only in its own
  case, as the game does, a folder name in any case. -List shows both.

  Link (default): a directory junction. Takes no space, every profile loads the same files, and Steam updates
  reach all profiles at once (also in the middle of a test session, so don't let Steam update while testing).
  Unsubscribing in Steam deletes the files and leaves the link broken: -List shows broken links.
  Before deleting a whole profile, remove its links (-Remove, or cmd /c rmdir on each link). Explorer and rmdir
  delete only the link, but don't rely on every tool doing so: some delete through a link into Steam's files.
  Copy (-Copy): a full copy, mirrored on each run. Use it if the game misbehaves with linked mods, or to pin
  a version. Copies carry a marker file (.pz-tools-workshop-item) holding the item id.

  The script only replaces or removes what it made: a junction into that Workshop item's folder, or a copy with
  its marker. Anything else at <profile>\mods\<Folder> (such as a dev mod from Deploy-PzMods.ps1) is left alone
  unless -Force is given; then a real folder is moved to <profile>\mods-backup-<date-time>\ first, never deleted.

  Subscribe to the items in Steam first, and let Steam download them (start the game once in Steam mode if
  needed).

  For each target that is a dev server profile (PZ-Dev-Server, PZ-Dev-Server-NoSteam, or PZ-Dev-Dump-NoSteam under
  the dev root; the last only when -CacheDir names it), the ids of the mods put in place there are also added to the
  Mods= line of <CacheDir>\Server\<ServerName>.ini, as Deploy-PzMods.ps1 does: new ones at the end, other entries
  and their order kept. -Remove takes out the ids of the links and copies it removes, and those of the item's mods
  that have no folder there at all; an id that a folder still there has (such as a dev mod from Deploy-PzMods.ps1)
  stays. In the Steam profiles (PZ-Dev and PZ-Dev-Server), that includes the mods in <CacheDir>\Workshop\, which
  only Steam mode loads. A broken link's mod.info is gone, so for it -Remove takes out the folder name unless
  Steam's download still has that folder; if the item isn't downloaded any more, add its ids with -ModId. Such an
  item's broken links can't be told apart, so -Remove -ModId removes all of them, whichever ids it names. Skipped,
  with a warning, when the ini doesn't exist yet (start the server once) or that server is running: a running server
  writes its ini from memory and would undo the change.
  Map mods still need their map folders in Map= by hand.

  For each target that is a dev client profile (PZ-Dev-NoSteam-A, -B, or -C, or PZ-Dev under the dev root; the last
  only when -CacheDir names it), the same ids are turned on, or with -Remove off, in <CacheDir>\mods\default.txt, as
  Deploy-PzMods.ps1 does: the active mods in the main menu and in new single player games. Skipped, with a warning,
  when the file doesn't exist yet (start the game once) or a game with that profile is running. Existing saves keep
  their own lists, and a client that joins a server loads the server's mods.

  -SkipModsLine leaves both Mods= and default.txt alone.

  Default targets are the non-Steam profiles (client A, client B, client C if its folder exists, server) under
  the dev root (PzPaths.ps1).

.EXAMPLE
  .\Link-PzWorkshopMods.ps1 1234567890 -DryRun          # show what would happen
  .\Link-PzWorkshopMods.ps1 1234567890, 2345678901      # link every mod in both items
  .\Link-PzWorkshopMods.ps1 1234567890 -ModId ModA      # only ModA (folder name or mod.info id) from that item
  .\Link-PzWorkshopMods.ps1 1234567890 -Copy            # copy instead of link
  .\Link-PzWorkshopMods.ps1 1234567890 -Remove          # remove the links or copies of that item
  .\Link-PzWorkshopMods.ps1 1234567890 -SkipModsLine    # link, but leave the server's Mods= alone
  .\Link-PzWorkshopMods.ps1 -List                       # what's in each profile's mods folder, with ids
#>
[CmdletBinding(DefaultParameterSetName = 'Add')]
param(
    # Workshop item ids (the number in the item's Steam URL).
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Add')]
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Remove')]
    [string[]]$ItemId,

    # Only these mods from the items, by folder name or mod.info id (ids match case). Default: every mod in them.
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [string[]]$ModId,

    # Copy instead of linking.
    [Parameter(ParameterSetName = 'Add')]
    [switch]$Copy,

    # Remove this script's links or copies of the items.
    [Parameter(Mandatory, ParameterSetName = 'Remove')]
    [switch]$Remove,

    # Show each profile's mods folder: each entry's folder name and mod.info id, and what it is: a link (and where
    # it points), a Workshop copy, another folder, or "not a mod" (such as a file).
    [Parameter(Mandatory, ParameterSetName = 'List')]
    [switch]$List,

    # Replace or remove what this script didn't make. Real folders are moved to mods-backup-<date-time>\.
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [switch]$Force,

    # Profiles to update. Default: the non-Steam client A, B (C if its folder exists), and server profiles under
    # the dev root.
    [string[]]$CacheDir,

    # Folder holding the default dev profiles. Default: $env:PZ_DEV_ROOT, else C:\Development (PzPaths.ps1).
    # With -CacheDir, used only to tell which targets are the dev server profiles (for Mods=) or dev client
    # profiles (for their active mods).
    [string]$DevRoot,

    # Server name (the -servername launch option) whose <ServerName>.ini gets the Mods= change.
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [string]$ServerName = 'servertest',

    # Don't change Mods= in the dev server profiles' ini, nor the dev client profiles' active mods.
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [switch]$SkipModsLine,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PzPaths.ps1')
. (Join-Path $PSScriptRoot 'PzServerIni.ps1')
. (Join-Path $PSScriptRoot 'PzClientMods.ps1')

$Marker = '.pz-tools-workshop-item'

if (-not $CacheDir) {
    $root = Get-PzDevRoot $DevRoot
    $CacheDir = @(Get-PzNoSteamClients $root) + @(Get-PzDevPath $root NoSteamServer)
}

# --- Guard: never touch the play profile ------------------------------------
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
if (-not $List -and -not $SkipModsLine) {
    $serverTargets = @(Get-PzServerTargets $targets $DevRoot $ServerName)
    $clientTargets = @(Get-PzClientTargets $targets $DevRoot)
}
# The Steam profiles among them: in Steam mode the game also loads mods from <profile>\Workshop\<folder>\Contents\mods,
# before mods\ (ZomboidFileSystem.getAllModFolders, build 26486631). Without Steam it ignores that folder.
$steamTargets = @()
if ($serverTargets.Count -or $clientTargets.Count) {
    $steamRoot = Get-PzDevRoot $DevRoot
    $steamPaths = @(foreach ($n in 'Game', 'Server') {
        [IO.Path]::GetFullPath((Get-PzDevPath $steamRoot $n)).TrimEnd('\')
    })
    $steamTargets = @($targets | Where-Object { $steamPaths -contains $_ })   # -contains ignores case
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Get-MarkerItem([string]$Dir) {
    $m = Join-Path $Dir $Marker
    if (-not (Test-PzReparsePoint $Dir) -and (Test-Path -LiteralPath $m)) {
        return ([IO.File]::ReadAllText($m)).Trim()
    }
    $null
}

function Test-SamePath([string]$A, [string]$B) {
    $A -and $B -and ($A.TrimEnd('\') -ieq $B.TrimEnd('\'))
}

function Test-Inside([string]$Path, [string]$Dir) {
    $Path -and ($Path.TrimEnd('\') + '\').StartsWith($Dir.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)
}

# Take whatever is at $Dst out of the way. Links are deleted (only the link, never the files it points to),
# this script's copies are deleted, anything else is moved to the backup folder.
function Clear-Destination([string]$Dst, [string]$ProfileDir, [string]$Tag) {
    if (Test-PzReparsePoint $Dst) {
        Write-Host "$Tag remove link $Dst"
        if (-not $DryRun) { [IO.Directory]::Delete($Dst, $false) }
    }
    elseif (Get-MarkerItem $Dst) {
        Write-Host "$Tag remove Workshop copy $Dst"
        if (-not $DryRun) { Remove-Item -LiteralPath $Dst -Recurse -Force }
    }
    else {
        $backup = Join-Path $ProfileDir "mods-backup-$stamp\$(Split-Path -Leaf $Dst)"
        Write-Host "$Tag move $Dst -> $backup"
        if (-not $DryRun) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $backup) | Out-Null
            Move-Item -LiteralPath $Dst -Destination $backup
        }
    }
}

# --- List ------------------------------------------------------------------------
if ($List) {
    foreach ($t in $targets) {
        $mods = Join-Path $t 'mods'
        Write-Host "== $mods"
        if (-not (Test-Path -LiteralPath $mods)) { Write-Host '   (no mods folder)'; continue }
        # Each entry's folder name and mod.info id (the one Mods= needs; '-' when there's none to read).
        $rows = @(foreach ($d in Get-ChildItem -LiteralPath $mods -Force | Sort-Object Name) {
            $mid = Get-PzModInfoId $d.FullName
            if (-not $mid) { $mid = '-' }
            if (Test-PzReparsePoint $d.FullName) {
                $target = Get-PzLinkTarget $d.FullName
                $state = 'link'
                # Test-Path says $true for a link whose target is gone, so check the target itself.
                if (-not $target -or -not (Test-Path -LiteralPath $target)) { $state = 'BROKEN link' }
                $what = "$state -> $target"
            }
            elseif ($item = Get-MarkerItem $d.FullName) { $what = "copy of Workshop item $item" }
            elseif ($d.PSIsContainer) { $what = 'folder' }
            else { $what = 'not a mod' }   # a file, such as the game's default.txt
            @{ Folder = $d.Name; Id = $mid; What = $what }
        })
        if ($rows.Count -eq 0) { Write-Host '   (empty)'; continue }
        $fw = [Math]::Max(6, ($rows | ForEach-Object { $_.Folder.Length } | Measure-Object -Maximum).Maximum)
        $iw = [Math]::Max(5, ($rows | ForEach-Object { $_.Id.Length } | Measure-Object -Maximum).Maximum)
        $fmt = "   {0,-$fw}  {1,-$iw}  {2}"
        Write-Host ($fmt -f 'Target', 'ModId', 'What')
        foreach ($r in $rows) { Write-Host ($fmt -f $r.Folder, $r.Id, $r.What) }
    }
    exit 0
}

# --- Resolve the items' mod folders -----------------------------------------------
# Folder: the mod's folder name, used on disk (<profile>\mods\<Folder>). Id: its mod.info id, used in Mods=.
# -ModId matches either: a folder name ignoring case, like any Windows folder name, an id matching case, as the game
# does (see Update-PzModsLine).
function Test-ModIdFilter([string]$Folder, [string]$Id) {
    (-not $ModId) -or ($ModId -contains $Folder) -or ($Id -and ($ModId -ccontains $Id))
}

$sources = @()   # @{ Item; Folder; Id; Path; ItemDir }
foreach ($id in $ItemId) {
    if ($id -notmatch '^\d+$') { throw "'$id' isn't a Workshop item id (digits only)." }
    $itemDir = Get-PzWorkshopItemDir $id
    if (-not $itemDir) {
        if ($Remove) {
            $sources += @{ Item = $id; Folder = $null; Id = $null; Path = $null; ItemDir = $null }
            continue
        }
        throw "Workshop item $id isn't downloaded. Subscribe to it in Steam and let it download first."
    }
    $modsDir = Join-Path $itemDir 'mods'
    $count = 0
    if (Test-Path -LiteralPath $modsDir) {
        foreach ($d in Get-ChildItem -LiteralPath $modsDir -Directory) {
            if (-not (Test-ModIdFilter $d.Name (Get-PzModInfoId $d.FullName))) { continue }
            $mid = Resolve-PzModId $d.FullName "[item $id]"
            $sources += @{ Item = $id; Folder = $d.Name; Id = $mid; Path = $d.FullName; ItemDir = $itemDir }
            $count++
        }
    }
    if ($count -eq 0 -and -not $Remove) {
        throw "Workshop item $id has no mods$(if ($ModId) { ' matching -ModId' }) under '$modsDir'."
    }
}

foreach ($t in $targets) {
    $tag = "[$(Split-Path -Leaf $t)]"
    if (-not (Test-Path -LiteralPath $t -PathType Container)) {
        Write-Warning "$tag '$t' doesn't exist. Start the game or server with this profile once first. Skipped."
        continue
    }
    $mods = Join-Path $t 'mods'
    $isServer = $serverTargets -contains $t
    $isClient = $clientTargets -contains $t
    $modsLineIds = @()   # mod.info ids to add to, or take out of, Mods= or the active mods

    # --- Remove ---------------------------------------------------------------------
    if ($Remove) {
        # Each folder here, with its mod.info id ($null for a broken link: its mod.info is gone with it).
        $here = @()
        if (Test-Path -LiteralPath $mods) {
            $here = @(Get-ChildItem -LiteralPath $mods -Force | ForEach-Object {
                @{ Dir = $_; Id = (Get-PzModInfoId $_.FullName) }
            })
        }
        $removed = @()   # paths taken out (or, with -DryRun, that would be)
        $candidates = @()   # ids that may come out of Mods=
        foreach ($id in $ItemId) {
            # The item's ids, from Steam's download, else from -ModId when it isn't downloaded any more.
            $itemIds = @($sources | Where-Object { $_.Item -eq $id -and $_.Id } | ForEach-Object { $_.Id })
            $gone = -not ($sources | Where-Object { $_.Item -eq $id -and $_.ItemDir })
            if ($gone -and $ModId) { $itemIds = $ModId }
            # This item's entries: links into its folder, or copies marked with its id. -Force with -ModId: also
            # whatever else holds those folder names or ids.
            $entries = @()
            foreach ($h in $here) {
                $d = $h.Dir
                $ours = $false
                if (Test-PzReparsePoint $d.FullName) {
                    $ours = (Get-PzLinkTarget $d.FullName) -match "\\steamapps\\workshop\\content\\108600\\$id\\"
                }
                elseif ((Get-MarkerItem $d.FullName) -eq $id) { $ours = $true }
                # A broken link of an item that isn't downloaded any more has no mod.info id to match -ModId, and
                # nothing tells which of the item's mods it was: it matches, so -ModId can't leave it behind.
                $broken = $ours -and $gone -and -not $h.Id
                if (-not ($broken -or (Test-ModIdFilter $d.Name $h.Id))) { continue }
                if (($ours -or ($Force -and $ModId)) -and $removed -notcontains $d.FullName) { $entries += $h }
            }
            foreach ($e in $entries) {
                Clear-Destination $e.Dir.FullName $t $tag
                $removed += $e.Dir.FullName
                # A broken link has no mod.info left: use the download's id for that folder, else the folder name.
                $eid = $e.Id
                if (-not $eid) {
                    $eid = @($sources | Where-Object { $_.Item -eq $id -and $_.Folder -eq $e.Dir.Name } |
                             ForEach-Object { $_.Id }) | Select-Object -First 1
                }
                if (-not $eid) { $eid = $e.Dir.Name }
                $candidates += $eid
            }
            if ($entries.Count -eq 0) { Write-Host "$tag nothing from item $id" }
            $candidates += $itemIds
        }

        # Out of Mods= or the active mods: the ids of what was removed, and the items' ids (a stale entry when they
        # have no folder here). An id that a folder still here has keeps its entry: that folder is what the game
        # loads. A folder with no readable mod.info keeps the entry named like it. Ids match case, as in the game
        # (Update-PzModsLine).
        $kept = @($here | Where-Object { $removed -notcontains $_.Dir.FullName } | ForEach-Object {
            if ($_.Id) { $_.Id } else { $_.Dir.Name }
        })
        # A Steam profile's Workshop\ holds mods too, such as those Deploy-PzMods.ps1 puts there.
        if ($steamTargets -contains $t) {
            $workshop = Join-Path $t 'Workshop'
            foreach ($w in Get-ChildItem -LiteralPath $workshop -Directory -ErrorAction SilentlyContinue) {
                $staged = Join-Path $w.FullName 'Contents\mods'
                foreach ($d in Get-ChildItem -LiteralPath $staged -Directory -ErrorAction SilentlyContinue) {
                    $wid = Get-PzModInfoId $d.FullName
                    $kept += if ($wid) { $wid } else { $d.Name }
                }
            }
        }
        $modsLineIds = @($candidates | Where-Object { $kept -cnotcontains $_ } | Select-Object -Unique)
        if ($isServer -and $modsLineIds.Count -gt 0) {
            Update-PzModsLine $t $ServerName $modsLineIds $false $tag $DryRun
        }
        if ($isClient -and $modsLineIds.Count -gt 0) { Update-PzDefaultMods $t $modsLineIds $false $tag $DryRun }
        continue
    }

    # --- Add ------------------------------------------------------------------------
    foreach ($s in $sources) {
        $dst = Join-Path $mods $s.Folder
        $what = "$($s.Folder) (item $($s.Item))"
        if ($s.Id -cne $s.Folder) { $what = "$($s.Folder) (id $($s.Id), item $($s.Item))" }

        if (Test-PzPathEntry $dst) {
            $isLink = Test-PzReparsePoint $dst
            $linkTarget = $null
            if ($isLink) { $linkTarget = Get-PzLinkTarget $dst }
            $ours = ($isLink -and (Test-Inside $linkTarget $s.ItemDir)) -or ((Get-MarkerItem $dst) -eq $s.Item)

            if (-not $Copy -and $isLink -and (Test-SamePath $linkTarget $s.Path)) {
                Write-Host "$tag ${what}: linked, up to date"
                $modsLineIds += $s.Id
                continue
            }
            if (-not $ours -and -not $Force) {
                $kind = 'a folder'
                if ($isLink) { $kind = "a link to $linkTarget" }
                Write-Warning "$tag $dst is $kind not made by this script. Skipped (use -Force to replace it)."
                continue
            }
            if ($Copy -and -not $isLink -and $ours) {
                # Our copy: mirror below updates it in place.
            }
            else {
                Clear-Destination $dst $t $tag
            }
        }

        if ($Copy) {
            Write-Host "$tag ${what}: copy -> $dst"
            $rcArgs = @('/MIR', '/XF', $Marker, '/NJH', '/NJS', '/NP', '/NDL', '/NFL')
            if ($DryRun) { $rcArgs += '/L' }
            robocopy $s.Path $dst @rcArgs | Out-Null
            if ($LASTEXITCODE -ge 8) { throw "$tag robocopy failed (exit $LASTEXITCODE) for $what." }
            if (-not $DryRun) { [IO.File]::WriteAllText((Join-Path $dst $Marker), $s.Item) }
        }
        else {
            Write-Host "$tag ${what}: link -> $($s.Path)"
            if (-not $DryRun) {
                New-Item -ItemType Directory -Force -Path $mods | Out-Null
                New-Item -ItemType Junction -Path $dst -Target $s.Path | Out-Null
            }
        }
        $modsLineIds += $s.Id
    }

    # --- Server or client mod list: the ModIds now in place (not those skipped above) ----------------
    if ($isServer -and $modsLineIds.Count -gt 0) { Update-PzModsLine $t $ServerName $modsLineIds $true $tag $DryRun }
    if ($isClient -and $modsLineIds.Count -gt 0) { Update-PzDefaultMods $t $modsLineIds $true $tag $DryRun }
}

exit 0   # don't leak robocopy's exit codes
