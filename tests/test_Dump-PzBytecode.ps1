# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\PzJavap.cs and scripts\Dump-PzBytecode.ps1, on small class files built here byte by byte (no JDK, and
# none of the game's code).

. (Join-Path $PSScriptRoot 'TestLib.ps1')

# Compiles PzJavap.cs the way Dump-PzBytecode.ps1 does. Windows PowerShell 5.1 compiles it as C# 5, so this also
# fails if the file uses newer C#.
Add-Type -AssemblyName System.IO.Compression
Add-Type -Path (Join-Path $ScriptsDir 'PzJavap.cs') `
         -ReferencedAssemblies ([System.IO.Compression.ZipArchive].Assembly.Location)
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Invoke-Dump([hashtable]$Params) { Invoke-TestScript 'Dump-PzBytecode.ps1' $Params }

# --- Class file builder --------------------------------------------------------------------------------

function ConvertTo-U2([int]$v) { [byte[]](@((($v -shr 8) -band 0xFF), ($v -band 0xFF))) }
function ConvertTo-U4([int]$v) {
    [byte[]](@((($v -shr 24) -band 0xFF), (($v -shr 16) -band 0xFF), (($v -shr 8) -band 0xFF), ($v -band 0xFF)))
}

# Bytes of a class file (Java 8, major 52) named $Name (internal form, zombie/test/Sample), extending Object.
# -Members adds:
#   public static final int MAX = 7;
#   private String name;
#   public static int answer() { return 42; }      bipush 42, ireturn
#   public String getName() { return this.name; } aload_0, getfield, areturn
function New-TestClassBytes([string]$Name, [switch]$Members) {
    $pool = New-Object Collections.ArrayList
    $addCp = { param([byte[]]$Entry) [void]$pool.Add($Entry); $pool.Count }
    $addUtf8 = {
        param([string]$s)
        $b = [Text.Encoding]::UTF8.GetBytes($s)
        & $addCp ([byte[]](@(1) + (ConvertTo-U2 $b.Length) + $b))
    }
    $thisClass = & $addCp ([byte[]](@(7) + (ConvertTo-U2 (& $addUtf8 $Name))))
    $superClass = & $addCp ([byte[]](@(7) + (ConvertTo-U2 (& $addUtf8 'java/lang/Object'))))

    $fields = New-Object Collections.Generic.List[byte]
    $methods = New-Object Collections.Generic.List[byte]
    $fieldCount = 0; $methodCount = 0
    if ($Members) {
        $code = & $addUtf8 'Code'
        # public static final int MAX = 7 (ConstantValue)
        $cv = & $addUtf8 'ConstantValue'
        $seven = & $addCp ([byte[]](@(3) + (ConvertTo-U4 7)))
        $fields.AddRange([byte[]]((ConvertTo-U2 0x0019) + (ConvertTo-U2 (& $addUtf8 'MAX')) +
                                  (ConvertTo-U2 (& $addUtf8 'I')) + (ConvertTo-U2 1) +
                                  (ConvertTo-U2 $cv) + (ConvertTo-U4 2) + (ConvertTo-U2 $seven)))
        # private String name
        $nameUtf = & $addUtf8 'name'
        $stringUtf = & $addUtf8 'Ljava/lang/String;'
        $fields.AddRange([byte[]]((ConvertTo-U2 0x0002) + (ConvertTo-U2 $nameUtf) + (ConvertTo-U2 $stringUtf) +
                                  (ConvertTo-U2 0)))
        $fieldCount = 2
        $nat = & $addCp ([byte[]](@(12) + (ConvertTo-U2 $nameUtf) + (ConvertTo-U2 $stringUtf)))
        $fieldRef = & $addCp ([byte[]](@(9) + (ConvertTo-U2 $thisClass) + (ConvertTo-U2 $nat)))

        $method = {
            param([int]$Access, [string]$MName, [string]$Desc, [int]$MaxStack, [int]$MaxLocals, [byte[]]$Bytecode)
            $attr = [byte[]]((ConvertTo-U2 $MaxStack) + (ConvertTo-U2 $MaxLocals) + (ConvertTo-U4 $Bytecode.Length) +
                             $Bytecode + (ConvertTo-U2 0) + (ConvertTo-U2 0))
            $methods.AddRange([byte[]]((ConvertTo-U2 $Access) + (ConvertTo-U2 (& $addUtf8 $MName)) +
                                       (ConvertTo-U2 (& $addUtf8 $Desc)) + (ConvertTo-U2 1) +
                                       (ConvertTo-U2 $code) + (ConvertTo-U4 $attr.Length) + $attr))
        }
        & $method 0x0009 'answer' '()I' 1 0 ([byte[]](0x10, 42, 0xAC))
        $getName = [byte[]](@(0x2A, 0xB4) + (ConvertTo-U2 $fieldRef) + @(0xB0))
        & $method 0x0001 'getName' '()Ljava/lang/String;' 1 1 $getName
        $methodCount = 2
    }

    $out = New-Object Collections.Generic.List[byte]
    $out.AddRange([byte[]](0xCA, 0xFE, 0xBA, 0xBE, 0, 0, 0, 52))
    $out.AddRange([byte[]](ConvertTo-U2 ($pool.Count + 1)))
    foreach ($e in $pool) { $out.AddRange([byte[]]$e) }
    $out.AddRange([byte[]]((ConvertTo-U2 0x0021) + (ConvertTo-U2 $thisClass) + (ConvertTo-U2 $superClass) +
                           (ConvertTo-U2 0) + (ConvertTo-U2 $fieldCount)))
    $out.AddRange($fields)
    $out.AddRange([byte[]](ConvertTo-U2 $methodCount))
    $out.AddRange($methods)
    $out.AddRange([byte[]](ConvertTo-U2 0))
    , $out.ToArray()
}

# A jar (zip) of entries: internal name -> bytes. Names ending in / or with no .class are written as given.
function New-TestJar([string]$Path, [hashtable]$Entries) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    $zip = [IO.Compression.ZipFile]::Open($Path, 'Create')
    try {
        foreach ($k in ($Entries.Keys | Sort-Object)) {
            $s = $zip.CreateEntry($k).Open()
            try { $b = [byte[]]$Entries[$k]; $s.Write($b, 0, $b.Length) } finally { $s.Dispose() }
        }
    }
    finally { $zip.Dispose() }
    $Path
}

# A jar like the game's, in miniature: the sample class, an inner class, a second package, a library class,
# module-info, and a META-INF class that are skipped.
function New-SampleJar([string]$Path) {
    New-TestJar $Path @{
        'zombie/test/Sample.class'          = (New-TestClassBytes 'zombie/test/Sample' -Members)
        'zombie/test/Sample$Inner.class'    = (New-TestClassBytes 'zombie/test/Sample$Inner')
        'zombie/other/Sample.class'         = (New-TestClassBytes 'zombie/other/Sample')
        'zombie/other/Thing.class'          = (New-TestClassBytes 'zombie/other/Thing')
        'org/lib/Library.class'             = (New-TestClassBytes 'org/lib/Library')
        'zombie/module-info.class'          = (New-TestClassBytes 'zombie/module-info')
        'META-INF/versions/9/X.class'       = (New-TestClassBytes 'X')
        'META-INF/MANIFEST.MF'              = ([Text.Encoding]::ASCII.GetBytes("Manifest-Version: 1.0`r`n"))
    }
}

# --- PzJavap.cs -------------------------------------------------------------------------------------------

Test 'the compiled assembly''s version matches the Version: line in PzJavap.cs' {
    $versions = @([IO.File]::ReadAllLines((Join-Path $ScriptsDir 'PzJavap.cs')) |
                  ForEach-Object { if ($_ -match '^// Version: (\S+)$') { $Matches[1] } })
    Assert-Equal 1 $versions.Count
    $attr = [PzTools.Javap].Assembly.GetCustomAttributes([Reflection.AssemblyInformationalVersionAttribute], $false)
    Assert-Equal 1 $attr.Count
    Assert-Equal $versions[0] $attr[0].InformationalVersion
}

Test 'Disassemble: declaration, fields, constants, methods and bytecode' {
    $text = [PzTools.Javap]::Disassemble((New-TestClassBytes 'zombie/test/Sample' -Members), $false)
    Assert-Match $text '(?m)^// class zombie\.test\.Sample  class-file 52\.0 = Java 8$'
    Assert-Match $text '(?m)^public class zombie\.test\.Sample \{$'
    Assert-Match $text 'public static final int MAX = 7;'
    Assert-Match $text 'private String name;'
    Assert-Match $text 'public static int answer\(\)'
    Assert-Match $text 'bipush\s+42'
    Assert-Match $text 'ireturn'
    Assert-Match $text 'public String getName\(\)'
    Assert-Match $text 'getfield\s+.*zombie\.test\.Sample\.name : String'
    Assert-Match $text '(?m)^\}$'
}

Test 'Disassemble: signatures only leaves out the bytecode' {
    $text = [PzTools.Javap]::Disassemble((New-TestClassBytes 'zombie/test/Sample' -Members), $true)
    Assert-Match $text 'public static int answer\(\)'
    Assert-NotMatch $text 'bipush'
    Assert-NotMatch $text 'getfield'
}

Test 'Disassemble: not a class file is an error' {
    Assert-Throws { [PzTools.Javap]::Disassemble([byte[]](1, 2, 3, 4, 0, 0, 0, 52), $false) } 'bad magic'
}

Test 'ClassSource: a jar, a folder and a single file; META-INF left out; names sorted' {
    $sb = New-TestSandbox
    $jar = New-SampleJar "$sb\game.jar"
    $src = New-Object PzTools.ClassSource $jar
    try {
        Assert-Equal @('org/lib/Library', 'zombie/module-info', 'zombie/other/Sample', 'zombie/other/Thing',
                       'zombie/test/Sample', 'zombie/test/Sample$Inner') @($src.Names)
        Assert-Match ([PzTools.Javap]::Disassemble($src.Read('zombie/test/Sample'), $true)) 'answer'
    }
    finally { $src.Dispose() }

    Set-TestFile "$sb\classes\zombie\a\B.class" -Bytes (New-TestClassBytes 'zombie/a/B')
    $src = New-Object PzTools.ClassSource "$sb\classes"
    Assert-Equal @('zombie/a/B') @($src.Names)
    Assert-Match ([PzTools.Javap]::Disassemble($src.Read('zombie/a/B'), $true)) 'class zombie\.a\.B'

    $src = New-Object PzTools.ClassSource "$sb\classes\zombie\a\B.class"
    Assert-Equal @('B') @($src.Names)
}

Test 'Resolve: full, dotted, inner with a dot, and partial names' {
    $src = New-Object PzTools.ClassSource (New-SampleJar "$(New-TestSandbox)\game.jar")
    try {
        $r = { param($q) @([PzTools.Javap]::Resolve($src, $q)) }
        Assert-Equal @('zombie/test/Sample') (& $r 'zombie/test/Sample')
        Assert-Equal @('zombie/test/Sample') (& $r 'zombie.test.Sample')
        Assert-Equal @('zombie/test/Sample') (& $r 'zombie.test.Sample.class')
        Assert-Equal @('zombie/test/Sample$Inner') (& $r 'zombie.test.Sample.Inner')
        Assert-Equal @('zombie/test/Sample$Inner') (& $r 'Sample.Inner')
        Assert-Equal @('zombie/test/Sample$Inner') (& $r 'sample$inner')
        Assert-Equal @('zombie/other/Thing') (& $r 'thing')
        Assert-Equal @('zombie/other/Thing') (& $r 'other.Thing')
        Assert-Equal @('zombie/other/Sample', 'zombie/test/Sample') (& $r 'Sample')
        Assert-Equal 0 (& $r 'Nope').Count
        Assert-Equal 0 (& $r 'ample').Count 'a partial name matches whole name parts only'
    }
    finally { $src.Dispose() }
}

Test 'Glob: dots or slashes, * and ?, whole name' {
    $g = [PzTools.Javap]::Glob([string[]]@('zombie.test.*', 'org/lib/Librar?'))
    Assert-True ($g.IsMatch('zombie/test/Sample'))
    Assert-True ($g.IsMatch('zombie/test/Sample$Inner'))
    Assert-True ($g.IsMatch('org/lib/Library'))
    Assert-False ($g.IsMatch('zombie/other/Thing'))
    Assert-False ($g.IsMatch('org/lib/Library2'))
    Assert-False ($g.IsMatch('x/zombie/test/A'))
}

# --- Dump-PzBytecode.ps1 ----------------------------------------------------------------------------------

Test 'dump of a jar: one .txt per zombie class, _index.txt and _dump-info.txt' {
    $sb = New-TestSandbox
    $jar = New-SampleJar "$sb\game.jar"
    $r = Invoke-Dump @{ Path = $jar; OutDir = "$sb\out" }
    Assert-Ok $r
    Assert-Match $r.Text 'Dumped 4 classes to .*out in .*\(0 errors\)'
    Assert-Exists "$sb\out\zombie\test\Sample.txt"
    Assert-Exists "$sb\out\zombie\test\Sample`$Inner.txt"
    Assert-Exists "$sb\out\zombie\other\Thing.txt"
    Assert-Missing "$sb\out\org"
    Assert-Missing "$sb\out\zombie\module-info.txt"
    Assert-Match (Get-TestFile "$sb\out\zombie\test\Sample.txt") 'bipush\s+42'
    $index = Get-TestFile "$sb\out\_index.txt"
    Assert-Match $index "(?m)^zombie/test/Sample`tpublic class zombie\.test\.Sample$"
    $info = Get-TestFile "$sb\out\_dump-info.txt"
    Assert-Match $info 'classes:\s+4'
    Assert-Match $info 'errors:\s+0'
    Assert-Match $info 'mode:\s+full bytecode'
}

