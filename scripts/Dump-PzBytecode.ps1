# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.1

<#
.SYNOPSIS
  Dump Project Zomboid's Java bytecode as readable text (javap -c -p style) for mod research.

.DESCRIPTION
  Reads the game's classes (projectzomboid.jar in Build 42, loose .class files in Build 41) and
  writes one text file per class: declaration, fields with constant values, method signatures with
  parameter names and generics, annotations, and disassembled bytecode with source line numbers,
  local variable names, resolved field/method references, lambda targets and string-concat templates.

  No JDK needed: the disassembler (PzJavap.cs, next to this script) is compiled on the fly by PowerShell.

  Output goes to <OutDir>\build-<Steam build id>, so dumps from different game updates sit side by
  side and can be diffed to see what a patch changed. An existing dump of the same build is replaced.

  The output is the game's code: keep it for your own reference, do not commit or redistribute it.

.EXAMPLE
  .\Dump-PzBytecode.ps1                                   # all zombie.* classes -> <dev root>\PZ-Bytecode\build-<id>
.EXAMPLE
  .\Dump-PzBytecode.ps1 -Class IsoPlayer                  # print one class to the console
.EXAMPLE
  .\Dump-PzBytecode.ps1 -Class zombie.characters.IsoGameCharacter.Location -SignaturesOnly
.EXAMPLE
  .\Dump-PzBytecode.ps1 -Include 'zombie/characters/*', 'zombie/inventory/*'
.EXAMPLE
  .\Dump-PzBytecode.ps1 -Include * -SignaturesOnly        # every class in the jar, API only
.EXAMPLE
  .\Dump-PzBytecode.ps1 -Path D:\SomeMod\media\java\MyMod.jar -OutDir D:\Dumps\MyMod
#>
[CmdletBinding(DefaultParameterSetName = 'All')]
param(
    # Print these classes to the pipeline instead of writing files. Full name (zombie.iso.IsoCell,
    # zombie/iso/IsoCell), inner class with dots or $, or a bare simple name matched in any package.
    [Parameter(Mandatory, ParameterSetName = 'Class', Position = 0)]
    [string[]]$Class,

    # Classes to dump, as wildcards on the class name (dots or slashes). Default: the game's own code.
    [Parameter(ParameterSetName = 'All')]
    [string[]]$Include = @('zombie/*'),

    # Classes to leave out, same wildcard form.
    [Parameter(ParameterSetName = 'All')]
    [string[]]$Exclude = @(),

    # Root folder for dumps. Each build gets its own subfolder.
    # Default: PZ-Bytecode under the dev root (-DevRoot, else $env:PZ_DEV_ROOT, else C:\Development; PzPaths.ps1).
    [Parameter(ParameterSetName = 'All')]
    [string]$OutDir,

    # Folder holding the dev folders. Ignored when -OutDir is given.
    [Parameter(ParameterSetName = 'All')]
    [string]$DevRoot,

    # Declarations only (no bytecode). Much smaller, good for browsing the API.
    [switch]$SignaturesOnly,

    # Game install folder. Default: found through Steam.
    [string]$GameDir,

    # Jar, folder of .class files, or single .class file to read instead of the game's code.
    # With -Path, the output goes straight into -OutDir (no build subfolder).
    [string]$Path
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'PzPaths.ps1')
# -Class prints to the console and needs no output folder.
if ($PSCmdlet.ParameterSetName -eq 'All' -and -not $OutDir) { $OutDir = Get-PzDevPath (Get-PzDevRoot $DevRoot) Bytecode }

