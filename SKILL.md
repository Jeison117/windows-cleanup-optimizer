---
name: windows-cleanup-optimizer
description: >-
  Audit and safely optimize Windows 11 disk space, caches, startup apps, and
  services.msc RAM usage without breaking gaming or software development tools.
  Use when the user asks to free up disk space, clean junk/caches, optimize
  Windows 11, reduce RAM/CPU background usage, or review services.msc.
---

# Windows Cleanup & Optimizer

Safe, audit-first workflow to reclaim disk space and reduce background RAM/CPU
usage on Windows 11 while protecting gaming and software development workflows.

## Mandatory Safety Rule

**NEVER delete files, uninstall apps, or disable services without explicit user
approval.** Always run the read-only audit first, present findings grouped by
risk level with exact sizes (GB/MB) and live RAM usage (MB), and ask the user
which items they want to clean or optimize.

---

## Workflow

### Step 1: Full Read-Only System Audit

Run [audit_system.ps1](./scripts/audit_system.ps1) first (makes zero changes):

```powershell
powershell -ExecutionPolicy Bypass -File "<skill-dir>/scripts/audit_system.ps1"
```

This scans:
1. **Drives & system files**: Free/used space, `hiberfil.sys`, `pagefile.sys`, and `Reserved Storage` state/size.
2. **User & AppData top folders**: Largest directories in `$env:USERPROFILE`, `AppData\Local`, `AppData\Roaming`, and `*-updater` residual installers.
3. **Dev & package caches**: `npm`, `pnpm`, `yarn`, `uv`, `pip`, `NuGet`, `Gradle`, `HuggingFace`, `OpenCode`, `Firebase`.
4. **GPU & browser caches**: AMD (`DxcCache`, `DxCache`, `OglCache`), NVIDIA (`DXCache`, `GLCache`), Edge (`Cache`, `Code Cache`, `Service Worker`), Chrome (`Cache`, `Code Cache`).
5. **Windows internals**: `LiveKernelReports`, `Windows\Temp`, `SoftwareDistribution\Download`, `DeliveryOptimization`, `WER`, `Prefetch`, and `WinSxS` reclaimable space (`DISM /AnalyzeComponentStore`).
6. **Installed software & games**: Top installed programs from Uninstall Registry and Steam/Rockstar folders.
7. **Windows 11 features & UWP bloatware**: Optional features, capabilities, and removable UWP packages.
8. **Startup & `services.msc` RAM/CPU**: `Run` registry keys and all Running/Automatic services sorted by live `WorkingSet64` (MB).

### Step 2: Present Findings & Ask Before Deleting

Group the audit results into clear tiers using [safety-matrix.md](./references/safety-matrix.md):

- **Level 1 — 100% Safe (Disk Caches & Residuals)**: Temp files, dev/package caches, GPU shader caches, browser `Cache`/`Code Cache`, `*-updater` installers, `LiveKernelReports` dumps, Recycle Bin, and `DISM /StartComponentCleanup`.
- **Level 2 — Optional (System & Tooling)**: Hibernation (`hiberfil.sys`), `Reserved Storage`, unused SDKs/runtimes (e.g., Rust, Java), unused Windows optional features/capabilities, and removable UWP apps (`Client.WebExperience` Widgets, `CrossDevice`, `DevHome`).
- **Level 3 — Heavy Software / Games**: Large games or media apps (list sizes, never touch unless explicitly requested).
- **RAM & CPU Optimization (`Startup` & `services.msc`)**:
  - Startup entries (`EdgeAutoLaunch`, updaters, chat/notes apps).
  - High-RAM non-critical services (e.g., OEM bloatware like HP HSA `SysInfoCap`/`AppHelperCap`/`NetworkCap`/`DiagsCap`, or setting local DBs like `MSSQL$SQLEXPRESS` from `Auto` to `Manual`).

Ask the user which specific levels, items, or service groups they approve.

### Step 3: Execute Approved Changes Only

- For **Level 1** disk cleanup, run [clean_level1.ps1](./scripts/clean_level1.ps1):
  ```powershell
  powershell -ExecutionPolicy Bypass -File "<skill-dir>/scripts/clean_level1.ps1"
  ```
  *(Note: `C:\Windows\Temp`, `SoftwareDistribution\Download`, and `DISM /StartComponentCleanup` require an elevated Administrator shell.)*

- For **Level 2 / Services / Startup**, run [optimize_windows.ps1](./scripts/optimize_windows.ps1) with only the user-approved switches:
  ```powershell
  powershell -ExecutionPolicy Bypass -File "<skill-dir>/scripts/optimize_windows.ps1" `
    -DisableHibernation `
    -DisableReservedStorage `
    -DisableServices "HPSysInfoCap","HPAppHelperCap" `
    -ManualServices "MSSQL`$SQLEXPRESS","SQLWriter"
  ```

### Step 4: Verify Results

After execution, always measure and report:
1. Free space before vs. after on `C:` (`Get-PSDrive C`).
2. Free RAM before vs. after (`Win32_OperatingSystem`) and `Get-Service` status/StartType for any modified services.
3. Whether any Windows feature/capability removal returned `RestartNeeded : True`.
