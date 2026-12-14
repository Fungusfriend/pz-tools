# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Compare-PzBytecode.ps1, on small dumps written here in Dump-PzBytecode.ps1's format (none of the game's
# code).

. (Join-Path $PSScriptRoot 'TestLib.ps1')

function Invoke-Compare([hashtable]$Params) { Invoke-TestScript 'Compare-PzBytecode.ps1' $Params }

# A dump folder: $Classes maps internal names (zombie/a/Thing) to the text of their .txt file. Writes _index.txt.
function New-TestDump([string]$Dir, [hashtable]$Classes) {
    $index = @()
    foreach ($name in ($Classes.Keys | Sort-Object)) {
        Set-TestFile (Join-Path $Dir (($name -replace '/', '\') + '.txt')) $Classes[$name]
        $index += "$name`tpublic class $($name -replace '/', '.')"
    }
    Set-TestFile (Join-Path $Dir '_index.txt') (($index -join "`r`n") + "`r`n")
    Set-TestFile (Join-Path $Dir '_dump-info.txt') "build id:  test`r`n"
    $Dir
}

# A class dump in Dump-PzBytecode.ps1's layout. $Line shifts the source line markers, $Off the bytecode offsets,
# $Slot the local variable slot, $Const the constant getValue returns; -Extra adds a method, -Annotate an
# annotation on getValue.
function New-TestClassText([string]$Name = 'zombie.a.Thing', [int]$Line = 10, [int]$Off = 0, [int]$Slot = 1,
                           [int]$Const = 7, [switch]$Extra, [switch]$Annotate, [string]$Java = '25') {
    $o = { param($n) $n + $Off }
    $t = @(
        "// class $Name  (source: Thing.java)  class-file 69.0 = Java $Java"
        "public class $Name {"
        '  private int count;'
        ''
    )
    if ($Annotate) { $t += '  @zombie.UsedFromLua' }
    $t += @(
        '  public int getValue(int x);'
        '    descriptor: (I)I'
        "    Code: stack=2, locals=$($Slot + 1), bytes=$(12 + $Off)"
        "      // line $Line"
        "        $(& $o 0): iload_$Slot  // x"
        "        $(& $o 1): ifeq            $(& $o 8)"
        "        $(& $o 4): bipush          $Const"
        "        $(& $o 6): ireturn"
        "      // line $($Line + 1)"
        "        $(& $o 8): iconst_0"
        "        $(& $o 9): ireturn"
        "    Exception table:"
        "      try [$(& $o 0), $(& $o 4)) -> $(& $o 8)  catch Exception"
        ''
    )
    if ($Extra) {
        $t += @(
            '  public void extra();'
            '    descriptor: ()V'
            '    Code: stack=0, locals=1, bytes=1'
            '        0: return'
            ''
        )
    }
    $t += '}'
    ($t -join "`r`n") + "`r`n"
}

# Two dumps under the test's dev root, build-100 (old) and build-200 (new).
function New-TestDumpPair([hashtable]$Old, [hashtable]$New) {
    $root = Join-Path $env:PZ_DEV_ROOT 'PZ-Bytecode'
    New-TestDump "$root\build-100" $Old | Out-Null
    New-TestDump "$root\build-200" $New | Out-Null
    $root
}

Test 'line numbers, offsets, branch targets, slots and the class-file line are ignored' {
    New-TestDumpPair @{ 'zombie/a/Thing' = (New-TestClassText) } `
                     @{ 'zombie/a/Thing' = (New-TestClassText -Line 40 -Off 3 -Slot 2 -Java '26') } | Out-Null
    $r = Invoke-Compare @{ Class = 'zombie.a.Thing' }
    Assert-Ok $r
    Assert-Match $r.Text 'Comparing build-100 -> build-200'
    Assert-Match $r.Text 'zombie/a/Thing: unchanged'
}

Test 'a changed constant, an added method and an annotation are reported per member' {
    New-TestDumpPair @{ 'zombie/a/Thing' = (New-TestClassText) } `
                     @{ 'zombie/a/Thing' = (New-TestClassText -Const 9 -Extra) } | Out-Null
    $r = Invoke-Compare @{ Class = 'Thing' }
    Assert-Ok $r
    Assert-Match $r.Text '(?m)^zombie/a/Thing:$'
    Assert-Match $r.Text '(?m)^  ~ public int getValue\(int x\);$'
    Assert-Match $r.Text '(?m)^  \+ public void extra\(\);$'
    Assert-NotMatch $r.Text 'count'

    New-TestDumpPair @{ 'zombie/a/Thing' = (New-TestClassText -Extra) } `
                     @{ 'zombie/a/Thing' = (New-TestClassText -Annotate) } | Out-Null
    $r = Invoke-Compare @{ Class = 'zombie/a/Thing' }
    Assert-Match $r.Text '(?m)^  ~ public int getValue\(int x\);$' 'an added annotation changes the member'
    Assert-Match $r.Text '(?m)^  - public void extra\(\);$'
}

Test 'fields and the class declaration' {
    $old = New-TestClassText
    $new = (New-TestClassText) -replace 'private int count;', 'private long count;' `
                               -replace 'public class zombie\.a\.Thing \{', 'public final class zombie.a.Thing {'
    New-TestDumpPair @{ 'zombie/a/Thing' = $old } @{ 'zombie/a/Thing' = $new } | Out-Null
    $r = Invoke-Compare @{ Class = 'Thing' }
    Assert-Match $r.Text '(?m)^  ~ \(class declaration\)$'
    Assert-Match $r.Text '(?m)^  \+ private long count;$'
    Assert-Match $r.Text '(?m)^  - private int count;$'
}

Test 'classes added and removed; unknown and ambiguous names warn' {
    $old = @{ 'zombie/a/Thing' = (New-TestClassText); 'zombie/a/Gone' = (New-TestClassText 'zombie.a.Gone') }
    $new = @{ 'zombie/a/Thing' = (New-TestClassText); 'zombie/b/Thing' = (New-TestClassText 'zombie.b.Thing') }
    New-TestDumpPair $old $new | Out-Null
    $r = Invoke-Compare @{ Class = 'zombie.a.Gone', 'zombie.b.Thing', 'Thing', 'Nope' }
    Assert-Ok $r
    Assert-Match $r.Text 'zombie/a/Gone: removed'
    Assert-Match $r.Text 'zombie/b/Thing: added'
    Assert-Match ($r.Warnings -join "`n") `
        "'Thing' matches 2 classes; use the full name:\s+zombie/a/Thing\s+zombie/b/Thing"
    Assert-Match ($r.Warnings -join "`n") "No class matches 'Nope'"
}

Test 'inner classes by dotted name' {
    $inner = New-TestClassText 'zombie.a.Thing$Part'
    New-TestDumpPair @{ 'zombie/a/Thing$Part' = $inner } @{ 'zombie/a/Thing$Part' = $inner } | Out-Null
    Assert-Match (Invoke-Compare @{ Class = 'Thing.Part' }).Text 'zombie/a/Thing\$Part: unchanged'
    Assert-Match (Invoke-Compare @{ Class = 'zombie.a.Thing.Part' }).Text 'zombie/a/Thing\$Part: unchanged'
}

Test '-All lists only changed classes and a count' {
    $old = @{ 'zombie/a/Thing' = (New-TestClassText); 'zombie/a/Same' = (New-TestClassText 'zombie.a.Same') }
    $new = @{ 'zombie/a/Thing' = (New-TestClassText -Const 9 -Line 50)
              'zombie/a/Same'  = (New-TestClassText 'zombie.a.Same' -Line 50) }
    New-TestDumpPair $old $new | Out-Null
    $r = Invoke-Compare @{ All = $true }
    Assert-Ok $r
    Assert-Match $r.Text '(?m)^zombie/a/Thing:$'
    Assert-NotMatch $r.Text 'Same'
    Assert-Match $r.Text '1 of 2 classes changed\.'
}

Test '-Method prints the cleaned-up diff of that member' {
    New-TestDumpPair @{ 'zombie/a/Thing' = (New-TestClassText) } `
                     @{ 'zombie/a/Thing' = (New-TestClassText -Const 9 -Line 30 -Off 2 -Extra) } | Out-Null
    $r = Invoke-Compare @{ Class = 'Thing'; Method = 'getValue', 'extra', 'count', 'nope' }
    Assert-Ok $r
    Assert-Match $r.Text '=== zombie/a/Thing\.getValue'
    Assert-Match $r.Text '(?m)^-\s+bipush\s+7$'
    Assert-Match $r.Text '(?m)^\+\s+bipush\s+9$'
    Assert-NotMatch $r.Text '// line' 'line markers are left out'
    Assert-NotMatch $r.Text '(?m)^[-+]\s+ifeq' 'a moved branch target is not a change'
    Assert-Match $r.Text '(?m)^\+\s+public void extra\(\);$' 'a new method is shown whole'
    Assert-Match $r.Text '=== zombie/a/Thing\.count\r?\n\(unchanged\)'
    Assert-Match ($r.Warnings -join "`n") "no member named 'nope'"
    Assert-NotMatch $r.Text '(?m)^(diff --git|index |--- |\+\+\+ )' 'git''s file header is left out'
}

Test 'default dumps: the two highest build ids; -Old and -New by id or folder' {
    $root = Join-Path $env:PZ_DEV_ROOT 'PZ-Bytecode'
    New-TestDump "$root\build-9" @{ 'zombie/a/Thing' = (New-TestClassText -Const 1) } | Out-Null
    New-TestDump "$root\build-100" @{ 'zombie/a/Thing' = (New-TestClassText -Const 2) } | Out-Null
    New-TestDump "$root\build-20" @{ 'zombie/a/Thing' = (New-TestClassText -Const 3) } | Out-Null
    Assert-Match (Invoke-Compare @{ Class = 'Thing' }).Text 'Comparing build-20 -> build-100' 'numeric, not text, order'
    Assert-Match (Invoke-Compare @{ Class = 'Thing'; New = '20' }).Text 'Comparing build-9 -> build-20'
    Assert-Match (Invoke-Compare @{ Class = 'Thing'; Old = 'build-9'; New = "$root\build-100" }).Text `
        'Comparing build-9 -> build-100'

    $elsewhere = New-TestDump (Join-Path (New-TestSandbox) 'mine') @{ 'zombie/a/Thing' = (New-TestClassText -Const 2) }
    $r = Invoke-Compare @{ Class = 'Thing'; Old = $elsewhere; New = "$root\build-100" }
    Assert-Ok $r
    Assert-Match $r.Text 'zombie/a/Thing: unchanged'
}

Test 'errors: one dump only, missing dump, not a dump, bad parameters' {
    $root = Join-Path $env:PZ_DEV_ROOT 'PZ-Bytecode'
    Assert-Failed (Invoke-Compare @{ Class = 'Thing' }) 'No build-<id> dumps'
    New-TestDump "$root\build-100" @{ 'zombie/a/Thing' = (New-TestClassText) } | Out-Null
    Assert-Failed (Invoke-Compare @{ Class = 'Thing' }) 'Need two dumps'
    Assert-Failed (Invoke-Compare @{ Class = 'Thing'; Old = '55' }) "No dump '55'"
    $notDump = New-TestDir (Join-Path (New-TestSandbox) 'notdump')
    Assert-Failed (Invoke-Compare @{ Class = 'Thing'; Old = $notDump }) 'is not a dump'
    Assert-Failed (Invoke-Compare @{}) 'Give -Class <name> or -All'
    Assert-Failed (Invoke-Compare @{ Class = 'Thing'; All = $true }) 'not both'
    Assert-Failed (Invoke-Compare @{ Class = 'Thing', 'Other'; Method = 'x' }) 'exactly one -Class'
}

Complete-Tests
