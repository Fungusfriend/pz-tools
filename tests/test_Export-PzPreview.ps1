# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Export-PzPreview.ps1, with a stand-in msedge.exe (compiled here) instead of Edge, so no browser or internet
# is needed. The stand-in writes its command line to args.txt next to itself and, for --screenshot=<path> and
# --window-size=<w>,<h>, a w x h PNG. PZTEST_FAKE_EDGE changes that: 'none' writes no image, 'size=<n>' an n x n
# one, 'big' a PNG padded past 1,024,000 bytes. Whether real Edge renders the page right is checked by hand.

. (Join-Path $PSScriptRoot 'TestLib.ps1')

$FakeEdgeDir = New-TestDir (Join-Path (New-TestSandbox) 'edge')
$FakeEdge = Join-Path $FakeEdgeDir 'msedge.exe'
$src = @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
public static class PzTestFakeEdge {
    public static int Main(string[] args) {
        string dir = Path.GetDirectoryName(typeof(PzTestFakeEdge).Assembly.Location);
        File.WriteAllText(Path.Combine(dir, "args.txt"), string.Join("\n", args));
        string shot = null; int w = 0, h = 0;
        foreach (string a in args) {
            if (a.StartsWith("--screenshot=")) shot = a.Substring(13);
            if (a.StartsWith("--window-size=")) {
                string[] p = a.Substring(14).Split(',');
                w = int.Parse(p[0]); h = int.Parse(p[1]);
            }
        }
        string mode = Environment.GetEnvironmentVariable("PZTEST_FAKE_EDGE") ?? "";
        if (shot == null || mode == "none") return 3;
        if (mode.StartsWith("size=")) { w = h = int.Parse(mode.Substring(5)); }
        using (Bitmap b = new Bitmap(w, h)) { b.Save(shot, ImageFormat.Png); }
        if (mode == "big") {
            using (FileStream f = new FileStream(shot, FileMode.Append)) { f.Write(new byte[1100000], 0, 1100000); }
        }
        return 0;
    }
}
'@
Add-Type -TypeDefinition $src -OutputAssembly $FakeEdge -OutputType ConsoleApplication `
    -ReferencedAssemblies System.Drawing

function Invoke-Export([string]$ReposRoot, [string]$Mod, [hashtable]$Params = @{}) {
    $p = @{ Mod = $Mod; ReposRoot = $ReposRoot; Edge = $FakeEdge } + $Params
    Invoke-TestScript 'Export-PzPreview.ps1' $p
}

# The stand-in's arguments from its last run, one per line.
function Get-EdgeArgs { @([IO.File]::ReadAllLines((Join-Path $FakeEdgeDir 'args.txt'))) }

function Get-PngSize([string]$Path) {
    Add-Type -AssemblyName System.Drawing
    $img = [System.Drawing.Image]::FromFile($Path)
    try { "$($img.Width)x$($img.Height)" } finally { $img.Dispose() }
}

# A repo with one mod folder (Folder, mod.info id Id) and art\preview.html from the template.
function New-PreviewRepo([string]$Name = 'my-mod', [hashtable]$Mods = @{ MyMod = 'MyMod' }) {
    $root = New-TestSandbox
    $repo = New-TestModRepo $root $Name $Mods
    Remove-Item -LiteralPath (Join-Path $repo 'preview.png')
    Assert-Ok (Invoke-Export $root $Name @{ New = $true })
    @{ Root = $root; Repo = $repo }
}

function Use-FakeEdgeMode([string]$Mode, [scriptblock]$Body) {
    $env:PZTEST_FAKE_EDGE = $Mode
    try { & $Body } finally { $env:PZTEST_FAKE_EDGE = $null }
}

Test '-New copies the template to art\preview.html' {
    $s = New-PreviewRepo
    $page = Join-Path $s.Repo 'art\preview.html'
    Assert-Equal (Get-TestFile (Join-Path $RepoRoot 'templates\preview.html')) (Get-TestFile $page)
}

Test 'run with powershell -File, it finds the repos next to pz-tools' {
    # A copy of pz-tools in a sandbox, with a mod repo beside it, so the default -ReposRoot points into the sandbox.
    $root = New-TestSandbox
    $tools = New-TestDir (Join-Path $root 'pz-tools')
    Copy-Item -Recurse -LiteralPath $ScriptsDir, (Join-Path $RepoRoot 'templates') -Destination $tools
    [void](New-TestModRepo $root 'my-mod' @{ MyMod = 'MyMod' })
    $shell = (Get-Process -Id $PID).Path
    $ErrorActionPreference = 'Continue'
    $out = & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass `
        -File (Join-Path $tools 'scripts\Export-PzPreview.ps1') 'my-mod' -New 2>&1 | Out-String
    Assert-Equal 0 $LASTEXITCODE "exit code; output: $out"
    Assert-Exists (Join-Path $root 'my-mod\art\preview.html')
}

