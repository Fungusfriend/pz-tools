# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# Test harness shared by the tests\test_*.ps1 files. Dot-source it at the top of a test file, define tests with
# Test, and end the file with Complete-Tests:
#
#   . (Join-Path $PSScriptRoot 'TestLib.ps1')
#   Test 'adds the id' { Assert-Equal 'a;b' (Get-Something) }
#   Complete-Tests
#
# Every test runs with USERPROFILE and PZ_DEV_ROOT pointing into a fresh sandbox under %TEMP%, so a script that
# falls back to its default paths writes there, never into the real play or dev profiles. Sandboxes are deleted
# after each test (links are removed, never followed). Set PZTEST_KEEP=1 to keep them for a look.
#
# A bug that is known but not fixed yet gets a test of the right behavior, marked -KnownBug:
#
#   # Known bug: <what goes wrong and why>
#   Test 'does the right thing' -KnownBug { ... }
#
# While it fails, it shows as KNOWN, with its failure, and doesn't fail the run. Once it passes it fails the run,
# so the fix that makes it pass also drops -KnownBug and the comment above it.

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ScriptsDir = Join-Path $RepoRoot 'scripts'
$TestTempRoot = Join-Path ([IO.Path]::GetTempPath()) 'pz-tools-tests'

$script:Passed = 0
$script:Known = 0
$script:Failed = New-Object Collections.ArrayList
$script:InTest = $false
$script:TestSandboxes = New-Object Collections.ArrayList   # removed after each test
$script:FileSandboxes = New-Object Collections.ArrayList   # removed by Complete-Tests
$script:Processes = New-Object Collections.ArrayList       # stopped after each test
$script:Utf8NoBom = New-Object Text.UTF8Encoding $false

# --- Tests -------------------------------------------------------------------------------

# Runs one test. PZTEST_FILTER (run-tests.ps1 -Filter) skips tests whose name doesn't match it (wildcards).
# -KnownBug: see the top of this file.
function Test([string]$Name, [scriptblock]$Body, [switch]$KnownBug) {
    if ($env:PZTEST_FILTER -and $Name -notlike $env:PZTEST_FILTER) { return }
    $saved = @{ USERPROFILE = $env:USERPROFILE; PZ_DEV_ROOT = $env:PZ_DEV_ROOT }
    $script:InTest = $true
    $passed = $false
    try {
        $sb = New-TestSandbox
        $env:USERPROFILE = New-TestDir (Join-Path $sb 'user')
        $env:PZ_DEV_ROOT = New-TestDir (Join-Path $sb 'dev')
        & $Body
        $passed = $true
    }
    catch {
        $pos = @($_.InvocationInfo.PositionMessage -split "`n" | Select-Object -First 2)
        if ($KnownBug) {
            $script:Known++
            Write-Host "  KNOWN $Name" -ForegroundColor Yellow
            Write-Host "        $($_.Exception.Message)" -ForegroundColor DarkGray
        }
        else {
            [void]$script:Failed.Add($Name)
            Write-Host "  FAIL  $Name" -ForegroundColor Red
            Write-Host "        $($_.Exception.Message)"
            foreach ($p in $pos) { Write-Host "        $($p.TrimEnd())" -ForegroundColor DarkGray }
        }
    }
    finally {
        $script:InTest = $false
        foreach ($p in $script:Processes) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
        $script:Processes.Clear()
        foreach ($k in $saved.Keys) { Set-Item "env:$k" $saved[$k] }
        Remove-TestSandboxes $script:TestSandboxes
    }
    if (-not $passed) { return }
    if ($KnownBug) {
        [void]$script:Failed.Add($Name)
        Write-Host "  FAIL  $Name" -ForegroundColor Red
        Write-Host '        Marked -KnownBug, but it passes now: the bug is fixed. Drop -KnownBug and its comment.'
    }
    else {
        $script:Passed++
        Write-Host "  PASS  $Name" -ForegroundColor Green
    }
}

# Prints the file's tally, removes the file's sandboxes, and exits 1 if any test failed.
function Complete-Tests {
    Remove-TestSandboxes $script:FileSandboxes
    $color = if ($script:Failed.Count) { 'Red' } else { 'Green' }
    $known = if ($script:Known) { ", $($script:Known) known bug(s)" } else { '' }
    Write-Host ("  {0} passed{1}, {2} failed" -f $script:Passed, $known, $script:Failed.Count) -ForegroundColor $color
    if ($script:Failed.Count) { exit 1 }
    exit 0
}

# --- Assertions ------------------------------------------------------------------------------

function Fail([string]$Message) { throw $Message }

function Assert-True($Condition, [string]$Message = 'Expected $true') {
    if (-not $Condition) { Fail $Message }
}

