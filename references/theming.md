# 主题与自定义 Segment 参考

## 内置主题

- 在线浏览：https://ohmyposh.dev/docs/themes
- 本地目录：`$env:POSH_THEMES_PATH`（winget 安装通常为
  `C:\Users\<用户名>\AppData\Local\Programs\oh-my-posh\themes`）
- 切换：`oh-my-posh init pwsh --config "$env:POSH_THEMES_PATH/<主题名>.omp.json" | Invoke-Expression`
- 原文作者偏好 `amro`；常用还有 `jandedobbeleer`、`paradox`。

把 `"<主题名>"` 换成目标主题即可。本 skill 用 `setup_profile.ps1 -Theme <主题名>`
自动完成这一步。

## 自定义主题的基本做法

1. 复制内置主题作为起点（本 skill 的 `derive_from_amro.ps1`）；
2. 或直接新建 JSON 文件（推荐从 assets/amro-python.omp.json 起步）；
3. 修改 blocks / segments；
4. 在 `$PROFILE` 里把 `--config` 指向该文件（绝对路径），用 `setup_profile.ps1 -ConfigPath`。

主题文件结构：`blocks[] -> alignment/newline/segments[]`，每个 segment 有
`type`（path、git、python、status、text 等）、`style`（plain/powerline/diamond）、
`foreground`/`background`、`template`（Go template 语法）、`properties`。

## 关键：Python / conda Segment

原文给出的自定义片段用于在提示符中显示 conda 环境名与 Python 版本。下面是
**校正后的可用版本**，并说明与原文的差别。

```json
{
  "type": "python",
  "style": "plain",
  "foreground": "#16d46b",
  "template": " \ue235 {{ if .Error }}{{ .Error }}{{ else }}{{ if .Venv }}{{ .Venv }} {{ end }}{{ .Full }}{{ end }} ",
  "properties": {
    "fetch_virtual_env": true,
    "display_default": true,
    "fetch_version": true,
    "home_enabled": true,
    "display_mode": "always"
  }
}
```

### 原文笔误与版本差异（务必注意）

| 原文写法 | 正确写法 | 说明 |
|----------|----------|------|
| `dispplay_default` | `display_default` | 原文多写了一个 `p`，属性不生效 |
| `display_virtual_env` | `fetch_virtual_env` | 新版 OMP 已更名；旧名被忽略 |
| `display_version` | `fetch_version` | 新版 OMP 已更名；旧名被忽略 |

属性含义：

- `display_mode: "always"` —— 关键。默认 `environment` 只在虚拟环境内显示；
  设为 `always` 才会在所有目录显示 Python 版本。
- `home_enabled: true` —— 在 Home 目录也显示（默认 false 会隐藏）。
- `display_default: true` —— 默认环境（system/base）也显示环境名。
- `fetch_virtual_env` / `fetch_version` —— 是否读取环境名与版本号（新版均默认 true）。

模板变量：`.Venv` 环境名、`.Full` 完整版本、`.Major/.Minor/.Patch`、`.Error` 错误信息。

## 原文连接线与状态箭头片段

上下两行之间的连接线（type 为 text）：

```json
{ "type": "text", "style": "plain", "foreground": "#21c7c7", "template": "\u256d\u2500" },
{ "type": "text", "style": "plain", "foreground": "#21c7c7", "template": "\u2570\u2500" }
```

`\u256d` = ╭，`\u2570` = ╰，`\u2500` = ─。

状态箭头（上一条命令失败时变红）：

```json
{
  "type": "status",
  "style": "plain",
  "foreground": "#e0f8ff",
  "foreground_templates": ["{{ if gt .Code 0 }}#ef5350{{ end }}"],
  "properties": { "always_enabled": true },
  "template": "\ue285\ueab6 "
}
```

`.Code` 是上一条命令的退出码，`gt .Code 0` 为真时用 `#ef5350`（红色）。
`\ue285\ueab6` 是 Nerd Font 图标，需要 Nerd Font 才能正确显示。

## 图标（glyph）转义说明

模板用 Unicode 转义引用 Nerd Font 图标：

- 码点 ≤ U+FFFF：用 `\uXXXX`（4 位），如 `\ue235`，JSON/YAML/TOML 通用。
- 码点 > U+FFFF：JSON 用代理对 `\uDB82\uDFC9`；YAML/TOML 用 8 位 `\U000F0BC9`；
  或直接写字面字符。本主题中的图标均在 BMP 内，`\uXXXX` 形式通用。

参考：https://ohmyposh.dev/docs/installation/fonts

## 配色方案

- 内置配色 + 自定义方案见：https://ohmyposh.dev/docs/configuration/colors
- 本 skill 提供 Catppuccin Mocha 方案片段：assets/terminal-settings.snippet.json
- 终端配色（scheme）与主题提示符配色（foreground/background）是两套设置，
  搭配调整效果更佳。