Test 'dump: _dump-info.txt has the script''s and PzJavap.cs''s versions from their Version: lines' {
    $sb = New-TestSandbox
    $jar = New-SampleJar "$sb\game.jar"
    Assert-Ok (Invoke-Dump @{ Path = $jar; OutDir = "$sb\out" })
    $v = @{}
    foreach ($name in 'Dump-PzBytecode.ps1', 'PzJavap.cs') {
        $v[$name] = @([IO.File]::ReadAllLines((Join-Path $ScriptsDir $name)) |
                      ForEach-Object { if ($_ -match '^(#|//) Version: (\S+)$') { $Matches[2] } })[0]
    }
    $expected = "versions:  Dump-PzBytecode.ps1 $($v['Dump-PzBytecode.ps1']), PzJavap.cs $($v['PzJavap.cs'])"
    Assert-Match (Get-TestFile "$sb\out\_dump-info.txt") "(?m)^$([regex]::Escape($expected))\r?$"
}

Test 'dump: -Include, -Exclude and -SignaturesOnly' {
    $sb = New-TestSandbox
    $jar = New-SampleJar "$sb\game.jar"
    Assert-Ok (Invoke-Dump @{ Path = $jar; OutDir = "$sb\out"; Include = 'zombie.test.*', 'org/*';
                              Exclude = '*$Inner'; SignaturesOnly = $true })
    Assert-Exists "$sb\out\zombie\test\Sample.txt"
    Assert-Exists "$sb\out\org\lib\Library.txt"
    Assert-Missing "$sb\out\zombie\test\Sample`$Inner.txt"
    Assert-Missing "$sb\out\zombie\other"
    Assert-NotMatch (Get-TestFile "$sb\out\zombie\test\Sample.txt") 'bipush'
    Assert-Match (Get-TestFile "$sb\out\_dump-info.txt") 'mode:\s+signatures only'
}

