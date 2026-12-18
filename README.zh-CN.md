# Windows 终端美化

中文 | [English](./README.md)

**这是一个供 AI 智能体（WorkBuddy）使用的 Skill，不是需要你逐条敲命令的工具包。** 智能体读取 `SKILL.md`（触发描述 + 工作流决策树），根据你的自然语言指令调用内置 PowerShell 脚本、打开画廊并验证结果。

底层是一套端到端、可重复执行的方案，把 Windows 默认控制台变成现代且信息丰富的提示符：**PowerShell 7 + Windows Terminal + Oh My Posh + Nerd Font**。项目提供用于检测、安装和配置的 PowerShell 脚本、交互式字体画廊、开箱即用的主题（含 conda/Python 版本提示符），以及一个验证脚本。

> 仅适用于 Windows。所有自动化逻辑均为 PowerShell（`*.ps1`），请在 PowerShell 7（`pwsh`）中运行；不会转换为 Bash。

---

## 目录

- [功能特性](#功能特性)
- [环境要求](#环境要求)
- [安装](#安装)
- [在智能体中使用](#在智能体中使用)
- [快速开始](#快速开始)
- [字体画廊](#字体画廊)
- [主题](#主题)
- [背景画廊](#背景画廊)
- [验证](#验证)
- [故障排查](#故障排查)
- [项目结构](#项目结构)

---

## 功能特性

- 先检测已有组件，只安装缺失项。
- 从 **72 款字体**的画廊中可视化挑选 Nerd Font，带实时预览。
- 通过 Oh My Posh 或 Nerd Fonts 官方 release zip 在当前用户目录下安装字体（无需管理员权限）。
- 幂等地配置 Oh My Posh 初始化行，支持内置或自定义主题。
- 在 Windows Terminal 中设置字体和默认 shell，**不丢失**配色、背景图和 JSONC 注释。
- 从背景画廊可视化挑选终端背景图：本机壁纸可指定任意目录、可浏览免密钥的 Picsum 网络壁纸库，或一键恢复纯色背景。
- 提供 conda/Python 感知主题：显示虚拟环境与 Python 版本、连接线、按退出码着色的状态箭头。
- 提供只读冒烟测试，确认主题**真正加载成功**。

## 环境要求

| 项目 | 说明 |
|------|------|
| Windows 10/11 | 目标平台 |
| PowerShell 7（`pwsh`） | 所有脚本首选；5.1 也可运行 |
| winget | 用于安装 PowerShell 7、Windows Terminal、Oh My Posh；文档提供手动回退方案 |
| 执行策略 | CurrentUser 设为 `RemoteSigned` 即可 |

## 安装

将该 skill 克隆到 WorkBuddy 的 skills 目录：

```powershell
git clone git@github.com:darkmi/windows-terminal-beautify.git `
  "$env:USERPROFILE\.workbuddy\skills\windows-terminal-beautify"
```

也可把仓库内容放到任意目录并从该目录运行脚本。无需构建步骤。

## 在智能体中使用

安装完成后，直接在 WorkBuddy 对话里用自然语言描述需求即可。智能体会加载 `SKILL.md`，按决策树选择工作流，调用 `scripts/*.ps1` 并回报改动结果。

指令示例：

- 「美化终端」→ 完整初始化流程
- 「字体画廊」→ 打开 `assets/font-gallery.html`
- 「切换主题 / 配置 oh-my-posh」→ 主题操作
- 「背景画廊 / 切换壁纸目录」→ 打开 `assets/background-gallery.html`
- 「终端图标乱码」→ 故障排查流程

画廊中「复制指令」按钮生成的是给智能体的提示词（形如 `@skill:windows-terminal-beautify ...`），不是 shell 命令；粘贴到对话中，智能体会自动执行并验证。脚本也可手动运行，见[快速开始](#快速开始)。

## 快速开始

如需手动执行，在 skill 目录按顺序运行，每个安装步骤后重新检测一次。

**1. 检测当前状态（只读）：**

```powershell
.\scripts\install.ps1 -CheckOnly
```

**2. 选择并安装字体。** 推荐走[字体画廊](#字体画廊)。快速使用默认值：

```powershell
.\scripts\install.ps1 -Font meslo
```

`-Font` 接受 `oh-my-posh font list` 中的名称。用 `-SkipPowerShell`、`-SkipTerminal`、`-SkipOhMyPosh`、`-SkipFont` 跳过指定组件。新安装的 `oh-my-posh` 可能需要先打开一个新终端，再执行后续步骤。

**3. 配置 PowerShell profile：**

```powershell
.\scripts\setup_profile.ps1 -Theme amro
```

`-Theme` 为内置主题名；`-ConfigPath <file.omp.json>` 指定自定义主题；`-ListThemes` 列出内置主题；`-ShowProfile` 打印当前 profile。内置主题使用裸主题名（`--config amro`），因此不需要 `POSH_THEMES_PATH` 环境变量。

**4. 在 Windows Terminal 中应用字体和默认 shell：**

```powershell
.\scripts\configure_terminal.ps1 -Font "MesloLGM Nerd Font" -SetPowerShell7Default
```

字体 slug 与 face 名对应关系：

| 字体 slug | face 名 |
|-----------|---------|
| `meslo` | `MesloLGM Nerd Font` |
| `jetbrainsmono` | `JetBrainsMono Nerd Font` |
| `firacode` | `FiraCode Nerd Font` |
| `cascadiacode` | `CaskaydiaCove Nerd Font` |

脚本会先备份 `settings.json`，采用精准文本替换以保留注释和自定义设置，同时在 `profiles.defaults` 和默认 profile 自身两处设置字体，并且仅在默认 shell 不是 PowerShell 7 时才更改它（绝不新建 profile）。`-ShowPath` 可打印配置文件路径。

**5. 验证：**

```powershell
.\scripts\verify_setup.ps1
```

**6. 打开一个全新的终端窗口**（仅开新标签页不够），或执行 `& $PROFILE`。

## 字体画廊

在 WorkBuddy（或浏览器）中打开 `assets/font-gallery.html`，可查看全部 72 款字体，预览通过 jsDelivr CDN 从官方 release 加载，并带搜索与筛选（推荐 / 等宽 / 可预览）。每张卡片都给出可直接运行的安装命令。

安装所选字体：

```powershell
.\scripts\install_font.ps1 -Font MesloLG
```

名称按 `assets/fonts.json` 精确或模糊匹配。脚本优先执行 `oh-my-posh font install`，失败时回退到官方 release zip，把 `.ttf` 安装到当前用户字体目录，读取真实 face 名并自动应用到 Windows Terminal。常用参数：`-List`、`-List -Search jet`、`-NoConfigure`、`-UseOhMyPosh`。

## 主题

- **带预览挑选主题：** 打开 `assets/theme-gallery.html`（用 WorkBuddy 文件预览）。它列出全部 125 个内置主题，带搜索和筛选，并**内嵌官网预渲染的预览图**——离线即可查看，无需联网。每张卡片还直达官网大图预览（`https://ohmyposh.dev/docs/themes#<name>`），点选后自动生成切换命令。也可打开[官网主题页](https://ohmyposh.dev/docs/themes)，其 "Open in Studio" 编辑器用 WebAssembly 实时渲染配置。
- 在终端列出内置主题：`.\scripts\setup_profile.ps1 -ListThemes`。winget/MSIX 安装下主题被编译进二进制（磁盘无 themes 目录），该命令会引导你使用画廊或官网页面。
- 切换主题：`.\scripts\setup_profile.ps1 -Theme <name>`。只覆盖受管理的初始化行，保留 profile 中其他代码。
- 从内置主题派生自定义主题：

  ```powershell
  .\scripts\derive_from_amro.ps1 -BaseTheme amro -Name my-prompt
  ```

- 显示 conda 环境 + Python 版本，带连接线和感知失败的状态箭头：

  ```powershell
  .\scripts\setup_profile.ps1 -ConfigPath ".\assets\amro-python.omp.json"
  ```

编辑主题 JSON 时，请查阅 `references/theming.md` 了解 python 段落属性与图标转义（原文中的 `dispplay_default`、`display_version` 等键已过时，此处已修正）。

## 背景画廊

`assets/background-gallery.html`（用 WorkBuddy 文件预览）提供两个来源：

- **本地壁纸**：内嵌指定目录下所有图片的缩略预览，**离线可见**，按文件名搜索，用「当前」标记 `settings.json` 正在使用的图片。在目录栏填入绝对路径并点「复制切换目录指令 ✓」，粘贴给我后我会执行 `node .\scripts\build_background_gallery.js "<目录>"`（依赖 `sharp`）扫描目录、重生成缩略图与页面数据。
- **网络壁纸 · Picsum**：分页调用免密钥、支持 CORS 的公开接口 `https://picsum.photos/v2/list`，展示缩略图与作者，「加载更多」翻页；网络失败不影响本地壁纸。

点击任意图片弹大图，弹窗内复制按钮对应四种指令：

| 操作 | 复制的提示词 | 智能体执行的命令 |
|------|--------------|------------------|
| 设置本地图片 | `... 请把终端背景设置为 <文件名> 并验证生效` | `set_background.ps1 -Image "<文件名>"` |
| 切换壁纸目录 | `... 请把背景画廊的本地壁纸目录切换到 <目录> 并重生成画廊` | `build_background_gallery.js "<目录>"` |
| 下载网络壁纸 | `... 请下载网络壁纸 <URL> 并设置为终端背景，然后验证生效` | `set_background.ps1 -DownloadUrl "<URL>"` |
| 清除背景 | `... 请清除终端背景图片并验证生效` | `set_background.ps1 -Clear` |

把提示词粘贴到 WorkBuddy 对话框即可自动执行。网络壁纸会先下载到本机壁纸目录（如 `picsum-1015.jpg`）再设置，因此终端离线仍可用。

也可手动执行：
```powershell
.\scripts\set_background.ps1 -Image "2255.jpg" -Opacity 0.08
.\scripts\set_background.ps1 -DownloadUrl "https://picsum.photos/id/1015/1920/1080"
.\scripts\set_background.ps1 -Clear
```
`-Image` 可接受纯文件名（目录由 `settings.json` 现有 `backgroundImage` 推断）或完整路径；`-ImageDir` 覆盖推断目录，`-DownloadDir` 覆盖下载目录，`-Opacity <0..1>` 设置 `backgroundImageOpacity`。脚本先备份 `settings.json`，用精准文本替换更新所有 `backgroundImage`（保留注释与其他设置），校验 JSON，失败时回滚备份，并打印回读结果。`-Clear` 则删除这些行。
- 打开新的 Windows Terminal 窗口（或重载设置）即可看到效果。

## 验证

`verify_setup.ps1` 是只读的端到端冒烟测试，检查：

1. `oh-my-posh` 可调用；
2. 主题配置确实能解析（在全新 `pwsh` 中点源 profile 并读回 `POSH_CONFIG`）；
3. 初始化行不依赖 `$env:POSH_THEMES_PATH`；
4. 默认 profile 是 PowerShell 7，而非 Windows PowerShell 5.1；
5. `profiles.defaults` 与默认 profile 均使用 Nerd Font。

退出码 `0` 表示全部通过；出现任何 `[FAIL]` 都应先修复再宣称完成。

## 故障排查

| 现象 | 处理 |
|------|------|
| 图标为方块 / 乱码 | 安装 Nerd Font **并在** Windows Terminal 设置中选中它（仅安装到系统不够）。 |
| 主题“没生效”但无报错 | 运行 `verify_setup.ps1`。两类静默失败：当 `POSH_THEMES_PATH` 未设置时初始化行使用了 `$env:POSH_THEMES_PATH/...`（导致 `POSH_CONFIG=''`）；或默认 profile 自带 `font.face` 覆盖了 `profiles.defaults`。脚本中均已修复，用户改过的配置需重新核对。 |
| 提示符脚本报错 | `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` |
| 安装后无法识别 `oh-my-posh` | 打开新终端刷新 PATH。 |
| 改动看不到效果 | 打开新窗口或执行 `& $PROFILE`；确认改的是正确的 PowerShell 7 `$PROFILE`。 |
| 缺少 conda 环境名 | 检查 `display_mode: "always"` 及 `references/theming.md` 中修正后的 python 段落属性名。 |

完整排查表见 `references/setup_guide.md`。

## 项目结构

```
windows-terminal-beautify/
├── SKILL.md                          # Skill 定义与工作流（面向 agent）
├── README.md                         # 本文件英文版
├── README.zh-CN.md                   # 本文件中文版
├── scripts/
│   ├── install.ps1                   # 检测/安装组件（-CheckOnly、-Font、-Skip*）
│   ├── install_font.ps1              # 安装 Nerd Font（OMP 优先，zip 回退）
│   ├── setup_profile.ps1             # 将 Oh My Posh 初始化行写入 $PROFILE
│   ├── configure_terminal.ps1        # 设置终端字体/默认 profile，保留注释
│   ├── verify_setup.ps1              # 只读端到端冒烟测试
│   ├── set_background.ps1            # 设置/清除背景图，下载网络壁纸
│   ├── build_background_gallery.js   # 扫描壁纸目录，重生成内嵌预览
│   └── derive_from_amro.ps1          # 将内置主题复制为可写的自定义主题
├── references/
│   ├── setup_guide.md                # 逐步安装、手动回退、故障排查
│   └── theming.md                    # 主题结构、python/conda 段落、图标转义
└── assets/
    ├── font-gallery.html             # 交互式画廊，72 款字体，实时预览
    ├── theme-gallery.html            # 125 个主题目录，内嵌离线预览，切换命令
    ├── background-gallery.html       # 本机 + Picsum 网络壁纸，内嵌离线预览
    ├── fonts.json                    # 全部 72 款 Nerd Font 目录
    ├── amro-python.omp.json          # conda/Python 感知自定义提示符
    └── terminal-settings.snippet.json # Windows Terminal 字体/配色片段
```
