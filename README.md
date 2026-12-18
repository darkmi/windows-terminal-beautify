# Windows Terminal Beautify

[中文](./README.zh-CN.md) | English

**This is a Skill for AI agents (WorkBuddy), not a toolkit you drive command by
command.** The agent reads `SKILL.md` (trigger description + workflow decision
tree), then calls the bundled PowerShell scripts, opens the galleries and
verifies the result in response to your natural-language requests.

Under the hood it is an end-to-end, idempotent workflow that turns the default
Windows console into a modern, informative prompt: **PowerShell 7 + Windows
Terminal + Oh My Posh + a Nerd Font**. It ships PowerShell scripts for detection,
installation and configuration, an interactive font gallery, ready-to-use themes
(including a conda/Python-version prompt), and a verification script.

> Windows only. All automation is PowerShell (`*.ps1`); run it in PowerShell 7
> (`pwsh`). Nothing here is translated to Bash.

---

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Using with an Agent](#using-with-an-agent)
- [Quick Start](#quick-start)
- [Font Gallery](#font-gallery)
- [Themes](#themes)
- [Background Gallery](#background-gallery)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)
- [Project Structure](#project-structure)

---

## Features

- Detect what is already installed, then install only what is missing.
- Pick a Nerd Font visually from a gallery of **72 fonts** with live previews.
- Install fonts per-user (no administrator rights) via Oh My Posh or the
  official Nerd Fonts release zip.
- Configure the Oh My Posh init line idempotently, with built-in or custom
  themes.
- Apply the font and default shell in Windows Terminal **without losing** your
  color scheme, background image or JSONC comments.
- Pick a terminal background image visually from a gallery of your local images
  (any directory you specify), browse the key-free Picsum network wallpaper
  library, or clear it back to a plain background.
- A conda/Python-aware theme showing the virtual environment and Python version,
  connection lines and an exit-code-colored status arrow.
- A read-only smoke test that verifies the theme **actually loads**.

## Requirements

| Item | Notes |
|------|-------|
| Windows 10/11 | Target platform |
| PowerShell 7 (`pwsh`) | Preferred for all scripts; 5.1 also works |
| winget | Used to install PowerShell 7, Windows Terminal and Oh My Posh; manual fallbacks are documented |
| Execution policy | `RemoteSigned` for CurrentUser is sufficient |

## Installation

Clone the skill into your WorkBuddy skills directory:

```powershell
git clone git@github.com:darkmi/windows-terminal-beautify.git `
  "$env:USERPROFILE\.workbuddy\skills\windows-terminal-beautify"
```

Or place the repository contents under any directory and run the scripts from
there. No build step is required.

## Using with an Agent

Once installed, just describe what you want in the WorkBuddy conversation. The
agent loads `SKILL.md`, picks a workflow from its decision tree, runs the
`scripts/*.ps1` scripts, and reports what changed.

Example requests:

- "美化终端 / Beautify my terminal" → full setup workflow
- "字体画廊 / show me the font gallery" → opens `assets/font-gallery.html`
- "切换主题 / 配置 oh-my-posh" → theme operations
- "背景画廊 / 切换壁纸目录" → opens `assets/background-gallery.html`
- "终端图标乱码 / fix broken prompt icons" → troubleshooting workflow

The **copy-command** buttons in the galleries produce agent prompts (for example
`@skill:windows-terminal-beautify ...`), not shell commands. Paste them into the
conversation and the agent executes and verifies the step. The scripts can also
be run manually — see [Quick Start](#quick-start).

## Quick Start

To run the scripts manually, execute these in order from the skill directory.
Re-check after each install step.

**1. Detect current state (read-only):**

```powershell
.\scripts\install.ps1 -CheckOnly
```

**2. Choose and install a font.** Prefer the
[font gallery](#font-gallery). For a quick default:

```powershell
.\scripts\install.ps1 -Font meslo
```

`-Font` accepts a name from `oh-my-posh font list`. Use `-SkipPowerShell`,
`-SkipTerminal`, `-SkipOhMyPosh`, `-SkipFont` to skip components. A newly
installed `oh-my-posh` may need a new terminal before later steps.

**3. Configure the PowerShell profile:**

```powershell
.\scripts\setup_profile.ps1 -Theme amro
```

`-Theme` takes a built-in theme name; `-ConfigPath <file.omp.json>` points at a
custom theme; `-ListThemes` lists built-ins; `-ShowProfile` prints the profile.
Built-in themes use a bare name (`--config amro`), so no `POSH_THEMES_PATH`
environment variable is required.

**4. Apply the font and default shell in Windows Terminal:**

```powershell
.\scripts\configure_terminal.ps1 -Font "MesloLGM Nerd Font" -SetPowerShell7Default
```

Match the face name to your font:

| Font slug | Face name |
|-----------|-----------|
| `meslo` | `MesloLGM Nerd Font` |
| `jetbrainsmono` | `JetBrainsMono Nerd Font` |
| `firacode` | `FiraCode Nerd Font` |
| `cascadiacode` | `CaskaydiaCove Nerd Font` |

The script backs up `settings.json`, applies targeted edits so comments and
custom settings survive, sets the font at both `profiles.defaults` and the
default profile itself, and only changes the default shell when it is not
already PowerShell 7 (it never creates a new profile). `-ShowPath` prints the
settings path.

**5. Verify:**

```powershell
.\scripts\verify_setup.ps1
```

**6. Open a brand-new terminal window** (a new tab is not enough) or run
`& $PROFILE`.

## Font Gallery

Open `assets/font-gallery.html` in WorkBuddy (or a browser) to see all 72 fonts
with live previews loaded from the official release via jsDelivr, plus search
and filters (recommended / monospace / previewable). Each card exposes a
ready-to-run install command.

Install the chosen font:

```powershell
.\scripts\install_font.ps1 -Font MesloLG
```

Resolution is exact or partial against `assets/fonts.json`. The script prefers
`oh-my-posh font install`, falls back to the official release zip, installs
`.ttf` files into the per-user font directory, reads the real face name and
applies it to Windows Terminal automatically. Useful flags: `-List`,
`-List -Search jet`, `-NoConfigure`, `-UseOhMyPosh`.

## Themes

- **Pick with a preview:** open `assets/theme-gallery.html` (via WorkBuddy's
  file preview). It lists all 125 built-in themes with search and filters and
  embeds the official pre-rendered preview for every theme — previews work
  **offline**, with no network needed. Each card also links to the larger live
  preview on the docs (`https://ohmyposh.dev/docs/themes#<name>`) and generates
  the exact switch command when selected. You can also open
  [the official themes page](https://ohmyposh.dev/docs/themes) directly; its
  "Open in Studio" editor renders configs live via WebAssembly.
- List built-ins in a terminal: `.\scripts\setup_profile.ps1 -ListThemes`. On
  winget/MSIX installs the themes are compiled into the binary (no themes
  folder on disk), so the command points you to the gallery/official page.
- Switch: `.\scripts\setup_profile.ps1 -Theme <name>`. Only the managed init
  line is overwritten; other profile code is preserved.
- Start a custom theme from a built-in one:

  ```powershell
  .\scripts\derive_from_amro.ps1 -BaseTheme amro -Name my-prompt
  ```

- Show conda env + Python version with connection lines and a failure-aware
  status arrow:

  ```powershell
  .\scripts\setup_profile.ps1 -ConfigPath ".\assets\amro-python.omp.json"
  ```

When editing theme JSON, consult `references/theming.md` for the python segment
properties and icon escapes (the source article contains outdated keys such as
`dispplay_default` and `display_version`, corrected here).

## Background Gallery

Pick a Windows Terminal background image from two sources in
`assets/background-gallery.html` (open via WorkBuddy's file preview):

- **本地壁纸 (Local)** — embeds scaled-down previews of every image in the
  configured directory so they display **offline**; search by file name, 当前
  marks the image used in `settings.json`. Enter an absolute directory path in
  the directory bar and "复制切换目录指令 ✓" copies a prompt; the agent then runs
  `node .\scripts\build_background_gallery.js "<目录>"` (needs `sharp`) to scan
  the directory and regenerate the embedded thumbnails.
- **网络壁纸 · Picsum (Network)** — pages through the public, key-free
  `https://picsum.photos/v2/list` API with CORS enabled; thumbnails and authors
  are shown, and "加载更多" loads the next page. Network failures never affect
  the local tab.

Click any image for a large preview. The modal's copy button produces one of:

| Action | Copied prompt | Command the agent runs |
|--------|---------------|------------------------|
| Set local image | `... 请把终端背景设置为 <文件名> 并验证生效` | `set_background.ps1 -Image "<文件名>"` |
| Switch directory | `... 请把背景画廊的本地壁纸目录切换到 <目录> 并重生成画廊` | `build_background_gallery.js "<目录>"` |
| Download network image | `... 请下载网络壁纸 <URL> 并设置为终端背景，然后验证生效` | `set_background.ps1 -DownloadUrl "<URL>"` |
| Clear | `... 请清除终端背景图片并验证生效` | `set_background.ps1 -Clear` |

Paste the prompt into the WorkBuddy chat and the agent applies it. Network
wallpapers are downloaded into the local wallpaper directory as
`picsum-<id>.jpg` before being set, so the terminal stays offline-capable.

Manual equivalents:
```powershell
.\scripts\set_background.ps1 -Image "2255.jpg" -Opacity 0.08
.\scripts\set_background.ps1 -DownloadUrl "https://picsum.photos/id/1015/1920/1080"
.\scripts\set_background.ps1 -Clear
```
`-Image` accepts a bare file name (the directory is inferred from the existing
`backgroundImage` in `settings.json`) or a full path; `-ImageDir` overrides the
inferred directory, `-DownloadDir` overrides the download destination, and
`-Opacity <0..1>` sets `backgroundImageOpacity`. The script backs up
`settings.json`, replaces every `backgroundImage` value with targeted text edits
(so comments and all other settings survive), validates the result, restores the
backup on failure, and prints a read-back. `-Clear` removes the lines entirely.
Open a new Windows Terminal window (or reload settings) to see the change.

## Verification

`verify_setup.ps1` is a read-only end-to-end smoke test. It checks that:

1. `oh-my-posh` is reachable;
2. the theme config actually resolves (the profile is dot-sourced in a fresh
   `pwsh` and `POSH_CONFIG` is read back);
3. the init line does not depend on `$env:POSH_THEMES_PATH`;
4. the default profile is PowerShell 7, not Windows PowerShell 5.1;
5. both `profiles.defaults` and the default profile use a Nerd Font.

Exit code `0` means all checks passed; fix any `[FAIL]` before declaring done.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Icons are boxes / garbled | Install a Nerd Font **and** select it in Windows Terminal settings (installing it on the system is not enough). |
| Theme "not applied", no error | Run `verify_setup.ps1`. Two silent failure modes: an init line using `$env:POSH_THEMES_PATH/...` when the variable is unset (`POSH_CONFIG=''`), or a default profile with its own `font.face` overriding `profiles.defaults`. Both are fixed in the scripts; re-check on user-modified setups. |
| Prompt script errors | `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` |
| `oh-my-posh` not recognized after install | Open a new terminal to refresh PATH. |
| Changes not visible | Open a new window or run `& $PROFILE`; verify the correct PowerShell 7 `$PROFILE` was edited. |
| conda env name missing | Check `display_mode: "always"` and the corrected python-segment property names in `references/theming.md`. |

See `references/setup_guide.md` for the full troubleshooting table.

## Project Structure

```
windows-terminal-beautify/
├── SKILL.md                          # Skill definition and workflow (for agents)
├── README.md                         # This file (English)
├── README.zh-CN.md                   # Chinese version
├── scripts/
│   ├── install.ps1                   # Detect/install components (-CheckOnly, -Font, -Skip*)
│   ├── install_font.ps1              # Install a Nerd Font (OMP first, zip fallback)
│   ├── setup_profile.ps1             # Write the Oh My Posh init line into $PROFILE
│   ├── configure_terminal.ps1        # Set terminal font/default profile, preserving comments
│   ├── verify_setup.ps1              # Read-only end-to-end smoke test
│   ├── set_background.ps1            # Set/clear background, download network wallpapers
│   ├── build_background_gallery.js   # Scan a wallpaper dir, regenerate embedded previews
│   └── derive_from_amro.ps1          # Copy a built-in theme into a writable custom theme
├── references/
│   ├── setup_guide.md                # Step-by-step setup, manual fallbacks, troubleshooting
│   └── theming.md                    # Theme structure, python/conda segment, icon escapes
└── assets/
    ├── font-gallery.html             # Interactive gallery, 72 fonts, live previews
    ├── theme-gallery.html            # Catalog of 125 themes, embedded offline previews, switch command
    ├── background-gallery.html       # Local + Picsum network wallpapers, offline previews
    ├── fonts.json                    # Catalog of all 72 Nerd Fonts
    ├── amro-python.omp.json          # conda/Python-aware custom prompt
    └── terminal-settings.snippet.json # Font/color-scheme snippet for Windows Terminal
```
