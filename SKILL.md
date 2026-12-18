---
name: windows-terminal-beautify
description: Beautify and configure the Windows terminal with PowerShell 7, Windows Terminal, Oh My Posh and Nerd Fonts. Use when the user asks to beautify/decorate their Windows command line or terminal, browse or pick a font from a font gallery, install or switch Oh My Posh themes, set or remove a terminal background image from a background gallery, pick the wallpaper directory to display, or browse the Picsum network wallpaper library, install Nerd Fonts (including choosing one visually), show conda/virtualenv and Python version in the prompt, fix broken/missing prompt icons, or set up a colorful custom prompt (e.g. requests like "美化终端", "字体画廊", "背景画廊", "设置终端背景", "切换壁纸目录", "网络壁纸", "选择/安装 Nerd Font", "配置 oh-my-posh", "终端图标乱码", "让终端显示 conda 环境"). Targets Windows only; all automation uses PowerShell.
agent_created: true
---

# Windows Terminal Beautify

## Overview

Provides an end-to-end, idempotent workflow to turn the default Windows console
into a modern, informative prompt: PowerShell 7 + Windows Terminal + Oh My Posh +
a Nerd Font. Bundled PowerShell scripts handle detection, installation, profile
and terminal configuration; bundled references and assets cover themes (including
the article's signature conda/Python-version prompt) and troubleshooting.

Only operate on Windows. Automation scripts are PowerShell (`*.ps1`) and must be
run in PowerShell 7 (`pwsh`) or Windows PowerShell 5.1; the gallery data builder
(`build_background_gallery.js`) is Node and needs `sharp`. Prefer running scripts
via a PowerShell host; do not translate them to Bash.

## Workflow Decision Tree

- User wants a full setup from scratch → run the "Full Setup" workflow.
- User already has components and wants a different look → "Theme Operations".
- User wants to set/remove the terminal background image, pick a wallpaper
  directory, or says "背景画廊 / 设置终端背景 / 切换背景 / 切换壁纸目录 /
  网络壁纸" → "Background Gallery Workflow".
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
   monospace / previewable) and a per-font 复制下载指令 ✓ action. The copy action
   produces a natural-language instruction
   (`@skill:windows-terminal-beautify 请把终端字体切换为 <name> 并验证生效`) for
   the user to paste into the WorkBuddy chat, with a toast confirmation — the
   agent then runs the install automatically. There is no large-preview modal
   or bottom action bar.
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
   - The script backs up settings.json first and applies targeted text edits,
     so comments and custom settings are preserved. It sets the font both in
     `profiles.defaults` and on the default profile itself (a profile-level font
     would otherwise override the default). `-ShowPath` prints the settings path.
   - `-SetPowerShell7Default` only changes the default when it is not already a
     PowerShell 7 profile; it never creates a new profile.
   - Alternatively, merge `assets/terminal-settings.snippet.json` into settings.json
     by hand for a curated font size and Catppuccin Mocha color scheme.

5. Verify before declaring done (read-only smoke test):
   ```powershell
   .\scripts\verify_setup.ps1
   ```
   It checks that oh-my-posh is reachable, the theme config actually resolves
   (dot-sources the profile in a fresh `pwsh` and reads `POSH_CONFIG`), the init
   line does not depend on `$env:POSH_THEMES_PATH`, the default profile is
   PowerShell 7 (not 5.1), and both `profiles.defaults` and the default profile
   itself use a Nerd Font. Exit 0 = all checks passed. Fix any `[FAIL]` before
   telling the user it is done.

6. Tell the user to open a brand-new terminal window (or run `& $PROFILE`).

## Theme Operations

### Theme selection with preview (preferred)

When the user wants to choose/switch a theme, show previews before applying:

1. Open `assets/theme-gallery.html` via `present_files`. It lists all 125 built-in
   themes with search and filters (recommended / no-Nerd-Font), and embeds the
   official pre-rendered preview SVG for every theme — previews display offline,
   no network needed. Each card also links to the larger live preview on the
   official docs (`https://ohmyposh.dev/docs/themes#<name>`) and its GitHub
   config file. Selecting a card generates the exact
   `setup_profile.ps1 -Theme <name>` command.
