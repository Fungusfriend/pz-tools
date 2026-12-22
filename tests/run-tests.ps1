# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

<#
.SYNOPSIS
  Runs the offline tests of the pz-tools scripts: every tests\test_*.ps1, each in its own PowerShell process.

.DESCRIPTION
  The tests run the scripts against throwaway profiles, repos, and a fake Steam library in %TEMP%\pz-tools-tests,
  with USERPROFILE and PZ_DEV_ROOT pointing there, so they never touch the real play or dev profiles, Steam's
  downloads, or the game. No install needed: plain Windows PowerShell 5.1, plus git for the Deploy-PzMods.ps1
  tests. Some tests start stand-in processes named java.exe or ProjectZomboid64.exe (a compiled program that only
  sleeps) to check the scripts' running-game guards and Suspend-PzClient.ps1; they're stopped when the test ends.

  They check what the scripts do with files, folders, and processes, not that the game reads the result as they
  expect: that still needs a check in the game.

.EXAMPLE
  .\tests\run-tests.ps1                         # every test file
  .\tests\run-tests.ps1 -File Deploy            # test files whose name contains Deploy
  .\tests\run-tests.ps1 -Filter '*Mods=*'       # only tests whose name matches
  .\tests\run-tests.ps1 -Keep                   # keep the sandboxes to look at them
#>
[CmdletBinding()]
param(
    # Only test files whose name contains one of these, e.g. Deploy or PzServerIni.
    [string[]]$File,

    # Only tests whose name matches this wildcard.
    [string]$Filter,

    # Keep the sandboxes in %TEMP%\pz-tools-tests instead of deleting them.
    [switch]$Keep
)

$ErrorActionPreference = 'Stop'

$files = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'test_*.ps1' | Sort-Object Name)
if ($File) { $files = @($files | Where-Object { $n = $_.Name; @($File | Where-Object { $n -like "*$_*" }).Count }) }
if ($files.Count -eq 0) { throw 'No test files match.' }

$shell = (Get-Process -Id $PID).Path   # the same PowerShell this runs in
$env:PZTEST_FILTER = $Filter
$env:PZTEST_KEEP = if ($Keep) { '1' } else { '' }

$failed = @()
$watch = [Diagnostics.Stopwatch]::StartNew()
foreach ($f in $files) {
    Write-Host $f.Name -ForegroundColor Cyan
    & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $f.FullName
    if ($LASTEXITCODE -ne 0) { $failed += $f.Name }
}

Write-Host ''
if ($failed.Count) {
    Write-Host ("{0} of {1} test files failed: {2}" -f $failed.Count, $files.Count, ($failed -join ', ')) `
        -ForegroundColor Red
    exit 1
}
Write-Host ("All {0} test files passed in {1:n1} s." -f $files.Count, $watch.Elapsed.TotalSeconds) `
    -ForegroundColor Green
exit 0
