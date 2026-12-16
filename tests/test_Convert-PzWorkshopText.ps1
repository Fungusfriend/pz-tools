# Copyright (c) 2026 Fungusfriend
# SPDX-License-Identifier: MIT

# scripts\Convert-PzWorkshopText.ps1, with files only: -Clipboard isn't tested, so the tests never touch the user's
# clipboard. It goes through the same code as -Out and -From apart from Set-Clipboard and Get-Clipboard.

. (Join-Path $PSScriptRoot 'TestLib.ps1')

$E = [string][char]0xE9   # e acute: the script must keep non-ASCII text (.ps1 files here are ASCII)

$Page = @(
    'version=1', 'title=My Mod', "description=Intro, caf$E.", 'description=', 'description=[h2]Features[/h2]',
    'description=[list]', 'description=[*]One', 'description=[/list]', 'tags=Build 42;QoL', 'visibility=public'
)

# A repo folder with a workshop.txt; returns the repos root, the workshop.txt path and a scratch folder.
function New-PageRepo([string[]]$Lines = $Page, [string]$Newline = "`r`n", [switch]$Bom, [switch]$NoFinalNewline) {
    $root = New-TestSandbox
    $path = Join-Path $root 'my-mod\workshop.txt'
    $text = ($Lines -join $Newline) + $(if ($NoFinalNewline) { '' } else { $Newline })
    $bytes = (New-Object Text.UTF8Encoding $false).GetBytes($text)
    if ($Bom) { $bytes = [byte[]](0xEF, 0xBB, 0xBF) + $bytes }
    Set-TestFile $path -Bytes $bytes
    @{ Root = $root; Path = $path; Scratch = (New-TestDir (Join-Path $root 'scratch')) }
}

function Invoke-Convert($Repo, [hashtable]$Params = @{}) {
    $p = @{ Mod = 'my-mod'; ReposRoot = $Repo.Root }
    foreach ($k in $Params.Keys) { $p[$k] = $Params[$k] }
    Invoke-TestScript 'Convert-PzWorkshopText.ps1' $p
}

function Get-Bytes([string]$Path) { , [IO.File]::ReadAllBytes($Path) }

# Writes text (UTF-8, no BOM) to a scratch file for -From.
function New-TextFile($Repo, [string]$Text) {
    $file = Join-Path $Repo.Scratch ([guid]::NewGuid().ToString('N') + '.txt')
    Set-TestFile $file $Text
    $file
}

# --- Taking the text out --------------------------------------------------------------------------

Test 'without -Add, the description lines go to the output without their prefixes' {
    $r = Invoke-Convert (New-PageRepo)
    Assert-Ok $r
    Assert-Equal "Intro, caf$E.`n`n[h2]Features[/h2]`n[list]`n[*]One`n[/list]" $r.Text
}

Test '-Out writes the text as UTF-8 without a BOM, CRLF, and leaves workshop.txt alone' {
    $repo = New-PageRepo
    $before = Get-Bytes $repo.Path
    $out = Join-Path $repo.Scratch 'page.txt'
    $r = Invoke-Convert $repo @{ Out = $out }
    Assert-Ok $r
    Assert-Match $r.Text '6 lines'
    $expected = (New-Object Text.UTF8Encoding $false).GetBytes(
        "Intro, caf$E.`r`n`r`n[h2]Features[/h2]`r`n[list]`r`n[*]One`r`n[/list]`r`n")
    Assert-Equal ([Convert]::ToBase64String($expected)) ([Convert]::ToBase64String((Get-Bytes $out)))
    Assert-Equal ([Convert]::ToBase64String($before)) ([Convert]::ToBase64String((Get-Bytes $repo.Path)))
}

Test '-Out and -From take paths relative to the current folder' {
    $repo = New-PageRepo
    Push-Location -LiteralPath $repo.Scratch
    try {
        Assert-Ok (Invoke-Convert $repo @{ Out = 'rel.txt' })
        Assert-Exists (Join-Path $repo.Scratch 'rel.txt')
        Assert-Match (Invoke-Convert $repo @{ Add = $true; From = 'rel.txt' }).Text 'No change'
    } finally { Pop-Location }
}

Test 'a page with no description lines is an error' {
    Assert-Failed (Invoke-Convert (New-PageRepo @('version=1', 'title=My Mod'))) 'has no description= lines'
}

# --- Putting it back ----------------------------------------------------------------------------

Test 'round trip: -Out then -Add -From changes nothing, also with a trailing empty description line' {
    foreach ($lines in @($Page, ($Page[0..7] + 'description=' + $Page[8..9]))) {
        $repo = New-PageRepo $lines
        $before = Get-Bytes $repo.Path
        $out = Join-Path $repo.Scratch 'page.txt'
        Assert-Ok (Invoke-Convert $repo @{ Out = $out })
        $r = Invoke-Convert $repo @{ Add = $true; From = $out }
        Assert-Ok $r
        Assert-Match $r.Text 'No change'
        Assert-Equal ([Convert]::ToBase64String($before)) ([Convert]::ToBase64String((Get-Bytes $repo.Path)))
    }
}

