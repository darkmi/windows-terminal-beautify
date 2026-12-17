#requires -Version 5.1
<#
.SYNOPSIS
    Detect and install the components required for a beautified Windows terminal.

.DESCRIPTION
    Checks / installs PowerShell 7, Windows Terminal, Oh My Posh and a Nerd Font.
    Idempotent: already-installed components are skipped. Use -CheckOnly for a
    read-only report. Safe to run repeatedly.

.PARAMETER CheckOnly
    Report component status only; do not install anything.

.PARAMETER Font
    Nerd Font family to install via `oh-my-posh font install`. Default: meslo.
    Common values: meslo, jetbrainsmono, firacode, cascadiacode.
    Run `oh-my-posh font list` to see all options.

.PARAMETER SkipPowerShell / SkipTerminal / SkipOhMyPosh / SkipFont
    Skip installing the corresponding component.

.EXAMPLE
    .\install.ps1 -CheckOnly

.EXAMPLE
    .\install.ps1 -Font jetbrainsmono
#>
[CmdletBinding()]
param(
    [switch]$CheckOnly,
    [string]$Font = 'meslo',
    [switch]$SkipPowerShell,
    [switch]$SkipTerminal,
    [switch]$SkipOhMyPosh,
    [switch]$SkipFont
)

$ErrorActionPreference = 'Stop'

function Write-Step { param([string]$Msg) Write-Host ("[*] " + $Msg) -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host ("[OK] " + $Msg) -ForegroundColor Green }
function Write-Warn2 { param([string]$Msg) Write-Host ("[!!] " + $Msg) -ForegroundColor Yellow }

function Test-Command {
    param([string]$Name)
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Test-NerdFontInstalled {
    param([string]$FamilyKeyword)
    # Check the machine font registry for a family matching the keyword.
    try {
        $fonts = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts' -ErrorAction SilentlyContinue
        if ($fonts) {
            $names = $fonts.PSObject.Properties.Name -join ' '
            if ($names -match $FamilyKeyword) { return $true }
        }
    } catch { }
    # Fallback: check user font directory.
    $userFonts = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    if ((Test-Path $userFonts) -and (Get-ChildItem $userFonts -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match $FamilyKeyword })) {
        return $true
    }
    return $false
}

function Install-WingetPackage {
    param([string]$Id, [string]$Label)
    Write-Step ("Installing {0} (winget id: {1}) ..." -f $Label, $Id)
    winget install --id $Id -e --accept-source-agreements --accept-package-agreements --silent
    if ($LASTEXITCODE -ne 0) {
        Write-Warn2 ("winget failed to install {0} (exit {1}). Install it manually and re-run." -f $Label, $LASTEXITCODE)
        return $false
    }
    Write-Ok ("{0} installed." -f $Label)
    return $true
}

# ----------------------------------------------------------------------------
Write-Host "Windows terminal beautify - component installer" -ForegroundColor White
Write-Host ("CheckOnly: {0}" -f [bool]$CheckOnly) -ForegroundColor DarkGray
Write-Host ""

$hasWinget = Test-Command 'winget'
if (-not $hasWinget) {
    Write-Warn2 "winget not found. Install App Installer from Microsoft Store, or install components manually."
}

# --- status snapshot ---------------------------------------------------------
$status = [ordered]@{
    PowerShell7    = Test-Command 'pwsh'
    WindowsTerminal = Test-Command 'wt'
    OhMyPosh       = Test-Command 'oh-my-posh'
    NerdFont       = Test-NerdFontInstalled -FamilyKeyword ([regex]::Escape($Font).Replace('\', ''))
}

Write-Host "----- Component status -----" -ForegroundColor White
foreach ($k in $status.Keys) {
    $mark = if ($status[$k]) { 'installed' } else { 'MISSING' }
    $color = if ($status[$k]) { 'Green' } else { 'Yellow' }
    Write-Host ("  {0,-16} : {1}" -f $k, $mark) -ForegroundColor $color
}
Write-Host ""

if ($CheckOnly) {
    Write-Step "CheckOnly set - no changes made."
    if ($status.OhMyPosh) {
        Write-Host ("  Oh My Posh version: " + (oh-my-posh version)) -ForegroundColor DarkGray
        Write-Host "  Available fonts: oh-my-posh font list" -ForegroundColor DarkGray
    }
    return
}

if (-not $hasWinget -and (-not $SkipPowerShell -or -not $SkipTerminal -or -not $SkipOhMyPosh)) {
    Write-Warn2 "Cannot auto-install without winget. Use the manual steps in references/setup_guide.md."
}

# --- PowerShell 7 ------------------------------------------------------------
if (-not $SkipPowerShell) {
    if ($status.PowerShell7) {
        Write-Ok "PowerShell 7 already present: $((Get-Command pwsh).Source)"
    } elseif ($hasWinget) {
        [void](Install-WingetPackage -Id 'Microsoft.PowerShell' -Label 'PowerShell 7')
    }
}

# --- Windows Terminal --------------------------------------------------------
if (-not $SkipTerminal) {
    if ($status.WindowsTerminal) {
        Write-Ok "Windows Terminal already present."
    } elseif ($hasWinget) {
        [void](Install-WingetPackage -Id 'Microsoft.WindowsTerminal' -Label 'Windows Terminal')
    }
}

# --- Oh My Posh --------------------------------------------------------------
if (-not $SkipOhMyPosh) {
    if ($status.OhMyPosh) {
        Write-Ok "Oh My Posh already present: $((oh-my-posh version))"
    } elseif ($hasWinget) {
        [void](Install-WingetPackage -Id 'JanDeDobbeleer.OhMyPosh' -Label 'Oh My Posh')
    }
}

# --- Nerd Font ---------------------------------------------------------------
# Refresh PATH so a just-installed oh-my-posh is visible in this session.
$env:Path = [System.Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [System.Environment]::GetEnvironmentVariable('Path', 'User')
$ompNow = Test-Command 'oh-my-posh'
if (-not $SkipFont) {
    if (-not $ompNow) {
        Write-Warn2 "oh-my-posh unavailable this session; open a NEW terminal and run: oh-my-posh font install $Font"
    } else {
        Write-Step ("Installing Nerd Font '{0}' via oh-my-posh ..." -f $Font)
        oh-my-posh font install $Font
        if ($LASTEXITCODE -eq 0) {
            Write-Ok ("Font '{0}' installed. Remember to select it in the terminal (see configure_terminal.ps1)." -f $Font)
        } else {
            Write-Warn2 "Font install failed. Try: oh-my-posh font list"
        }
    }
}

Write-Host ""
Write-Step "Next steps:"
Write-Host "  1. .\setup_profile.ps1 -Theme amro        # write the oh-my-posh init line to your profile" -ForegroundColor DarkGray
Write-Host "  2. .\configure_terminal.ps1 -Font '<Face>'  # apply the font in Windows Terminal" -ForegroundColor DarkGray
Write-Host "  3. Open a brand-new terminal window." -ForegroundColor DarkGray
