#requires -Version 5.1
<#
.SYNOPSIS
    Set or clear the Windows Terminal background image in settings.json.

.DESCRIPTION
    Backs up settings.json, then applies targeted text replacements on every
    "backgroundImage" value (profiles.defaults and individual profiles alike),
    so JSONC comments, formatting and all other settings are preserved.
    The parsed object is used for decisions only. A backup is always kept.

    -Image accepts a full path or just a file name; in the latter case the
    directory is inferred from the existing backgroundImage in settings.json
    (or supplied with -ImageDir). -DownloadUrl fetches a remote wallpaper into
    the wallpaper directory first, then applies it like a local image.
    -Clear removes every backgroundImage line, restoring a plain background.
    -Opacity updates backgroundImageOpacity.

.PARAMETER Image
    Background image path, or a file name inside -ImageDir.

.PARAMETER ImageDir
    Directory used when -Image is a bare file name.

.PARAMETER DownloadUrl
    HTTP(S) URL of a wallpaper to download into the wallpaper directory before
    setting it as the background.

.PARAMETER DownloadDir
    Directory to save downloaded wallpapers; defaults to the inferred
    wallpaper directory.

.PARAMETER Clear
    Remove all backgroundImage entries.

.PARAMETER Opacity
    Set backgroundImageOpacity (0..1).

.PARAMETER ShowPath
    Print the settings.json path and exit.

.EXAMPLE
    .\set_background.ps1 -Image "2255.jpg" -Opacity 0.08

.EXAMPLE
    .\set_background.ps1 -Clear

.EXAMPLE
    .\set_background.ps1 -DownloadUrl "https://picsum.photos/id/1015/1920/1080"
#>
[CmdletBinding()]
param(
    [string]$Image,
    [string]$ImageDir,
    [string]$DownloadUrl,
    [string]$DownloadDir,
    [switch]$Clear,
    [double]$Opacity = -1,
    [switch]$ShowPath
)

$ErrorActionPreference = 'Stop'
function Write-Step { param([string]$Msg) Write-Host ("[*] " + $Msg) -ForegroundColor Cyan }
function Write-Ok   { param([string]$Msg) Write-Host ("[OK] " + $Msg) -ForegroundColor Green }
function Write-Warn2{ param([string]$Msg) Write-Host ("[!!] " + $Msg) -ForegroundColor Yellow }

if (-not $Clear -and -not $Image -and -not $DownloadUrl -and $Opacity -lt 0 -and -not $ShowPath) {
    Write-Warn2 "Nothing to do. Specify -Image, -DownloadUrl, -Clear, -Opacity or -ShowPath."
    return
}
if ($Clear -and ($Image -or $DownloadUrl)) { Write-Warn2 "-Clear and -Image/-DownloadUrl are mutually exclusive."; return }
if ($Image -and $DownloadUrl) { Write-Warn2 "-Image and -DownloadUrl are mutually exclusive."; return }
if ($Opacity -ge 0 -and ($Opacity -gt 1 -or $Opacity -lt 0)) { Write-Warn2 "-Opacity must be between 0 and 1."; return }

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

# Resolve the image path.
$resolved = $null

if ($DownloadUrl) {
    $dlDir = $DownloadDir
    if (-not $dlDir) {
        $existing = $parsed.profiles.defaults.backgroundImage
        if ($existing) { $dlDir = Split-Path -Parent $existing }
    }
    if (-not $dlDir) { Write-Warn2 "Cannot infer download directory; pass -DownloadDir."; return }
    if (-not (Test-Path -LiteralPath $dlDir -PathType Container)) {
        Write-Warn2 ("Download directory not found: " + $dlDir); return
    }
    $idMatch = [regex]::Match($DownloadUrl, '/id/(\d+)/')
    if ($idMatch.Success) { $fileName = 'picsum-' + $idMatch.Groups[1].Value + '.jpg' }
    else { $fileName = 'wallpaper-' + (Get-Date -Format yyyyMMdd-HHmmss) + '.jpg' }
    $dest = Join-Path $dlDir $fileName
    if (Test-Path -LiteralPath $dest -PathType Leaf) {
        Write-Step ("Already downloaded: " + $dest)
    } else {
        Write-Step ("Downloading: " + $DownloadUrl)
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $DownloadUrl -OutFile $dest -UseBasicParsing -ErrorAction Stop
        } catch {
            Write-Warn2 ("Download failed: " + $_.Exception.Message); return
        }
    }
    if (-not (Test-Path -LiteralPath $dest -PathType Leaf) -or (Get-Item -LiteralPath $dest).Length -eq 0) {
        Write-Warn2 ("Downloaded file is missing or empty: " + $dest); return
    }
    $resolved = $dest
    Write-Step ("Image: " + $resolved)
}