function Assert-False($Condition, [string]$Message = 'Expected $false') {
    if ($Condition) { Fail $Message }
}

# Case-sensitive. Arrays are compared item by item.
function Assert-Equal($Expected, $Actual, [string]$Message) {
    $e = @($Expected); $a = @($Actual)
    $same = $e.Count -eq $a.Count
    for ($i = 0; $same -and $i -lt $e.Count; $i++) {
        if ($null -eq $e[$i] -or $null -eq $a[$i]) { $same = $null -eq $e[$i] -and $null -eq $a[$i] }
        else { $same = $e[$i] -ceq $a[$i] }
    }
    if (-not $same) {
        $show = { param($x) if ($null -eq $x) { '$null' } else { "'" + (@($x) -join "', '") + "'" } }
        $prefix = if ($Message) { "$Message`: " } else { '' }
        Fail "${prefix}expected $(& $show $Expected), got $(& $show $Actual)"
    }
}

function Assert-Match([string]$Text, [string]$Pattern, [string]$Message) {
    if ($Text -notmatch $Pattern) {
        $prefix = if ($Message) { "$Message`: " } else { '' }
        Fail "${prefix}no match for /$Pattern/ in:`n$Text"
    }
}

function Assert-NotMatch([string]$Text, [string]$Pattern, [string]$Message) {
    if ($Text -match $Pattern) {
        $prefix = if ($Message) { "$Message`: " } else { '' }
        Fail "${prefix}unexpected match for /$Pattern/ in:`n$Text"
    }
}

# The block must throw, with a message matching $Pattern.
function Assert-Throws([scriptblock]$Block, [string]$Pattern = '.') {
    $thrown = $null
    try { & $Block } catch { $thrown = $_.Exception.Message }
    if ($null -eq $thrown) { Fail "Expected an error matching /$Pattern/, but nothing was thrown." }
    if ($thrown -notmatch $Pattern) { Fail "Expected an error matching /$Pattern/, got: $thrown" }
}

# Anything at the path, a broken link included.
function Test-Entry([string]$Path) {
    try { [void][IO.File]::GetAttributes($Path); $true } catch { $false }
}

function Assert-Exists([string]$Path) {
    if (-not (Test-Entry $Path)) { Fail "Expected $Path to exist." }
}

function Assert-Missing([string]$Path) {
    if (Test-Entry $Path) { Fail "Expected nothing at $Path." }
}

function Test-Junction([string]$Path) {
    try { [bool]([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::ReparsePoint) } catch { $false }
}

# --- Running the scripts ----------------------------------------------------------------------

# Runs a script in this process with splatted parameters. Returns Text (every stream as text, one line per record),
# Warnings, Error (the message of the error that stopped it, else $null), and ExitCode. Never throws for the script's
# own errors: check them with Assert-Ok and Assert-Failed.
function Invoke-TestScript([string]$Path, [hashtable]$Params = @{}) {
    if (-not [IO.Path]::IsPathRooted($Path)) { $Path = Join-Path $ScriptsDir $Path }
    $records = New-Object Collections.ArrayList
    $err = $null
    $global:LASTEXITCODE = 0
    try { & $Path @Params *>&1 | ForEach-Object { [void]$records.Add($_) } }
    catch { $err = $_.Exception.Message }
    $warnings = @($records | Where-Object { $_ -is [Management.Automation.WarningRecord] } |
                  ForEach-Object { $_.Message })
    $lines = @($records | ForEach-Object {
        if ($_ -is [Management.Automation.WarningRecord]) { "WARNING: $($_.Message)" }
        elseif ($_ -is [Management.Automation.ErrorRecord]) { "ERROR: $($_.Exception.Message)" }
        else { "$_" }
    })
    New-Object PSObject -Property @{
        Text     = ($lines -join "`n")
        Warnings = $warnings
        Error    = $err
        ExitCode = $global:LASTEXITCODE
    }
}

function Assert-Ok($Result) {
    if ($Result.Error) { Fail "Script failed: $($Result.Error)`nOutput:`n$($Result.Text)" }
    if ($Result.ExitCode -ne 0) { Fail "Script exited $($Result.ExitCode).`nOutput:`n$($Result.Text)" }
}

function Assert-Failed($Result, [string]$Pattern = '.') {
    if (-not $Result.Error) { Fail "Expected the script to fail with /$Pattern/.`nOutput:`n$($Result.Text)" }
    if ($Result.Error -notmatch $Pattern) { Fail "Expected an error matching /$Pattern/, got: $($Result.Error)" }
}

# --- Sandboxes and files ----------------------------------------------------------------------

# A new, empty folder under %TEMP%\pz-tools-tests. Inside a test it's removed when the test ends, outside one
# (setup shared by a file's tests) when Complete-Tests runs.
function New-TestSandbox {
    $dir = Join-Path $TestTempRoot ([guid]::NewGuid().ToString('N').Substring(0, 12))
    [void][IO.Directory]::CreateDirectory($dir)
    if ($script:InTest) { [void]$script:TestSandboxes.Add($dir) } else { [void]$script:FileSandboxes.Add($dir) }
    $dir
}

function New-TestDir([string]$Path) {
    [void][IO.Directory]::CreateDirectory($Path)
    $Path
}

# Writes a UTF-8 file (no BOM), creating its folder. -Bytes writes them as they are.
function Set-TestFile([string]$Path, [string]$Text = '', [byte[]]$Bytes) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    if ($PSBoundParameters.ContainsKey('Bytes')) { [IO.File]::WriteAllBytes($Path, $Bytes) }
    else { [IO.File]::WriteAllText($Path, $Text, $script:Utf8NoBom) }
}