Test 'dump: a class that fails to parse is listed, the rest still dump' {
    $sb = New-TestSandbox
    $jar = New-TestJar "$sb\bad.jar" @{
        'zombie/Good.class' = (New-TestClassBytes 'zombie/Good')
        'zombie/Bad.class'  = ([byte[]](0xCA, 0xFE, 0xBA, 0xBE, 0, 0))
    }
    $r = Invoke-Dump @{ Path = $jar; OutDir = "$sb\out" }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'zombie/Bad:'
    Assert-Match (Get-TestFile "$sb\out\zombie\Bad.txt") '^// FAILED to disassemble zombie/Bad'
    Assert-Match (Get-TestFile "$sb\out\zombie\Good.txt") 'class zombie\.Good'
    Assert-Match (Get-TestFile "$sb\out\_dump-info.txt") '(?m)errors:\s+1\r?\nzombie/Bad:'
}

Test 'dump: replaces its own earlier dump, refuses any other folder' {
    $sb = New-TestSandbox
    $jar = New-SampleJar "$sb\game.jar"
    Assert-Ok (Invoke-Dump @{ Path = $jar; OutDir = "$sb\out" })
    Set-TestFile "$sb\out\stale.txt" 'from an older build'
    Assert-Ok (Invoke-Dump @{ Path = $jar; OutDir = "$sb\out" })
    Assert-Missing "$sb\out\stale.txt"
    Assert-Exists "$sb\out\zombie\test\Sample.txt"

    Set-TestFile "$sb\mine\notes.txt" 'keep'
    Assert-Failed (Invoke-Dump @{ Path = $jar; OutDir = "$sb\mine" }) 'is not a dump made by this script'
    Assert-Equal 'keep' (Get-TestFile "$sb\mine\notes.txt")
    New-TestDir "$sb\empty" | Out-Null
    Assert-Ok (Invoke-Dump @{ Path = $jar; OutDir = "$sb\empty" })
}

