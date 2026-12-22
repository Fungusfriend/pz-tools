# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.1

<#
.SYNOPSIS
  Renders a mod repo's art\preview.html, with headless Microsoft Edge, to its Workshop thumbnail (preview.png,
  512x512) or, with -Poster, its in-game poster (256x256, in the mod's common\ folder).

.DESCRIPTION
  A text logo for a mod: an HTML page with the mod's name in a web font, made from templates\preview.html (-New
  copies it into the repo). The font, colors, and font settings are the page's, so each mod can have its own; see
  docs\WORKSHOP-PAGE.md, "Preview image and poster".

  The page lays itself out at 512x512 and scales itself with ?size=<n>, so the 256x256 poster is drawn sharp rather
  than resized. Fonts from Google Fonts load while rendering, so this needs internet access. Edge runs with a
  throwaway profile in %TEMP%, so it doesn't touch, or clash with, an Edge window that's open.

  Outputs, unless -Out says otherwise:
    preview      <repo>\preview.png. The game's uploader accepts only a PNG of exactly 256x256 or 512x512, at most
                 1,024,000 bytes (SteamWorkshopItem.validatePreviewImage, build 26486631); this warns otherwise.
    -Poster      <repo>\Contents\mods\<ModId>\common\<modid>_poster.png (folder name, lowercased). Nothing checks a
                 poster's size, but the Mods screen draws the main poster stretched to 200x200, so keep it square.
                 Warns if mod.info has no poster= line for it; this never edits mod.info.

  The output is replaced only once Edge has written the new image. Rendering the same page twice gives the same
  bytes, so an unchanged image shows no diff in git.

.EXAMPLE
  .\scripts\Export-PzPreview.ps1 my-mod -New             # start my-mod\art\preview.html from the template
  .\scripts\Export-PzPreview.ps1 my-mod                  # my-mod\preview.png
  .\scripts\Export-PzPreview.ps1 my-mod -Poster          # my-mod\Contents\mods\<ModId>\common\<modid>_poster.png
  .\scripts\Export-PzPreview.ps1 my-mod -Out C:\temp\a.png   # a draft somewhere else, to compare
