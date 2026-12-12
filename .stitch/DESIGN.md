# Design System: GitRadar (macOS Native)

## 1. Visual Theme & Atmosphere
GitRadar is a native macOS desktop application for panoramic Git repository management, remote GitHub Star tracking, and GitHub Ranking discovery. Inspired by **Linear**, **Fork**, and **GitHub Desktop**, the aesthetic is **restrained, utilitarian, high-density, and precision-crafted**. It rejects saturated gradients and flashy neon effects in favor of neutral graphite/slate surfaces, 1px hairline borders, calm Slate Blue accents, and tiny 6px semantic status dots.

## 2. Color Palette & Roles
* **Canvas Background — Cool Window Mist (`#F4F5F7`)**: Main window background, top control header, and inspector header background (macOS `windowBackgroundColor`).
* **Card & Surface — Pure Crisp White (`#FFFFFF`)**: Repository cards, data tables, README/AI summary body panels, and modal section cards (macOS `controlBackgroundColor`).
* **Subtle Surface — Whisper Tint (`#EBEEF2`)**: Secondary surface fill for inline tags, branch pills, compact tool buttons, segmented control wells, and table headers (`primary @ 3.5% opacity`).
* **Hairline Border — Fine Graphite Line (`#E1E4E8`)**: 1px crisp borders separating cards, panels, dividers, and input fields (`primary @ 8% opacity`).
* **Primary Brand Accent — Slate Steel Blue (`#4075B3`)**: Primary interactive actions ("一键 Clone", "完成", "添加扫描目录", active links, and primary highlights).
* **Selected Border — Focus Steel Blue (`#457AB8`)**: 1.5px active card selection stroke with subtle 6% tinted fill.
* **Primary Text — Deep Charcoal (`#1F2328`)**: Repository titles, headings, and primary data values.
* **Secondary Text — Muted Slate (`#656D76`)**: Subtitles, relative timestamps, descriptions, and metadata labels.
* **Semantic Status — Forest Green (`#2EA043`)**: Clean working tree, cloned locally status, native Chinese README badge, and completed steps.
* **Semantic Status — Amber Ochre (`#C69026`)**: Uncommitted changes (dirty), star icons, trending flame badges, and step-2 warning highlights.
* **Semantic Status — Sync Slate Blue (`#5285C2`)**: Ahead/behind commit counters (`↑2 ↓1`), release version tags (`v0.4.0`), and recent activity indicators.
* **Semantic Status — Alert Crimson (`#CF222E`)**: Merge conflicts, sync errors, archived badges, and destructive action confirmations.
* **Semantic Status — Neutral Graphite (`#737D8A`)**: Untracked files, uncloned neutral states, and default secondary indicators.
* **Avatar Pool — Muted Morandi Graphite Tiles**: Deep slate (`#303D4F`), pine (`#33453D`), warm umber (`#453B33`), dusk violet (`#3D384A`), and titanium (`#3B3D42`) with soft pastel foreground initials/icons.

## 3. Typography Rules
* **Primary UI Font**: System Sans-Serif (`SF Pro Text` / `Inter` / `PingFang SC`), clean and legible at dense desktop sizes (`11px–15px`).
  * Window & Detail Titles: `15px` Bold
  * Card Titles & Section Headers: `13px–14px` Semibold
  * Body & Summaries: `11.5px–12px` Regular with relaxed line height (`1.45`)
  * Compact Badges & Tool Buttons: `10px–11px` Medium
* **Technical & Data Font**: Monospace (`SF Mono` / `JetBrains Mono`) strictly used for file paths (`~/AI/GitRadar`), branch names (`main`), commit hashes (`a1b2c3d`), ahead/behind counts (`↑3 ↓1`), star counts (`12.4k`), release tags (`v0.4.0`), and rank badges (`#1`).

## 4. Component Stylings
* **Repository Cards**: Subtly rounded corners (`8px`), flat white surface, `1px` hairline border (no heavy drop shadows), transitioning to `1.5px` Steel Blue border with 6% tint when selected. Structured into 4 clean tiers: Header (36px avatar + name/path + status pill), Metadata Row (branch pill + counters + provider), Single-line Excerpt + Relative Time, and Divider + Footer Tool Bar (`Finder`, `远程主页` / `一键 Clone`, URL).
* **Buttons**: Compact desktop controls with `5px` rounded corners. Secondary actions use Whisper Tint fill + `1px` hairline border. Primary actions use solid Slate Steel Blue (`#4075B3`) with white text.
* **Status Pills & Badges**: `4px–5px` rounded rectangles combining a `6px` semantic dot or `9px` SF Symbol icon with crisp tabular text. Ranking badges use Gold (`#D9941F`), Silver (`#73859E`), and Bronze (`#B87042`) soft-tinted badges for Top 1–3.
* **Segmented Controls**: Recessed Whisper Tint capsule container (`6px–8px` radius) with crisp white active segment and subtle Steel Blue border.
* **Inputs & Forms**: Native macOS rounded-border text fields (`6px` radius) with monospace styling for paths, URLs, and tokens.

## 5. Layout Principles
* **Three-Column Desktop Architecture**:
  1. **Left Sidebar (`225px` fixed)**: Native macOS sidebar list grouped into 6 collapsible sections (`仓库视图`, `远程 Star 仓库`, `GitHub 排行榜`, `远程平台`, `虚拟分组`, `扫描根目录`) with a pinned bottom status bar showing repository count and settings trigger.
  2. **Center Workspace (Fluid)**: Top `44px` compact control header (current view title + count badge on left; contextual filters, batch actions, and sort picker on right), optional slim status banner, and scrollable responsive card grid (`310px–460px` adaptive columns, `10px` gap) or dense multi-column data table.
  3. **Right Detail Inspector (`410px` fixed)**: Vertically split into 3 zones — Top Action Header, Middle AI Summary / Chinese-First README Panel (~42% height with segmented tab toggle), and Bottom Contextual Tabs (`变更 / 提交 / 远程` for local repos, or `Release / 仓库与克隆` for remote repos).
* **Modal Sheets**: Centered macOS sheets with clean header bar, `1px` divider, structured card tables, and bottom-right action footer (`SettingsSheet` at `940×580`, `TripleConfirmSheet` at `520px` width).
