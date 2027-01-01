# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.1.0

# Dev folder locations shared by the pz-tools scripts. Dot-source it: . (Join-Path $PSScriptRoot 'PzPaths.ps1')
#
# Every dev folder (profiles, bytecode dump) sits under one root. To move them, move the folders and then either:
#   - set the user environment variable PZ_DEV_ROOT to the new root (machine-specific, nothing to commit), or
#   - change $PzDefaultDevRoot below.
# A script's -DevRoot parameter overrides both for one run. Launch shortcuts hold full paths: update them by hand.

$PzDefaultDevRoot = 'C:\Development'

# Folder names under the root.
$PzDevFolders = @{
    Game          = 'PZ-Dev'                  # Steam dev game profile
    Server        = 'PZ-Dev-Server'           # Steam dev dedicated server profile
    NoSteamA      = 'PZ-Dev-NoSteam-A'        # non-Steam client A
    NoSteamB      = 'PZ-Dev-NoSteam-B'        # non-Steam client B
    NoSteamC      = 'PZ-Dev-NoSteam-C'        # non-Steam client C, optional (see Get-PzNoSteamClients)
    NoSteamServer = 'PZ-Dev-Server-NoSteam'   # non-Steam dedicated server
    NoSteamDump   = 'PZ-Dev-Dump-NoSteam'     # non-Steam server for data dumps, optional
    Bytecode      = 'PZ-Bytecode'             # Dump-PzBytecode.ps1 output
}

# The dev root: -DevRoot if given, else PZ_DEV_ROOT, else $PzDefaultDevRoot.
function Get-PzDevRoot([string]$DevRoot) {
    if (-not $DevRoot) { $DevRoot = $env:PZ_DEV_ROOT }
    if (-not $DevRoot) { $DevRoot = $PzDefaultDevRoot }
    # No TrimEnd: a drive root such as D:\ would become D:, which is relative to that drive's current folder.
    $DevRoot = [IO.Path]::GetFullPath($DevRoot)
    # Fail here rather than create fresh, empty profiles when the root moved or its drive is missing.
    if (-not (Test-Path -LiteralPath $DevRoot -PathType Container)) {
        throw "Dev root '$DevRoot' doesn't exist. Pass -DevRoot, or set PZ_DEV_ROOT (see PzPaths.ps1)."
    }
    $DevRoot
}

# Steam library folders (each holds steamapps\), from the registry and libraryfolders.vdf.
function Get-PzSteamLibraries {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return @() }
    $steam = $steam -replace '/', '\'
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        $libs += Select-String -LiteralPath $vdf -Pattern '"path"\s+"([^"]+)"' |
            ForEach-Object { $_.Matches[0].Groups[1].Value -replace '\\\\', '\' }
    }
    @($libs | ForEach-Object { [IO.Path]::GetFullPath($_).TrimEnd('\') } | Sort-Object -Unique)
}

# Folder Steam downloaded a Project Zomboid Workshop item to, or $null if it isn't downloaded.
function Get-PzWorkshopItemDir([string]$ItemId) {
    foreach ($lib in Get-PzSteamLibraries) {
        $dir = [IO.Path]::Combine($lib, 'steamapps\workshop\content\108600', $ItemId)
        if (Test-Path -LiteralPath $dir -PathType Container) { return $dir }
    }
    $null
}

# True if anything is at $Path, a broken link included (Test-Path says $false for a link whose target is gone).
function Test-PzPathEntry([string]$Path) {
    try { [void][IO.File]::GetAttributes($Path); $true } catch { $false }
}

# True for a junction or symbolic link, broken or not. Writing into one writes into its target.
function Test-PzReparsePoint([string]$Path) {
    try { [bool]([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) } catch { $false }
}

# Target of a junction or symbolic link, or $null.
function Get-PzLinkTarget([string]$Path) {
    try {
        $t = (Get-Item -LiteralPath $Path -Force -ErrorAction Stop).Target
        if ($t) { return [IO.Path]::GetFullPath(@($t)[0]).TrimEnd('\') }
    } catch { }
    $null
}

# Full path of a folder from $PzDevFolders, e.g. Get-PzDevPath $root NoSteamA.
function Get-PzDevPath([string]$Root, [string]$Name) {
    if (-not $PzDevFolders.ContainsKey($Name)) { throw "Unknown dev folder '$Name'." }
    [IO.Path]::Combine($Root, $PzDevFolders[$Name])
}

# Non-Steam client profiles: A and B always, C only if its folder exists. C is an optional third client
# (docs\MP-TWO-CLIENTS.md): creating PZ-Dev-NoSteam-C opts in, so two-client setups don't get a third, unused profile.
function Get-PzNoSteamClients([string]$Root) {
    $clients = @((Get-PzDevPath $Root NoSteamA), (Get-PzDevPath $Root NoSteamB))
    $c = Get-PzDevPath $Root NoSteamC
    if (Test-Path -LiteralPath $c -PathType Container) { $clients += $c }
    $clients
}
