# Windows Cleanup & Optimizer

An open-standard **Agent Skill** (`SKILL.md`) and native PowerShell toolkit for **auditing and safely optimizing Windows 11** (disk space, developer/GPU caches, startup apps, and `services.msc` RAM usage) **without breaking gaming or software development tools**.

Compatible with **any AI coding agent** that supports Agent Skills (Claude Code, OpenAI Codex, Cursor, Windsurf, OpenCode, Antigravity, Gemini CLI, etc.).

## Core Principles

1. **Audit First (Read-Only):** Runs a comprehensive scanner before touching any file or service.
2. **Ask Before Deleting:** Categorizes findings by risk level and requires explicit user confirmation before removing or disabling anything.
3. **Dev & Gaming Safe:** Protects WSL2, Windows Defender, Microsoft Store, Winget, WebView2, Steam/anti-cheat services, audio, and GPU drivers.

## Repository Structure

```text
windows-cleanup-optimizer/
├── SKILL.md                    # Agent skill instructions
├── README.md                   # Documentation & installation
├── scripts/
│   ├── audit_system.ps1        # Full read-only disk, cache, startup, and services.msc RAM audit
│   ├── clean_level1.ps1        # Safe Level 1 cleanup (caches, temps, updaters, LiveKernelReports, DISM)
│   └── optimize_windows.ps1    # Parameterized Level 2, UWP, startup, and service optimizer
└── references/
    └── safety-matrix.md        # Risk classification & protected components
```

## Installation

### Option 1: Universal Install (any AI agent via `skills` CLI)
```bash
npx skills add Jeison117/windows-cleanup-optimizer
```

### Option 2: Manual Install by Agent (Windows)

Clone into the global skills directory of your preferred agent:

- **Antigravity / Gemini CLI:**
  ```powershell
  git clone https://github.com/Jeison117/windows-cleanup-optimizer.git "$env:USERPROFILE\.gemini\config\skills\windows-cleanup-optimizer"
  ```
- **Claude Code:**
  ```powershell
  git clone https://github.com/Jeison117/windows-cleanup-optimizer.git "$env:USERPROFILE\.claude\skills\windows-cleanup-optimizer"
  ```
- **Codex CLI:**
  ```powershell
  git clone https://github.com/Jeison117/windows-cleanup-optimizer.git "$env:USERPROFILE\.codex\skills\windows-cleanup-optimizer"
  ```
- **Cursor / OpenCode / Cross-agent (`.agents/skills/`):**
  ```powershell
  git clone https://github.com/Jeison117/windows-cleanup-optimizer.git "$env:USERPROFILE\.agents\skills\windows-cleanup-optimizer"
  ```

## Standalone Script Usage

Run the read-only audit first:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\audit_system.ps1
```

Run safe Level 1 cleanup (run PowerShell as Administrator to also include `Windows\Temp` and `DISM`):
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\clean_level1.ps1
```
