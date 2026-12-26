# sysup - Safe, Interactive Windows, Driver & Developer Toolchain Updater

[![PowerShell CI](https://github.com/ommedical/sysup/actions/workflows/ci.yml/badge.svg)](https://github.com/ommedical/sysup/actions/workflows/ci.yml) [![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)](https://github.com/ommedical/sysup) [![PowerShell 5.1 and 7+](https://img.shields.io/badge/PowerShell-5.1%20%7C%207%2B-5391FE?logo=powershell&logoColor=white)](https://github.com/ommedical/sysup) [![Zero Dependencies](https://img.shields.io/badge/Dependencies-Zero-brightgreen)](https://github.com/ommedical/sysup) [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE) [![GitHub Stars](https://img.shields.io/github/stars/ommedical/sysup?style=flat)](https://github.com/ommedical/sysup/stargazers) [![Last Commit](https://img.shields.io/github/last-commit/ommedical/sysup)](https://github.com/ommedical/sysup/commits/main)

sysup is a zero-dependency PowerShell utility for Windows 10 and Windows 11 (compatible with both Windows PowerShell 5.1 and PowerShell 7+) that scans, reviews, updates, and rolls back your entire system from one unified terminal menu.

---

## Table of Contents

1. [What sysup Checks & Updates](#1-what-sysup-checks-updates)
2. [Key Safety & Recovery Features](#2-key-safety-recovery-features)
3. [System Requirements](#3-system-requirements)
4. [Installation](#4-installation)
5. [Usage & Interactive Menu Guide](#5-usage-interactive-menu-guide)
6. [OEM Camera & USB Driver Protection](#6-oem-camera-usb-driver-protection)
7. [Rollback, Snapshots & Backup Center (R)](#7-rollback-snapshots-backup-center-r)
8. [Safe Power & Restart Center (P)](#8-safe-power-restart-center-p)
9. [State Files & Storage Locations](#9-state-files-storage-locations)
10. [Uninstallation](#10-uninstallation)
11. [License](#11-license)

[↑ Back to Top](#table-of-contents)
---

## 1. What sysup Checks & Updates

sysup organizes pending updates into three clean, numbered groups:

- Group 1 - Developer Runtimes & Tools: Node.js (LTS), npm CLI, Rust (rustup / rustc / cargo), and WSL status.
- Group 2 - Windows Applications: All desktop and Microsoft Store apps tracked by winget (Current -> Available).
- Group 3 - Hardware Drivers: Official drivers from Windows Update via Microsoft.Update.Session COM API, matched with currently installed driver versions via Win32_PnPSignedDriver.


[↑ Back to Top](#table-of-contents)
---

## 2. Key Safety & Recovery Features

- Zero Blind Installs: Never runs winget upgrade --all automatically. Every update batch displays exact Current -> Available versions and requires explicit Y/N confirmation.
- Dynamic OEM Detection & Driver Guard: Detects your PC manufacturer (Dell, HP, Lenovo, ASUS, Acer, MSI, Microsoft Surface, or custom desktop) via Win32_ComputerSystem, flags OEM-sensitive Camera, USB, Biometric, Firmware, and OtherHardware drivers with [CAUTION: OEM Sensitive], excludes them from all, and launches an interactive safety advisory.
- Pre-Flight Health Checks: Checks free disk space on your system drive (>= 2.0 GB) and inspects Windows pending-reboot registry keys (CBS, WindowsUpdate, PendingFileRenameOperations), blocking driver installs if Windows is waiting for a restart.
- Automatic Checkpoints & Atomic Logs: Creates a Windows System Restore Point (when run as Administrator) before updates and atomically writes all version transitions to ~/.sysup/history.json via temporary .tmp swap files so crashes never corrupt state.
- Smart Exit-Code Handling: Cleanly reports Success, Reboot Required (3010/1641), Hash Mismatch (-1978335215, when a vendor updates an installer URL in place), and Already Latest.


[↑ Back to Top](#table-of-contents)
---

## 3. System Requirements

- OS: Windows 10 (1809+) or Windows 11
- Shell: Windows PowerShell 5.1 or PowerShell 7+
- Built-in Tools: Windows Package Manager (winget) and Windows Update service
- Optional Runtimes: node, npm, rustup, and wsl are automatically detected if installed and gracefully skipped if absent
- Administrator Privileges: Only required when installing Hardware Drivers or creating/deleting Windows System Restore Points


[↑ Back to Top](#table-of-contents)
---

## 4. Installation

### Option A: One-Step Profile Installation (Recommended)

    git clone https://github.com/ommedical/sysup.git
    cd sysup
    .\install.ps1
    . $PROFILE
    sysup

(If PowerShell blocks local scripts on a fresh Windows setup, run Set-ExecutionPolicy -Scope CurrentUser RemoteSigned once and repeat .\install.ps1.)

### Option B: Run Without Modifying Profile

        . .\sysup.ps1
    sysup


[↑ Back to Top](#table-of-contents)
---

## 5. Usage & Interactive Menu Guide

Type sysup (or its aliases sysupdate / manage-dev) in any PowerShell window, or run sysup -Help for the built-in plain-English quick reference:

- [U] Update   : Select items by number (e.g. 1,3) or all, review the pre-install impact summary, and confirm Y/N.
- [I] Ignore   : Hide noisy or self-updating items from future scans.
- [M] Manage   : View your hidden/ignored list, add any Package/Driver ID manually, or un-ignore items.
- [R] Rollback : Open the Backups, Snapshots & Rollback Center to revert versions or clean old backups.
- [P] Power    : Open the System Restart Center to reboot immediately, schedule a 60-second restart, or cancel a pending reboot.
- [S] Scan     : Re-run a live network and system scan across all three groups.
- [H] Help     : Display the layman-friendly guide and safety rules directly in your terminal.
- [Q] Quit     : Exit sysup safely without modifying anything (pressing Enter also exits).


[↑ Back to Top](#table-of-contents)
---

## 6. OEM Camera & USB Driver Protection

Generic or optional OtherHardware / system drivers from Windows Update can occasionally override laptop manufacturer customizations for webcams, IR/Windows Hello sensors, or USB controllers. When you select any driver tagged [CAUTION: OEM Sensitive], sysup pauses and presents an interactive advisory:

- [1] Ignore & Hide (Recommended): Permanently adds the driver ID to ~/.sysup/ignore.txt while continuing with any safe updates in your batch.
- [2] Skip for Now: Removes the sensitive driver from the current batch without hiding it permanently.
- [3] Proceed Anyway: Keeps the driver in the queue and creates a Windows System Restore Point before installing.


[↑ Back to Top](#table-of-contents)
---

## 7. Rollback, Snapshots & Backup Center (R)

Pressing R inventories four recovery layers on your system:

1. Recorded Update History (~/.sysup/history.json): Rewinds npm (npm install -g npm@PREV_VER), restores previous Rust toolchains, attempts versioned winget downgrades (winget install --version PREV_VER), or launches Device Manager for drivers.
2. Backed-Up Rust Toolchains (rustup toolchain list): Switches your active default toolchain (rustup default) or uninstalls unused toolchains (rustup toolchain uninstall) while protecting your active default from accidental deletion.
3. PowerShell Profile Backups ($PROFILE.bak*): Restores a previous profile snapshot (saving your current profile first) or cleans up old .bak files.
4. Windows System Restore Points (Get-ComputerRestorePoint): Launches Windows System Restore (rstrui.exe) or removes old restore points (requires typing YES in all caps).


[↑ Back to Top](#table-of-contents)
---

## 8. Safe Power & Restart Center (P)

sysup inspects Windows pending-reboot registry flags at startup and after every installation batch. Pressing P lets you:

- [1] Restart Now: Reboots immediately after Y/N confirmation.
- [2] Restart in 60s: Schedules a graceful 60-second countdown (shutdown /r /t 60) so you can save files and close editors.
- [3] Cancel Scheduled: Aborts an active countdown (shutdown /a).


[↑ Back to Top](#table-of-contents)
---

## 9. State Files & Storage Locations

- $PROFILE               : Stores the sysup function and sysupdate / manage-dev aliases
- $PROFILE.bak           : Automatic backup of your profile created before installation
- ~/.sysup/ignore.txt    : Plain-text list of ignored winget package IDs and Driver:UPDATE_ID entries
- ~/.sysup/history.json  : Rolling log of the last 50 updates (FromVersion -> ToVersion) for rollback


[↑ Back to Top](#table-of-contents)
---

## 10. Uninstallation

    .\uninstall.ps1


[↑ Back to Top](#table-of-contents)
---

## 11. License

Released under the MIT License (see LICENSE).









[↑ Back to Top](#table-of-contents)
