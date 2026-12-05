<#
.SYNOPSIS
  Deploy Project Zomboid mod repos into a DEV game profile (-cachedir), never the play profile.

.DESCRIPTION
  Each repo root must match the Workshop item layout:
    <repo>\Contents\mods\<ModId>\...
    <repo>\workshop.txt
    <repo>\preview.png
  Only Contents\, workshop.txt and preview.png are deployed (whitelist), so .git, CI files,
  README etc. never reach the game or a Workshop upload.

.EXAMPLE
  .\Deploy-PzMods.ps1 MyModA                    # working tree -> dev profile
  .\Deploy-PzMods.ps1 MyModA -Ref v1.2.0        # committed tag/branch/commit only (git archive)
  .\Deploy-PzMods.ps1 MyModA, MyModB -DryRun    # show what would change
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [string[]]$Mod,

    # Git ref to deploy. Omit to deploy the working tree (including uncommitted edits).
    [string]$Ref,

    # Folder containing the mod repos. Default: parent of the pz-tools folder this script lives in,
    # so mod repos sit next to pz-tools (e.g. project-zomboid\MyModA).
    [string]$ReposRoot = (Split-Path -Parent $PSScriptRoot),

    # Dev game profile, same value as the -cachedir launch option. Avoid spaces.
    [string]$CacheDir = 'C:\Development\PZ-Dev',

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

# --- Guard: never deploy into the play profile -------------------------------
$playProfile = [IO.Path]::GetFullPath((Join-Path $env:USERPROFILE 'Zomboid')).TrimEnd('\')
$target      = [IO.Path]::GetFullPath($CacheDir).TrimEnd('\')
if (($target + '\').StartsWith($playProfile + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw "CacheDir '$target' is inside the play profile '$playProfile'. Refusing."
}

function Test-WorkshopId([string]$Path) {
    (Test-Path -LiteralPath $Path) -and
        (Select-String -LiteralPath $Path -Pattern '^\s*id\s*=\s*\d+' -Quiet)
}

foreach ($m in $Mod) {
    $src = Join-Path $ReposRoot $m
    if (-not (Test-Path -LiteralPath (Join-Path $src 'Contents\mods'))) {
        throw "[$m] '$src' has no Contents\mods folder. Wrong name or layout?"
    }

    $tmp = $null
    try {
        # --- Pick source: committed ref or working tree ----------------------
        if ($Ref) {
            git -C $src rev-parse --verify --quiet "$Ref^{commit}" | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "[$m] Ref '$Ref' not found." }

            $tmp = Join-Path ([IO.Path]::GetTempPath()) ("pzdeploy-" + [guid]::NewGuid())
            $zip = "$tmp.zip"
            git -C $src archive --format=zip -o $zip $Ref
            if ($LASTEXITCODE -ne 0) { throw "[$m] git archive failed." }
            Expand-Archive -LiteralPath $zip -DestinationPath $tmp
            Remove-Item -LiteralPath $zip
            $from = $tmp
            Write-Host "[$m] Deploying ref '$Ref'"
        }
        else {
            $from = $src
            $dirty = git -C $src status --porcelain
            if ($dirty) { Write-Warning "[$m] Working tree has uncommitted changes; deploying them." }
            Write-Host "[$m] Deploying working tree"
        }

        $dst = Join-Path $target "Workshop\$m"

        # --- Guard: don't drop the Workshop item id ---------------------------
        # After the first upload the game writes id=<n> into the deployed workshop.txt.
        # Overwriting it with an id-less copy makes the next upload create a NEW Workshop item.
        if ((Test-WorkshopId (Join-Path $dst 'workshop.txt')) -and
            -not (Test-WorkshopId (Join-Path $from 'workshop.txt'))) {
            throw "[$m] Deployed workshop.txt has a Workshop id but the source doesn't. " +
                  "Copy the id= line into the repo's workshop.txt and commit it, then redeploy."
        }

        # --- Mirror Contents\ ------------------------------------------------
        $rcArgs = @('/MIR', '/XD', '.git', '.vscode', '.idea', '/XF', 'Thumbs.db', 'desktop.ini',
                    '/NJH', '/NP', '/NDL')
        if ($DryRun) { $rcArgs += '/L' }
        robocopy (Join-Path $from 'Contents') (Join-Path $dst 'Contents') @rcArgs
        if ($LASTEXITCODE -ge 8) { throw "[$m] robocopy failed (exit $LASTEXITCODE)." }

        # --- Top-level Workshop files ----------------------------------------
        foreach ($f in 'workshop.txt', 'preview.png') {
            $p = Join-Path $from $f
            if (-not (Test-Path -LiteralPath $p)) { Write-Warning "[$m] Missing $f"; continue }
            if ($DryRun) { Write-Host "[$m] Would copy $f" }
            else         { Copy-Item -LiteralPath $p -Destination $dst -Force }
        }
    }
    finally {
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
}

exit 0   # don't leak robocopy's non-zero "files copied" codes