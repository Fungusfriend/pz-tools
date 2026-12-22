# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.1

<#
.SYNOPSIS
  Compare two bytecode dumps from Dump-PzBytecode.ps1 member by member, to see what a game update changed.

.DESCRIPTION
  Lists the methods and fields that were added (+), removed (-), or changed (~) between two dumps, per class.
  Changes that only move code around are ignored: source line markers, bytecode offsets, branch and switch
  targets, exception table ranges, local variable slot numbers (the names stay), and the Code: size line. So a
  method shows as changed only when its instructions, the fields and methods it uses, its constants, its
  annotations, or its declaration changed.

  With -Method, prints the diff of that method's bytecode (every overload) instead, cleaned up the same way.
  That needs git on the PATH (it runs git diff --no-index).

  By default it compares the two newest builds in <dev root>\PZ-Bytecode (highest build ids). -Old and -New take
  a build id (26486631 or build-26486631) or a dump folder.

  The output quotes the game's code: keep it for your own reference, do not commit or publish it.

.EXAMPLE
  .\Compare-PzBytecode.ps1 -Class IsoPlayer, zombie.chat.ChatElement   # changed members of these classes
.EXAMPLE
  .\Compare-PzBytecode.ps1 -Class ISWorldObjectContextMenuLogic -Method doClickedPlayerMenu
.EXAMPLE
  .\Compare-PzBytecode.ps1 -All                                         # every changed class (about 1.5 min)
.EXAMPLE
  .\Compare-PzBytecode.ps1 -Class GameClient -Old 26486631 -New 27379912
#>
[CmdletBinding()]
param(
    # Classes to compare: full name (zombie.chat.ChatElement or zombie/chat/ChatElement), inner class with dots
    # or $, or a bare simple name matched in any package.
    [Parameter(Position = 0)]
    [string[]]$Class,

    # Method or field names: print their bytecode diff. Needs exactly one -Class.
    [string[]]$Method,

    # Compare every class in both dumps.
    [switch]$All,

    # Older dump: build id or folder. Default: the second-newest build under the dev root.
    [string]$Old,

    # Newer dump: build id or folder. Default: the newest build under the dev root.
    [string]$New,

    # Folder holding the dev folders (PzPaths.ps1). Used to find dumps given by build id or by default.
    [string]$DevRoot,

    # Lines of context around each change with -Method.
    [int]$Context = 3
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'PzPaths.ps1')

if ($All -and $Class) { throw 'Give -Class or -All, not both.' }
if (-not $All -and -not $Class) { throw 'Give -Class <name> or -All.' }
if ($Method -and @($Class).Count -ne 1) { throw '-Method needs exactly one -Class.' }

# --- Dumps ------------------------------------------------------------------------------------

function Get-BuildDirs([string]$Root) {
    if (-not (Test-Path -LiteralPath $Root)) { return @() }
    @(Get-ChildItem -LiteralPath $Root -Directory | Where-Object { $_.Name -match '^build-(\d+)$' } |
        Sort-Object { [long]($_.Name -replace '^build-', '') } -Descending)
}

function Resolve-Dump([string]$Spec, [string]$Root) {
    if (Test-Path -LiteralPath $Spec -PathType Container) { return (Resolve-Path -LiteralPath $Spec).ProviderPath }
    $name = if ($Spec -match '^build-') { $Spec } else { "build-$Spec" }
    $dir = Join-Path $Root $name
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { throw "No dump '$Spec' (looked for $dir)." }
    $dir
}

function Test-Folder([string]$p) { $p -and (Test-Path -LiteralPath $p -PathType Container) }

# The dev root is needed only to find dumps by build id or by default.
$bytecodeRoot = $null
if (-not (Test-Folder $Old) -or -not (Test-Folder $New)) {
    $bytecodeRoot = Get-PzDevPath (Get-PzDevRoot $DevRoot) Bytecode
}
$builds = if ($bytecodeRoot) { Get-BuildDirs $bytecodeRoot } else { @() }
if (-not $New) {
    if ($builds.Count -lt 1) { throw "No build-<id> dumps in $bytecodeRoot. Run Dump-PzBytecode.ps1 first." }
    $New = $builds[0].FullName
}
$NewDir = Resolve-Dump $New $bytecodeRoot
if (-not $Old) {
    # The newest build older than -New (or, if -New isn't a build-<id> folder, the newest other build).
    $newId = if ((Split-Path -Leaf $NewDir) -match '^build-(\d+)$') { [long]$Matches[1] } else { [long]::MaxValue }
    $older = @($builds | Where-Object {
        $_.FullName -ne $NewDir -and [long]($_.Name -replace '^build-', '') -lt $newId })
    if ($older.Count -lt 1) { throw "Need two dumps to compare; found only $NewDir. Pass -Old." }
    $Old = $older[0].FullName
}
$OldDir = Resolve-Dump $Old $bytecodeRoot
foreach ($d in $OldDir, $NewDir) {
    if (-not (Test-Path -LiteralPath (Join-Path $d '_index.txt'))) { throw "$d is not a dump (no _index.txt)." }
}