Test 'dump of the game: build-<id> from the Steam app manifest, under the dev root by default' {
    $lib = Join-Path (New-TestSandbox) 'Library'
    $game = New-TestDir "$lib\steamapps\common\ProjectZomboid"
    New-SampleJar "$game\projectzomboid.jar" | Out-Null
    $acf = "`"AppState`"`n{`n`t`"appid`"`t`t`"108600`"`n`t`"buildid`"`t`t`"12345`"`n}`n"
    Set-TestFile "$lib\steamapps\appmanifest_108600.acf" $acf
    Assert-Ok (Invoke-Dump @{ GameDir = $game })
    $out = "$env:PZ_DEV_ROOT\PZ-Bytecode\build-12345"
    Assert-Exists "$out\zombie\test\Sample.txt"
    Assert-Match (Get-TestFile "$out\_dump-info.txt") 'build id:\s+12345'

    $other = New-TestDir (Join-Path (New-TestSandbox) 'Other')
    Assert-Ok (Invoke-Dump @{ GameDir = $game; DevRoot = $other })
    Assert-Exists "$other\PZ-Bytecode\build-12345\_index.txt"
}

Test 'dump of the game: Build 41 loose classes; build-unknown without a manifest' {
    $game = New-TestDir (Join-Path (New-TestSandbox) 'B41')
    Set-TestFile "$game\zombie\a\B.class" -Bytes (New-TestClassBytes 'zombie/a/B')
    Set-TestFile "$game\org\c\D.class" -Bytes (New-TestClassBytes 'org/c/D')
    $out = Join-Path (New-TestSandbox) 'out'
    Assert-Ok (Invoke-Dump @{ GameDir = $game; OutDir = $out })
    Assert-Exists "$out\build-unknown\zombie\a\B.txt"
    Assert-Missing "$out\build-unknown\org"
}

Test 'dump of the game: a folder without the game is an error' {
    $empty = New-TestDir (Join-Path (New-TestSandbox) 'Empty')
    Assert-Failed (Invoke-Dump @{ GameDir = $empty; OutDir = "$empty\out" }) 'No projectzomboid\.jar or zombie\\ folder'
    Assert-Failed (Invoke-Dump @{ GameDir = "$empty\Missing"; OutDir = "$empty\out" }) 'install not found'
}

Test '-Class prints matching classes; ambiguous and unknown names are reported' {
    $sb = New-TestSandbox
    $jar = New-SampleJar "$sb\game.jar"
    $r = Invoke-Dump @{ Path = $jar; Class = 'Thing', 'zombie.test.Sample.Inner' }
    Assert-Ok $r
    Assert-Match $r.Text 'public class zombie\.other\.Thing'
    Assert-Match $r.Text 'class zombie\.test\.Sample\$Inner'
    $r = Invoke-Dump @{ Path = $jar; Class = 'Sample', 'Nope'; SignaturesOnly = $true }
    Assert-Match ($r.Warnings -join "`n") `
        "'Sample' matches 2 classes; use the full name:\s+zombie\.other\.Sample\s+zombie\.test\.Sample"
    Assert-Match $r.Text "No class matches 'Nope'"
    Assert-Missing "$env:PZ_DEV_ROOT\PZ-Bytecode"
}

Complete-Tests
