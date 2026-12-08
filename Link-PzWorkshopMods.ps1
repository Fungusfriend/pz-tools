# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

<#
.SYNOPSIS
  Make Steam Workshop mods available to the non-Steam dev profiles, by directory junction (default) or copy.

.DESCRIPTION
  A game or server started without Steam can't download Workshop items and loads mods only from
  <profile>\mods\<ModId>. This puts each mod of the given Workshop items there:

    <Steam library>\steamapps\workshop\content\108600\<ItemId>\mods\<ModId>  ->  <profile>\mods\<ModId>

  Link (default): a directory junction. Takes no space, every profile loads the same files, and Steam updates
  reach all profiles at once (also in the middle of a test session, so don't let Steam update while testing).
  Unsubscribing in Steam deletes the files and leaves the link broken: -List shows broken links.
  Before deleting a whole profile, remove its links (-Remove, or cmd /c rmdir on each link). Explorer and rmdir
  delete only the link, but don't rely on every tool doing so: some delete through a link into Steam's files.
  Copy (-Copy): a full copy, mirrored on each run. Use it if the game misbehaves with linked mods, or to pin
  a version. Copies carry a marker file (.pz-tools-workshop-item) holding the item id.

  The script only replaces or removes what it made: a junction into that Workshop item's folder, or a copy with
  its marker. Anything else at <profile>\mods\<ModId> (such as a dev mod from Deploy-PzMods.ps1) is left alone
  unless -Force is given; then a real folder is moved to <profile>\mods-backup-<date-time>\ first, never deleted.

  Subscribe to the items in Steam first, and let Steam download them (start the game once in Steam mode if
  needed). Enable the mods on the non-Steam server with Mods= (and Map= for map mods) in servertest.ini.

  Default targets are the non-Steam profiles (client A, client B, client C if its folder exists, server) under
  the dev root (PzPaths.ps1).

.EXAMPLE
  .\Link-PzWorkshopMods.ps1 2169435993 -DryRun          # show what would happen
  .\Link-PzWorkshopMods.ps1 2169435993, 2392709985      # link every mod in both items
  .\Link-PzWorkshopMods.ps1 2169435993 -ModId ModA      # only ModA from that item
  .\Link-PzWorkshopMods.ps1 2169435993 -Copy            # copy instead of link
  .\Link-PzWorkshopMods.ps1 2169435993 -Remove          # remove the links or copies of that item
  .\Link-PzWorkshopMods.ps1 -List                       # what's in each profile's mods folder
#>
[CmdletBinding(DefaultParameterSetName = 'Add')]
param(
    # Workshop item ids (the number in the item's Steam URL).
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Add')]
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Remove')]
    [string[]]$ItemId,

    # Only these mod ids from the items. Default: every mod in them.
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [string[]]$ModId,

    # Copy instead of linking.
    [Parameter(ParameterSetName = 'Add')]
    [switch]$Copy,

    # Remove this script's links or copies of the items.
    [Parameter(Mandatory, ParameterSetName = 'Remove')]
    [switch]$Remove,

    # Show each profile's mods folder: links (and where they point), Workshop copies, other folders.
    [Parameter(Mandatory, ParameterSetName = 'List')]
    [switch]$List,

    # Replace or remove what this script didn't make. Real folders are moved to mods-backup-<date-time>\.
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [switch]$Force,

    # Profiles to update. Default: the non-Steam client A, B (C if its folder exists) and server profiles under
    # the dev root.
    [string[]]$CacheDir,

    # Folder holding the default dev profiles. Default: $env:PZ_DEV_ROOT, else C:\Development (PzPaths.ps1).
    [string]$DevRoot,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PzPaths.ps1')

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
        foreach ($d in Get-ChildItem -LiteralPath $mods -Force | Sort-Object Name) {
            if (Test-PzReparsePoint $d.FullName) {
                $target = Get-PzLinkTarget $d.FullName
                $state = 'link'
                # Test-Path says $true for a link whose target is gone, so check the target itself.
                if (-not $target -or -not (Test-Path -LiteralPath $target)) { $state = 'BROKEN link' }
                Write-Host ("   {0,-32} {1} -> {2}" -f $d.Name, $state, $target)
            }
            elseif ($item = Get-MarkerItem $d.FullName) {
                Write-Host ("   {0,-32} copy of Workshop item {1}" -f $d.Name, $item)
            }
            else {
                Write-Host ("   {0,-32} folder" -f $d.Name)
            }
        }
    }
    exit 0
}