2. Alternatively, open the official preview page directly with `present_files`
   using the URL `https://ohmyposh.dev/docs/themes`; each theme also has an
   "Open in Studio" editor for live config editing.
3. After the user picks a name, apply with `setup_profile.ps1 -Theme <name>` and
   tell them to open a new terminal window.

Note: the official themes page pre-renders each preview as a static SVG at build
time (it does not use WASM); only the Studio editor renders live via a ~20 MB
WASM build. The local gallery embeds those pre-rendered SVGs with their font
stack extended to `MesloLGM Nerd Font` so Nerd Font glyphs render correctly
offline. File size is ~625 KB.

- List built-in themes in a terminal: `setup_profile.ps1 -ListThemes`. On
  MSIX/winget installs themes are compiled into the binary and no themes folder
  exists on disk, so this prints guidance to the gallery/official page instead.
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

## Background Gallery Workflow

Use when the user wants to choose/set a terminal background image, pick the
wallpaper directory, or says "背景画廊 / 设置终端背景 / 切换背景 / 清除背景 /
切换壁纸目录 / 网络壁纸". `assets/background-gallery.html` has two sources:
local wallpapers from a user-specified directory, and the Picsum Photos network
library.

1. Open the gallery via `present_files` with `assets/background-gallery.html`.
   - **本地壁纸** tab: embeds scaled-down previews of every image in the
     configured directory so they display offline; search by file name. One
     image is flagged 当前 (the one currently in settings.json). The directory
     bar accepts an absolute path and copies a switch-directory prompt.
   - **网络壁纸 · Picsum** tab: pages through `https://picsum.photos/v2/list`
     (no API key, CORS-enabled), showing thumbnails and authors; "加载更多"
     loads the next page. Network failures do not affect the local tab.
   - Clicking an image opens a large preview modal with a copy button;
     "复制清除指令 ✓" reverts to a plain background.
2. Copied prompts and the matching commands:
   - Local image — `@skill:windows-terminal-beautify 请把终端背景设置为 <文件名> 并验证生效`
     ```powershell
     .\scripts\set_background.ps1 -Image "<文件名>"
     ```
   - Switch local directory — `@skill:windows-terminal-beautify 请把背景画廊的本地壁纸目录切换到 <目录> 并重生成画廊`
     ```
     node .\scripts\build_background_gallery.js "<目录>"
     ```
     Scans the directory with `sharp`, regenerates the embedded thumbnails and
     refreshes `DIR`, `CURRENT` and `IMAGES` in the HTML. `sharp` resolves from
     NODE_PATH or `~\node_modules\sharp`. Re-present the gallery afterwards.
   - Network image — `@skill:windows-terminal-beautify 请下载网络壁纸 <URL> 并设置为终端背景，然后验证生效`
     ```powershell
     .\scripts\set_background.ps1 -DownloadUrl "<URL>"
     ```
     Downloads into the wallpaper directory as `picsum-<id>.jpg` (or
     `wallpaper-<timestamp>.jpg`), then applies it like a local image.
     `-DownloadDir` overrides the directory.
   - Clear — `@skill:windows-terminal-beautify 请清除终端背景图片并验证生效`
     ```powershell
     .\scripts\set_background.ps1 -Clear
     ```
   - `-Image` accepts a bare file name (directory inferred from the existing
     `backgroundImage` in settings.json) or a full path; `-ImageDir` overrides
     the inferred directory. `-Opacity <0..1>` optionally sets
     `backgroundImageOpacity`.
3. The script backs up settings.json, then replaces every `backgroundImage`
   value (in `profiles.defaults` and in individual profiles) with targeted text
   edits, so JSONC comments and all other settings are preserved. `-Clear`
   removes those lines entirely. It validates the edited JSON, restores the
   backup on failure, and prints a read-back of every resulting value. Verify
   with that read-back (and `verify_setup.ps1` if needed), then tell the user to
   open a new Windows Terminal window (or reload settings).
4. The gallery is a static page and cannot execute PowerShell; the clipboard
   prompt is the bridge to the agent, matching the theme gallery workflow.
   Browser sandboxing prevents a static page from obtaining an absolute local
   directory path, so directory changes are regenerated on the agent side.

