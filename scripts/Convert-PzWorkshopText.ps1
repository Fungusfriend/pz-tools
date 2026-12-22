# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.1

<#
.SYNOPSIS
  Strips the description= prefixes from a mod's workshop.txt, to preview or edit the page elsewhere, or puts
  edited text back into it with the prefixes re-added.

.DESCRIPTION
  A Workshop page is the description= lines of the mod's workshop.txt, one line each. Tools such as Steam Text
  Editor (https://daug32.github.io/SteamTextEditor/), which previews Steam's BBCode, take the text without the
  prefixes. See "Previewing the page" in docs\WORKSHOP-PAGE.md.

  Without -Add: writes the page's text, one line per description= line (an empty one is an empty line), to the
  output, to -Out <file>, or to the clipboard with -Clipboard. workshop.txt is only read.

  With -Add: reads text from -From <file> or, with -Clipboard, from the clipboard, and replaces the page's
  description= lines with it, one description= line per line of text. The new lines go where the first
  description= line was (after title= if there was none); every other line (version=, title=, tags=,
  visibility=) stays as it is, and so do the file's line endings and byte order mark. One newline at the end of
  the text is dropped, so text written without -Add comes back unchanged. Text that already has description=
  prefixes, or is empty, is refused. -DryRun prints the new workshop.txt instead of writing it.

  Either way it warns when the page is over 7800 characters, which leaves room for the lines Steam appends on
  upload (description limit 8000).

.EXAMPLE
  .\scripts\Convert-PzWorkshopText.ps1 my-mod -Clipboard               # copy the page's text, without prefixes
  .\scripts\Convert-PzWorkshopText.ps1 my-mod -Add -Clipboard          # put the clipboard's text back
  .\scripts\Convert-PzWorkshopText.ps1 my-mod -Out page.txt            # to a file (UTF-8)
  .\scripts\Convert-PzWorkshopText.ps1 my-mod -Add -From page.txt -DryRun
#>
[CmdletBinding()]
param(
    # The mod's repo folder, next to pz-tools (or under -ReposRoot). Its workshop.txt is used.
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Mod,

    # Put text back into workshop.txt instead of taking it out.
    [switch]$Add,

    # Without -Add: copy the text to the clipboard. With -Add: read the text from the clipboard.
    [switch]$Clipboard,

    # Without -Add: write the text to this file (UTF-8, no byte order mark) instead of the output.
    [string]$Out,

    # With -Add: read the text from this file (UTF-8, with or without a byte order mark).
    [string]$From,

    # With -Add: print the new workshop.txt instead of writing it.
    [switch]$DryRun,

    # Folder holding the mod repos. Default: the folder above pz-tools.
    [string]$ReposRoot
)
$ErrorActionPreference = 'Stop'

$MaxDescription = 7800
$Prefix = 'description='
$Utf8NoBom = New-Object Text.UTF8Encoding $false

if ($Add) {
    if ($Out) { throw '-Out is for taking text out; with -Add, use -From or -Clipboard.' }
    if ($From -and $Clipboard) { throw 'Pass -From or -Clipboard, not both.' }
    if (-not $From -and -not $Clipboard) { throw 'With -Add, pass -From <file> or -Clipboard.' }
} else {
    if ($From) { throw '-From is for -Add.' }
    if ($DryRun) { throw '-DryRun is for -Add; without -Add nothing is written to workshop.txt.' }
    if ($Out -and $Clipboard) { throw 'Pass -Out or -Clipboard, not both.' }
}

if (-not $ReposRoot) { $ReposRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot) }
$repo = Join-Path $ReposRoot $Mod
if (-not (Test-Path -LiteralPath $repo -PathType Container)) { throw "No repo '$repo'. Wrong name, or pass -ReposRoot." }
$path = Join-Path $repo 'workshop.txt'
if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "No '$path'." }

# A path as given, made absolute against the current folder (not the process's, which .NET would use).
function Resolve-UserPath([string]$Path) {
    if (-not [IO.Path]::IsPathRooted($Path)) { $Path = Join-Path (Get-Location).ProviderPath $Path }
    [IO.Path]::GetFullPath($Path)
}

# Splits text into lines on CRLF, LF, or CR. With -DropFinal, a newline at the very end doesn't make an extra line.
function Split-Lines([string]$Text, [switch]$DropFinal) {
    $lines = @([regex]::Split($Text, "\r\n|\n|\r"))
    if ($DropFinal -and $lines.Count -gt 1 -and $lines[-1] -eq '') { $lines = @($lines[0..($lines.Count - 2)]) }
    , $lines
}

