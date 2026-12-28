# GitRadar

![Version](https://img.shields.io/badge/version-v0.6.3-blue)
![Platform](https://img.shields.io/badge/platform-macOS%2014.0%2B-lightgrey)
![Swift](https://img.shields.io/badge/Swift-6.0-orange)
![License](https://img.shields.io/badge/license-MIT-green)

**macOS 原生全平台本地 Git 仓库全景管理工具。**  
基于 `Swift 6 + SwiftUI` 构建，统一扫描与管理散落在本机多个目录下的所有 Git 仓库，同时集成远程 GitHub Star 追踪、实时仓库排行榜与 AI Skill 管理。

---

## 功能特性

| 模块 | 说明 |
| :--- | :--- |
| **多目录扫描** | 支持添加多个本地根目录或拖拽文件夹，自动递归发现所有 `.git` 仓库。 |
| **全平台识别** | 自动识别 GitHub、GitLab、Gitee、Bitbucket、Gitea/Codeberg、CNB/Coding、自建 Git 与纯本地仓库。 |
| **远程 Star 追踪** | 支持配置多个 GitHub 账号与 Token，自动分页同步全部 Star 仓库、支持后台定时静默拉取（默认每 6 小时）与启动补拉、追踪近期版本更新，并支持设置默认目录一键 Clone。 |
| **GitHub 排行榜与每日新星雷达** | 内置 **每日新星雷达**（近 7 天 ≥90★ 新星、反刷星过滤、自定义赛道、每日历史快照、防霸榜排序、零 Token 9 维本地评估与 A~E 部署门槛、待测分拣及 Markdown/离线 HTML 日报导出）、**Trending 趋势热榜**、**新晋黑马榜**、**AI / Agent 专题榜** 与 **全站 Star 总榜**，并与本机已克隆及已 Star 状态实时联动。 |
| **Skill 管理** | 统一扫描与管理 `Antigravity`、`Claude Code`、`Agents 通用`、`Codex CLI`、自定义目录及仓库内项目级 `SKILL.md`；支持订阅远程 GitHub Skill 源、一键安装至 `~/.agents/skills`、本地导入/模板新建及 AI 项目摘要预览。 |
| **过滤与屏蔽** | 支持按远程域名（如自建 Gitea/GitLab）、组织（Owner/Org）或仓库一键隐藏，提供「未过滤 / 已过滤」双表管理。 |
| **AI 摘要与中文 README** | 支持 OpenAI 兼容接口（可自动获取模型列表），右侧默认展示仓库与 Skill 的 AI 中文项目摘要并持久化缓存；README / `SKILL.md` 自动优先探测中文版本，支持按需手动 AI 翻译。 |
| **外观样式与动态图标** | 支持跟随 macOS 系统外观、浅色模式与深色模式实时切换，内置经典钢蓝、石墨炭黑、暖纸陶土、森林青绿 4 套主题强调色、卡片/表格布局偏好，以及随外观与强调色实时联动的动态应用图标。 |
| **状态与详情** | 实时展示未提交改动、领先/落后提交数、分支状态、最新 Release 动态与项目 `README` 简介预览。 |
| **快捷打开** | 支持一键打开 `Finder`、远程主页，右键菜单支持在 **VS Code** 与 **Antigravity IDE** 中打开项目。 |
| **分级安全确认** | 单项目 `Fetch / Pull / Push` 一键确认；批量 `Fetch / Pull` 采用三步递进确认，防止误操作。 |
| **应用内在线自更新** | 基于 GitHub Releases 原生检测新版本、后台下载与 SHA-256 校验，一键原子替换并自动重启完成升级（支持自动静默检查、跳过版本与 Pre-release 通道）。 |

---

## 安装与运行

### 1. DMG 安装（推荐）

1. 从 Releases 下载 `GitRadar-v0.6.3.dmg`，将 `GitRadar.app` 拖入 `/Applications`（应用程序）。
2. 由于项目未购买 Apple 开发者证书公证，首次打开若提示 **「已损坏，无法打开」** 或 **「无法验证开发者」**，请在终端执行以下命令解除隔离限制：

```bash
sudo xattr -rd com.apple.quarantine /Applications/GitRadar.app
open /Applications/GitRadar.app
```

### 2. 源码编译

环境要求：`macOS 14.0+`、`Swift 6.0+`（Xcode 或 Command Line Tools）。

```bash
# 调试运行
swift run

# 打包 Release 版 GitRadar.app 与 DMG 镜像（产物位于 dist/）
./scripts/build_app.sh
```

---

## 版本与协议

- **更新日志**：[CHANGELOG.md](CHANGELOG.md)
- **开源协议**：[MIT License](LICENSE)
