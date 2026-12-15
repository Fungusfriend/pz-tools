# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# Checks across the repo: scripts parse, license headers, script versions, style, JSON, the README script table, and
# Markdown links.

. (Join-Path $PSScriptRoot 'TestLib.ps1')

$CodeFiles = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'scripts'), (Join-Path $RepoRoot 'tests') -File |
               Where-Object { $_.Extension -in '.ps1', '.cs' })
$MarkdownFiles = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -File -Filter '*.md' |
                   Where-Object { $_.FullName -notmatch '\\\.git\\' })

function Get-RepoPath([IO.FileInfo]$File) { $File.FullName.Substring($RepoRoot.Length + 1) }

Test 'every .ps1 parses' {
    $bad = @()
    foreach ($f in $CodeFiles | Where-Object Extension -eq '.ps1') {
        $tokens = $null; $errors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
        foreach ($e in $errors) { $bad += "$(Get-RepoPath $f):$($e.Extent.StartLineNumber): $($e.Message)" }
    }
    Assert-Equal @() $bad
}

Test 'every .ps1 and .cs starts with the MIT copyright and SPDX lines' {
    $bad = @()
    foreach ($f in $CodeFiles) {
        $head = @([IO.File]::ReadAllLines($f.FullName) | Select-Object -First 2)
        $c = if ($f.Extension -eq '.cs') { '//' } else { '#' }
        if ($head.Count -lt 2 -or $head[0] -notmatch "^$c Copyright \(c\) \d{4} Fungusfriend$" -or
            $head[1] -ne "$c SPDX-License-Identifier: MIT") { $bad += Get-RepoPath $f }
    }
    Assert-Equal @() $bad
}

# Each script's version: bumped in every change to it (README, Versions).
Test 'every script has a MAJOR.MINOR.PATCH version line after the license lines' {
    $bad = @()
    foreach ($f in $CodeFiles | Where-Object { $_.DirectoryName -like '*\scripts' }) {
        $c = if ($f.Extension -eq '.cs') { '//' } else { '#' }
        $head = @([IO.File]::ReadAllLines($f.FullName) | Select-Object -First 3)
        if ($head.Count -lt 3 -or $head[2] -notmatch "^$c Version: (0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$") {
            $bad += Get-RepoPath $f
        }
    }
    Assert-Equal @() $bad
}

Test '.ps1 files are ASCII (Windows PowerShell 5.1 reads files without a BOM as ANSI)' {
    $bad = @()
    foreach ($f in $CodeFiles | Where-Object Extension -eq '.ps1') {
        $bytes = [IO.File]::ReadAllBytes($f.FullName)
        $i = [Array]::FindIndex($bytes, [Predicate[byte]] { param($b) $b -gt 0x7F })
        if ($i -ge 0) { $bad += "$(Get-RepoPath $f) at byte $i" }
    }
    Assert-Equal @() $bad
}

# Only tests\ for now: scripts\ has older lines over 120.
Test 'test code lines are at most 120 characters' {
    $bad = @()
    foreach ($f in $CodeFiles | Where-Object { $_.DirectoryName -like '*\tests' }) {
        $n = 0
        foreach ($line in [IO.File]::ReadAllLines($f.FullName)) {
            $n++
            if ($line.Length -gt 120) { $bad += "$(Get-RepoPath $f):$n ($($line.Length))" }
        }
    }
    Assert-Equal @() $bad
}

Test 'JSON files parse' {
    foreach ($f in Get-ChildItem -LiteralPath $RepoRoot -Recurse -File -Filter '*.json' |
                   Where-Object { $_.FullName -notmatch '\\\.git\\' }) {
        try { Get-Content -Raw -LiteralPath $f.FullName | ConvertFrom-Json | Out-Null }
        catch { Fail "$(Get-RepoPath $f): $($_.Exception.Message)" }
    }
}

Test 'the README lists every script' {
    $readme = Get-TestFile (Join-Path $RepoRoot 'README.md')
    $missing = @(Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'scripts') -Filter '*.ps1' |
                 Where-Object { $readme -notmatch [regex]::Escape("``scripts\$($_.Name)``") } |
                 ForEach-Object Name)
    Assert-Equal @() $missing
}

# --- Markdown links ----------------------------------------------------------------------------------

# Lines outside fenced code blocks.
function Get-ProseLines([string]$Path) {
    $inFence = $false
    $n = 0
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $n++
        if ($line -match '^\s*(```|~~~)') { $inFence = -not $inFence; continue }
        if (-not $inFence) { New-Object PSObject -Property @{ Number = $n; Text = $line } }
    }
}

