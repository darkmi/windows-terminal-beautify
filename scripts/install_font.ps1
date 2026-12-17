#requires -Version 5.1
<#
.SYNOPSIS
    Install a Nerd Font selected from the bundled font gallery (assets/fonts.json).

.DESCRIPTION
    Fonts come from the official Nerd Fonts download page
    (https://www.nerdfonts.com/font-downloads), whose files are published as
    GitHub release zips under ryanoasis/nerd-fonts. This script:
      1. Resolves the chosen font by patchedName, display name or slug (fuzzy).
      2. Downloads and extracts the official release zip.
      3. Installs the .ttf files into the per-user font directory and registers
         them in HKCU (no admin required).
      4. Reads the real font face names and, by default, applies the Mono face
         to Windows Terminal via configure_terminal.ps1.

    Idempotent: re-running just re-registers the font. Use -List to browse.

.PARAMETER Font
    Font selector: patchedName (e.g. JetBrainsMono), display name
    (e.g. "JetBrains Mono"), or slug (e.g. jetbrains-mono). Case-insensitive,
    partial match allowed.

.PARAMETER List
    List all available fonts from assets/fonts.json and exit.

.PARAMETER Search
    Filter the -List output by a keyword.

.PARAMETER NoConfigure
    Do not automatically apply the installed font to Windows Terminal.

.PARAMETER UseOhMyPosh
    Install via `oh-my-posh font install <slug>` instead of the release zip.
    Faster, but Oh My Posh uses its own slug set; falls back to the zip method
    if the slug is not recognized.

.EXAMPLE
    .\install_font.ps1 -List

.EXAMPLE
    .\install_font.ps1 -List -Search jet

.EXAMPLE
    .\install_font.ps1 -Font JetBrainsMono

.EXAMPLE
    .\install_font.ps1 -Font "Fira Code" -NoConfigure
#>
[CmdletBinding()]
param(
    [string]$Font,
    [switch]$List,
    [string]$Search,
    [switch]$NoConfigure,
    [switch]$UseOhMyPosh
)

$ErrorActionPreference = 'Stop'
function Write-Step { param([string]$Msg) Write-Host ("[*] " + $Msg) -ForegroundColor Cyan }
function Write-Ok    { param([string]$Msg) Write-Host ("[OK] " + $Msg) -ForegroundColor Green }
function Write-Warn2 { param([string]$Msg) Write-Host ("[!!] " + $Msg) -ForegroundColor Yellow }

# Locate fonts.json next to this script's parent (skill/assets/fonts.json).
$assetsFile = Join-Path (Split-Path $PSScriptRoot -Parent) 'assets\fonts.json'
if (-not (Test-Path $assetsFile)) { throw "Font catalog not found: $assetsFile" }
$catalog = Get-Content $assetsFile -Raw -Encoding UTF8 | ConvertFrom-Json

if ($List) {
    $rows = if ($Search) { $catalog | Where-Object { ($_.name + ' ' + $_.display + ' ' + $_.slug) -match [regex]::Escape($Search) } } else { $catalog }
    Write-Host ("{0,-20} {1,-28} {2}" -f 'NAME', 'DISPLAY', 'RECOMMENDED')
    foreach ($f in $rows) {
        $rec = if ($f.recommended) { '*' } else { '' }
        Write-Host ("{0,-20} {1,-28} {2}" -f $f.name, $f.display, $rec)
    }
    Write-Host ""
    Write-Host ("Total: {0}. Install with: .\install_font.ps1 -Font <NAME>" -f $rows.Count) -ForegroundColor DarkGray
    return
}

if (-not $Font) { throw "Specify -Font <name>, or use -List to browse. See the font gallery (assets/font-gallery.html)." }

# Resolve selection (exact first, then partial; search name/display/slug).
$key = $Font.ToLowerInvariant()
$match = $catalog | Where-Object { $_.name.ToLowerInvariant() -eq $key -or $_.display.ToLowerInvariant() -eq $key -or $_.slug.ToLowerInvariant() -eq $key } | Select-Object -First 1
if (-not $match) {
    $match = $catalog | Where-Object { $_.name.ToLowerInvariant() -like "*$key*" -or $_.display.ToLowerInvariant() -like "*$key*" -or $_.slug.ToLowerInvariant() -like "*$key*" } | Select-Object -First 1
}
if (-not $match) {
    Write-Warn2 "No font matched '$Font'. Closest matches:"
    $catalog | Where-Object { $_.name.ToLowerInvariant() -like "*$key*" -or $_.display.ToLowerInvariant() -like "*$key*" } | Select-Object -First 8 | ForEach-Object { Write-Host ("  " + $_.name + "  (" + $_.display + ")") }
    throw "Font not found. Run .\install_font.ps1 -List to see all fonts."
}

Write-Step ("Selected font: {0} ({1})" -f $match.name, $match.display)

# --- Option A: install via Oh My Posh CLI -------------------------------------
if ($UseOhMyPosh -and (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    Write-Step ("Installing via oh-my-posh font install {0} ..." -f $match.slug)
    oh-my-posh font install $match.slug
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "oh-my-posh reported success."
        if (-not $NoConfigure) {
            Write-Warn2 "Identify the exact face name in terminal settings; expected something like '$($match.face)'."
        }
        return
    }
    Write-Warn2 "oh-my-posh install failed for slug '$($match.slug)'; falling back to release zip."
}

# --- Option B: download official release zip ----------------------------------
Add-Type -AssemblyName System.IO.Compression.FileSystem | Out-Null
$tmpRoot = Join-Path $env:TEMP ("nerdfont-" + $match.name + "-" + [guid]::NewGuid().ToString('N').Substring(0,6))
$zipPath = $tmpRoot + '.zip'
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null

Write-Step ("Downloading official release zip from Nerd Fonts ...`n  " + $match.zip)
try {
    Invoke-WebRequest -Uri $match.zip -OutFile $zipPath -UseBasicParsing
} catch {
    throw "Download failed: $($_.Exception.Message)"
}
Write-Ok ("Downloaded ({0:N1} MB)." -f ((Get-Item $zipPath).Length / 1MB))

Write-Step "Extracting ..."
[System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $tmpRoot)
$ttfs = Get-ChildItem $tmpRoot -Recurse -Filter *.ttf
if (-not $ttfs) { throw "No .ttf files found in the release zip." }
Write-Ok ("Found {0} font files." -f $ttfs.Count)

# --- Install into per-user font directory -------------------------------------
$userFontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
if (-not (Test-Path $userFontDir)) { New-Item -ItemType Directory -Path $userFontDir -Force | Out-Null }

# Read real face name from each ttf using PrivateFontCollection.
Add-Type -AssemblyName System.Drawing | Out-Null
$faces = [System.Collections.Generic.List[string]]::new()
foreach ($ttf in $ttfs) {
    $dest = Join-Path $userFontDir $ttf.Name
    Copy-Item -Path $ttf.FullName -Destination $dest -Force
    try {
        $pfc = New-Object System.Drawing.Text.PrivateFontCollection
        $pfc.AddFontFile($dest)
        foreach ($fam in $pfc.Families) { if ($fam.Name -and -not $faces.Contains($fam.Name)) { $faces.Add($fam.Name) } }
        $pfc.Dispose()
    } catch { }

    # Register in HKCU so the font persists for the user.
    $regName = $ttf.Name + "_" + $match.name
    try {
        New-ItemProperty -Path 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts' -Name $regName -Value $dest -PropertyType String -Force | Out-Null
    } catch { }
}
Write-Ok ("Installed {0} font files to: {1}" -f $ttfs.Count, $userFontDir)

# Prefer the "Mono" face (fixed width) for terminals.
$monoFace = $faces | Where-Object { $_ -match 'Mono' } | Select-Object -First 1
$preferredFace = if ($monoFace) { $monoFace } elseif ($faces.Count -gt 0) { $faces[0] } else { $match.face }

# Cleanup temp.
Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Ok ("Font installed. Face name to use in terminal: " + $preferredFace)
Write-Host ("  All faces: " + ($faces -join ', ')) -ForegroundColor DarkGray

if (-not $NoConfigure) {
    $cfg = Join-Path $PSScriptRoot 'configure_terminal.ps1'
    if (Test-Path $cfg) {
        Write-Step "Applying font to Windows Terminal ..."
        & $cfg -Font $preferredFace
    } else {
        Write-Warn2 "configure_terminal.ps1 not found; set the font manually in Windows Terminal settings."
    }
}

Write-Warn2 "Open a NEW terminal window to see the font. If icons look wrong, also verify the theme uses Nerd Font glyphs."
Write-Host ("Font source: https://www.nerdfonts.com/font-downloads") -ForegroundColor DarkGray