Test '-Add replaces the description lines and keeps the other lines in place' {
    $repo = New-PageRepo
    $r = Invoke-Convert $repo @{ Add = $true; From = (New-TextFile $repo "New intro.`n`n[b]Bold[/b]`n") }
    Assert-Ok $r
    Assert-Match $r.Text 'Wrote 3 description lines'
    Assert-Equal (@('version=1', 'title=My Mod', 'description=New intro.', 'description=',
                    'description=[b]Bold[/b]', 'tags=Build 42;QoL', 'visibility=public') -join "`r`n") `
                 (Get-TestFile $repo.Path).TrimEnd()
}

Test '-Add keeps LF line endings, a BOM, and a missing final newline' {
    $repo = New-PageRepo -Newline "`n" -Bom -NoFinalNewline
    Assert-Ok (Invoke-Convert $repo @{ Add = $true; From = (New-TextFile $repo "A`r`nB") })
    $bytes = Get-Bytes $repo.Path
    Assert-Equal '239,187,191' (($bytes[0..2]) -join ',')
    $text = (New-Object Text.UTF8Encoding $false).GetString($bytes, 3, $bytes.Length - 3)
    Assert-Equal "version=1`ntitle=My Mod`ndescription=A`ndescription=B`ntags=Build 42;QoL`nvisibility=public" $text
}

Test '-Add puts the text where the first description line was, and drops the rest' {
    $repo = New-PageRepo @('version=1', 'title=T', 'description=a', 'tags=x', 'description=b', 'visibility=public')
    Assert-Ok (Invoke-Convert $repo @{ Add = $true; From = (New-TextFile $repo 'new') })
    Assert-Equal "version=1`r`ntitle=T`r`ndescription=new`r`ntags=x`r`nvisibility=public" `
                 (Get-TestFile $repo.Path).TrimEnd()
}

Test '-Add with no description lines puts the text after title=' {
    $repo = New-PageRepo @('version=1', 'title=T', 'tags=x')
    Assert-Ok (Invoke-Convert $repo @{ Add = $true; From = (New-TextFile $repo "one`ntwo") })
    Assert-Equal "version=1`r`ntitle=T`r`ndescription=one`r`ndescription=two`r`ntags=x" `
                 (Get-TestFile $repo.Path).TrimEnd()
}

Test '-Add reads a file with a BOM without keeping the BOM in the text' {
    $repo = New-PageRepo
    $file = Join-Path $repo.Scratch 'bom.txt'
    Set-TestFile $file -Bytes ([byte[]](0xEF, 0xBB, 0xBF) + [Text.Encoding]::ASCII.GetBytes('Hi'))
    Assert-Ok (Invoke-Convert $repo @{ Add = $true; From = $file })
    Assert-Match (Get-TestFile $repo.Path) "(?m)^title=My Mod\r\ndescription=Hi\r\ntags="
}

Test '-Add refuses empty text and text that already has prefixes, and leaves workshop.txt alone' {
    $repo = New-PageRepo
    $before = [Convert]::ToBase64String((Get-Bytes $repo.Path))
    Assert-Failed (Invoke-Convert $repo @{ Add = $true; From = (New-TextFile $repo "`r`n  `r`n") }) 'is empty'
    Assert-Failed (Invoke-Convert $repo @{ Add = $true; From = (New-TextFile $repo "a`ndescription=b") }) `
                  'already has description= prefixes \(1 lines\)'
    Assert-Equal $before ([Convert]::ToBase64String((Get-Bytes $repo.Path)))
}

Test '-Add -DryRun prints the new file and writes nothing' {
    $repo = New-PageRepo
    $before = [Convert]::ToBase64String((Get-Bytes $repo.Path))
    $r = Invoke-Convert $repo @{ Add = $true; DryRun = $true; From = (New-TextFile $repo 'Dry') }
    Assert-Ok $r
    Assert-Match $r.Text '(?m)^description=Dry$'
    Assert-Match $r.Text 'Dry run: .* not written'
    Assert-Equal $before ([Convert]::ToBase64String((Get-Bytes $repo.Path)))
}

Test 'a page over 7800 characters warns, both ways' {
    $repo = New-PageRepo
    $long = New-TextFile $repo ('x' * 7801)
    $r = Invoke-Convert $repo @{ Add = $true; From = $long }
    Assert-Ok $r
    Assert-Match ($r.Warnings -join "`n") 'The page is 7801 characters, over 7800'
    $r = Invoke-Convert $repo
    Assert-Match ($r.Warnings -join "`n") 'The page is 7801 characters'
    Assert-Equal 0 @((Invoke-Convert (New-PageRepo)).Warnings).Count
}

# --- Parameters and paths -----------------------------------------------------------------------

Test 'parameters that don''t go together are errors' {
    $repo = New-PageRepo
    $f = New-TextFile $repo 'x'
    Assert-Failed (Invoke-Convert $repo @{ Add = $true }) 'pass -From <file> or -Clipboard'
    Assert-Failed (Invoke-Convert $repo @{ Add = $true; From = $f; Clipboard = $true }) 'not both'
    Assert-Failed (Invoke-Convert $repo @{ Add = $true; From = $f; Out = $f }) '-Out is for taking text out'
    Assert-Failed (Invoke-Convert $repo @{ From = $f }) '-From is for -Add'
    Assert-Failed (Invoke-Convert $repo @{ DryRun = $true }) '-DryRun is for -Add'
    Assert-Failed (Invoke-Convert $repo @{ Out = $f; Clipboard = $true }) 'not both'
}

Test 'a missing repo, workshop.txt or -From file is an error' {
    $repo = New-PageRepo
    Assert-Failed (Invoke-Convert $repo @{ Mod = 'nope' }) "No repo '.*nope'"
    Remove-Item -LiteralPath $repo.Path
    Assert-Failed (Invoke-Convert $repo) "No '.*workshop\.txt'"
    $repo = New-PageRepo
    Assert-Failed (Invoke-Convert $repo @{ Add = $true; From = (Join-Path $repo.Scratch 'gone.txt') }) 'No file'
}

Complete-Tests
