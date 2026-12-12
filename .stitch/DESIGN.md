---
name: 'GitRadar'
description: 'Warm minimalist macOS desktop design system for GitRadar — prioritizing editorial breathing room, human-scale typography, and restrained warm-neutral surfaces over generic cold-slate AI styling.'
title: 'GitRadar'
version: 2.0.0
generated: false
colors:
  primary: '#b84a14'
  on-primary: '#ffffff'
  primary-hover: '#9e3e0f'
  primary-subtle: '#fdf3ed'
  secondary: '#1c1b1a'
  on-secondary: '#ffffff'
  accent: '#5c5c58'
  neutral: '#f7f7f5'
  surface: '#ffffff'
  on-surface: '#18181b'
  on-surface-variant: '#5c5c58'
  surface-dim: '#f7f7f5'
  surface-container: '#efefeb'
  background: '#f7f7f5'
  text-primary: '#18181b'
  text-secondary: '#5c5c58'
  text-muted: '#6b6b64'
  border: '#e6e6e1'
  outline: '#d4d4ce'
  border-subtle: '#f0f0ec'
  error: '#dc2626'
  success: '#0F7636'
  warning: '#9A5200'
  info: '#2563eb'
typography:
  display-lg:
    fontFamily: 'Inter'
    fontSize: 32px
    fontWeight: 700
    lineHeight: 1.2
  display-lg-mobile:
    fontFamily: 'Inter'
    fontSize: 26px
    fontWeight: 700
    lineHeight: 1.25
  headline-lg:
    fontFamily: 'Inter'
    fontSize: 24px
    fontWeight: 600
    lineHeight: 1.3
  headline-md:
    fontFamily: 'Inter'
    fontSize: 18px
    fontWeight: 600
    lineHeight: 1.35
  headline-sm:
    fontFamily: 'Inter'
    fontSize: 15px
    fontWeight: 600
    lineHeight: 1.4
  title-lg:
    fontFamily: 'Inter'
    fontSize: 16px
    fontWeight: 600
    lineHeight: 1.35
  body-md:
    fontFamily: 'Inter'
    fontSize: 14px
    fontWeight: 400
    lineHeight: 1.5
  body-sm:
    fontFamily: 'Inter'
    fontSize: 13px
    fontWeight: 400
    lineHeight: 1.45
  label-sm:
    fontFamily: 'Inter'
    fontSize: 12px
    fontWeight: 500
    lineHeight: 1.4
  code-md:
    fontFamily: 'JetBrains Mono'
    fontSize: 12px
    fontWeight: 400
    lineHeight: 1.45
rounded:
  sm: 4px
  DEFAULT: 6px
  md: 8px
  lg: 10px
  xl: 12px
  full: 9999px
spacing:
  unit: 8px
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
  xl: 32px
motion:
  fast:
    duration: 150ms
    timingFunction: ease-out
  standard:
    duration: 250ms
    timingFunction: ease-in-out
---

# GitRadar Design System Specification

## Overview
A calm, human-crafted macOS desktop interface for managing local Git repositories, remote GitHub Stars, trending projects, and local/remote AI Skills. Designed in **light mode** with warm alabaster navigation chrome (`#f7f7f5`), crisp pure-white workspaces (`#ffffff`), hairline warm-stone dividers (`#e6e6e1`), and a restrained terracotta primary accent (`#b84a14`).

## Colors
- **Primary CTA**: `#b84a14` (Warm Terracotta) with `#ffffff` text and `#9e3e0f` hover (`#fdf3ed` subtle tint)
- **Sidebar / Window Chrome**: `#f7f7f5` (Warm Alabaster)
- **Active Nav / Track**: `#efefeb` (Soft Stone Pill)
- **Main Content Surface**: `#ffffff` (Crisp White)
- **Primary Text**: `#18181b` | **Secondary Text**: `#5c5c58` | **Muted Text**: `#6b6b64`
- **Hairline Borders**: `#e6e6e1` (primary) and `#f0f0ec` (subtle row dividers)
- **Semantic Status**: Success `#0F7636`, Warning `#9A5200`, Error `#dc2626`, Info `#2563eb`

## Typography
- **UI Font**: Inter (paired with system CJK fallbacks `"PingFang SC"`, `"Hiragino Sans GB"`, `"Microsoft YaHei"`)
- **Code / Git Refs Font**: JetBrains Mono (`font-code`)
- **Human-Scale Hierarchy**:
  - Page Titles (`headline-lg`): 24px Semibold (`-0.02em` tracking)
  - Section & Modal Titles (`headline-md`): 18px Semibold
  - Card & Group Titles (`headline-sm`): 15px Semibold
  - Primary Body & Table Rows (`body-md`): 14px Regular
  - Navigation & Controls (`body-sm`): 13px Regular/Medium
  - Metadata & Badges (`label-sm`): 12px Medium
  - Monospace Paths & Branches (`code-md`): 12px JetBrains Mono

## Layout & App Shell
- **Single-Layer macOS Shell**: Traffic lights and sidebar toggle live at the top of the `228px` warm-alabaster sidebar (`#f7f7f5`). No redundant global 44px top toolbar stacked above the page header.
- **Crisp White Main Canvas**: Main workspace sits on `#ffffff` with generous `px-8 py-6` breathing room, a clean page header (title + 1-line subtitle on the left, search & actions on the right), and borderless/soft-pill filter bars.
- **Flat Elevation**: Prefer whitespace and `1px` hairline borders (`border-border` / `border-border-subtle`) over drop shadows. Reserve `shadow-xl` only for floating modal dialogs.

## Do's and Don'ts
- **Do**: Keep cards, table rows, and settings items airy with at most 1–2 metadata cues and 1 primary action per row.
- **Do**: Use `tabular-nums` for all repository counts, star counts, and timestamps.
- **Don't**: Stack double headers, overuse bordered pill badges, or use cold slate-blue gradients.
- **Don't**: Drop below `12px` for readable labels or `13px` for primary navigation and table text.
