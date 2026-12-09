# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

<#
.SYNOPSIS
  Deploy Project Zomboid mod repos into the DEV game and dev server profiles (-cachedir), never the play profile.

.DESCRIPTION
  Each repo root must match the Workshop item layout:
    <repo>\Contents\mods\<ModId>\...
    <repo>\workshop.txt
    <repo>\preview.png
  Only Contents\, workshop.txt and preview.png are deployed (whitelist), so .git, CI files,
  README etc. never reach the game or a Workshop upload.

  Each mod goes to <CacheDir>\Workshop\<repo> for every CacheDir: by default the dev game profile and the
  dev dedicated server profile. The client and a Steam-mode server both load mods from there.

  -NoSteam is for the game and server started without Steam (-nosteam, -Dzomboid.steam=0), which read
  <CacheDir>\mods\<ModId> and ignore the Workshop folder. Each Contents\mods\<ModId> folder is mirrored to
  <CacheDir>\mods\<ModId>; workshop.txt and preview.png are not copied. The default targets are separate
  non-Steam profiles (clients A and B, client C if its folder exists, and a server), so a profile never
  holds the same mod in both places.

  -Remove undeploys instead: it deletes what a deploy of the same mods to the same profiles would write, i.e.
  <CacheDir>\Workshop\<repo>, or with -NoSteam each <CacheDir>\mods\<ModId> the repo's working tree has under
  Contents\mods. Nothing else in the profile is touched: other mods, the game's own files and links made by
  Link-PzWorkshopMods.ps1 stay. A ModId the repo no longer has isn't removed; delete that folder by hand.
  It refuses to remove a deployed copy whose workshop.txt has a Workshop id the repo's workshop.txt lacks.

  For each target that is a dev server profile (PZ-Dev-Server or PZ-Dev-Server-NoSteam under the dev root),
  the mod's ModIds are also added to (or with -Remove, taken out of) the Mods= line of
  <CacheDir>\Server\<ServerName>.ini. New ModIds go at the end; other entries and their order stay. Skipped,
  with a warning, when the ini doesn't exist yet (start the server once) or that server is running: a running
  server writes its ini from memory and would undo the change. -SkipModsLine leaves Mods= alone.

  Default profiles are under the dev root (see PzPaths.ps1): -DevRoot, else $env:PZ_DEV_ROOT, else C:\Development.

.EXAMPLE
  .\Deploy-PzMods.ps1 MyModA                    # working tree -> dev game and dev server profiles
  .\Deploy-PzMods.ps1 MyModA -CacheDir D:\Dev\PZ-Dev  # one profile, any path
  .\Deploy-PzMods.ps1 MyModA -Ref v1.2.0        # committed tag/branch/commit only (git archive)
  .\Deploy-PzMods.ps1 MyModA, MyModB -DryRun    # show what would change
  .\Deploy-PzMods.ps1 MyModA -NoSteam           # -> non-Steam client A, client B and server profiles
  .\Deploy-PzMods.ps1 MyModA -DevRoot D:\Dev    # default profiles, under another root
  .\Deploy-PzMods.ps1 MyModA -NoSteam -Remove -DryRun  # show what undeploying from the non-Steam profiles deletes
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [string[]]$Mod,

    # Git ref to deploy. Omit to deploy the working tree (including uncommitted edits).
    [string]$Ref,

    # Folder containing the mod repos. Default: parent of the pz-tools folder this script lives in (it's in
    # pz-tools\scripts), so mod repos sit next to pz-tools (e.g. project-zomboid\MyModA).
    [string]$ReposRoot = (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)),

    # Dev profiles, same values as the -cachedir launch option. Avoid spaces.
    # Default: the game and the dedicated server; with -NoSteam, the non-Steam clients A, B (C if its folder
    # exists) and server.
    [string[]]$CacheDir,

    # Deploy to <CacheDir>\mods\<ModId> for the game and server started without Steam.
    [switch]$NoSteam,

    # Folder holding the default dev profiles. Default: $env:PZ_DEV_ROOT, else C:\Development (PzPaths.ps1).
    # With -CacheDir, used only to tell which targets are the dev server profiles (for Mods=).
    [string]$DevRoot,

    # Undeploy: delete the mods' deployed copies from the profiles instead of copying them.
    [switch]$Remove,

    # Server name (the -servername launch option) whose <ServerName>.ini gets the Mods= change.
    [string]$ServerName = 'servertest',

    # Don't change Mods= in the dev server profiles' ini.
    [switch]$SkipModsLine,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'PzPaths.ps1')

if ($Remove -and $Ref) { throw "-Ref has no effect with -Remove. Leave it out." }

# A mod name is a repo folder name, used in target paths (Workshop\<repo>). '..' or a path would point
# the mirror, or -Remove, at another folder.
foreach ($m in $Mod) {
    if ($m -notmatch '^[^\\/:*?"<>|]+$' -or $m -match '^\.+$') {
        throw "'$m' isn't a repo folder name. Give the name of the folder next to pz-tools, e.g. MyModA."
    }
}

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