if ($Image) {
    if (Test-Path -LiteralPath $Image -PathType Leaf) {
        $resolved = (Resolve-Path -LiteralPath $Image).Path
    } else {
        $dir = $ImageDir
        if (-not $dir) {
            $existing = $parsed.profiles.defaults.backgroundImage
            if ($existing) { $dir = Split-Path -Parent $existing }
        }
        if (-not $dir) { Write-Warn2 "Cannot infer image directory; pass -ImageDir or a full path."; return }
        $candidate = Join-Path $dir $Image
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            Write-Warn2 ("Image not found: " + $candidate); return
        }
        $resolved = $candidate
    }
    Write-Step ("Image: " + $resolved)
}

$pattern = '("backgroundImage"\s*:\s*)"[^"]*"'
$count = ([regex]::Matches($newText, $pattern)).Count

if ($resolved) {
    $escaped = $resolved.Replace('\', '\\')
    $evaluator = [System.Text.RegularExpressions.MatchEvaluator]{
        param($m) $m.Groups[1].Value + '"' + $escaped + '"'
    }
    $newText = [regex]::Replace($newText, $pattern, $evaluator)
    if ($count -eq 0) {
        Write-Warn2 "No existing backgroundImage found; adding one to profiles.defaults."
        $dm = $newText.IndexOf('"defaults"', [System.StringComparison]::OrdinalIgnoreCase)
        if ($dm -ge 0) {
            $open = $newText.IndexOf('{', $dm)
            if ($open -ge 0) { $newText = $newText.Insert($open + 1, "`n      `"backgroundImage`": `"$escaped`",") }
        }
    }
    Write-Ok ("backgroundImage set in " + [Math]::Max($count,1) + " place(s).")
}

if ($Clear) {
    # Remove entire backgroundImage lines (they are never the last property here).
    $newText = [regex]::Replace($newText, '(?m)^[ \t]*"backgroundImage"\s*:\s*"[^"]*",?\r?\n', '')
    Write-Ok ("backgroundImage removed from " + $count + " place(s).")
}

if ($Opacity -ge 0) {
    $opPattern = '("backgroundImageOpacity"\s*:\s*)[0-9.]+'
    $opCount = ([regex]::Matches($newText, $opPattern)).Count
    if ($opCount -gt 0) {
        $opEval = [System.Text.RegularExpressions.MatchEvaluator]{
            param($m) $m.Groups[1].Value + $Opacity.ToString([System.Globalization.CultureInfo]::InvariantCulture)
        }
        $newText = [regex]::Replace($newText, $opPattern, $opEval)
    } else {
        $dm = $newText.IndexOf('"defaults"', [System.StringComparison]::OrdinalIgnoreCase)
        if ($dm -ge 0) {
            $open = $newText.IndexOf('{', $dm)
            if ($open -ge 0) { $newText = $newText.Insert($open + 1, "`n      `"backgroundImageOpacity`": $($Opacity.ToString([System.Globalization.CultureInfo]::InvariantCulture)),") }
        }
    }
    Write-Ok ("backgroundImageOpacity set to " + $Opacity.ToString([System.Globalization.CultureInfo]::InvariantCulture))
}

# Verify the edited text still parses before writing.
$verifyOk = $false
try { [void]($newText | ConvertFrom-Json); $verifyOk = $true } catch { }
if (-not $verifyOk) {
    try {
        $s = [regex]::Replace([regex]::Replace($newText, '/\*.*?\*/', '', 'Singleline'), '(?m)^\s*//.*$', '')
        [void]($s | ConvertFrom-Json); $verifyOk = $true
    } catch { }
}
if (-not $verifyOk) {
    Write-Warn2 "Edited JSON failed validation; no changes written. Original restored from backup."
    Copy-Item -Path $backup -Destination $settingsPath -Force
    return
}

[System.IO.File]::WriteAllText($settingsPath, $newText, (New-Object System.Text.UTF8Encoding($false)))
Write-Ok ("Updated (comments preserved): " + $settingsPath)

# Read back and report every backgroundImage value.
$back = Get-Content $settingsPath -Raw
$values = [regex]::Matches($back, '"backgroundImage"\s*:\s*"([^"]*)"') | ForEach-Object { $_.Groups[1].Value }
if ($values.Count -eq 0) { Write-Ok "Read-back: no background image (plain background)." }
else {
    foreach ($v in $values) { Write-Ok ("Read-back: " + $v) }
}
Write-Step "Open a new Windows Terminal window (or reload settings) to apply changes."
