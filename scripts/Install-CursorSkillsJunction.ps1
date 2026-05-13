<#
.SYNOPSIS
  Maps this repo's skills/ folder to %USERPROFILE%\.cursor\skills via a directory junction.

.DESCRIPTION
  Cursor loads personal agent skills from ~/.cursor/skills/<skill-name>/SKILL.md.
  A junction keeps skills in this repo while making them visible in every project.

.NOTES
  Run from PowerShell. If .cursor\skills already exists, the script stops unless
  -ForceRemoveExisting is used (backs up to .cursor\skills.backup before removal).
#>
[CmdletBinding()]
param(
    [switch] $ForceRemoveExisting
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path $PSScriptRoot -Parent
$devSkills = Join-Path $repoRoot "skills" | Resolve-Path
$cursorDir = Join-Path $env:USERPROFILE ".cursor"
$cursorSkills = Join-Path $cursorDir "skills"

if (-not (Test-Path $devSkills)) {
    Write-Error "Expected skills directory not found: $devSkills"
}

if (-not (Test-Path $cursorDir)) {
    New-Item -ItemType Directory -Path $cursorDir | Out-Null
    Write-Host "Created: $cursorDir"
}

function Test-PathIsJunction {
    param([string] $Path)
    if (-not (Test-Path $Path)) { return $false }
    $item = Get-Item -LiteralPath $Path -Force
    return [bool]($item.Attributes -band [IO.FileAttributes]::ReparsePoint)
}

if (Test-Path $cursorSkills) {
    $isJunction = Test-PathIsJunction $cursorSkills
    if ($isJunction) {
        $link = Get-Item -LiteralPath $cursorSkills
        $target = @($link.Target)[0]
        $expected = [System.IO.Path]::GetFullPath($devSkills.Path.TrimEnd('\', '/'))
        $actual = if ($target) { [System.IO.Path]::GetFullPath($target.TrimEnd('\', '/')) } else { "" }
        if ($actual -eq $expected) {
            Write-Host "Junction already points to this repo: $cursorSkills"
            exit 0
        }
        Write-Error "Junction exists but points elsewhere: $cursorSkills -> $target`nRemove it manually or run with -ForceRemoveExisting."
    }

    $children = Get-ChildItem -LiteralPath $cursorSkills -Force -ErrorAction SilentlyContinue
    if ($children.Count -gt 0 -and -not $ForceRemoveExisting) {
        Write-Error @"
$cursorSkills exists and is not empty (and is not a junction to this repo).

Move those skills into:
  $($devSkills.Path)

Or back up the folder and remove it, then re-run this script.
To replace automatically: .\Install-CursorSkillsJunction.ps1 -ForceRemoveExisting
"@
    }

    if ($ForceRemoveExisting) {
        $backup = "$cursorSkills.backup.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $cursorSkills -Destination $backup -Recurse -Force
        Write-Host "Backed up to: $backup"
        Remove-Item -LiteralPath $cursorSkills -Recurse -Force
    }
    else {
        Remove-Item -LiteralPath $cursorSkills -Recurse -Force
    }
}

Write-Host "Creating junction..."
cmd.exe /c "mklink /J `"$cursorSkills`" `"$($devSkills.Path)`""
if ($LASTEXITCODE -ne 0) {
    Write-Error "mklink failed (exit $LASTEXITCODE). On some systems, enable Developer Mode or run as Administrator for symlink privileges."
}

Write-Host "Done. Personal skills path: $cursorSkills -> $($devSkills.Path)"
Write-Host "Add skills as: skills/<skill-name>/SKILL.md"