function Get-TestFile([string]$Path) { [IO.File]::ReadAllText($Path) }

function New-TestJunction([string]$Path, [string]$Target) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    New-Item -ItemType Junction -Path $Path -Target $Target | Out-Null
}

function Remove-TestSandboxes($List) {
    if ($env:PZTEST_KEEP -eq '1') {
        foreach ($d in $List) { Write-Host "        kept $d" -ForegroundColor DarkGray }
    }
    else {
        foreach ($d in $List) {
            if (Test-Path -LiteralPath $d) {
                try { Remove-TestTree (New-Object IO.DirectoryInfo $d) }
                catch { Write-Warning "Couldn't remove sandbox $d`: $($_.Exception.Message)" }
            }
        }
    }
    $List.Clear()
}

# Deletes a folder tree; a junction or symbolic link inside it is removed as a link, never followed.
function Remove-TestTree([IO.DirectoryInfo]$Dir) {
    foreach ($e in $Dir.GetFileSystemInfos()) {
        $isLink = ($e.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
        $isDir = ($e.Attributes -band [IO.FileAttributes]::Directory) -ne 0
        if ($isDir -and -not $isLink) { Remove-TestTree $e; continue }
        if ($isDir) { [IO.Directory]::Delete($e.FullName, $false); continue }
        if ($e.Attributes -band [IO.FileAttributes]::ReadOnly) { $e.Attributes = 'Normal' }
        $e.Delete()
    }
    $Dir.Attributes = 'Directory'
    $Dir.Delete()
}

# --- Fixtures ---------------------------------------------------------------------------------

# A mod folder in the Build 42 layout: <Dir>\42\mod.info with id=<Id> (none if $Id is empty), and a Lua file in
# common\.
function New-TestModFolder([string]$Dir, [string]$Id, [string]$Lua = 'return 1') {
    $info = "name=Test mod`r`n"
    if ($Id) { $info += "id=$Id`r`n" }
    Set-TestFile (Join-Path $Dir '42\mod.info') $info
    Set-TestFile (Join-Path $Dir 'common\media\lua\shared\Test.lua') $Lua
}

# A mod repo at <ReposRoot>\<Name>, laid out like a Workshop item, with a README that must not deploy. $Mods maps
# each mod folder name to its mod.info id. -Git makes it a git repo with everything committed.
function New-TestModRepo([string]$ReposRoot, [string]$Name, [hashtable]$Mods, [string]$WorkshopId, [switch]$Git) {
    $repo = Join-Path $ReposRoot $Name
    foreach ($folder in $Mods.Keys) { New-TestModFolder (Join-Path $repo "Contents\mods\$folder") $Mods[$folder] }
    $ws = "version=1`r`ntitle=$Name`r`n"
    if ($WorkshopId) { $ws = "id=$WorkshopId`r`n" + $ws }
    Set-TestFile (Join-Path $repo 'workshop.txt') $ws
    Set-TestFile (Join-Path $repo 'preview.png') -Bytes ([byte[]](0x89, 0x50, 0x4E, 0x47))
    Set-TestFile (Join-Path $repo 'README.md') "# $Name"
    if ($Git) {
        Invoke-TestGit $repo init -q
        Invoke-TestGit $repo add -A
        Invoke-TestGit $repo commit -q -m 'Test commit'
    }
    $repo
}

# Runs git in $Repo with a fixed test identity, ignoring the user's git config for line endings.
function Invoke-TestGit([string]$Repo, [Parameter(ValueFromRemainingArguments)][string[]]$GitArgs) {
    $ErrorActionPreference = 'Continue'   # git writes progress and hints to stderr
    $out = & git -C $Repo -c user.name=pz-tools-test -c user.email=test@example.invalid -c core.autocrlf=false `
                 -c init.defaultBranch=main @GitArgs 2>&1
    if ($LASTEXITCODE -ne 0) { throw "git $($GitArgs -join ' ') failed in $Repo`: $out" }
    @($out | Where-Object { $_ -is [string] })
}

# Writes <ProfileDir>\Server\servertest.ini with the given Mods= value and a few lines around it.
function New-TestServerIni([string]$ProfileDir, [string]$Mods = '', [switch]$Bom, [string]$Newline = "`r`n") {
    $text = (@('PVP=true', "Mods=$Mods", 'Map=Muldraugh, KY', 'WorkshopItems=') -join $Newline) + $Newline
    $bytes = $script:Utf8NoBom.GetBytes($text)
    if ($Bom) { $bytes = [byte[]](0xEF, 0xBB, 0xBF) + $bytes }
    Set-TestFile (Join-Path $ProfileDir 'Server\servertest.ini') -Bytes $bytes
}

# The value of the Mods= line in <ProfileDir>\Server\servertest.ini.
function Get-TestModsLine([string]$ProfileDir) {
    $text = Get-TestFile (Join-Path $ProfileDir 'Server\servertest.ini')
    $m = [regex]::Match($text, '(?m)^Mods=([^\r\n]*)')
    if (-not $m.Success) { Fail "No Mods= line in $ProfileDir\Server\servertest.ini" }
    $m.Groups[1].Value
}

# Writes <ProfileDir>\mods\default.txt as the game does, with the given active mod ids.
function New-TestDefaultMods([string]$ProfileDir, [string[]]$Ids = @(), [string]$Newline = "`r`n") {
    $lines = @('VERSION = 1,', '', 'mods', '{') + @($Ids | ForEach-Object { "    mod = $_," }) +
             @('}', '', 'maps', '{', '}', '')
    Set-TestFile (Join-Path $ProfileDir 'mods\default.txt') ($lines -join $Newline)
}

# The active mod ids in <ProfileDir>\mods\default.txt, joined with ';'.
function Get-TestDefaultMods([string]$ProfileDir) {
    $text = Get-TestFile (Join-Path $ProfileDir 'mods\default.txt')
    @([regex]::Matches($text, '(?m)^\s*mod = ([^,\r\n]*),') | ForEach-Object { $_.Groups[1].Value }) -join ';'
}

# The default dev profile folders under the test's dev root (PZ_DEV_ROOT). -NoSteamC creates client C's too.
function New-TestDevProfiles([switch]$NoSteamC) {
    $names = 'PZ-Dev', 'PZ-Dev-Server', 'PZ-Dev-NoSteam-A', 'PZ-Dev-NoSteam-B', 'PZ-Dev-Server-NoSteam'
    if ($NoSteamC) { $names += 'PZ-Dev-NoSteam-C' }
    $p = @{}
    foreach ($n in $names) { $p[$n] = New-TestDir (Join-Path $env:PZ_DEV_ROOT $n) }
    $p
}

# --- Stand-in processes -------------------------------------------------------------------------

$script:SleeperExe = $null

# Starts a process that only sleeps, from an exe named $ExeName (e.g. java.exe), with the given command line
# arguments, so scripts that look for running games or servers by name and command line find it. Stopped when the
# test ends.
function Start-TestProcess([string]$ExeName, [string]$Arguments) {
    if (-not $script:SleeperExe) {
        $dir = Join-Path (New-TestSandboxForFile) 'sleeper'
        [void][IO.Directory]::CreateDirectory($dir)
        $script:SleeperExe = Join-Path $dir 'sleeper.exe'
        $src = 'public static class PzTestSleeper { public static void Main() { ' +
               'System.Threading.Thread.Sleep(120000); } }'
        Add-Type -TypeDefinition $src -OutputAssembly $script:SleeperExe -OutputType ConsoleApplication
    }
    $dir = New-TestDir (Join-Path (New-TestSandbox) 'bin')
    $exe = Join-Path $dir $ExeName
    Copy-Item -LiteralPath $script:SleeperExe -Destination $exe
    $p = Start-Process -FilePath $exe -ArgumentList $Arguments -PassThru -WindowStyle Hidden
    [void]$script:Processes.Add($p)
    # Win32_Process sees it once it has started; wait for that so the script under test finds it.
    $deadline = (Get-Date).AddSeconds(10)
    while (-not (Get-CimInstance Win32_Process -Filter "ProcessId = $($p.Id)" -ErrorAction SilentlyContinue)) {
        if ((Get-Date) -gt $deadline) { Fail "Stand-in process $ExeName didn't start." }
        Start-Sleep -Milliseconds 50
    }
    $p
}

# A sandbox that lasts for the whole test file, even when asked for inside a test.
function New-TestSandboxForFile {
    $was = $script:InTest
    $script:InTest = $false
    try { New-TestSandbox } finally { $script:InTest = $was }
}
