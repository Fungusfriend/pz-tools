# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT
# Version: 1.0.1

<#
.SYNOPSIS
  Freeze one dev game client for an exact number of seconds, to simulate a lag spike in multiplayer tests.

.DESCRIPTION
  Finds the running ProjectZomboid64.exe started with -cachedir=<profile>, suspends the whole process, waits,
  then resumes it. The resume runs even when the script fails or is stopped with Ctrl+C. It uses the same
  Windows calls as Resource Monitor's Suspend process (NtSuspendProcess / NtResumeProcess in ntdll).

  Freeze the client that should notice the lag (the viewer), not the player it should lose: while a player
  is silent, the server keeps sending their last state to everyone near them, once a second, so nobody times
  them out. A frozen viewer hears nothing, and when it resumes it drops every remote player it hasn't heard
  from for over 5 s (GameClient.timeoutRemotePlayers, build 42). Freeze it for longer than that but shorter
  than the server's timeout for a silent connection (RakNet's, set in native code; about 10 s in tests).
  The default, 7 s, sits in between.

  Profiles: A, B, C are the non-Steam clients (see docs\MP-TWO-CLIENTS.md), Game the Steam dev game, all
  under the dev root (see PzPaths.ps1). -CacheDir takes any profile path instead.

.EXAMPLE
  .\Suspend-PzClient.ps1 B                  # freeze client B for 7 s: B times out the other players
  .\Suspend-PzClient.ps1 B -Seconds 6       # shorter, if 7 s gets B disconnected
  .\Suspend-PzClient.ps1 -CacheDir D:\Dev\PZ-Dev-NoSteam-A -Seconds 8
  .\Suspend-PzClient.ps1 B -DryRun          # show which process would be frozen
#>
[CmdletBinding(DefaultParameterSetName = 'Client')]
param(
    # Which dev client: A, B, C (non-Steam), or Game (Steam dev game).
    [Parameter(Mandatory, Position = 0, ParameterSetName = 'Client')]
    [ValidateSet('A', 'B', 'C', 'Game')]
    [string]$Client,

    # The client's profile, the same value as its -cachedir launch option.
    [Parameter(Mandatory, ParameterSetName = 'CacheDir')]
    [string]$CacheDir,

    # How long the process stays frozen.
    [ValidateRange(0.5, 60)]
    [double]$Seconds = 7,

    # Folder holding the default dev profiles. Default: $env:PZ_DEV_ROOT, else C:\Development (PzPaths.ps1).
    [Parameter(ParameterSetName = 'Client')]
    [string]$DevRoot,

    # Find the process and say what would happen, without freezing it.
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'PzPaths.ps1')

if ($Client) {
    $folder = @{ A = 'NoSteamA'; B = 'NoSteamB'; C = 'NoSteamC'; Game = 'Game' }[$Client]
    $CacheDir = Get-PzDevPath (Get-PzDevRoot $DevRoot) $folder
}
$profileDir = [IO.Path]::GetFullPath($CacheDir).TrimEnd('\')

# --- Find the game process for that profile --------------------------------------
# The client's command line names its profile: -cachedir=<path>, maybe quoted or with a trailing '\'.
$pattern = '(?i)-cachedir="?' + [regex]::Escape($profileDir) + '\\?"?(\s|$)'
$found = @(Get-CimInstance Win32_Process -Filter "Name = 'ProjectZomboid64.exe'" |
           Where-Object { $_.CommandLine -match $pattern })
if ($found.Count -eq 0) { throw "No running ProjectZomboid64.exe with -cachedir=$profileDir." }
if ($found.Count -gt 1) {
    throw "$($found.Count) processes use -cachedir=$profileDir (ids $(($found | ForEach-Object ProcessId) -join ', ')). " +
          "Close the extra ones."
}
$procId = [int]$found[0].ProcessId

if ($DryRun) {
    Write-Host "Would freeze process $procId (-cachedir=$profileDir) for $Seconds s."
    return
}

# --- Suspend, wait, resume ----------------------------------------------------------
if (-not ('PzNtProcess' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class PzNtProcess {
    [DllImport("ntdll.dll")] public static extern int NtSuspendProcess(IntPtr processHandle);
    [DllImport("ntdll.dll")] public static extern int NtResumeProcess(IntPtr processHandle);
}
'@
}

$proc = [Diagnostics.Process]::GetProcessById($procId)
$handle = $proc.Handle
$watch = New-Object Diagnostics.Stopwatch
$status = [PzNtProcess]::NtSuspendProcess($handle)
if ($status -ne 0) { throw ("Couldn't suspend process {0} (NTSTATUS 0x{1:X8})." -f $procId, $status) }
$watch.Start()
Write-Host "Froze process $procId (-cachedir=$profileDir). Resuming in $Seconds s..."
try {
    Start-Sleep -Milliseconds ([int]($Seconds * 1000))
}
finally {
    # Runs on Ctrl+C too, so the game is never left frozen.
    $status = [PzNtProcess]::NtResumeProcess($handle)
    $watch.Stop()
    if ($status -ne 0) {
        Write-Warning (("Couldn't resume process {0} (NTSTATUS 0x{1:X8}). Resume it in Resource Monitor " +
                        "(CPU, right-click it, Resume process).") -f $procId, $status)
    }
    else {
        Write-Host ("Resumed process {0} after {1:N2} s." -f $procId, $watch.Elapsed.TotalSeconds)
    }
    $proc.Dispose()
}
