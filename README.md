# sysup - Safe Windows Updater & Terminal Productivity Suite

[![PowerShell CI](https://github.com/ommedical/sysup/actions/workflows/ci.yml/badge.svg)](https://github.com/ommedical/sysup/actions/workflows/ci.yml) [![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)](https://github.com/ommedical/sysup) [![PowerShell 5.1 and 7+](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/ommedical/sysup) [![Zero Dependencies](https://img.shields.io/badge/Dependencies-Zero-brightgreen)](https://github.com/ommedical/sysup) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE) [![GitHub Stars](https://img.shields.io/github/stars/ommedical/sysup?style=flat)](https://github.com/ommedical/sysup/stargazers) [![Last Commit](https://img.shields.io/github/last-commit/ommedical/sysup)](https://github.com/ommedical/sysup/commits/main)

sysup is an all-in-one PowerShell 5.1 & 7+ system updater and terminal productivity suite for Windows 10 and Windows 11. It scans, reviews, updates, and rolls back developer runtimes, Winget apps, and hardware drivers—while equipping your terminal with an interactive live-preview **Oh My Posh** theme gallery (defaulting to kali), **automatic duplicate command history cleanup**, **fish-style auto-suggestions**, and **On/Off feature toggles**.

---

## Table of Contents

1. [What Is Included](#1-what-is-included)
2. [Key Safety & Recovery Features](#2-key-safety--recovery-features)
3. [System Requirements](#3-system-requirements)
4. [Installation](#4-installation)
5. [Interactive Updater Menu (sysup)](#5-interactive-updater-menu-sysup)
6. [Feature Toggles & Theme Reset (`toggles`)](#6-feature-toggles--theme-reset-toggles)
7. [Paginated Live Theme Gallery (`theme`)](#7-paginated-live-theme-gallery-theme)
8. [History Cleaner & File/IP Utilities (ch, `bf`, ip)](#8-history-cleaner--fileip-utilities-ch-bf-ip)
9. [Power Productivity Tools (port, sweep, x, sysinfo, j)](#9-power-productivity-tools-port-sweep-x-sysinfo-j)
10. [OEM Camera & USB Driver Protection](#10-oem-camera--usb-driver-protection)
11. [Rollback, Snapshots & Backup Center (R)](#11-rollback-snapshots--backup-center-r)
12. [State Files & Storage Locations](#12-state-files--storage-locations)
13. [Uninstallation](#13-uninstallation)
14. [License](#14-license)

---

## 1. What Is Included

### System, App & Driver Updater (sysup)
- **Group 1 — Developer Runtimes & Tools:** Node.js (LTS), npm CLI, Rust (`rustup` / `rustc` / cargo), and WSL status.
- **Group 2 — Windows Applications:** All desktop and Microsoft Store apps tracked by winget (Current -> Available).
- **Group 3 — Hardware Drivers:** Official drivers from Windows Update via Microsoft.Update.Session COM API, matched with currently installed driver versions via Win32_PnPSignedDriver.

### Terminal Productivity Suite (Configurable On/Off)
- **Paginated Live-Preview Theme Gallery (`theme` / set-theme):** Renders real ANSI color snapshots of all 123 Oh My Posh themes directly in your console with Next/Previous pagination, keyword filtering, and one-key default reset (kali).
- **Dynamic Feature Toggles (`toggles` / sysup-config):** Turn any suite feature On or Off anytime without editing $PROFILE, persisted in ~/.sysup/config.json.
- **Automatic Command History Deduplication (ch / clean-history):** Prevents duplicate commands from being saved (-HistoryNoDuplicates) and strips existing duplicates on startup while keeping the newest entries.
- **Fish-Style Command Auto-Suggestions:** Enables PSReadLine ListView predictions, MenuComplete on Tab, and prefix history search on UpArrow/DownArrow.
- **Developer Helper Shortcuts (`bf` & ip):** Timestamped incremental file backups (`backup-file`) and fast public IPv4 lookup (my-ip).


### Power Productivity Tools (Toggle `[5]` in `toggles`)
- **Port Inspector & Process Killer (`port` / `kill-port`):** Lists active listening TCP ports with Process Name, PID, and RAM usage (`port 3000`), or terminates a locked port safely with `Y/N` confirmation (`kill-port 3000`).
- **Safe Disk & Cache Cleaner (`sweep` / `clean-temp`):** Calculates reclaimable space across Windows User Temp and optional developer caches (`sweep -IncludeDevCaches` for `npm`/`pip`) before cleaning safely.
- **Smart Archive Extractor (`extract` / `x`):** Extracts `.zip`, `.tar`, `.gz`, `.tgz`, or `.7z` archives into a clean subfolder with one command (`extract archive.zip`).
- **System & Hardware Health Snapshot (`sysinfo` / `health`):** Displays device OEM, Windows build, CPU load, RAM used/free, free drive space, battery charge/status, uptime, and local IPv4 address.
- **Directory Bookmarks Jumper (`jump` / `j`):** Saves frequent folder shortcuts (`j -Save dev`) and jumps straight to them from anywhere (`j dev`), persisted in `~/.sysup/bookmarks.json`.

[↑ Back to Top](#table-of-contents)

---

## 2. Key Safety & Recovery Features

- **Zero Blind Installs:** Never runs winget upgrade --all automatically. Every update batch displays exact Current -> Available versions and requires explicit Y/N confirmation.
- **Dynamic OEM Detection & Driver Guard:** Detects your PC manufacturer (Dell, HP, Lenovo, ASUS, Acer, MSI, Microsoft Surface, or custom desktop) via Win32_ComputerSystem, flags OEM-sensitive Camera, USB, Biometric, Firmware, and OtherHardware drivers with [CAUTION: OEM Sensitive], excludes them from `all`, and launches an interactive safety advisory.
- **Pre-Flight Health Checks:** Checks free disk space on your system drive (>= 2.0 GB) and inspects Windows pending-reboot registry keys (CBS, WindowsUpdate, PendingFileRenameOperations), blocking driver installs if Windows is waiting for a restart.
- **Automatic Checkpoints & Atomic Logs:** Creates a Windows System Restore Point (when run as Administrator) before updates and atomically writes all state/config files via .tmp swap files so crashes never corrupt state.
- **Smart Exit-Code Handling:** Cleanly reports Success, Reboot Required (3010/1641), Hash Mismatch (-1978335215), and Already Latest.

[↑ Back to Top](#table-of-contents)

---

## 3. System Requirements

- **OS:** Windows 10 (1809+) or Windows 11
- **Shell:** Windows PowerShell 5.1 or PowerShell 7+
- **Built-in Tools:** Windows Package Manager (winget) and Windows Update service
- **Optional Runtimes:** `node`, `npm`, `rustup`, and wsl are automatically detected if installed and gracefully skipped if absent
- **Administrator Privileges:** Only required when installing Hardware Drivers or creating/deleting Windows System Restore Points

[↑ Back to Top](#table-of-contents)

---

## 4. Installation

### Option A: Full Suite Installation with Automatic Dependencies (Recommended)

install.ps1 automatically backs up $PROFILE, installs **Oh My Posh**, downloads and registers **CaskaydiaCove Nerd Font**, downloads all **123 Oh My Posh themes** to ~/.poshthemes, configures Windows Terminal's default font face, and injects the suite cleanly into $PROFILE:

```powershell
git clone https://github.com/ommedical/sysup.git
cd sysup
.\install.ps1
. $PROFILE
sysup
```

*(If PowerShell blocks local scripts on a fresh Windows setup, run Set-ExecutionPolicy -Scope CurrentUser RemoteSigned once and repeat .\install.ps1.)*

### Option B: Install Code Only (Skip Oh My Posh & Font Downloads)

```powershell
.\install.ps1 -SkipDependencies
. $PROFILE
```

### Option C: Run Temporarily Without Modifying Profile

```powershell
. .\sysup.ps1
sysup
```

[↑ Back to Top](#table-of-contents)

---

## 5. Interactive Updater Menu (sysup)

Type sysup (or its aliases sysupdate / manage-dev) in any PowerShell window, or run sysup -Help:

- **[U] Update:** Select items by number (e.g. 1,3) or `all`, review the pre-install impact summary, and confirm Y/N.
- **[I] Ignore:** Hide noisy or self-updating items from future scans.
- **[M] Manage:** View your hidden/ignored list, add any Package/Driver ID manually, or un-ignore items.
- **[R] Rollback:** Open the Backups, Snapshots & Rollback Center to revert versions or clean old backups.
- **[C] Config:** Open the Feature Toggles & Theme Reset menu (sysup-config).
- **[P] Power:** Open the System Restart Center to reboot immediately, schedule a 60-second restart, or cancel a pending reboot.
- **[S] Scan:** Re-run a live network and system scan across all three groups.
- **[H] Help:** Display the plain-English guide and safety rules directly in your terminal.
- **[Q] Quit:** Exit sysup safely without modifying anything (pressing Enter also exits).

[↑ Back to Top](#table-of-contents)

---

## 6. Feature Toggles & Theme Reset (`toggles`)

Run `toggles` (or sysup-config, or press [C] inside sysup) anytime to toggle any terminal feature On or Off or reset your prompt theme:

- **[1] Auto History Deduplication (ch):** Toggle automatic startup duplicate removal and -HistoryNoDuplicates On/Off.
- **[2] Fish-Style Auto-Suggestions:** Toggle PSReadLine ListView predictions and MenuComplete On/Off.
- **[3] Oh My Posh Custom Prompt:** Toggle Oh My Posh On/Off (reverts cleanly to the standard PowerShell prompt when Off).
- **[5] Power Tools (port / sweep / x / sysinfo / j):** Toggle all 5 power tool aliases On/Off.
- **[4] Utility Aliases (`bf` / ip):** Toggle `backup-file` and my-ip global aliases On/Off.
- **[T] Open Live Theme Gallery:** Launch `theme` directly.
- **[R] Reset Theme to Default:** Restores the default kali theme (set-theme -Reset).
- **[D] Reset ALL Toggles to Factory Defaults:** Resets ~/.sysup/config.json to default settings.

[↑ Back to Top](#table-of-contents)

---

## 7. Paginated Live Theme Gallery (`theme`)

Run `theme` (or set-theme) to preview real rendered color snapshots of every theme in ~/.poshthemes:

- **[1–123] Apply Theme:** Enter any theme's number to apply it immediately and save it permanently to ~/.sysup/config.json.
- **[N] Next / [P] Prev:** Step through themes 8 per page (featured developer themes appear first, followed by A–Z).
- **[A] Show All:** Render all 123 live theme snapshots in one scrollable view (`theme` -All).
- **[F] Filter / [R] Reset:** Search themes live by keyword (e.g., kali, `tokyo`, minimal, dark, power).
- **[D] Default Theme:** Reset immediately to kali (`theme` -Reset or `theme` tokyo for direct switching).

[↑ Back to Top](#table-of-contents)

---

## 8. History Cleaner & File/IP Utilities (ch, `bf`, ip)

- **ch / clean-history:** Removes duplicate and blank entries from (Get-PSReadLineOption).HistorySavePath while keeping the newest occurrence of each command and printing stats.
- **`bf` <filename> / `backup-file`:** Creates an incremental timestamped copy in the current directory (e.g., `app_20261226_143000_01.py).
- **ip / my-ip:** Fetches and displays your current public IPv4 address.

[↑ Back to Top](#table-of-contents)

---

## 9. Power Productivity Tools (`port`, `sweep`, `x`, `sysinfo`, `j`)

All 5 power utilities can be toggled On or Off anytime via option `[5]` inside `toggles` (`sysup-config`).

### 1. Port Inspector & Process Killer (`port` / `kill-port`)
- **What it is for:** Inspecting active listening TCP ports and stopping stuck background servers.
- **Why use it:** Eliminates multi-step `netstat` + Task Manager lookups when a port like `3000` or `8080` is already in use.
- **How to use & Examples:**
```powershell
port                 # List all active listening TCP ports, PIDs, process names & RAM usage
port 3000            # Check specifically what is running on port 3000
kill-port 3000       # Safely terminate the process on port 3000 (asks Y/N first)
```

### 2. Safe Disk & Cache Cleaner (`sweep` / `clean-temp`)
- **What it is for:** Reclaiming disk space from Windows temporary files and package manager caches.
- **Why use it:** Calculates exact reclaimable MBs and prompts `Y/N` before cleaning, automatically skipping locked files in use.
- **How to use & Examples:**
```powershell
sweep                      # Scan and clean Windows User Temp (%TEMP%)
sweep -IncludeDevCaches    # Also clean npm and Python pip caches
clean-temp                 # Alias for sweep
```

### 3. Smart Archive Extractor (`extract` / `x`)
- **What it is for:** Unpacking compressed archives into a dedicated subfolder with one command.
- **Why use it:** Supports `.zip`, `.tar`, `.gz`, `.tgz`, and `.7z` without memorizing different CLI extraction flags or scattering files across your current folder.
- **How to use & Examples:**
```powershell
extract release.zip                 # Extracts into .\release\
x backup.tar.gz                     # Alias: extracts into .\backup\
extract archive.zip -Destination D:\Out
```

### 4. System & Hardware Health Snapshot (`sysinfo` / `health`)
- **What it is for:** Viewing a real-time diagnostic card of your PC hardware, OS build, and network status.
- **Why use it:** Shows OEM vendor, Windows build, CPU load, RAM used/free, C: free space, battery charge/status, uptime, and local IPv4 in under a second.
- **How to use & Examples:**
```powershell
sysinfo              # Display full system & hardware health card
health               # Alias for sysinfo
```

### 5. Directory Bookmarks Jumper (`jump` / `j`)
- **What it is for:** Saving short aliases for frequently visited folders and jumping to them from anywhere.
- **Why use it:** Saves typing long directory paths repeatedly; bookmarks persist in `~/.sysup/bookmarks.json`.
- **How to use & Examples:**
```powershell
j -Save dev          # Bookmark your current directory as 'dev'
j dev                # Jump straight to 'dev' from any folder
j                    # List all saved bookmarks
j -Remove dev        # Delete the 'dev' bookmark
```

[↑ Back to Top](#table-of-contents)

---
## 10. OEM Camera & USB Driver Protection

Generic or optional OtherHardware / system drivers from Windows Update can occasionally override laptop manufacturer customizations for webcams, IR/Windows Hello sensors, or USB controllers. When you select any driver tagged [CAUTION: OEM Sensitive], sysup pauses and presents an interactive advisory:

- **[1] Ignore & Hide (Recommended):** Permanently adds the driver ID to ~/.sysup/ignore.txt while continuing with any safe updates in your batch.
- **[2] Skip for Now:** Removes the sensitive driver from the current batch without hiding it permanently.
- **[3] Proceed Anyway:** Keeps the driver in the queue and creates a Windows System Restore Point before installing.

[↑ Back to Top](#table-of-contents)

---

## 11. Rollback, Snapshots & Backup Center (R)

Pressing R inside sysup inventories four recovery layers on your system:

1. **Recorded Update History (~/.sysup/history.json):** Rewinds `npm` (`npm` install -g npm@PREV_VER), restores previous Rust toolchains, attempts versioned winget downgrades (winget install --version PREV_VER), or launches Device Manager for drivers.
2. **Backed-Up Rust Toolchains (`rustup` toolchain list):** Switches your active default toolchain (`rustup` default) or uninstalls unused toolchains (`rustup` toolchain uninstall) while protecting your active default from accidental deletion.
3. **PowerShell Profile Backups ($PROFILE.bak*):** Restores a previous profile snapshot (saving your current profile first) or cleans up old .bak files.
4. **Windows System Restore Points (Get-ComputerRestorePoint):** Launches Windows System Restore (`rstrui.exe`) or removes old restore points (requires typing YES in all caps).

[↑ Back to Top](#table-of-contents)

---

## 12. State Files & Storage Locations

- **$PROFILE:** Loads the sysup terminal suite functions and aliases.
- **$PROFILE.bak:** Automatic backup of your profile created before installation.
- **~/.sysup/config.json:** Stores your On/Off feature toggles and active Oh My Posh theme path.
- **~/.sysup/ignore.txt:** Plain-text list of ignored winget package IDs and Driver:UPDATE_ID entries.
- **~/.sysup/history.json:** Rolling log of the last 50 updates (FromVersion -> ToVersion) for rollback.
- **~/.poshthemes/:** Local offline cache of all 123 official Oh My Posh .omp.json themes.

[↑ Back to Top](#table-of-contents)

---

## 13. Uninstallation

```powershell
# Remove suite from $PROFILE while keeping logs, config & themes
.\uninstall.ps1

# Remove suite AND delete ~/.sysup and ~/.poshthemes
.\uninstall.ps1 -PurgeData
```

[↑ Back to Top](#table-of-contents)

---

## 14. License

Released under the MIT License (see [LICENSE](LICENSE)).

[↑ Back to Top](#table-of-contents)






