# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\PzPaths.ps1: the dev root, dev folder names, and link helpers.

. (Join-Path $PSScriptRoot 'TestLib.ps1')
. (Join-Path $ScriptsDir 'PzPaths.ps1')

Test 'Get-PzDevRoot: -DevRoot wins over PZ_DEV_ROOT' {
    $other = New-TestDir (Join-Path (New-TestSandbox) 'other')
    Assert-Equal $other (Get-PzDevRoot $other)
}

Test 'Get-PzDevRoot: PZ_DEV_ROOT when no -DevRoot' {
    Assert-Equal $env:PZ_DEV_ROOT (Get-PzDevRoot '')
}

Test 'Get-PzDevRoot: the default when neither is set' {
    $env:PZ_DEV_ROOT = ''
    $script:PzDefaultDevRoot = New-TestDir (Join-Path (New-TestSandbox) 'default')
    try { Assert-Equal $script:PzDefaultDevRoot (Get-PzDevRoot '') }
    finally { $script:PzDefaultDevRoot = 'C:\Development' }
}

Test 'Get-PzDevRoot: a missing root is an error, not a new folder' {
    $missing = Join-Path (New-TestSandbox) 'gone'
    Assert-Throws { Get-PzDevRoot $missing } "Dev root .*gone' doesn't exist"
    Assert-Missing $missing
}

Test 'Get-PzDevRoot: makes a relative path full' {
    Push-Location (Split-Path -Parent $env:PZ_DEV_ROOT)
    [Environment]::CurrentDirectory = (Get-Location).Path
    try { Assert-Equal $env:PZ_DEV_ROOT (Get-PzDevRoot (Split-Path -Leaf $env:PZ_DEV_ROOT)) }
    finally { Pop-Location; [Environment]::CurrentDirectory = (Get-Location).Path }
}

Test 'Get-PzDevRoot: keeps the backslash of a drive root' {
    $drive = [IO.Path]::GetPathRoot($env:SystemRoot)   # C:\
    Assert-Equal $drive (Get-PzDevRoot $drive)
}

Test 'Get-PzDevPath: joins the folder name to the root' {
    Assert-Equal 'X:\Dev\PZ-Dev-Server-NoSteam' (Get-PzDevPath 'X:\Dev' NoSteamServer)
    Assert-Equal 'X:\Dev\PZ-Dev-Dump-NoSteam' (Get-PzDevPath 'X:\Dev' NoSteamDump)
    Assert-Equal 'X:\Dev\PZ-Bytecode' (Get-PzDevPath 'X:\Dev' Bytecode)
}

Test 'Get-PzDevPath: an unknown name is an error' {
    Assert-Throws { Get-PzDevPath 'X:\Dev' Nope } "Unknown dev folder 'Nope'"
}

Test 'Get-PzNoSteamClients: A and B only, while C has no folder' {
    $root = $env:PZ_DEV_ROOT
    Assert-Equal @("$root\PZ-Dev-NoSteam-A", "$root\PZ-Dev-NoSteam-B") (Get-PzNoSteamClients $root)
}

Test 'Get-PzNoSteamClients: C too once its folder exists' {
    $root = $env:PZ_DEV_ROOT
    New-TestDir "$root\PZ-Dev-NoSteam-C" | Out-Null
    Assert-Equal @("$root\PZ-Dev-NoSteam-A", "$root\PZ-Dev-NoSteam-B", "$root\PZ-Dev-NoSteam-C") `
                 (Get-PzNoSteamClients $root)
}

Test 'Link helpers: a folder, a file, nothing' {
    $sb = New-TestSandbox
    $dir = New-TestDir "$sb\dir"
    Set-TestFile "$sb\file.txt" 'x'
    Assert-True (Test-PzPathEntry $dir)
    Assert-True (Test-PzPathEntry "$sb\file.txt")
    Assert-False (Test-PzPathEntry "$sb\none")
    Assert-False (Test-PzReparsePoint $dir)
    Assert-False (Test-PzReparsePoint "$sb\none")
    Assert-Equal $null (Get-PzLinkTarget $dir)
}

Test 'Link helpers: a junction and its target' {
    $sb = New-TestSandbox
    $target = New-TestDir "$sb\target"
    New-TestJunction "$sb\link" $target
    Assert-True (Test-PzPathEntry "$sb\link")
    Assert-True (Test-PzReparsePoint "$sb\link")
    Assert-Equal $target (Get-PzLinkTarget "$sb\link")
}

Test 'Link helpers: a broken junction still counts as there' {
    $sb = New-TestSandbox
    $target = New-TestDir "$sb\target"
    New-TestJunction "$sb\link" $target
    [IO.Directory]::Delete($target)
    Assert-False (Test-Path -LiteralPath "$sb\link\x") 'precondition'
    Assert-True (Test-PzPathEntry "$sb\link")
    Assert-True (Test-PzReparsePoint "$sb\link")
}

Test 'Get-PzWorkshopItemDir: $null for an item no library has' {
    # Reads the real Steam libraries (read only): no item has this id.
    Assert-Equal $null (Get-PzWorkshopItemDir '0')
}

Complete-Tests
