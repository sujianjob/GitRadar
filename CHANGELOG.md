# Changelog

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 规范，并采用 [语义化版本 (Semantic Versioning)](https://semver.org/lang/zh-CN/) 进行版本管理。

## [0.5.1] - 2026-12-13

### Added
- **Skill 详情接入 AI 项目摘要与中文翻译**：本地 Skill 与远程 Skill 右侧检查器统一接入 `ReadmeOverviewSectionView`，默认自动生成并缓存中文结构化项目摘要，支持与 `SKILL.md` 原文及 AI 中文译文一键切换。
- **偏好设置新增「外观样式」标签页**：支持实时切换外观模式（跟随系统 / 浅色模式 / 深色模式）、4 套主题强调色（经典钢蓝 / 石墨炭黑 / 暖纸陶土 / 森林青绿）以及默认主看板布局，并持久化保存。
- **本机 Skill 目录支持移除与恢复默认**：在「偏好设置 → Skill 源」中支持单条移除默认本机 AI 工具 Skill 目录（仅移出扫描列表，不删磁盘文件），并提供「恢复默认」一键还原。

### Changed
- **偏好设置弹窗重构为左侧竖向导航栏**：由顶部横向 Tab 升级为 `176px` 左侧导航栏 + 右侧工作区（`980×600`），彻底解决标签增多后的横向拥挤与裁切问题。
- **精简默认 Skill 目录与安装路径**：本机默认扫描目录定型为 `Antigravity`（`~/.gemini/config/skills`）、`Claude Code`（`~/.claude/skills`）、`Agents 通用`（`~/.agents/skills`）与 `Codex CLI`（`~/.codex/skills`）；远程 Skill 一键安装默认目标路径统一为 `~/.agents/skills`。

---

## [0.5.0] - 2026-12-13

### Added
- **Skill 管理模块（本地 Skill + 远程 Skill）**：
  - 侧边栏新增「Skill 管理」分区（`本地 Skill` / `远程 Skill`），支持实时计数与快捷导入/新建入口。
  - **本地 Skill 扫描与管理**：自动扫描 `~/.claude/skills`、`~/.gemini/config/skills`、`~/.agents/skills`、`~/.cursor/skills`、`~/.codex/skills`、自定义目录及各监控仓库内的项目级 Skill；解析 `SKILL.md` Frontmatter，支持作用域筛选（全部 / 全局 / 项目级）、全文预览、Finder/编辑器快捷打开、从本地目录导入、基于模板新建以及移至废纸篓。
  - **远程 Skill 源同步与一键安装**：内置 `anthropics/skills` 与 `vercel-labs/agent-skills` 源，支持通过 GitHub Git Trees API 同步发现远程 `SKILL.md` 并一键安装到本地 AI 工具目录。
  - **偏好设置新增「Skill 源」标签页**：集中管理本机 AI 工具 Skill 目录与远程 GitHub Skill 源仓库。

### Changed
- **左侧菜单栏按原型精简重构**：移除「远程平台」与「虚拟分组」侧边栏区块，保留「仓库视图 / 远程 Star 仓库 / GitHub 排行榜 / Skill 管理 / 扫描目录」五大分组；「扫描目录」改为单行等宽缩写路径（如 `~/AI`），采用自定义圆角胶囊高亮替代系统蓝条。

### Fixed
- 修复 macOS `NavigationSplitView` 下侧边栏使用 `ScrollView` 导致的顶部标题栏坐标错位（悬停与点击偏下两行）问题，改为原生 `List(.sidebar)` 搭配无动画局部悬停组件。

---

## [0.4.1] - 2026-12-13

### Changed
- **自适应 macOS 原生外观与配色重构**：
  - 全面切换为跟随 macOS 系统外观的自适应主题：浅色模式采用冷灰画布（`#F6F8FA`）、纯白卡片（`#FFFFFF`）与经典 GitHub 钢蓝主色（`#0969DA`）；深色模式自动切换为深石墨画布（`#161618`）、卡片（`#232326`）与亮蓝主色（`#3B82F6`），并收束项目头像色板为克制中性石墨/冷岩系。
- **界面质感精修（4px 栅格、中文排版与去冗余装饰）**：
  - 在 `AppTheme` 中统一收敛 4px 栅格间距、嵌套圆角规范、5 档中文可读字号体系（`12px–16px`，消除 `< 12px` 中文）以及统一缓动曲线（`cubic-bezier(0.22, 1, 0.36, 1)`）。
  - 精简本地仓库、远程 Star 与 GitHub 排行榜三类卡片：移除选中态外发光环与冗余胶囊堆砌，突出「等宽分支刻度 + 6px 状态点」与 `.monospacedDigit()` 等宽对齐数字。
  - 右侧详情检查器与「项目摘要 / README」区域升级为纯文字编辑风底线 Tab，放宽中文阅读行距（`5.5–6pt`），清理视图中全部装饰性 `sparkles` 图标。
  - 优化偏好设置顶部栏（极简无外框 Tab 与深炭黑「完成」按钮）、批量操作三次确认弹窗结构，并精简窗口标题与搜索占位文案。

---

## [0.4.0] - 2026-11-27

### Added
- **右侧面板新增「项目摘要」且默认展示**：
  - 统一重构本地仓库、远程 Star 与 GitHub 榜单三大详情视图的右侧 README 区域，顶部新增「项目摘要 / README」切换栏，默认展示 AI 生成的中文结构化项目摘要（一句话定位、核心特性、适用场景与技术栈）。
  - 摘要与译文持久化缓存在 `~/Library/Application Support/GitRadar/ai_cache.json`，再次点击已生成过摘要的仓库直接秒开，无需重复消耗 Token；支持一键「重新生成」。
- **中文优先 README 智能探测**：
  - 本地与远程均新增正文中文语言判定；若默认 `README.md` 非中文，自动解析文档顶部语言切换链接（如 `[简体中文](docs/README_zh.md)`）并多策略扫描/并发探测常见中文 README 文件，存在时优先默认展示中文原版。
  - 若不存在原生中文 README，直接展示原文，同时保留右上角手动「AI 翻译」与「看原文 / 看中文译文」切换能力。
- **AI 助手设置中心（OpenAI 兼容协议）**：
  - 偏好设置新增「AI 助手」标签页，支持任意 OpenAI 兼容 `/chat/completions` 接口（内置 DeepSeek、OpenAI、硅基流动、通义千问、智谱 GLM、本地 Ollama 一键预设）。
  - 支持通过 `GET /models` 自动拉取可用模型列表、下拉快速切换与在线连通性测试，并支持一键清空本地 AI 缓存。

### Changed
- **AI 请求健壮性与兜底机制**：
  - 内置 3 级自动降级重试（参数自动放宽与超长上下文精简），兼容推理模型及多段 `content` / `reasoning_content` 等多种返回格式，并自动清理 `<think>` 标签。
  - 多次重试仍失败时自动切换本地规则兜底摘要，确保右侧摘要区始终可读并支持一键重试。

### Fixed
- 修复远程 Star 列表加载 README 期间提前发起 AI 请求导致触发 `URLError.cancelled` 误报失败的竞态问题。
- 修复右侧顶部栏模型名称过长时挤压「项目摘要」按钮导致文字折行的布局问题。
- 修复无 Release 的远程 Star 仓库每次点击卡片重复触发远程拉取，以及跨视图缓存未命中的问题。

---

## [0.3.0] - 2026-11-23

### Added
- **GitHub 仓库排行榜（四大核心榜单）**：
  - 新增 **Trending 趋势热榜**（支持今日 / 本周 / 本月飙升，优先解析官方 Trending 页面并附带 Search API 兜底回退）。
  - 新增 **新晋黑马榜**（筛选近 7 / 30 / 90 天内新创建且 Star 增长最快的项目，自动计算新建天数与日均 Star 增速）。
  - 新增 **AI / Agent 专题榜**（聚合 `LLM / Agent / MCP / Skill` 领域的近期新秀、近期活跃与殿堂总榜）。
  - 新增 **全站 Star 总榜**（支持按全部语言或 Python、TypeScript、Rust、Go、Swift 等 11 种主流语言筛选 Top 殿堂级项目）。
  - 排行榜卡片与详情面板深度打通本地状态：自动标记「本机已克隆」与「已收藏 (@account)」，支持一键 Clone 或直接在 Finder / VS Code / Antigravity IDE 中打开。
- **远程 GitHub Star 仓库多账号追踪与管理**：
  - 支持同时添加、编辑多个 GitHub 账号并配置 Personal Access Token（内置一键在线测试 Token 有效性与配额余量）。
  - 自动分页拉取账号下全部 Star 仓库，提供「全部远程 Star」、「近期版本更新」、「本机已克隆」与按单账号筛选视图。
  - 支持设置「默认 Clone 目录」（配置后点击「一键 Clone」直接静默克隆至目标目录并自动纳入本地仓库监控）。
  - 右侧详情面板支持按需拉取远程项目的中文/英文 `README.md` 全文预览与最新 GitHub Release 版本说明。

### Changed
- **构建脚本跨架构增强**：
  - `scripts/build_app.sh` 新增 macOS Universal Binary (`arm64 + x86_64`) 编译支持与 CommandLineTools SDK 兼容处理。

---

## [0.2.0] - 2026-11-09

### Added
- **域名 / 组织 / 仓库级过滤与屏蔽管理**：
  - 支持一键屏蔽自建 Gitea / GitLab 域名、远程组织（Owner/Org）、单个仓库或自定义路径关键字。
  - 采用「未过滤 / 已过滤」双表视图设计，支持随时查看命中规则、一键过滤或恢复已隐藏仓库。
- **统一顶部 Tab「偏好设置」中心**：
  - 整合 `扫描目录`、`过滤管理`、`分组管理`、`Git 与缓存`、`执行日志` 与 `关于我们` 六大模块。
  - 采用卡片式对齐表格（Card-Table）设计，消除文字折行与列表错位。
- **右键菜单 IDE 快捷打开能力**：
  - 在仓库卡片及表格行右键菜单中新增「在 VS Code 中打开」与「在 Antigravity IDE 中打开」（优先匹配 `/Applications/Antigravity IDE.app`）。
- **开源协议与版本管理体系**：
  - 新增 `LICENSE`（MIT 开源协议）、`VERSION` 单一版本源与 `CHANGELOG.md`。

### Changed
- **分级安全确认机制**：
  - 单项目 Git 操作（单仓 `Fetch`、`Pull`、`Push`、切换分支、提交、放弃单文件修改）简化为 **1 步快捷确认**。
  - 批量高风险 Git 操作（`批量 Fetch`、`一键批量 Pull`）保留 **3 步递进式风险确认**。
- **主看板与卡片布局细节优化**：
  - 移除中间主视图左上角与侧边栏重复的状态胶囊按钮，改为展示当前选中视图图标、标题与仓库数量徽章，修复焦点常驻问题。
  - 修复卡片模式下超长远程 URL 撑高卡片的问题，改为单行尾部自动截断（悬停可查看完整 URL）。

---

## [0.1.0] - 2026-11-09

### Added
- **GitRadar 首个原生版本发布**：
  - 基于 Swift 6 + SwiftUI + AppKit 构建 macOS 原生多目录 Git 仓库全景管理工具。
  - 支持跨目录递归扫描 `.git` 仓库、拖拽文件夹添加与自定义虚拟分组。
  - 支持 GitHub、GitLab、Gitee、Bitbucket、Codeberg/Gitea、CNB/Coding、自建 Git 与纯本地仓库识别。
  - 支持多级项目真实图标扫描、远程组织头像缓存与技术栈双字母徽标生成。
  - 支持右侧详情栏 ≥ 2/5 高度 README 简介预览、工作区改动查看、提交历史与远程分支管理。