# --- Resolve the items' mod folders -----------------------------------------------
$sources = @()   # @{ Item; ModId; Path; ItemDir }
foreach ($id in $ItemId) {
    if ($id -notmatch '^\d+$') { throw "'$id' isn't a Workshop item id (digits only)." }
    $itemDir = Get-PzWorkshopItemDir $id
    if (-not $itemDir) {
        if ($Remove) { $sources += @{ Item = $id; ModId = $null; Path = $null; ItemDir = $null }; continue }
        throw "Workshop item $id isn't downloaded. Subscribe to it in Steam and let it download first."
    }
    $modsDir = Join-Path $itemDir 'mods'
    $found = @()
    if (Test-Path -LiteralPath $modsDir) {
        $found = @(Get-ChildItem -LiteralPath $modsDir -Directory | Select-Object -ExpandProperty Name)
    }
    if ($ModId) { $found = @($found | Where-Object { $ModId -contains $_ }) }
    if ($found.Count -eq 0 -and -not $Remove) {
        throw "Workshop item $id has no mods$(if ($ModId) { ' matching -ModId' }) under '$modsDir'."
    }
    foreach ($m in $found) {
        $sources += @{ Item = $id; ModId = $m; Path = (Join-Path $modsDir $m); ItemDir = $itemDir }
    }
}

foreach ($t in $targets) {
    $tag = "[$(Split-Path -Leaf $t)]"
    if (-not (Test-Path -LiteralPath $t -PathType Container)) {
        Write-Warning "$tag '$t' doesn't exist. Start the game or server with this profile once first. Skipped."
        continue
    }
    $mods = Join-Path $t 'mods'

    # --- Remove ---------------------------------------------------------------------
    if ($Remove) {
        foreach ($id in $ItemId) {
            # This item's entries: links into its folder, or copies marked with its id.
            $entries = @()
            if (Test-Path -LiteralPath $mods) {
                foreach ($d in Get-ChildItem -LiteralPath $mods -Force) {
                    if ($ModId -and -not ($ModId -contains $d.Name)) { continue }
                    if (Test-PzReparsePoint $d.FullName) {
                        $target = Get-PzLinkTarget $d.FullName
                        if ($target -match "\\steamapps\\workshop\\content\\108600\\$id\\") { $entries += $d.FullName }
                    }
                    elseif ((Get-MarkerItem $d.FullName) -eq $id) { $entries += $d.FullName }
                }
            }
            # -Force with -ModId: also take out whatever else holds those names.
            if ($Force -and $ModId) {
                foreach ($m in $ModId) {
                    $p = Join-Path $mods $m
                    if ((Test-PzPathEntry $p) -and -not ($entries -contains $p)) { $entries += $p }
                }
            }
            if ($entries.Count -eq 0) { Write-Host "$tag nothing from item $id"; continue }
            foreach ($e in $entries) { Clear-Destination $e $t $tag }
        }
        continue
    }

    # --- Add ------------------------------------------------------------------------
    foreach ($s in $sources) {
        $dst = Join-Path $mods $s.ModId
        $what = "$($s.ModId) (item $($s.Item))"

        if (Test-PzPathEntry $dst) {
            $isLink = Test-PzReparsePoint $dst
            $linkTarget = $null
            if ($isLink) { $linkTarget = Get-PzLinkTarget $dst }
            $ours = ($isLink -and (Test-Inside $linkTarget $s.ItemDir)) -or ((Get-MarkerItem $dst) -eq $s.Item)

            if (-not $Copy -and $isLink -and (Test-SamePath $linkTarget $s.Path)) {
                Write-Host "$tag ${what}: linked, up to date"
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
    }
}

exit 0   # don't leak robocopy's exit codes
