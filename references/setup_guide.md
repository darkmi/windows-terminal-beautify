# Windows 终端美化：完整安装与配置参考

> 来源：知乎专栏《美化你的命令行：使用 PowerShell 7 和 Oh My Posh 的终极指南》
> (https://zhuanlan.zhihu.com/p/690118041, 作者 F4lc0n, 编辑于 2024-04-01)
> 本文档在原文基础上按 Oh My Posh 当前版本做了校正，并补充了 winget 自动化命令与排错。

## 目标效果

提示符显示：当前用户、当前目录（ Git 分支）、conda/虚拟环境名称与 Python 版本，
末尾的状态箭头在上一条命令失败时变红。核心组件：

| 组件 | 作用 | 官方地址 |
|------|------|----------|
| PowerShell 7 | 更强、跨平台的 Shell | https://github.com/PowerShell/PowerShell |
| Windows Terminal | 现代终端宿主（标签页、配色、字体） | Microsoft Store 搜索 "Windows Terminal" |
| Oh My Posh | 提示符主题引擎 | https://ohmyposh.dev |
| Nerd Font | 打过图标补丁的字体，显示主题 glyph | https://www.nerdfonts.com |

## 步骤 0：环境检测（推荐先跑）

```powershell
.\scripts\install.ps1 -CheckOnly
```

输出 PowerShell 7 / Windows Terminal / Oh My Posh / Nerd Font 的安装状态。

## 步骤 1：安装 PowerShell 7

winget（推荐）：

```powershell
winget install --id Microsoft.PowerShell -e --accept-source-agreements --accept-package-agreements
```

也可从 https://github.com/PowerShell/PowerShell/releases 下载 MSI。
验证：`pwsh --version`。

## 步骤 2：安装 Windows Terminal

```powershell
winget install --id Microsoft.WindowsTerminal -e --accept-source-agreements --accept-package-agreements
```

或从 Microsoft Store 安装。安装后至少启动一次以生成 settings.json。

## 步骤 3：安装 Oh My Posh

winget（推荐，随附主题文件）：

```powershell
winget install --id JanDeDobbeleer.OhMyPosh -e --accept-source-agreements --accept-package-agreements
```

Microsoft Store 版（可自动更新）：

```powershell
winget install XP8K0HKJFRXGCK
```

手动脚本安装：

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
Invoke-Expression ((New-Object System.Net.WebClient).DownloadString('https://ohmyposh.dev/install.ps1'))
```

验证：`oh-my-posh version`；升级：`winget upgrade JanDeDobbeleer.OhMyPosh`。

## 步骤 4：选择并安装 Nerd Font

### 方式 A：字体画廊（可视化选择，推荐）

字体来源为官网 https://www.nerdfonts.com/font-downloads 的全部 72 款字体，
元数据见 `assets/fonts.json`。用 `present_files` 打开 `assets/font-gallery.html`：

- 每款字体从官方 Release 经 jsDelivr CDN 加载**实时预览**；
- 支持搜索、按「推荐 / 等宽 / 可预览」筛选、每款附带下载链接；
- 点选字体卡片后底部生成安装命令。

选中后执行（`<FontName>` 为画廊显示的名字，如 JetBrainsMono）：

```powershell
.\scripts\install_font.ps1 -Font JetBrainsMono
```

该脚本会：按名字在 `fonts.json` 中匹配（精确/模糊）→ 从官网 GitHub Release 下载 zip
→ 解压并把 .ttf 安装到当前用户字体目录（**无需管理员**）→ 读取真实 face name →
自动调用 `configure_terminal.ps1` 应用到 Windows Terminal。

常用选项：

```powershell
.\scripts\install_font.ps1 -List                    # 列出全部字体
.\scripts\install_font.ps1 -List -Search jet        # 按关键词筛选
.\scripts\install_font.ps1 -Font "Fira Code" -NoConfigure  # 只装不应用到终端
.\scripts\install_font.ps1 -Font MesloLG -UseOhMyPosh      # 走 OMP CLI 安装
```

### 方式 B：Oh My Posh CLI（最省事，无需画廊）

```powershell
oh-my-posh font list                 # 列出所有可选字体（OMP 自己的 slug 集）
oh-my-posh font install meslo        # 官方推荐，对应 MesloLGM Nerd Font
oh-my-posh font install jetbrainsmono # 原文作者偏好，对应 JetBrainsMono Nerd Font
```

> 字体必须装在**宿主系统**上（不是 WSL/容器内），因为它是终端 UI 设置。
> 管理员运行则全机安装，普通用户运行则装到当前用户字体目录。

也可从 https://www.nerdfonts.com/font-downloads 手动下载安装。原文作者喜欢
JetBrainsMono Nerd Font（配合 PyCharm）。

**face 名称对照**（配置到终端时用）：`MesloLG` → `MesloLGM Nerd Font`；
`JetBrainsMono` → `JetBrainsMono Nerd Font`；`CaskaydiaCove` → `CaskaydiaCove Nerd Font`；
`FiraCode` → `FiraCode Nerd Font`。`install_font.ps1` 会自动读取真实 face name，无需手动查。

## 步骤 5：设置 PowerShell 7 为 Windows Terminal 默认 Shell

- `Win+R` 输入 `wt` 打开终端；
- 快捷键 `Ctrl+,` 打开设置；
- 在「启动 → 默认配置文件」选择 PowerShell 7。

自动化脚本可同时设置字体与默认配置文件：

```powershell
.\scripts\configure_terminal.ps1 -Font "MesloLGM Nerd Font" -SetPowerShell7Default
```

脚本会先备份 settings.json，再修改；改完建议新开窗口验证。

## 步骤 6：设置终端字体

设置界面：左侧选「PowerShell」配置文件 → 外观 → 字体，选择 Nerd Font 字体。
必须选 Nerd Font，否则图标显示为方框/乱码。

settings.json 等价写法（见 assets/terminal-settings.snippet.json）：

```json
{
  "profiles": { "defaults": { "font": { "face": "MesloLGM Nerd Font" } } }
}
```

## 步骤 7：创建 PowerShell 配置文件并写入主题

检查/创建 `$PROFILE`：

```powershell
if (-not (Test-Path $PROFILE)) { New-Item -Path $PROFILE -Type File -Force }
notepad $PROFILE
```

在文件末尾加入（jandedobbeleer 主题）：

```powershell
oh-my-posh init pwsh --config "$env:POSH_THEMES_PATH/jandedobbeleer.omp.json" | Invoke-Expression
```

原文作者偏好的 amro 主题：

```powershell
oh-my-posh init pwsh --config "$env:POSH_THEMES_PATH/amro.omp.json" | Invoke-Expression
```

自动化（幂等，可重复运行、安全切换主题）：

```powershell
.\scripts\setup_profile.ps1 -Theme amro
.\scripts\setup_profile.ps1 -ListThemes        # 列出所有内置主题
.\scripts\setup_profile.ps1 -ShowProfile       # 查看当前 profile 内容
```

重载：`& $PROFILE` 或新开终端窗口。

## 步骤 8：自定义主题（conda 环境 + Python 版本）

详见 references/theming.md 与 assets/amro-python.omp.json。快捷方式：

```powershell
.\scripts\derive_from_amro.ps1 -BaseTheme amro -Name amro-python
```

## 故障排查

| 现象 | 原因 | 处理 |
|------|------|------|
| 图标显示方框/乱码 | 未安装或未选用 Nerd Font | 用字体画廊点选并安装：`.\scripts\install_font.ps1 -Font MesloLG`；或在终端设置里选 Nerd Font |
| 打开新终端报脚本错误 | 执行策略受限 | `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` |
| 改完没生效 | 未重载 profile / 未开新窗口 | `& $PROFILE` 或重开终端；确认改的是 PowerShell 7 的 `$PROFILE` |
| `oh-my-posh` 不识别 | 安装后 PATH 未刷新 | 完全关闭终端重开 |
| winget 安装失败 | 未装 App Installer 或网络问题 | 从 Microsoft Store 装 App Installer，或按上文手动安装 |
| conda 环境名不显示 | python segment 属性名过时/拼写错 | 见 theming.md 的属性名对照 |
