#requires -Version 5.1
<#
.SYNOPSIS
    Idempotently configure the PowerShell 7 profile to load Oh My Posh.

.DESCRIPTION
    Creates $PROFILE if missing, removes any previous single-line oh-my-posh init
    entries, then appends exactly one init line pointing at either a built-in
    theme or a custom theme config file. This makes theme switching safe to repeat.

.PARAMETER Theme
    Built-in theme name (without .omp.json), e.g. amro, jandedobbeleer, paradox.
    Ignored when -ConfigPath is supplied. Default: amro.

.PARAMETER ConfigPath
    Full path to a custom .omp.json theme file. Takes precedence over -Theme.

.PARAMETER ListThemes
    List all built-in themes and exit.

.PARAMETER ShowProfile
    Print the resolved $PROFILE path and its current content, then exit.

.EXAMPLE
    .\setup_profile.ps1 -Theme amro

.EXAMPLE
    .\setup_profile.ps1 -ConfigPath "$HOME\mytheme.omp.json"

.EXAMPLE
    .\setup_profile.ps1 -ListThemes
#>
[CmdletBinding()]
param(
    [string]$Theme = 'amro',
    [string]$ConfigPath,
    [switch]$ListThemes,
    [switch]$ShowProfile
)

$ErrorActionPreference = 'Stop'

function Write-Step { param([string]$Msg) Write-Host ("[*] " + $Msg) -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host ("[OK] " + $Msg) -ForegroundColor Green }
function Write-Warn2 { param([string]$Msg) Write-Host ("[!!] " + $Msg) -ForegroundColor Yellow }

if ($ListThemes) {
    if (Test-CommandSafe 'oh-my-posh') {
        $themesPath = $env:POSH_THEMES_PATH
        if (-not $themesPath -and (Test-CommandSafe 'oh-my-posh')) {
            $themesPath = Join-Path (Split-Path (Get-Command oh-my-posh).Source) 'themes'
        }
        if ($themesPath -and (Test-Path $themesPath)) {
            Get-ChildItem $themesPath -Filter '*.omp.json' | ForEach-Object { $_.BaseName -replace '\.omp$','' } | Sort-Object
        } else {
            Write-Warn2 "Themes path not found. Browse themes online: https://ohmyposh.dev/docs/themes"
        }
    } else {
        Write-Warn2 "oh-my-posh not found in PATH. Run install.ps1 first."
    }
    return
}

function Test-CommandSafe { param([string]$Name) return [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

# Resolve the profile for the current host (pwsh 7 -> ...\PowerShell\7\...).
$profilePath = $PROFILE
Write-Step ("Profile path: " + $profilePath)

if ($ShowProfile) {
    if (Test-Path $profilePath) { Get-Content $profilePath -Raw } else { Write-Warn2 "Profile does not exist yet." }
    return
}

if (-not (Test-CommandSafe 'oh-my-posh')) {
    Write-Warn2 "oh-my-posh not found in PATH. Run install.ps1 first; continuing to write the init line anyway."
}

# Build the init line.
if ($ConfigPath) {
    if (-not (Test-Path $ConfigPath)) { throw "ConfigPath not found: $ConfigPath" }
    $themeArg = ("'" + $ConfigPath.Replace("'", "''") + "'")
} else {
    $themeArg = ('"$env:POSH_THEMES_PATH/' + $Theme + '.omp.json"')
}
$initLine = 'oh-my-posh init pwsh --config ' + $themeArg + ' | Invoke-Expression'

# Ensure profile + parent directory exist.
$parent = Split-Path $profilePath -Parent
if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
if (-not (Test-Path $profilePath)) { New-Item -ItemType File -Path $profilePath -Force | Out-Null }

# Read existing lines, strip any previous oh-my-posh init line, then append.
$lines = @(Get-Content $profilePath -ErrorAction SilentlyContinue)
$filtered = $lines | Where-Object { $_ -notmatch 'oh-my-posh\s+init' }
$newContent = @($filtered) + @('', '# >>> oh-my-posh (managed by windows-terminal-beautify skill) >>>', $initLine, '# <<< oh-my-posh <<<', '')
Set-Content -Path $profilePath -Value $newContent -Encoding UTF8

Write-Ok "Profile configured. init line:"
Write-Host ("  " + $initLine) -ForegroundColor DarkGray

# Execution policy hint (only warn; never change policy silently).
$policy = Get-ExecutionPolicy -Scope CurrentUser
if ($policy -in @('Restricted', 'AllSigned')) {
    Write-Warn2 ("Execution policy is '{0}'. If the prompt fails to load, run once:" -f $policy)
    Write-Host "  Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned" -ForegroundColor DarkGray
}

Write-Step "Reload with:  & `$PROFILE   (or open a new terminal window)."