## Troubleshooting

Read `references/setup_guide.md` → "故障排查" table. Common fixes:

- Box/garbled icons: install a Nerd Font and select it in the terminal settings
  (a font installed on the system is not enough — the terminal must use it).
- Theme appears "not applied" but no error: run `verify_setup.ps1`. Two silent
  failure modes, both fixed in the scripts but worth checking on user-modified
  setups: (1) an init line using `$env:POSH_THEMES_PATH/...` when that variable
  is unset -> `POSH_CONFIG=''` and fallback to the default prompt; (2) the
  default profile has its own `font.face` (e.g. Courier New) that overrides
  `profiles.defaults` -> Nerd Font glyphs never render.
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
- `configure_terminal.ps1` — set Windows Terminal font (both `profiles.defaults`
  and the default profile itself) and ensure a PowerShell 7 default; edits are
  targeted text replacements so JSONC comments are preserved, with backup.
- `install_font.ps1` — install a chosen font via `oh-my-posh font install` first,
  falling back to the official release zip (`-Font`, `-List`, `-Search`,
  `-NoConfigure`, `-UseOhMyPosh`); a name map fixes community-name -> OMP-name
  differences (e.g. MesloLG -> Meslo); auto-applies face.
- `verify_setup.ps1` — read-only end-to-end smoke test; exits 0 when all checks pass.
- `set_background.ps1` — set or clear the Windows Terminal background image
  (`-Image`, `-ImageDir`, `-DownloadUrl`, `-DownloadDir`, `-Clear`, `-Opacity`,
  `-ShowPath`); downloads network wallpapers to the local directory first, and
  targeted text replacements keep JSONC comments, with backup, validation and
  read-back.
- `build_background_gallery.js` — Node gallery builder; scans a wallpaper
  directory with `sharp` and regenerates embedded thumbnails plus `DIR`,
  `CURRENT`, `IMAGES` in `background-gallery.html`.
- `derive_from_amro.ps1` — copy a built-in theme into a writable custom theme.

### references/
- `setup_guide.md` — full step-by-step setup, commands, manual fallbacks, and a
  troubleshooting table (adapted from the source article with corrections).
- `theming.md` — theme structure, python/conda segment, status arrow, icon escapes,
  color schemes.

### assets/
- `font-gallery.html` — interactive, self-contained font gallery with live
  previews, search/filters and per-font 复制下载指令 ✓ actions (no large-preview
  modal). The copied payload is a natural-language `@skill:...` instruction for
  pasting into the WorkBuddy chat (toast feedback), matching theme-gallery
  behavior. Present it to the user for font selection; open via `present_files`.
- `theme-gallery.html` — self-contained catalog of all 125 built-in Oh My Posh
  themes with search/filters (recommended / no-Nerd-Font) and the official
  pre-rendered preview SVG embedded for every theme (offline-capable, ~625 KB).
  Each card also links to the official live preview anchor and the theme's
  GitHub config, and generates the `setup_profile.ps1 -Theme <name>` command on
  selection. Present it when the user is choosing a theme; open via `present_files`.
- `background-gallery.html` — gallery with two tabs: local wallpapers with
  embedded scaled previews (offline, ~890 KB), file-name search, a 当前 marker
  and a directory-switch prompt; plus a Picsum network library loaded from the
  public `v2/list` API with paging. Both open a large-preview modal with a
  prompt-copy button (local set / network download-and-set), and there is a
  clear-background button. Present it via `present_files` when the user is
  choosing a terminal background.
- `fonts.json` — structured catalog of all 72 Nerd Fonts (name, display, slug,
  face, description, preview CDN URL, official release zip URL, recommended flag).
- `amro-python.omp.json` — ready-to-use custom prompt with user, path, git,
  conda/Python version, connection lines and exit-code-colored status arrow.
- `terminal-settings.snippet.json` — Windows Terminal font/color-scheme snippet.

## Source

Based on the Zhihu article "美化你的命令行：使用 PowerShell 7 和 Oh My Posh 的终极指南"
(https://zhuanlan.zhihu.com/p/690118041). Commands and theme properties have been
verified against current Oh My Posh documentation and corrected where outdated.