# Class names (internal form, zombie/chat/ChatElement) listed in a dump's _index.txt.
function Get-ClassNames([string]$Dir) {
    $names = New-Object Collections.Generic.List[string]
    foreach ($l in [IO.File]::ReadAllLines((Join-Path $Dir '_index.txt'))) {
        $tab = $l.IndexOf("`t")
        if ($tab -gt 0) { $names.Add($l.Substring(0, $tab)) }
    }
    , $names
}

$oldNames = Get-ClassNames $OldDir
$newNames = Get-ClassNames $NewDir
$allNames = @($oldNames + $newNames | Sort-Object -Unique)

# Matches a -Class query against the class names, as Dump-PzBytecode.ps1 does: full name with dots or slashes,
# inner classes with dots or $, or a simple name (with its outer classes) in any package. Case is ignored.
function Resolve-ClassName([string]$Query) {
    $q = ($Query -replace '\.class$', '') -replace '\.', '/'
    $exact = @($allNames | Where-Object { $_ -ieq $q })
    if ($exact.Count) { return $exact }
    # Try each split between package and nested class names: a/b/C/D -> a/b/C$D, a/b$C$D ...
    $parts = $q -split '/'
    $forms = @()
    for ($i = $parts.Count; $i -ge 1; $i--) {
        $outer = ($parts[0..($i - 1)] -join '/')
        $inner = if ($i -lt $parts.Count) { '$' + ($parts[$i..($parts.Count - 1)] -join '$') } else { '' }
        $forms += "$outer$inner"
    }
    $found = @()
    foreach ($f in $forms) {
        $found += @($allNames | Where-Object { $_ -ieq $f -or $_ -ilike "*/$f" })
    }
    @($found | Sort-Object -Unique)
}

# --- Normalizing ----------------------------------------------------------------------------------

$rx = [Text.RegularExpressions.RegexOptions]::Multiline
$normalizers = @(
    @('^[ \t]*// line \d+[ \t]*\r?\n', ''),                                  # source line markers
    @('^[ \t]*Code: stack=[^\r\n]*\r?\n', ''),                               # sizes
    @('^([ \t]*)(-?\d+|default):[ \t]+\d+([ \t]*\})?[ \t]*$', '$1case $2: N$3'), # switch table entries
    @('^[ \t]*\d+:[ \t]+', '    '),                                          # bytecode offsets
    @('\b(goto(?:_w)?|if\w*|jsr(?:_w)?)([ \t]+)\d+', '$1$2N'),               # branch targets
    @('try \[\d+, \d+\) -> \d+', 'try [N, N) -> N'),                         # exception table ranges
    @('\b([ailfd](?:load|store)|ret)(?:_\d|[ \t]+\d+)', '$1 #'),             # local variable slots
    @('\biinc([ \t]+)\d+,', 'iinc$1#,')
)

function Get-NormalizedText([string]$Path) {
    $t = [IO.File]::ReadAllText($Path)
    foreach ($n in $normalizers) { $t = [regex]::Replace($t, $n[0], $n[1], $rx) }
    $t
}

# Splits a normalized class dump into members: header (declaration lines before the first member, without the
# "// class ... class-file" line, which changes with every compiler update) and one entry per method or field,
# keyed by its declaration. Annotations above a member belong to it.
function Get-Members([string]$Text) {
    $members = New-Object 'Collections.Specialized.OrderedDictionary'
    $header = New-Object Collections.Generic.List[string]
    $pending = New-Object Collections.Generic.List[string]
    $cur = $null
    foreach ($l in ($Text -split '\r?\n')) {
        if ($l -match '^// class ') { continue }
        if ($l -match '^  @') { $pending.Add($l); continue }
        if ($l -match '^  [^ @}]' -and $l.TrimEnd().EndsWith(';')) {
            $key = $l.Trim()
            $cur = New-Object Collections.Generic.List[string]
            $cur.AddRange($pending); $pending.Clear()
            $cur.Add($l)
            $members[$key] = $cur
            continue
        }
        if ($null -eq $cur) { $header.Add($l) } else { $cur.Add($l) }
    }
    New-Object PSObject -Property @{ Header = ($header -join "`n").Trim(); Members = $members }
}