# The anchors GitHub makes for a Markdown file's headings: lowercase, punctuation dropped, spaces to hyphens, and
# -1, -2 ... on repeats.
function Get-Anchors([string]$Path) {
    $seen = @{}
    foreach ($l in Get-ProseLines $Path) {
        if ($l.Text -notmatch '^#{1,6}\s+(.+?)\s*#*\s*$') { continue }
        $t = $Matches[1] -replace '\[([^\]]*)\]\([^)]*\)', '$1'      # link text only
        $slug = ($t.ToLowerInvariant() -replace '[^\p{L}\p{N}\s_-]', '') -replace ' ', '-'
        if ($seen.ContainsKey($slug)) { $seen[$slug]++; "$slug-$($seen[$slug])" }
        else { $seen[$slug] = 0; $slug }
    }
}

Test 'Markdown links to files and headings in the repo resolve' {
    $anchors = @{}
    $bad = @()
    foreach ($f in $MarkdownFiles) {
        foreach ($l in Get-ProseLines $f.FullName) {
            # Inline code can hold text that looks like a link.
            $text = $l.Text -replace '`[^`]*`', ''
            foreach ($m in [regex]::Matches($text, '\]\(([^)\s]+)\)')) {
                $link = $m.Groups[1].Value
                if ($link -match '^[a-z][a-z0-9+.-]*:') { continue }   # https:, mailto: ...
                $file, $anchor = $link -split '#', 2
                $target = $f.FullName
                if ($file) {
                    $target = [IO.Path]::GetFullPath((Join-Path $f.DirectoryName ([Uri]::UnescapeDataString($file))))
                    if (-not (Test-Path -LiteralPath $target)) {
                        $bad += "$(Get-RepoPath $f):$($l.Number): no file $link"; continue
                    }
                }
                if (-not $anchor) { continue }
                if ($target -notmatch '\.md$') { continue }
                if (-not $anchors.ContainsKey($target)) { $anchors[$target] = @(Get-Anchors $target) }
                if ($anchors[$target] -notcontains $anchor) {
                    $bad += "$(Get-RepoPath $f):$($l.Number): no heading for $link"
                }
            }
        }
    }
    Assert-Equal @() $bad
}

# --- The harness ----------------------------------------------------------------------------------

# Runs a test file made of $Tests in a new PowerShell process; returns its exit code and output.
function Invoke-TestFile([string]$Tests) {
    $file = Join-Path (New-TestSandbox) 'test_Harness.ps1'
    Set-TestFile $file (@(
        ". '$(Join-Path $PSScriptRoot 'TestLib.ps1')'", '$env:PZTEST_FILTER = $null', $Tests, 'Complete-Tests'
    ) -join "`r`n")
    $shell = (Get-Process -Id $PID).Path
    $ErrorActionPreference = 'Continue'
    $out = & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $file 2>&1 | Out-String
    New-Object PSObject -Property @{ ExitCode = $LASTEXITCODE; Text = $out }
}

Test 'harness: a failing test fails the run' {
    $r = Invoke-TestFile "Test 'ok' { }`r`nTest 'bad' { Assert-Equal 1 2 }"
    Assert-Equal 1 $r.ExitCode
    Assert-Match $r.Text 'FAIL  bad'
    Assert-Match $r.Text '1 passed, 1 failed'
}

Test 'harness: a -KnownBug test that fails is KNOWN and the run passes' {
    $r = Invoke-TestFile "Test 'ok' { }`r`nTest 'bug' -KnownBug { Assert-Equal 1 2 }"
    Assert-Equal 0 $r.ExitCode
    Assert-Match $r.Text 'KNOWN bug'
    Assert-Match $r.Text "expected '1', got '2'"
    Assert-Match $r.Text '1 passed, 1 known bug\(s\), 0 failed'
}

Test 'harness: a -KnownBug test that passes fails the run' {
    $r = Invoke-TestFile "Test 'fixed' -KnownBug { }"
    Assert-Equal 1 $r.ExitCode
    Assert-Match $r.Text 'FAIL  fixed'
    Assert-Match $r.Text 'Marked -KnownBug, but it passes now'
}

Test 'Get-Anchors: GitHub''s heading anchors' {
    $md = Join-Path (New-TestSandbox) 'a.md'
    Set-TestFile $md (@(
        '# Layout', '## In-game testing gotchas', '### ~~Old decision~~', '## House rules (Fungusfriend)',
        '## Layout', '```', '# not a heading', '```', '### `code` and [a link](x.md)', ('## Status: ' + [char]0x274C)
    ) -join "`n")
    Assert-Equal @('layout', 'in-game-testing-gotchas', 'old-decision', 'house-rules-fungusfriend', 'layout-1',
                   'code-and-a-link', 'status-') @(Get-Anchors $md)
}

Complete-Tests