#>
[CmdletBinding()]
param(
    # The mod repo's folder name under -ReposRoot, as for Deploy-PzMods.ps1.
    [Parameter(Mandatory, Position = 0)]
    [string]$Mod,

    # Render the poster (256x256) instead of preview.png.
    [switch]$Poster,

    # Image size in pixels. Default: 512, or 256 with -Poster.
    [ValidateSet(0, 256, 512)]
    [int]$Size = 0,

    # Which folder under Contents\mods gets the poster, when there's more than one.
    [string]$ModId,

    # Write the image here instead.
    [string]$Out,

    # Copy templates\preview.html to <repo>\art\preview.html and stop. Never overwrites.
    [switch]$New,

    # Folder containing the mod repos. Default: the folder above pz-tools. (Set below, not here: run with
    # powershell -File, Windows PowerShell 5.1 has no $PSScriptRoot yet while it fills in parameter defaults.)
    [string]$ReposRoot,

    # msedge.exe. Default: Edge's usual install folder.
    [string]$Edge = (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),

    # Milliseconds Edge waits (in page time) for the font to load before the screenshot.
    [int]$WaitMs = 10000
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PzPaths.ps1')
. (Join-Path $PSScriptRoot 'PzServerIni.ps1')   # Get-PzModInfoFile

if (-not $ReposRoot) { $ReposRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
$repo = Join-Path $ReposRoot $Mod
if (-not (Test-Path -LiteralPath $repo -PathType Container)) { throw "No repo '$repo'. Wrong name, or pass -ReposRoot." }
$page = Join-Path $repo 'art\preview.html'

if ($New) {
    if (Test-Path -LiteralPath $page) { throw "'$page' exists already; edit it, or delete it to start over." }
    $template = Join-Path (Split-Path -Parent $PSScriptRoot) 'templates\preview.html'
    [void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $page))
    Copy-Item -LiteralPath $template -Destination $page
    $name = if ($Mod -match '\s') { "'$Mod'" } else { $Mod }
    "Created $page from the template. Edit the text, font and settings, then render it:"
    "  .\scripts\Export-PzPreview.ps1 $name"
    "  .\scripts\Export-PzPreview.ps1 $name -Poster"
    return
}

if (-not (Test-Path -LiteralPath $page)) { throw "No '$page'. Start one with -New." }
if (-not (Test-Path -LiteralPath $Edge)) { throw "Microsoft Edge not found at '$Edge'. Pass -Edge <path to msedge.exe>." }
if ($Size -eq 0) { $Size = if ($Poster) { 256 } else { 512 } }

$posterName = $null
if (-not $Out) {
    if ($Poster) {
        $modsDir = Join-Path $repo 'Contents\mods'
        $folders = @(Get-ChildItem -LiteralPath $modsDir -Directory -ErrorAction SilentlyContinue | ForEach-Object Name)
        if ($ModId) {
            if ($folders -notcontains $ModId) { throw "No folder '$ModId' in '$modsDir'. Folders: $($folders -join ', ')" }
            $folder = $ModId
        } elseif ($folders.Count -eq 1) {
            $folder = $folders[0]
        } elseif ($folders.Count -eq 0) {
            throw "No mod folders in '$modsDir'."
        } else {
            throw "'$modsDir' has several mod folders ($($folders -join ', ')); pick one with -ModId."
        }
        $posterName = $folder.ToLowerInvariant() + '_poster.png'
        $Out = Join-Path $modsDir "$folder\common\$posterName"
    } else {
        $Out = Join-Path $repo 'preview.png'
    }
}
$Out = [IO.Path]::GetFullPath($Out)
[void](New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Out))

$work = Join-Path ([IO.Path]::GetTempPath()) ('pz-preview-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
$shot = Join-Path $work 'shot.png'
try {
    $url = (New-Object Uri ([IO.Path]::GetFullPath($page))).AbsoluteUri + "?size=$Size"
    $edgeArgs = @('--headless', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
        "--window-size=$Size,$Size", "--virtual-time-budget=$WaitMs", "--user-data-dir=`"$work\profile`"",
        "--screenshot=`"$shot`"", "`"$url`"")
    $p = Start-Process -FilePath $Edge -ArgumentList $edgeArgs -Wait -PassThru -WindowStyle Hidden
    if (-not (Test-Path -LiteralPath $shot)) { throw "Edge exited with code $($p.ExitCode) and wrote no image." }
    Move-Item -LiteralPath $shot -Destination $Out -Force
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Image]::FromFile($Out)
try { $w = $img.Width; $h = $img.Height } finally { $img.Dispose() }
$bytes = (Get-Item -LiteralPath $Out).Length
'{0}: {1}x{2}, {3:N0} bytes' -f $Out, $w, $h, $bytes

if ($w -ne $Size -or $h -ne $Size) { Write-Warning "Expected ${Size}x${Size}, got ${w}x${h}." }
if (-not $Poster -and $bytes -gt 1024000) {
    Write-Warning "The game's uploader refuses a preview.png over 1,024,000 bytes."
}
if ($posterName) {
    # The mod.info the game reads: the newest version folder's, else common\'s (PzServerIni.ps1).
    $info = Get-PzModInfoFile (Split-Path -Parent (Split-Path -Parent $Out))
    $pattern = '^poster=' + [regex]::Escape($posterName) + '\s*$'
    $hasLine = $info -and @(Get-Content -LiteralPath $info | Where-Object { $_ -match $pattern }).Count -gt 0
    if (-not $hasLine) { Write-Warning "Add 'poster=$posterName' to the mod's mod.info so the game shows it." }
}
