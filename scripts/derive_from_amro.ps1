#requires -Version 5.1
<#
.SYNOPSIS
    Copy a built-in Oh My Posh theme and register it as a custom theme.

.DESCRIPTION
    Useful as a starting point for custom themes: copies an installed built-in
    theme (default: amro) to a writable custom path, points the PowerShell profile
    at it, then prints the exact path so it can be edited. The article's signature
    python/conda segment and status arrow are documented in references/theming.md.

.PARAMETER BaseTheme
    Built-in theme name to copy. Default: amro.

.PARAMETER Name
    Output file name (without .omp.json). Default: amro-python.

.EXAMPLE
    .\derive_from_amro.ps1 -BaseTheme amro -Name my-prompt
#>
[CmdletBinding()]
param(
    [string]$BaseTheme = 'amro',
    [string]$Name = 'amro-python'
)

$ErrorActionPreference = 'Stop'
function Write-Step { param([string]$Msg) Write-Host ("[*] " + $Msg) -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host ("[OK] " + $Msg) -ForegroundColor Green }
function Write-Warn2 { param([string]$Msg) Write-Host ("[!!] " + $Msg) -ForegroundColor Yellow }

$themesPath = $env:POSH_THEMES_PATH
if (-not $themesPath -and (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    $themesPath = Join-Path (Split-Path (Get-Command oh-my-posh).Source) 'themes'
}
if (-not $themesPath -or -not (Test-Path $themesPath)) {
    throw "Oh My Posh themes directory not found. Run install.ps1 first."
}

$source = Join-Path $themesPath ($BaseTheme + '.omp.json')
if (-not (Test-Path $source)) { throw "Theme not found: $source" }

$destDir = Join-Path $env:USERPROFILE '.config\oh-my-posh'
if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
$dest = Join-Path $destDir ($Name + '.omp.json')
Copy-Item -Path $source -Destination $dest -Force
Write-Ok ("Copied theme to: " + $dest)

# Point the profile at the new custom theme (reuse setup_profile.ps1 logic inline).
$initLine = 'oh-my-posh init pwsh --config ' + ("'" + $dest.Replace("'", "''") + "'") + ' | Invoke-Expression'
$lines = @(Get-Content $PROFILE -ErrorAction SilentlyContinue) | Where-Object { $_ -notmatch 'oh-my-posh\s+init' }
Set-Content -Path $PROFILE -Value (@($lines) + @('', '# oh-my-posh (custom theme)', $initLine, '')) -Encoding UTF8
Write-Ok "Profile now loads the custom theme."

Write-Step "Edit the theme with:  notepad '$dest'"
Write-Step "Then reload with:  & `$PROFILE"
Write-Warn2 "See references/theming.md for the python/conda segment and status-arrow snippets."