function Get-ClassFile([string]$Dir, [string]$Name) { Join-Path $Dir (($Name -replace '/', '\') + '.txt') }

# Lines describing what changed in one class; nothing if it didn't.
function Compare-Class([string]$Name) {
    $o = Get-ClassFile $OldDir $Name; $n = Get-ClassFile $NewDir $Name
    $hasOld = Test-Path -LiteralPath $o; $hasNew = Test-Path -LiteralPath $n
    if (-not $hasOld -and -not $hasNew) { return @("${Name}: not in either dump") }
    if (-not $hasOld) { return @("${Name}: added") }
    if (-not $hasNew) { return @("${Name}: removed") }
    if ([IO.File]::ReadAllText($o) -ceq [IO.File]::ReadAllText($n)) { return @() }
    $ot = Get-NormalizedText $o; $nt = Get-NormalizedText $n
    if ($ot -ceq $nt) { return @() }
    $A = Get-Members $ot; $B = Get-Members $nt
    $out = @()
    if ($A.Header -cne $B.Header) { $out += '  ~ (class declaration)' }
    foreach ($k in $B.Members.Keys) {
        if (-not $A.Members.Contains($k)) { $out += "  + $k" }
        elseif (($A.Members[$k] -join "`n") -cne ($B.Members[$k] -join "`n")) { $out += "  ~ $k" }
    }
    foreach ($k in $A.Members.Keys) { if (-not $B.Members.Contains($k)) { $out += "  - $k" } }
    if (-not $out.Count) { return @() }
    @("${Name}:") + $out
}

# Members of a class whose name is $MemberName (methods, overloads included, and fields).
function Select-Members($Parsed, [string]$MemberName) {
    $re = '[ .]' + [regex]::Escape($MemberName) + '(\(|;$)'
    @($Parsed.Members.Keys | Where-Object { $_ -match $re })
}

# The text of these members of a parsed class (those it has), blank-line separated; '' for a missing class.
function Get-MemberText($Parsed, [string[]]$Keys) {
    if (-not $Parsed) { return '' }
    $texts = @($Keys | Where-Object { $Parsed.Members.Contains($_) } |
               ForEach-Object { $Parsed.Members[$_] -join "`n" })
    $texts -join "`n`n"
}

# --- Run ----------------------------------------------------------------------------------------

Write-Output "Comparing $(Split-Path -Leaf $OldDir) -> $(Split-Path -Leaf $NewDir)"

if ($All) {
    $changed = 0
    foreach ($name in $allNames) {
        $lines = @(Compare-Class $name)
        if ($lines.Count) { $changed++; $lines }
    }
    Write-Output "$changed of $($allNames.Count) classes changed."
    return
}

$targets = @()
foreach ($q in $Class) {
    $m = @(Resolve-ClassName $q)
    if ($m.Count -eq 0) { Write-Warning "No class matches '$q'."; continue }
    if ($m.Count -gt 1) {
        Write-Warning ("'$q' matches $($m.Count) classes; use the full name:`n  " + ($m -join "`n  "))
        continue
    }
    $targets += $m[0]
}

if (-not $Method) {
    foreach ($name in $targets) {
        $lines = @(Compare-Class $name)
        if ($lines.Count) { $lines } else { "${name}: unchanged" }
    }
    return
}

if ($targets.Count -ne 1) { return }
$name = $targets[0]
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw '-Method needs git on the PATH.' }
$o = Get-ClassFile $OldDir $name; $n = Get-ClassFile $NewDir $name
$A = if (Test-Path -LiteralPath $o) { Get-Members (Get-NormalizedText $o) } else { $null }
$B = if (Test-Path -LiteralPath $n) { Get-Members (Get-NormalizedText $n) } else { $null }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('pz-compare-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
[void][IO.Directory]::CreateDirectory($tmp)
try {
    foreach ($mn in $Method) {
        $keys = @()
        if ($A) { $keys += Select-Members $A $mn }
        if ($B) { $keys += Select-Members $B $mn }
        $keys = @($keys | Select-Object -Unique)
        if (-not $keys.Count) { Write-Warning "${name}: no member named '$mn' in either dump."; continue }
        $oldText = Get-MemberText $A $keys
        $newText = Get-MemberText $B $keys
        Write-Output "=== $name.$mn"
        if ($oldText -ceq $newText) { Write-Output '(unchanged)'; continue }
        $of = Join-Path $tmp 'old.txt'; $nf = Join-Path $tmp 'new.txt'
        [IO.File]::WriteAllText($of, $oldText + "`n"); [IO.File]::WriteAllText($nf, $newText + "`n")
        # Run from the temp folder, so no repo's .gitattributes or config applies; git writes hints to stderr.
        $ErrorActionPreference = 'Continue'
        $gitArgs = @('-C', $tmp, '-c', 'core.autocrlf=false', '-c', 'core.safecrlf=false',
                     'diff', '--no-index', '--no-color', "-U$Context", '--', 'old.txt', 'new.txt')
        $diff = & git @gitArgs 2>$null
        $ErrorActionPreference = 'Stop'
        $global:LASTEXITCODE = 0   # git diff exits 1 when the files differ; that's not a failure here
        # Drop git's file header (diff --git, index, ---, +++); keep the hunks.
        @($diff) | Where-Object { $_ -notmatch '^(diff --git|index |--- |\+\+\+ |(new|deleted) file mode)' }
    }
}
finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
