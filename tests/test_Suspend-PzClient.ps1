# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Suspend-PzClient.ps1, against a stand-in ProjectZomboid64.exe (a program that only sleeps).

. (Join-Path $PSScriptRoot 'TestLib.ps1')

function Invoke-Suspend([hashtable]$Params) { Invoke-TestScript 'Suspend-PzClient.ps1' $Params }

# Number of the process's threads that are suspended now.
function Get-SuspendedThreads([int]$ProcessId) {
    $p = Get-Process -Id $ProcessId
    @($p.Threads | Where-Object {
        $_.ThreadState -eq 'Wait' -and $_.WaitReason -eq 'Suspended'
    }).Count
}

Test 'freezes the client for the given time, then resumes it' {
    $profileB = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-B"
    $game = Start-TestProcess 'ProjectZomboid64.exe' "-nosteam -cachedir=$profileB"
    Assert-Equal 0 (Get-SuspendedThreads $game.Id) 'running before'

    # Run the script in another process, so this one can watch the stand-in while it's frozen. It inherits
    # PZ_DEV_ROOT, so client B is the stand-in's profile.
    $sb = New-TestSandbox
    $shell = (Get-Process -Id $PID).Path
    $script = Join-Path $ScriptsDir 'Suspend-PzClient.ps1'
    $runner = Start-Process -FilePath $shell -PassThru -WindowStyle Hidden `
        -RedirectStandardOutput "$sb\out.txt" -RedirectStandardError "$sb\err.txt" `
        -ArgumentList '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$script`"",
                      'B', '-Seconds', '3'
    [void]$runner.Handle   # without an open handle, ExitCode stays $null after the exit
    [void]$script:Processes.Add($runner)

    $seen = $false
    $deadline = (Get-Date).AddSeconds(15)
    while (-not $runner.HasExited -and (Get-Date) -lt $deadline) {
        if ((Get-SuspendedThreads $game.Id) -gt 0) { $seen = $true; break }
        Start-Sleep -Milliseconds 100
    }
    Assert-True $seen 'the stand-in was frozen'
    Assert-True ($runner.WaitForExit(15000)) 'the script finished'
    Assert-Equal 0 $runner.ExitCode "exit code; stderr: $(Get-TestFile "$sb\err.txt")"
    $out = Get-TestFile "$sb\out.txt"
    Assert-Match $out "Froze process $($game.Id) \(-cachedir=.*PZ-Dev-NoSteam-B\)"
    Assert-Match $out "Resumed process $($game.Id) after 3[.,]\d\d s"
    Assert-Equal 0 (Get-SuspendedThreads $game.Id) 'running after'
}

Test '-DryRun finds the process and leaves it running' {
    $profileA = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-A"
    $game = Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=`"$profileA\`" -nosteam"
    $r = Invoke-Suspend @{ Client = 'A'; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text "Would freeze process $($game.Id) .*for 7 s"
    Assert-Equal 0 (Get-SuspendedThreads $game.Id)
}

Test '-CacheDir and Game pick the profile' {
    $dev = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev"
    $game = Start-TestProcess 'ProjectZomboid64.exe' "-debug -cachedir=$dev"
    Assert-Match (Invoke-Suspend @{ Client = 'Game'; DryRun = $true }).Text "Would freeze process $($game.Id)"
    $r = Invoke-Suspend @{ CacheDir = "$dev\"; Seconds = 2.5; DryRun = $true }
    Assert-Ok $r
    Assert-Match $r.Text "Would freeze process $($game.Id) .*for 2.5 s"
}

Test 'no process for the profile is an error' {
    $profileB = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-B"
    Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=$profileB-Other" | Out-Null
    Start-TestProcess 'java.exe' "-cachedir=$profileB" | Out-Null
    Assert-Failed (Invoke-Suspend @{ Client = 'B'; DryRun = $true }) 'No running ProjectZomboid64.exe with -cachedir='
}

Test 'two processes for one profile is an error' {
    $profileB = New-TestDir "$env:PZ_DEV_ROOT\PZ-Dev-NoSteam-B"
    Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=$profileB" | Out-Null
    Start-TestProcess 'ProjectZomboid64.exe' "-cachedir=$profileB" | Out-Null
    Assert-Failed (Invoke-Suspend @{ Client = 'B'; DryRun = $true }) '2 processes use -cachedir='
}

Test '-Seconds must be 0.5 to 60; Client must be A, B, C or Game' {
    Assert-Failed (Invoke-Suspend @{ Client = 'B'; Seconds = 0.4; DryRun = $true }) 'Seconds'
    Assert-Failed (Invoke-Suspend @{ Client = 'B'; Seconds = 61; DryRun = $true }) 'Seconds'
    Assert-Failed (Invoke-Suspend @{ Client = 'D'; DryRun = $true }) 'Client'
}

Complete-Tests
