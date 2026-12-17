#requires -Version 5.1
<#
.SYNOPSIS
    Apply a Nerd Font and default shell in Windows Terminal settings.json.

.DESCRIPTION
    Backs up settings.json, then updates profiles.defaults.font.face and optionally
    the default profile (PowerShell 7) using JSONC-tolerant comment stripping.
    If automatic parsing fails, it falls back to a regex edit of font.face only.

.PARAMETER Font
    Font face name as it appears in Windows Terminal, e.g. "MesloLGM Nerd Font",
    "JetBrainsMono Nerd Font", "CaskaydiaCove Nerd Font". Default: MesloLGM Nerd Font.

.PARAMETER SetPowerShell7Default
    Also set the PowerShell 7 profile as the startup default profile.

.PARAMETER ShowPath
    Print the settings.json path and exit.

.EXAMPLE
    .\configure_terminal.ps1 -Font "MesloLGM Nerd Font" -SetPowerShell7Default

.EXAMPLE
    .\configure_terminal.ps1 -ShowPath
#>
[CmdletBinding()]
param(
    [string]$Font = 'MesloLGM Nerd Font',
    [switch]$SetPowerShell7Default,
    [switch]$ShowPath
)

$ErrorActionPreference = 'Stop'
function Write-Step { param([string]$Msg) Write-Host ("[*] " + $Msg) -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host ("[OK] " + $Msg) -ForegroundColor Green }
function Write-Warn2 { param([string]$Msg) Write-Host ("[!!] " + $Msg) -ForegroundColor Yellow }

# Locate Windows Terminal settings.json (Store or portable install).
$candidates = @(
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
)
$settingsPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $settingsPath) {
    Write-Warn2 "Windows Terminal settings.json not found. Is Windows Terminal installed and launched at least once?"
    if ($ShowPath) { Write-Host ($candidates -join "`n") }
    return
}

if ($ShowPath) { Write-Host $settingsPath; return }

# Backup before any modification.
$backup = "$settingsPath.bak.$(Get-Date -Format yyyyMMdd-HHmmss)"
Copy-Item -Path $settingsPath -Destination $backup -Force
Write-Step ("Backup saved: " + $backup)

$raw = Get-Content $settingsPath -Raw

# Strip JSONC comments (line and block). Good enough for typical WT settings files.
$stripped = [regex]::Replace($raw, '/\*.*?\*/', '', 'Singleline')
$stripped = [regex]::Replace($stripped, '(?m)^\s*//.*$', '')
$stripped = [regex]::Replace($stripped, ',\s*([}\]])', '$1')  # remove trailing commas

$parsed = $null
$jsonOk = $false
try {
    $parsed = $stripped | ConvertFrom-Json
    $jsonOk = $true
} catch {
    Write-Warn2 "Could not parse settings.json as JSON; falling back to regex edit of font.face only."
}

if ($jsonOk) {
    if (-not $parsed.profiles) { $parsed | Add-Member -NotePropertyName profiles -NotePropertyValue ([pscustomobject]@{}) }
    if (-not $parsed.profiles.defaults) { $parsed.profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([pscustomobject]@{}) }
    if (-not $parsed.profiles.defaults.font) { $parsed.profiles.defaults | Add-Member -NotePropertyName font -NotePropertyValue ([pscustomobject]@{}) }
    $parsed.profiles.defaults.font | Add-Member -NotePropertyName face -NotePropertyValue $Font -Force
    Write-Ok ("Default font face set to: " + $Font)

    if ($SetPowerShell7Default) {
        $pwshProfile = $parsed.profiles.list | Where-Object {
            ($_.name -match 'PowerShell 7') -or ($_.commandline -match 'pwsh')
        } | Select-Object -First 1
        if ($pwshProfile -and $pwshProfile.guid) {
            $parsed | Add-Member -NotePropertyName defaultProfile -NotePropertyValue $pwshProfile.guid -Force
            Write-Ok ("Default profile set to: " + $pwshProfile.name)
        } else {
            Write-Warn2 "PowerShell 7 profile not found in settings; set it manually via the UI."
        }
    }

    $out = $parsed | ConvertTo-Json -Depth 100
    Set-Content -Path $settingsPath -Value $out -Encoding UTF8
    Write-Ok ("Updated: " + $settingsPath)
    Write-Warn2 "Comments were stripped from settings.json by the JSON rewrite. Original saved in the .bak file."
} else {
    # Fallback: only replace/add the font face inside profiles.defaults via regex.
    if ($raw -match '"font"\s*:\s*\{') {
        $newRaw = [regex]::Replace($raw, '("font"\s*:\s*\{[^}]*?"face"\s*:\s*)"[^"]*"', ('${1}"' + $Font + '"'), 'Singleline')
    } else {
        $newRaw = [regex]::Replace($raw, '("profiles"\s*:\s*\{)', ('$1' + "`n" + '  "defaults": { "font": { "face": "' + $Font + '" } },'), 'Singleline', 1)
    }
    Set-Content -Path $settingsPath -Value $newRaw -Encoding UTF8
    Write-Ok ("Fallback edit applied; verify font.face = " + $Font)
}

Write-Step "Open a new Windows Terminal window to apply changes."