Test '-New never overwrites a page' {
    $s = New-PreviewRepo
    $page = Join-Path $s.Repo 'art\preview.html'
    Set-TestFile $page 'mine'
    Assert-Failed (Invoke-Export $s.Root 'my-mod' @{ New = $true }) 'exists already'
    Assert-Equal 'mine' (Get-TestFile $page)
}

Test 'renders preview.png at 512x512 from the page, with ?size=512' {
    $s = New-PreviewRepo
    $r = Invoke-Export $s.Root 'my-mod'
    Assert-Ok $r
    $png = Join-Path $s.Repo 'preview.png'
    Assert-Equal '512x512' (Get-PngSize $png)
    Assert-Match $r.Text '512x512'
    Assert-Equal @() $r.Warnings
    $a = Get-EdgeArgs
    Assert-True ($a -contains '--headless') 'headless'
    Assert-True ($a -contains '--window-size=512,512') 'window size'
    Assert-True ($a -contains '--force-device-scale-factor=1') 'scale factor'
    $url = (New-Object Uri (Join-Path $s.Repo 'art\preview.html')).AbsoluteUri + '?size=512'
    Assert-True ($a -contains $url) "page URL $url in: $($a -join ' | ')"
}

Test 'Edge gets a throwaway profile, removed afterwards' {
    $s = New-PreviewRepo
    Assert-Ok (Invoke-Export $s.Root 'my-mod')
    $dataDir = @(Get-EdgeArgs | Where-Object { $_ -like '--user-data-dir=*' })
    Assert-Equal 1 $dataDir.Count
    $dir = $dataDir[0].Substring(16)
    Assert-True ($dir.StartsWith([IO.Path]::GetTempPath())) "profile in %TEMP%: $dir"
    Assert-Missing (Split-Path -Parent $dir)
}

Test '-New prints the render commands, quoting a name with spaces' {
    $root = New-TestSandbox
    [void](New-TestModRepo $root 'my mod' @{ MyMod = 'MyMod' })
    $r = Invoke-Export $root 'my mod' @{ New = $true }
    Assert-Ok $r
    Assert-Match $r.Text ([regex]::Escape(".\scripts\Export-PzPreview.ps1 'my mod' -Poster"))
}

Test 'a repo path with spaces gets an encoded URL' {
    $s = New-PreviewRepo 'my mod'
    Assert-Ok (Invoke-Export $s.Root 'my mod')
    Assert-True (@(Get-EdgeArgs | Where-Object { $_ -like 'file:///*/my%20mod/art/preview.html?size=512' }).Count -eq 1)
    Assert-Exists (Join-Path $s.Repo 'preview.png')
}

Test '-Poster renders 256x256 to common\<modid>_poster.png, with ?size=256' {
    $s = New-PreviewRepo -Mods @{ MyMod = 'MyMod' }
    Set-TestFile (Join-Path $s.Repo 'Contents\mods\MyMod\42\mod.info') "id=MyMod`r`nposter=mymod_poster.png`r`n"
    $r = Invoke-Export $s.Root 'my-mod' @{ Poster = $true }
    Assert-Ok $r
    Assert-Equal '256x256' (Get-PngSize (Join-Path $s.Repo 'Contents\mods\MyMod\common\mymod_poster.png'))
    Assert-True ((Get-EdgeArgs) -contains '--window-size=256,256') 'window size'
    Assert-True (@(Get-EdgeArgs | Where-Object { $_ -like '*?size=256' }).Count -eq 1) 'size in URL'
    Assert-Equal @() $r.Warnings
    Assert-Missing (Join-Path $s.Repo 'preview.png')
}

