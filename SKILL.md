---
name: windows-terminal-beautify
description: Beautify and configure the Windows terminal with PowerShell 7, Windows Terminal, Oh My Posh and Nerd Fonts. Use when the user asks to beautify/decorate their Windows command line or terminal, browse or pick a font from a font gallery, install or switch Oh My Posh themes, install Nerd Fonts (including choosing one visually), show conda/virtualenv and Python version in the prompt, fix broken/missing prompt icons, or set up a colorful custom prompt (e.g. requests like "美化终端", "字体画廊", "选择/安装 Nerd Font", "配置 oh-my-posh", "终端图标乱码", "让终端显示 conda 环境"). Targets Windows only; all automation uses PowerShell.
agent_created: true
---

# Windows Terminal Beautify

## Overview

Provides an end-to-end, idempotent workflow to turn the default Windows console
into a modern, informative prompt: PowerShell 7 + Windows Terminal + Oh My Posh +
a Nerd Font. Bundled PowerShell scripts handle detection, installation, profile
and terminal configuration; bundled references and assets cover themes (including
the article's signature conda/Python-version prompt) and troubleshooting.

Only operate on Windows. All scripts are PowerShell (`*.ps1`) and must be run in
PowerShell 7 (`pwsh`) or Windows PowerShell 5.1. Prefer running scripts via a
PowerShell host; do not translate them to Bash.

## Workflow Decision Tree

- User wants a full setup from scratch → run the "Full Setup" workflow.
- User already has components and wants a different look → "Theme Operations".
- User reports icons as boxes/garbled text, or prompt not loading → "Troubleshooting".
- User asks "what does this article/tutorial say" → consult `references/setup_guide.md`
  and `references/theming.md`, then summarize.

## Full Setup

Execute in order. After each install step, re-check status with the detector.

1. Detect current state (read-only):
   ```powershell
   .\scripts\install.ps1 -CheckOnly
   ```
   Report which components are installed/missing before making changes.

2. Let the user choose a font via the **font gallery**, then install it. See
   "Font Gallery Workflow" below. For a quick default, skip the gallery:
   ```powershell
   .\scripts\install.ps1 -Font meslo
   ```
   - `install.ps1` installs PowerShell 7, Windows Terminal and Oh My Posh via
     winget. To install a Nerd Font with a visual preview and user selection,
     prefer `install_font.ps1` + the gallery rather than `-Font`.
   - `-Font` accepts a name from `oh-my-posh font list` (e.g. `meslo`).
   - `-SkipPowerShell` / `-SkipTerminal` / `-SkipOhMyPosh` / `-SkipFont` skip
     individual components. If winget is unavailable, follow the manual commands
     in `references/setup_guide.md`.
   - Inform the user that a newly installed `oh-my-posh` may require opening a new
     terminal before later steps.

### Font Gallery Workflow

Use this whenever the user wants to pick a font interactively, or says "show me
fonts", "which font looks good", "install a Nerd Font", or "字体画廊/选择字体".
Fonts come from the official Nerd Fonts download page
(https://www.nerdfonts.com/font-downloads) and are catalogued in `assets/fonts.json`.

1. Open the gallery: call `present_files` with
   `assets/font-gallery.html`. It shows all 72 fonts with live previews loaded
   from the official release via jsDelivr CDN, plus search, filters (recommended /
   monospace / previewable) and a download link per font. Each card click reveals
   a ready-to-run install command.
2. Ask the user which font they want. Accept the displayed name, the friendly
   name, or the slug. If unsure, recommend `MesloLG`, `JetBrainsMono`,
   `CaskaydiaCove`, `FiraCode` or `Hack` (flagged as recommended in the gallery).
3. Install the chosen font:
   ```powershell
   .\scripts\install_font.ps1 -Font <FontName>
   ```
   - Resolves the name against `assets/fonts.json` (exact or partial match).
   - Downloads the official release zip, installs the .ttf files into the
     per-user font directory (no admin needed), reads the real face name and
     applies it to Windows Terminal automatically.
   - `-NoConfigure` skips auto-applying to the terminal; `-List` lists fonts;
     `-List -Search jet` filters; `-UseOhMyPosh` installs via the OMP CLI instead.
4. Tell the user to open a brand-new terminal window.

3. Configure the PowerShell profile to load Oh My Posh (idempotent, safe to re-run):
   ```powershell
   .\scripts\setup_profile.ps1 -Theme amro
   ```
   - `-Theme` takes a built-in theme name (default `amro`, the article's favorite;
     `jandedobbeleer` and `paradox` are also common).
   - `-ConfigPath <file.omp.json>` points at a custom theme (takes precedence).
   - `-ListThemes` lists built-ins; `-ShowProfile` prints the current profile.
   - To use the bundled conda/Python theme:
     ```powershell
     .\scripts\setup_profile.ps1 -ConfigPath ".\assets\amro-python.omp.json"
     ```

4. Apply the font and (optionally) the default shell in Windows Terminal:
   ```powershell
   .\scripts\configure_terminal.ps1 -Font "MesloLGM Nerd Font" -SetPowerShell7Default
   ```
   - Match the `-Font` face name to the installed Nerd Font:
     `meslo` → `MesloLGM Nerd Font`; `jetbrainsmono` → `JetBrainsMono Nerd Font`;
     `firacode` → `FiraCode Nerd Font`; `cascadiacode` → `CaskaydiaCove Nerd Font`.
   - The script backs up settings.json first and strips JSONC comments when it
     rewrites the file (backup retained). `-ShowPath` prints the settings path.
   - Alternatively, merge `assets/terminal-settings.snippet.json` into settings.json
     by hand for a curated font size and Catppuccin Mocha color scheme.

5. Tell the user to open a brand-new terminal window (or run `& $PROFILE`).

## Theme Operations

- List built-in themes: `setup_profile.ps1 -ListThemes`, or browse
  https://ohmyposh.dev/docs/themes.
- Switch theme: `setup_profile.ps1 -Theme <name>` (overwrites only the managed
  init line; existing profile code is preserved).
- Start a custom theme from a built-in one:
  ```powershell
  .\scripts\derive_from_amro.ps1 -BaseTheme amro -Name my-prompt
  ```
  copies the built-in theme to `%USERPROFILE%\.config\oh-my-posh\` and points the
  profile at it; then edit the printed file path.
- Show conda env + Python version, connection lines and a failure-aware status
  arrow: use `assets/amro-python.omp.json` as the config and apply with
  `setup_profile.ps1 -ConfigPath ...`.
- When editing theme JSON, read `references/theming.md` first for the python
  segment properties, icon escapes and the corrections to the source article
  (`dispplay_default` → `display_default`, `display_version` → `fetch_version`,
  `display_virtual_env` → `fetch_virtual_env`).

## Troubleshooting

Read `references/setup_guide.md` → "故障排查" table. Common fixes:

- Box/garbled icons: install a Nerd Font and select it in the terminal settings
  (a font installed on the system is not enough — the terminal must use it).
- Prompt script errors: set execution policy
  `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned`.
- `oh-my-posh` not recognized after install: open a new terminal to refresh PATH.
- Changes not visible: open a new window or run `& $PROFILE`; verify the correct
  PowerShell 7 `$PROFILE` was edited.
- conda env name missing: check `display_mode: "always"` and the corrected
  python-segment property names in `references/theming.md`.

## Resources

### scripts/
- `install.ps1` — detect/install components (`-CheckOnly`, `-Font`, `-Skip*`).
- `setup_profile.ps1` — idempotently write the Oh My Posh init line into `$PROFILE`
  (`-Theme`, `-ConfigPath`, `-ListThemes`, `-ShowProfile`).
- `configure_terminal.ps1` — set Windows Terminal font/default profile, with backup.
- `install_font.ps1` — install a chosen font from the official Nerd Fonts release
  (`-Font`, `-List`, `-Search`, `-NoConfigure`, `-UseOhMyPosh`); auto-applies face.
- `derive_from_amro.ps1` — copy a built-in theme into a writable custom theme.

### references/
- `setup_guide.md` — full step-by-step setup, commands, manual fallbacks, and a
  troubleshooting table (adapted from the source article with corrections).
- `theming.md` — theme structure, python/conda segment, status arrow, icon escapes,
  color schemes.

### assets/
- `font-gallery.html` — interactive, self-contained font gallery with live
  previews, search/filters and per-font install commands. Present it to the user
  for font selection; open via `present_files`.
- `fonts.json` — structured catalog of all 72 Nerd Fonts (name, display, slug,
  face, description, preview CDN URL, official release zip URL, recommended flag).
- `amro-python.omp.json` — ready-to-use custom prompt with user, path, git,
  conda/Python version, connection lines and exit-code-colored status arrow.
- `terminal-settings.snippet.json` — Windows Terminal font/color-scheme snippet.

## Source

Based on the Zhihu article "美化你的命令行：使用 PowerShell 7 和 Oh My Posh 的终极指南"
(https://zhuanlan.zhihu.com/p/690118041). Commands and theme properties have been
verified against current Oh My Posh documentation and corrected where outdated.
