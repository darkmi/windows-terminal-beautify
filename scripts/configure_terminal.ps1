#requires -Version 5.1
<#
.SYNOPSIS
    Apply a Nerd Font and default shell in Windows Terminal settings.json.

.DESCRIPTION
    Backs up settings.json, then sets profiles.defaults.font.face AND the font
    of the default profile itself (a profile-level font overrides defaults, so
    leaving it unchanged makes the theme icons fail to render). With
    -SetPowerShell7Default, the default is only changed when it is not already
    a PowerShell 7 profile; selection prefers source=Windows.Terminal.PowershellCore
    and never creates a new profile.

    Edits are applied as targeted text replacements on the original file, so
    JSONC comments and formatting are preserved. The parsed object is used for
    decisions only. A backup is always kept.

.PARAMETER Font
    Font face name as it appears in Windows Terminal, e.g. "MesloLGM Nerd Font".

.PARAMETER SetPowerShell7Default
    Ensure a PowerShell 7 profile (not 5.1) is the startup default.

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

# Return the span of the JSON object enclosing MarkerIndex, tracking strings so
# braces inside string values (e.g. a guid "{...}") do not corrupt the stack.
function Find-EnclosingObjectSpan {
    param([string]$Text, [int]$MarkerIndex)
    $stack = [System.Collections.Generic.Stack[int]]::new()
    $inStr = $false; $esc = $false; $start = -1; $end = -1
    for ($i = 0; $i -lt $Text.Length; $i++) {
        if ($i -eq $MarkerIndex -and $stack.Count -gt 0) { $start = $stack.Peek() }
        $c = $Text[$i]
        if ($inStr) {
            if ($esc) { $esc = $false }
            elseif ($c -eq '\') { $esc = $true }
            elseif ($c -eq '"') { $inStr = $false }
            continue
        }
        if ($c -eq '"') { $inStr = $true }
        elseif ($c -eq '{') { $stack.Push($i) }
        elseif ($c -eq '}') {
            if ($stack.Count -gt 0) {
                $open = $stack.Pop()
                if ($start -ge 0 -and $open -eq $start) { $end = $i; break }
            }
        }
    }
    if ($start -lt 0 -or $end -lt 0) { return $null }
    return @{ Start = $start; End = $end }
}

# Within an object's text, set font.face without touching anything else.
function Set-FaceInObjectText {
    param([string]$Obj, [string]$Face)
    if ($Obj -match '("font"\s*:\s*\{[^}]*?"face"\s*:\s*)"[^"]*"') {
        return [regex]::Replace($Obj, '("font"\s*:\s*\{[^}]*?"face"\s*:\s*)"[^"]*"', ('${1}"' + $Face + '"'), 1)
    }
    if ($Obj -match '("font"\s*:\s*\{)') {
        return [regex]::Replace($Obj, '("font"\s*:\s*\{)', ('$1"face":"' + $Face + '",'), 1)
    }
    $close = $Obj.LastIndexOf('}')
    if ($close -lt 0) { return $Obj }
    $prefix = $Obj.Substring(0, $close).TrimEnd()
    $suffix = $Obj.Substring($close)
    $insert = if ($prefix.EndsWith(',')) { '"font":{"face":"' + $Face + '"}' } else { ',"font":{"face":"' + $Face + '"}' }
    return $prefix + $insert + $suffix
}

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
$newText = $raw

# Parse for decisions only. PS7 handles JSONC natively; PS5.1 needs a stripped copy.
$parsed = $null
try {
    $parsed = $raw | ConvertFrom-Json
} catch {
    $stripped = [regex]::Replace($raw, '/\*.*?\*/', '', 'Singleline')
    $stripped = [regex]::Replace($stripped, '(?m)^\s*//.*$', '')
    $stripped = [regex]::Replace($stripped, ',\s*([}\]])', '$1')
    try { $parsed = $stripped | ConvertFrom-Json } catch { }
}
if (-not $parsed) {
    Write-Warn2 "Could not parse settings.json; no changes made. Original left intact."
    return
}

function Test-IsPwsh7 {
    param($p)
    if (-not $p -or $p.hidden) { return $false }
    if ($p.source -eq 'Windows.Terminal.PowershellCore') { return $true }
    if ($p.commandline -match 'pwsh') { return $true }
    return $false
}

# Decide the default profile guid.
$targetGuid = $parsed.defaultProfile
if ($SetPowerShell7Default) {
    $currentObj = $parsed.profiles.list | Where-Object { $_.guid -eq $targetGuid } | Select-Object -First 1
    if (Test-IsPwsh7 $currentObj) {
        Write-Ok ("Default already PowerShell 7: " + $currentObj.name)
    } else {
        # Prefer a visible source-based pwsh core profile; never create one.
        # The 5.1 "Windows PowerShell" profile has no PowershellCore source and
        # is therefore excluded.
        $cand = $parsed.profiles.list | Where-Object { Test-IsPwsh7 $_ } | Select-Object -First 1
        if ($cand -and $cand.guid) {
            $targetGuid = $cand.guid
            Write-Ok ("Default profile set to: " + $cand.name)
        } else {
            Write-Warn2 "No visible PowerShell 7 profile found; keeping current default."
        }
    }
}

# 1) Global defaults font.
$defMarker = $newText.IndexOf('"defaults"', [System.StringComparison]::OrdinalIgnoreCase)
if ($defMarker -ge 0) {
    $span = Find-EnclosingObjectSpan $newText $defMarker
    if ($span) {
        $obj = $newText.Substring($span.Start, $span.End - $span.Start + 1)
        $newObj = Set-FaceInObjectText $obj $Font
        $newText = $newText.Remove($span.Start, $span.End - $span.Start + 1).Insert($span.Start, $newObj)
    }
} else {
    $root = $newText.IndexOf('{')
    if ($root -ge 0) {
        $newText = $newText.Insert($root + 1, "`n  `"profiles`": { `"defaults`": { `"font`": { `"face`": `"$Font`" } } },")
    }
}
Write-Ok ("Default font face set to: " + $Font)