function Test-Length([string[]]$Lines) {
    $length = ($Lines -join "`n").Length
    if ($length -gt $MaxDescription) {
        Write-Warning "The page is $length characters, over $MaxDescription (Steam's limit is 8000, with the lines it appends)."
    }
    $length
}

$bytes = [IO.File]::ReadAllBytes($path)
$bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
$fileText = $Utf8NoBom.GetString($bytes, $(if ($bom) { 3 } else { 0 }), $bytes.Length - $(if ($bom) { 3 } else { 0 }))
$newline = if ($fileText.Contains("`r`n")) { "`r`n" } elseif ($fileText.Contains("`n")) { "`n" } else { "`r`n" }
$endsWithNewline = $fileText -match '(\r\n|\n|\r)$'
$fileLines = Split-Lines $fileText -DropFinal
$descIndexes = @(for ($i = 0; $i -lt $fileLines.Count; $i++) { if ($fileLines[$i].StartsWith($Prefix, 'Ordinal')) { $i } })

if (-not $Add) {
    if ($descIndexes.Count -eq 0) { throw "'$path' has no $Prefix lines." }
    $lines = @($descIndexes | ForEach-Object { $fileLines[$_].Substring($Prefix.Length) })
    $length = Test-Length $lines
    if ($Clipboard) {
        Set-Clipboard -Value ($lines -join "`r`n")
        "Copied the page's text from $path to the clipboard: $($lines.Count) lines, $length characters."
    } elseif ($Out) {
        $outPath = Resolve-UserPath $Out
        [IO.File]::WriteAllText($outPath, ($lines -join "`r`n") + "`r`n", $Utf8NoBom)
        "Wrote the page's text from $path to ${outPath}: $($lines.Count) lines, $length characters."
    } else {
        $lines
    }
    return
}

if ($Clipboard) {
    $text = Get-Clipboard -Raw
    if ($null -eq $text) { $text = '' }
    $source = 'the clipboard'
} else {
    $fromPath = Resolve-UserPath $From
    if (-not (Test-Path -LiteralPath $fromPath -PathType Leaf)) { throw "No file '$fromPath'." }
    $text = [IO.File]::ReadAllText($fromPath, $Utf8NoBom)   # a byte order mark is still detected and dropped
    $source = $fromPath
}
$newLines = Split-Lines $text -DropFinal
if (-not ($newLines | Where-Object { $_.Trim() -ne '' })) { throw "The text from $source is empty; workshop.txt is unchanged." }
$prefixed = @($newLines | Where-Object { $_.StartsWith($Prefix, 'Ordinal') })
if ($prefixed.Count) {
    throw "The text from $source already has $Prefix prefixes ($($prefixed.Count) lines); pass it without them."
}
$length = Test-Length $newLines

# Where the new lines go: at the first description= line, else after title= (or version=), else at the top.
if ($descIndexes.Count) {
    $at = $descIndexes[0]
} else {
    $at = 0
    for ($i = 0; $i -lt $fileLines.Count; $i++) {
        if ($fileLines[$i].StartsWith('title=', 'Ordinal') -or $fileLines[$i].StartsWith('version=', 'Ordinal')) { $at = $i + 1 }
    }
}
$result = New-Object Collections.Generic.List[string]
for ($i = 0; $i -lt $fileLines.Count; $i++) {
    if ($i -eq $at) { foreach ($l in $newLines) { $result.Add($Prefix + $l) } }
    if ($descIndexes -notcontains $i) { $result.Add($fileLines[$i]) }
}
if ($at -ge $fileLines.Count) { foreach ($l in $newLines) { $result.Add($Prefix + $l) } }

$newText = ($result -join $newline) + $(if ($endsWithNewline) { $newline } else { '' })
if ($newText -ceq $fileText) {
    "No change: $path already has this text."
    return
}
if ($DryRun) {
    Split-Lines $newText -DropFinal | ForEach-Object { $_ }
    "Dry run: $path not written ($($newLines.Count) description lines, $length characters)."
    return
}
$newBytes = $Utf8NoBom.GetBytes($newText)
if ($bom) { $newBytes = [byte[]](0xEF, 0xBB, 0xBF) + $newBytes }
[IO.File]::WriteAllBytes($path, $newBytes)
"Wrote $($newLines.Count) description lines from $source to $path ($length characters)."