Test '-Poster warns when mod.info has no poster= line for it' {
    $s = New-PreviewRepo
    $r = Invoke-Export $s.Root 'my-mod' @{ Poster = $true }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") "Add 'poster=mymod_poster\.png'"
}

Test '-Poster with several mod folders needs -ModId' {
    $s = New-PreviewRepo -Mods @{ ModA = 'ModA'; ModB = 'ModB' }
    Assert-Failed (Invoke-Export $s.Root 'my-mod' @{ Poster = $true }) 'several mod folders.*-ModId'
    Assert-Ok (Invoke-Export $s.Root 'my-mod' @{ Poster = $true; ModId = 'ModB' })
    Assert-Exists (Join-Path $s.Repo 'Contents\mods\ModB\common\modb_poster.png')
    Assert-Missing (Join-Path $s.Repo 'Contents\mods\ModA\common\moda_poster.png')
    Assert-Failed (Invoke-Export $s.Root 'my-mod' @{ Poster = $true; ModId = 'Nope' }) "No folder 'Nope'"
}

Test '-Out writes elsewhere and leaves preview.png alone' {
    $s = New-PreviewRepo
    $out = Join-Path (New-TestSandbox) 'drafts\a.png'
    Assert-Ok (Invoke-Export $s.Root 'my-mod' @{ Out = $out })
    Assert-Equal '512x512' (Get-PngSize $out)
    Assert-Missing (Join-Path $s.Repo 'preview.png')
}

Test 'no page: an error that points to -New' {
    $root = New-TestSandbox
    [void](New-TestModRepo $root 'my-mod' @{ MyMod = 'MyMod' })
    Assert-Failed (Invoke-Export $root 'my-mod') 'Start one with -New'
}

Test 'no repo, or no Edge: an error' {
    $s = New-PreviewRepo
    Assert-Failed (Invoke-Export $s.Root 'nope') "No repo"
    $r = Invoke-TestScript 'Export-PzPreview.ps1' @{ Mod = 'my-mod'; ReposRoot = $s.Root; Edge = 'C:\nope\msedge.exe' }
    Assert-Failed $r 'Edge not found'
}

Test 'Edge writes no image: an error, and the old image stays' {
    $s = New-PreviewRepo
    $png = Join-Path $s.Repo 'preview.png'
    Set-TestFile $png -Bytes ([byte[]](1, 2, 3))
    Use-FakeEdgeMode 'none' {
        Assert-Failed (Invoke-Export $s.Root 'my-mod') 'wrote no image'
    }
    Assert-Equal 3 (Get-Item -LiteralPath $png).Length
}

Test 'an image of the wrong size: a warning' {
    $s = New-PreviewRepo
    Use-FakeEdgeMode 'size=300' {
        $r = Invoke-Export $s.Root 'my-mod'
        Assert-Ok $r
        Assert-Match ($r.Warnings -join "`n") 'Expected 512x512, got 300x300'
    }
}

Test 'a preview.png over 1,024,000 bytes: a warning; not for a poster' {
    $s = New-PreviewRepo
    Set-TestFile (Join-Path $s.Repo 'Contents\mods\MyMod\42\mod.info') "id=MyMod`r`nposter=mymod_poster.png`r`n"
    Use-FakeEdgeMode 'big' {
        $r = Invoke-Export $s.Root 'my-mod'
        Assert-Match ($r.Warnings -join "`n") '1,024,000 bytes'
        $r = Invoke-Export $s.Root 'my-mod' @{ Poster = $true }
        Assert-Equal @() $r.Warnings
    }
}

Complete-Tests