# 2) The default profile's own font (profile-level overrides defaults).
if ($targetGuid) {
    $guidMarker = '"guid": "' + $targetGuid + '"'
    $gi = $newText.IndexOf($guidMarker, [System.StringComparison]::OrdinalIgnoreCase)
    if ($gi -lt 0) { $gi = $newText.IndexOf($targetGuid, [System.StringComparison]::OrdinalIgnoreCase) }
    if ($gi -ge 0) {
        $span = Find-EnclosingObjectSpan $newText $gi
        if ($span) {
            $obj = $newText.Substring($span.Start, $span.End - $span.Start + 1)
            $newObj = Set-FaceInObjectText $obj $Font
            $newText = $newText.Remove($span.Start, $span.End - $span.Start + 1).Insert($span.Start, $newObj)
            $pname = ($parsed.profiles.list | Where-Object { $_.guid -eq $targetGuid } | Select-Object -First 1).name
            Write-Ok ("Default profile font set to " + $Font + " (profile: " + $pname + ")")
        }
    } else {
        Write-Warn2 "Default profile guid not found in file; its own font was not updated."
    }
}

# 3) defaultProfile value (only when explicitly requested).
if ($SetPowerShell7Default -and $targetGuid -and $targetGuid -ne $parsed.defaultProfile) {
    if ($newText -match '("defaultProfile"\s*:\s*)"[^"]*"') {
        $newText = [regex]::Replace($newText, '("defaultProfile"\s*:\s*)"[^"]*"', ('${1}"' + $targetGuid + '"'), 1)
    } else {
        $root = $newText.IndexOf('{')
        $newText = $newText.Insert($root + 1, "`n  `"defaultProfile`": `"$targetGuid`",")
    }
}

# Verify the edited text still parses before writing.
$verifyOk = $false
try { [void]($newText | ConvertFrom-Json); $verifyOk = $true } catch { }
if (-not $verifyOk) {
    # PS5.1 may choke on comments that were fine in the original; that is
    # acceptable as long as the stripped copy parses.
    try { [void](([regex]::Replace([regex]::Replace($newText, '/\*.*?\*/', '', 'Singleline'), '(?m)^\s*//.*$', '') | ConvertFrom-Json)); $verifyOk = $true } catch { }
}
if (-not $verifyOk) {
    Write-Warn2 "Edited JSON failed validation; no changes written. Original restored from backup."
    Copy-Item -Path $backup -Destination $settingsPath -Force
    return
}

[System.IO.File]::WriteAllText($settingsPath, $newText, (New-Object System.Text.UTF8Encoding($false)))
Write-Ok ("Updated (comments preserved): " + $settingsPath)
Write-Step "Open a new Windows Terminal window to apply changes."