# --- Compile the disassembler ------------------------------------------------
if (-not ('PzTools.Javap' -as [type])) {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -Path (Join-Path $PSScriptRoot 'PzJavap.cs') `
             -ReferencedAssemblies ([System.IO.Compression.ZipArchive].Assembly.Location)
}

# This script's version (its header's Version: line) and the disassembler's, for _dump-info.txt. The disassembler's
# comes from the compiled type, not the file: a session keeps the first PzJavap.cs it compiled, even after an edit.
function Get-PzDumpVersions {
    $own = 'unknown'
    foreach ($line in [IO.File]::ReadAllLines($PSCommandPath) | Select-Object -First 5) {
        if ($line -match '^# Version: (\S+)$') { $own = $Matches[1]; break }
    }
    $attr = @([PzTools.Javap].Assembly.GetCustomAttributes([Reflection.AssemblyInformationalVersionAttribute], $false))
    $javap = if ($attr.Count) { $attr[0].InformationalVersion } else { 'unknown' }
    "Dump-PzBytecode.ps1 $own, PzJavap.cs $javap"
}

function Find-PzGameDir {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return $null }
    $libraries = @($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
        $libraries += Select-String -LiteralPath $vdf -Pattern '"path"\s+"([^"]+)"' |
            ForEach-Object { $_.Matches[0].Groups[1].Value -replace '\\\\', '\' }
    }
    foreach ($lib in $libraries) {
        $dir = Join-Path $lib 'steamapps\common\ProjectZomboid'
        if (Test-Path -LiteralPath $dir) { return (Resolve-Path -LiteralPath $dir).Path }
    }
    return $null
}

function Get-PzBuildId([string]$Dir) {
    # <library>\steamapps\common\ProjectZomboid -> <library>\steamapps\appmanifest_108600.acf
    $acf = Join-Path (Split-Path -Parent (Split-Path -Parent $Dir)) 'appmanifest_108600.acf'
    if (-not (Test-Path -LiteralPath $acf)) { return $null }
    $m = Select-String -LiteralPath $acf -Pattern '"buildid"\s+"(\d+)"' | Select-Object -First 1
    if ($m) { $m.Matches[0].Groups[1].Value } else { $null }
}

# --- Pick the input -----------------------------------------------------------
$buildId = $null
if ($Path) {
    $inputPath = (Resolve-Path -LiteralPath $Path).Path
} else {
    if (-not $GameDir) { $GameDir = Find-PzGameDir }
    if (-not $GameDir -or -not (Test-Path -LiteralPath $GameDir)) {
        throw 'Project Zomboid install not found through Steam. Pass -GameDir <install folder>.'
    }
    $jar = Join-Path $GameDir 'projectzomboid.jar'
    if (Test-Path -LiteralPath $jar) {
        $inputPath = $jar                                        # Build 42+
    } elseif (Test-Path -LiteralPath (Join-Path $GameDir 'zombie')) {
        $inputPath = $GameDir                                    # Build 41: loose classes
    } else {
        throw "No projectzomboid.jar or zombie\ folder in '$GameDir'."
    }
    $buildId = Get-PzBuildId $GameDir
}

$source = New-Object PzTools.ClassSource $inputPath
try {
    # --- Single classes to the console -----------------------------------------
    if ($PSCmdlet.ParameterSetName -eq 'Class') {
        foreach ($q in $Class) {
            $hits = [PzTools.Javap]::Resolve($source, $q)
            if ($hits.Count -eq 0) { Write-Error "No class matches '$q'." -ErrorAction Continue; continue }
            if ($hits.Count -gt 1) {
                Write-Warning ("'$q' matches $($hits.Count) classes; use the full name:`n  " +
                               (($hits | ForEach-Object { $_ -replace '/', '.' }) -join "`n  "))
                continue
            }
            [PzTools.Javap]::Disassemble($source.Read($hits[0]), [bool]$SignaturesOnly)
        }
        return
    }

    # --- Whole dump to files ---------------------------------------------------
    if ($Path) {
        $target = [IO.Path]::GetFullPath($OutDir)
    } else {
        $target = Join-Path ([IO.Path]::GetFullPath($OutDir)) ("build-" + $(if ($buildId) { $buildId } else { 'unknown' }))
    }
    $marker = Join-Path $target '_dump-info.txt'
    if (Test-Path -LiteralPath $target) {
        if (Test-Path -LiteralPath $marker) {
            Remove-Item -LiteralPath $target -Recurse -Force    # our own earlier dump: regenerate
        } elseif (Get-ChildItem -LiteralPath $target -Force | Select-Object -First 1) {
            throw "'$target' exists and is not a dump made by this script. Refusing to write into it."
        }
    }
    New-Item -ItemType Directory -Force -Path $target | Out-Null

    $sw = [Diagnostics.Stopwatch]::StartNew()
    $progress = [Action[int, int, string]] {
        param($done, $total, $name)
        $pct = if ($total) { [int](100 * $done / $total) } else { 100 }
        Write-Progress -Activity 'Disassembling' -Status "$done / $total  $name" -PercentComplete $pct
    }
    $result = [PzTools.Javap]::DumpAll($source, $target, $Include, $Exclude, [bool]$SignaturesOnly, $progress)
    Write-Progress -Activity 'Disassembling' -Completed

    @(
        "source:    $inputPath"
        "build id:  $(if ($buildId) { $buildId } else { 'n/a' })"
        "source date: $((Get-Item -LiteralPath $inputPath).LastWriteTime.ToString('yyyy-MM-dd HH:mm'))"
        "dumped:    $((Get-Date).ToString('yyyy-MM-dd HH:mm'))"
        "versions:  $(Get-PzDumpVersions)"
        "include:   $($Include -join ', ')"
        "exclude:   $($Exclude -join ', ')"
        "mode:      $(if ($SignaturesOnly) { 'signatures only' } else { 'full bytecode' })"
        "classes:   $($result.Classes)"
        "errors:    $($result.Errors.Count)"
    ) + $result.Errors | Set-Content -LiteralPath $marker -Encoding UTF8

    if ($result.Classes -eq 0) { Write-Warning "No classes matched -Include $($Include -join ', ')." }
    foreach ($e in $result.Errors) { Write-Warning $e }
    Write-Host ("Dumped {0} classes to {1} in {2:n1}s ({3} errors)." -f
                $result.Classes, $target, $sw.Elapsed.TotalSeconds, $result.Errors.Count)
}
finally {
    $source.Dispose()
}
