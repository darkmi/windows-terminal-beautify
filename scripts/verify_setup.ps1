#requires -Version 5.1
<#
.SYNOPSIS
    End-to-end smoke test for a beautified terminal. Read-only: makes no changes.

.DESCRIPTION
    Checks the things that commonly fail silently and were historically hard to
    spot: a theme init line that points at an unset $env:POSH_THEMES_PATH (so the
    prompt falls back to default with POSH_CONFIG empty), and a profile-level
    font that overrides profiles.defaults and hides Nerd Font icons.

    Exits 0 when all checks pass, 1 otherwise, so it can be used in scripts.

.EXAMPLE
    .\verify_setup.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$env:Path = [System.Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [System.Environment]::GetEnvironmentVariable('Path', 'User')
$fail = 0
function Ok   { param($m) Write-Host ("[OK]   " + $m) -ForegroundColor Green }
function Bad  { param($m) Write-Host ("[FAIL] " + $m) -ForegroundColor Red; $script:fail++ }
function Info { param($m) Write-Host ("[INFO] " + $m) -ForegroundColor DarkGray }

# 1) Components
foreach ($cmd in @('pwsh', 'wt', 'oh-my-posh')) {
    if (Get-Command $cmd -ErrorAction SilentlyContinue) { Ok "$cmd present" }
    else { Bad "$cmd not found in PATH" }
}

$profile = Join-Path $env:USERPROFILE 'Documents\PowerShell\Microsoft.PowerShell_profile.ps1'

# 2) Theme actually resolves. `oh-my-posh init pwsh` prints a script; the
# POSH_CONFIG env var is only set when that script is executed via Invoke-
# Expression (as the profile does). So dot-source the real profile in a fresh
# pwsh and read POSH_CONFIG back - this catches the empty-env-var failure mode.
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    # Pass the profile path via an env var: `pwsh -Command <script> -args x`
    # treats -args as script text, so the argument never binds reliably.
    $env:__VERIFY_PROFILE = $profile
    $probe = @'
. $env:__VERIFY_PROFILE *> $null
Write-Output ("__POSH_CONFIG__" + $env:POSH_CONFIG + "__END__")
'@
    $raw = (& pwsh -NoLogo -NoProfile -Command $probe 2>$null | Out-String)
    Remove-Item Env:\__VERIFY_PROFILE -ErrorAction SilentlyContinue
    $m = [regex]::Match($raw, '__POSH_CONFIG__(.*?)__END__', 'Singleline')
    $cfg = if ($m.Success) { $m.Groups[1].Value.Trim() } else { '' }
    if ($cfg -and (Test-Path $cfg)) { Ok "theme resolves via profile: $cfg" }
    else { Bad "theme config could not be resolved (POSH_CONFIG='$cfg')" }
}

# 3) Managed init line is present and uses a bare theme name
if (Test-Path $profile) {
    $line = (Select-String -Path $profile -Pattern 'oh-my-posh\s+init' | Select-Object -First 1).Line
    if (-not $line) { Bad 'no oh-my-posh init line in PowerShell 7 profile' }
    elseif ($line -match 'POSH_THEMES_PATH') { Bad 'init line still depends on $env:POSH_THEMES_PATH (unreliable on winget/MSIX)' }
    else { Ok "init line: $($line.Trim())" }
} else {
    Bad "PowerShell 7 profile not found: $profile"
}

# 4) Terminal fonts: defaults AND the default profile itself
$candidates = @(
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json')
)
$settings = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $settings) { Bad 'Windows Terminal settings.json not found' }
else {
    try { $s = Get-Content $settings -Raw | ConvertFrom-Json } catch { $s = $null }
    if (-not $s) { Bad 'settings.json could not be parsed' }
    else {
        $globalFace = $s.profiles.defaults.font.face
        if ($globalFace -match 'Nerd Font') { Ok "defaults.font.face = $globalFace" }
        else { Bad "defaults.font.face is '$globalFace' (expected a Nerd Font)" }

        $def = $s.profiles.list | Where-Object { $_.guid -eq $s.defaultProfile } | Select-Object -First 1
        if (-not $def) { Bad 'defaultProfile guid not found in profiles.list' }
        else {
            Info "default profile: $($def.name) [$($def.source)]"
            if ($def.source -eq 'Windows.Terminal.PowershellCore' -or $def.commandline -match 'pwsh') {
                Ok 'default profile is PowerShell 7 (not Windows PowerShell 5.1)'
            } else {
                Bad "default profile is not PowerShell 7 (source='$($def.source)')"
            }
            $defFace = $def.font.face
            if (-not $defFace) { Ok 'default profile has no own font; inherits defaults' }
            elseif ($defFace -match 'Nerd Font') { Ok "default profile font = $defFace" }
            else { Bad "default profile font is '$defFace' (overrides defaults; icons will be boxes)" }
        }
    }
}

Write-Host ""
if ($fail -eq 0) { Write-Host "ALL CHECKS PASSED" -ForegroundColor Green; exit 0 }
else { Write-Host ("$fail CHECK(S) FAILED") -ForegroundColor Red; exit 1 }