# --- Dev server profiles among the targets: their ini gets the Mods= change -----------
$serverTargets = @()
if (-not $SkipModsLine) {
    if ($ServerName -notmatch '^[^\\/:*?"<>|]+$' -or $ServerName -match '^\.+$') {
        throw "'$ServerName' isn't a server name."
    }
    $serverRoot = $null
    try { $serverRoot = Get-PzDevRoot $DevRoot } catch { }   # a custom -CacheDir may not need a dev root
    if ($serverRoot) {
        $serverPaths = @(foreach ($n in 'Server', 'NoSteamServer') {
            [IO.Path]::GetFullPath((Get-PzDevPath $serverRoot $n)).TrimEnd('\')
        })
        $serverTargets = @($targets | Where-Object { $serverPaths -contains $_ })   # -contains ignores case
    }
}

# A server started with -cachedir=<profile>: its command line names the profile.
function Test-PzServerRunning([string]$ProfileDir) {
    $pattern = '(?i)zombie\.network\.GameServer\b.*-cachedir="?' + [regex]::Escape($ProfileDir) + '\\?"?(\s|$)'
    @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match $pattern }).Count -gt 0
}

# Adds the ModIds to, or takes them out of, the Mods= line of a server profile's ini. The game strips '\'
# from Mods= entries (the Build 42 '\ModId' form), so entries are compared without it, ignoring case.
function Update-PzModsLine([string]$ProfileDir, [string[]]$Ids, [bool]$Add, [string]$Name) {
    $ini = Join-Path $ProfileDir "Server\$ServerName.ini"
    $verb = if ($Add) { 'add' } else { 'remove' }
    if (-not (Test-Path -LiteralPath $ini)) {
        Write-Warning "[$Name] No $ini (start the server once to create it). Mods= not changed: $verb $($Ids -join ';') by hand."
        return
    }
    $bytes = [IO.File]::ReadAllBytes($ini)
    $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
    $skip = if ($bom) { 3 } else { 0 }
    $text = (New-Object Text.UTF8Encoding $false).GetString($bytes, $skip, $bytes.Length - $skip)
    $found = [regex]::Matches($text, '(?m)^Mods=([^\r\n]*)')
    if ($found.Count -ne 1) {
        Write-Warning "[$Name] $ini has $($found.Count) Mods= lines, expected 1. Mods= not changed: $verb $($Ids -join ';') by hand."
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
    if ($new -eq $value.Value) { Write-Host "[$Name] Mods= already up to date in $ini"; return }

    if (Test-PzServerRunning $ProfileDir) {
        Write-Warning ("[$Name] The server for $ProfileDir is running and would overwrite its ini. Mods= not changed. " +
                       "Stop it, then set: Mods=$new")
        return
    }
    if ($DryRun) { Write-Host "[$Name] Would change $ini`: Mods=$($value.Value) -> Mods=$new"; return }
    $text = $text.Substring(0, $value.Index) + $new + $text.Substring($value.Index + $value.Length)
    [IO.File]::WriteAllText($ini, $text, (New-Object Text.UTF8Encoding $bom))
    Write-Host "[$Name] $ini`: Mods=$new"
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
        if (-not (Test-Path -LiteralPath (Join-Path $src 'Contents\mods'))) {
            throw "[$m] '$src' has no Contents\mods folder. Wrong name or layout?"
        }
        # ModIds come from the working tree, the same folders a deploy without -Ref writes.
        $modIds = @(Get-ChildItem -LiteralPath (Join-Path $src 'Contents\mods') -Directory |
                    Select-Object -ExpandProperty Name)
        if ($modIds.Count -eq 0) { throw "[$m] Contents\mods has no mod folders." }
        $undeployed += @{ Name = $m; Ids = $modIds }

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
        foreach ($s in $serverTargets) { Update-PzModsLine $s $u.Ids $false $u.Name }
    }
    exit 0
}

foreach ($m in $Mod) {
    $src = Join-Path $ReposRoot $m
    if (-not (Test-Path -LiteralPath (Join-Path $src 'Contents\mods'))) {
        throw "[$m] '$src' has no Contents\mods folder. Wrong name or layout?"
    }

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
        if ($DryRun) { $rcArgs += '/L' }

        $modIds = @(Get-ChildItem -LiteralPath (Join-Path $from 'Contents\mods') -Directory |
                    Select-Object -ExpandProperty Name)
        if ($modIds.Count -eq 0) { throw "[$m] Contents\mods has no mod folders." }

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

        # --- Server mod list ---------------------------------------------------
        foreach ($s in $serverTargets) { Update-PzModsLine $s $modIds $true $m }
    }
    finally {
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}

exit 0   # don't leak robocopy's non-zero "files copied" codes