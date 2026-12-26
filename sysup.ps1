<#
.SYNOPSIS
    sysup - Safe, interactive Windows, Driver & Developer Toolchain Updater + Terminal Productivity Suite.
.DESCRIPTION
    Works across all Windows 10/11 PCs and OEMs (Dell, HP, Lenovo, ASUS, Acer, MSI, Surface, custom desktops)
    and supports both Windows PowerShell 5.1 and PowerShell 7+.
#>

$global:SysupStateDir   = Join-Path $HOME ".sysup"
$global:SysupConfigFile = Join-Path $global:SysupStateDir "config.json"
$global:PoshThemesDir   = Join-Path $HOME ".poshthemes"

if (-not (Test-Path $global:SysupStateDir)) {
    New-Item -ItemType Directory -Path $global:SysupStateDir -Force | Out-Null
}

function Get-SysupSuiteConfig {
    $defaultTheme = Join-Path $global:PoshThemesDir "kali.omp.json"
    $defaults = [ordered]@{
        AutoCleanHistory = $true
        AutoSuggestions  = $true
        OhMyPoshEnabled  = $true
        UtilityHelpers   = $true
        PowerTools       = $true
        ActiveThemePath  = $defaultTheme
    }
    if (-not (Test-Path $global:SysupConfigFile)) {
        $defaults | ConvertTo-Json -Depth 3 | Set-Content $global:SysupConfigFile -Encoding UTF8
        return [PSCustomObject]$defaults
    }
    try {
        $loaded = Get-Content $global:SysupConfigFile -Raw -ErrorAction Stop | ConvertFrom-Json
        foreach ($k in $defaults.Keys) {
            if ($null -eq $loaded.PSObject.Properties[$k]) {
                $loaded | Add-Member -NotePropertyName $k -NotePropertyValue $defaults[$k]
            }
        }
        return $loaded
    } catch {
        $defaults | ConvertTo-Json -Depth 3 | Set-Content $global:SysupConfigFile -Encoding UTF8
        return [PSCustomObject]$defaults
    }
}

function Save-SysupSuiteConfig([PSCustomObject]$Config) {
    $tmp = "$global:SysupConfigFile.tmp"
    $Config | ConvertTo-Json -Depth 3 | Set-Content -Path $tmp -Encoding UTF8 -Force
    Move-Item -Path $tmp -Destination $global:SysupConfigFile -Force
}

$global:SysupConfig = Get-SysupSuiteConfig
$global:PoshActiveConfig = $global:SysupConfig.ActiveThemePath

function backup-file {
    param([string]$file = "sample.py")
    if (-not (Test-Path $file)) { Write-Host "File not found: $file" -ForegroundColor Red; return }
    $baseName  = [System.IO.Path]::GetFileNameWithoutExtension($file)
    $extension = [System.IO.Path]::GetExtension($file)
    $dateStr   = Get-Date -Format 'yyyyMMdd_HHmmss'
    $pattern   = "$baseName" + "_\d{8}_\d{6}_(\d+)" + [regex]::Escape($extension) + "$"
    $existing  = Get-ChildItem -File | Where-Object { $_.Name -match $pattern }
    $version   = 1
    if ($existing) {
        $versions = $existing | ForEach-Object { [int]($_.Name -replace ".*_(\d+)$([regex]::Escape($extension))", '$1') }
        $version = ($versions | Measure-Object -Maximum).Maximum + 1
    }
    $newName = "$baseName`_$dateStr`_$($version.ToString("00"))$extension"
    if ($newName -eq $file) { Write-Host "Cannot overwrite original file" -ForegroundColor Red; return }
    Copy-Item $file $newName
    Write-Host "Created: $newName" -ForegroundColor Green
}

function my-ip {
    try { (Invoke-WebRequest -Uri ("https://api." + "ipify.org") -UseBasicParsing -TimeoutSec 8).Content }
    catch { Write-Host "Unable to fetch public IP (check internet connection)." -ForegroundColor Yellow }
}

if ($global:SysupConfig.UtilityHelpers) {
    Set-Alias -Name bf -Value backup-file -Scope Global -ErrorAction SilentlyContinue
    Set-Alias -Name ip -Value my-ip -Scope Global -ErrorAction SilentlyContinue
}

function clean-history {
    param([switch]$Quiet)
    if (-not (Get-Module -Name PSReadLine)) { return }
    $historyPath = (Get-PSReadLineOption).HistorySavePath
    if (-not $historyPath -or -not (Test-Path $historyPath)) {
        if (-not $Quiet) { Write-Host "History file not found." -ForegroundColor Yellow }
        return
    }
    try {
        $lines = @(Get-Content $historyPath -ErrorAction Stop)
        $totalBefore = $lines.Count
        [array]::Reverse($lines)
        $seen = [System.Collections.Generic.HashSet[string]]::new()
        $uniqueNewest = @(foreach ($line in $lines) {
            if (-not [string]::IsNullOrWhiteSpace($line) -and $seen.Add($line)) { $line }
        })
        [array]::Reverse($uniqueNewest)
        $removed = $totalBefore - $uniqueNewest.Count
        if ($removed -gt 0) {
            $tmp = "$historyPath.tmp"
            $uniqueNewest | Set-Content -Path $tmp -Encoding UTF8 -Force
            Move-Item -Path $tmp -Destination $historyPath -Force
        }
        if (-not $Quiet) {
            Write-Host "History Stats: Kept $($uniqueNewest.Count) unique commands (Removed $removed duplicates/blanks)." -ForegroundColor Green
        }
    } catch {
        if (-not $Quiet) { Write-Host "Could not clean history file: $($_.Exception.Message)" -ForegroundColor Yellow }
    }
}

Set-Alias -Name ch -Value clean-history -Scope Global -ErrorAction SilentlyContinue

function Apply-SysupReadLineSettings {
    param([PSCustomObject]$Cfg)
    if (-not (Get-Module -Name PSReadLine)) { return }
    try {
        if ($Cfg.AutoCleanHistory) {
            Set-PSReadLineOption -HistoryNoDuplicates -ErrorAction SilentlyContinue
            clean-history -Quiet
        } else {
            Set-PSReadLineOption -HistoryNoDuplicates:$false -ErrorAction SilentlyContinue
        }
        if ($Cfg.AutoSuggestions) {
            Set-PSReadLineOption -PredictionSource HistoryAndPlugin -ErrorAction SilentlyContinue
            Set-PSReadLineOption -PredictionViewStyle ListView -ErrorAction SilentlyContinue
            Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete -ErrorAction SilentlyContinue
            Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward -ErrorAction SilentlyContinue
            Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward -ErrorAction SilentlyContinue
        } else {
            Set-PSReadLineOption -PredictionSource None -ErrorAction SilentlyContinue
            Set-PSReadLineKeyHandler -Key Tab -Function Complete -ErrorAction SilentlyContinue
            Set-PSReadLineKeyHandler -Key UpArrow -Function PreviousHistory -ErrorAction SilentlyContinue
            Set-PSReadLineKeyHandler -Key DownArrow -Function NextHistory -ErrorAction SilentlyContinue
        }
    } catch {}
}

Apply-SysupReadLineSettings -Cfg $global:SysupConfig

function Reset-DefaultPrompt {
    function global:prompt {
        "PS $($executionContext.SessionState.Path.CurrentLocation)$('>' * ($nestedPromptLevel + 1)) "
    }
}

function Apply-SysupPromptTheme {
    param([PSCustomObject]$Cfg)
    if (-not $Cfg.OhMyPoshEnabled -or -not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        Reset-DefaultPrompt
        return
    }
    $themePath = $Cfg.ActiveThemePath
    if (-not $themePath -or -not (Test-Path $themePath)) {
        $fallback = Join-Path $global:PoshThemesDir "kali.omp.json"
        if (Test-Path $fallback) {
            $themePath = $fallback
            $Cfg.ActiveThemePath = $fallback
            Save-SysupSuiteConfig $Cfg
        } else {
            Reset-DefaultPrompt
            return
        }
    }
    try {
        $global:PoshActiveConfig = $themePath
        oh-my-posh init pwsh --config $themePath | Invoke-Expression
    } catch {
        Reset-DefaultPrompt
    }
}

function set-theme {
    param([string]$ThemeName, [int]$PageSize = 8, [switch]$All, [switch]$Reset)
    $cfg = Get-SysupSuiteConfig
    if ($Reset) {
        $defaultFile = Join-Path $global:PoshThemesDir "kali.omp.json"
        $cfg.OhMyPoshEnabled = $true
        $cfg.ActiveThemePath = $defaultFile
        Save-SysupSuiteConfig $cfg
        Apply-SysupPromptTheme -Cfg $cfg
        Write-Host "Reset Oh My Posh theme to default ('kali')." -ForegroundColor Green
        return
    }
    if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue) -or -not (Test-Path $global:PoshThemesDir)) {
        Write-Host "Oh My Posh or themes folder missing. Run install.ps1 first." -ForegroundColor Yellow
        return
    }
    $featuredNames = @("kali","catppuccin_mocha","tokyo","atomic","clean-detailed","jandedobbeleer","powerlevel10k_rainbow","agnoster","dracula","nordtron","night-owl","onehalf.minimal","peru")
    $allRawFiles   = @(Get-ChildItem "$global:PoshThemesDir\*.omp.json" -ErrorAction SilentlyContinue | Sort-Object BaseName)
    if ($allRawFiles.Count -eq 0) { Write-Host "No .omp.json themes found in $global:PoshThemesDir. Run install.ps1 first." -ForegroundColor Yellow; return }
    $featuredFiles = @($featuredNames | ForEach-Object { $n = $_; $allRawFiles | Where-Object { ($_.BaseName -replace '\.omp$', '') -eq $n } })
    $otherFiles    = @($allRawFiles | Where-Object { ($_.BaseName -replace '\.omp$', '') -notin $featuredNames })
    $catalog       = @($featuredFiles + $otherFiles)

    if ($ThemeName) {
        $match = $catalog | Where-Object { ($_.BaseName -replace '\.omp$', '') -eq $ThemeName } | Select-Object -First 1
        if (-not $match) { Write-Host "Theme '$ThemeName' not found." -ForegroundColor Yellow; return }
        $selectedFile = $match
    } else {
        $filteredList = @($catalog); $page = 0; $showAllMode = [bool]$All; $searchFilter = ""; $selectedFile = $null
        while ($true) {
            $totalItems = $filteredList.Count
            if ($totalItems -eq 0) { $filteredList = @($catalog); $searchFilter = ""; $page = 0; continue }
            $totalPages = if ($showAllMode) { 1 } else { [Math]::Ceiling($totalItems / $PageSize) }
            if ($page -ge $totalPages) { $page = $totalPages - 1 }
            if ($page -lt 0) { $page = 0 }
            $startIdx = if ($showAllMode) { 0 } else { $page * $PageSize }
            $endIdx   = if ($showAllMode) { $totalItems - 1 } else { [Math]::Min($startIdx + $PageSize - 1, $totalItems - 1) }

            $prevEncoding  = [Console]::OutputEncoding
            [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
            $prevSessionId = $env:POSH_SESSION_ID
            $env:POSH_SESSION_ID = ""

            Clear-Host
            Write-Host "================ OH MY POSH THEME GALLERY ($totalItems Themes) ================" -ForegroundColor Cyan
            Write-Host ("Page {0} of {1} (Items {2}-{3} of {4})" -f ($page + 1), $totalPages, ($startIdx + 1), ($endIdx + 1), $totalItems) -ForegroundColor DarkGray
            Write-Host ""
            for ($i = $startIdx; $i -le $endIdx; $i++) {
                $file = $filteredList[$i]
                $cleanName = $file.BaseName -replace '\.omp$', ''
                $isCurrent = ($file.FullName -eq $cfg.ActiveThemePath)
                $activeTag = if ($isCurrent) { " [ACTIVE]" } else { "" }
                $rawPrompt = (oh-my-posh print primary --config $file.FullName --shell pwsh --pwd $PWD 2>$null) -join "`n"
                $cleanAnsi = $rawPrompt -replace '%\{', '' -replace '%\}', ''
                Write-Host ("[{0,3}] {1}{2}" -f ($i + 1), $cleanName, $activeTag) -ForegroundColor $(if ($isCurrent) { "Green" } else { "Cyan" })
                [Console]::WriteLine($cleanAnsi + "`e[0m")
                Write-Host ""
            }
            $env:POSH_SESSION_ID = $prevSessionId
            [Console]::OutputEncoding = $prevEncoding

            Write-Host "Options: [1-$totalItems] Apply | [N] Next | [P] Prev | [A] All | [F] Filter | [R] Reset | [D] Default Theme | [Enter] Quit" -ForegroundColor Yellow
            $inputVal = (Read-Host "Choice").Trim()
            if ([string]::IsNullOrWhiteSpace($inputVal)) { return }
            if ($inputVal -match "^\d+$" -and [int]$inputVal -ge 1 -and [int]$inputVal -le $totalItems) {
                $selectedFile = $filteredList[[int]$inputVal - 1]; break
            }
            switch -Regex ($inputVal.ToUpper()) {
                "^N$" { $showAllMode = $false; if ($page + 1 -lt $totalPages) { $page++ } else { $page = 0 } }
                "^P$" { $showAllMode = $false; if ($page -gt 0) { $page-- } else { $page = $totalPages - 1 } }
                "^A$" { $showAllMode = $true }
                "^F$" { $q = (Read-Host "Keyword").Trim(); if ($q) { $searchFilter = $q; $filteredList = @($catalog | Where-Object { ($_.BaseName -replace '\.omp$', '') -like "*$q*" }); $page = 0; $showAllMode = $false } }
                "^R$" { $filteredList = @($catalog); $searchFilter = ""; $page = 0; $showAllMode = $false }
                "^D$" { $selectedFile = Get-Item (Join-Path $global:PoshThemesDir "kali.omp.json") -ErrorAction SilentlyContinue; if ($selectedFile) { break } }
            }
            if ($selectedFile) { break }
        }
    }
    $cfg.OhMyPoshEnabled = $true
    $cfg.ActiveThemePath = $selectedFile.FullName
    Save-SysupSuiteConfig $cfg
    Apply-SysupPromptTheme -Cfg $cfg
    Write-Host "Switched to '$(($selectedFile.BaseName -replace '\.omp$', ''))' and saved!" -ForegroundColor Green
}

Set-Alias -Name theme -Value set-theme -Scope Global -ErrorAction SilentlyContinue

function sysup-config {
    while ($true) {
        $cfg = Get-SysupSuiteConfig
        $curThemeName = if ($cfg.ActiveThemePath) { [System.IO.Path]::GetFileNameWithoutExtension($cfg.ActiveThemePath) -replace '\.omp$', '' } else { "None" }
        Write-Host ""
        Write-Host "============ SYSUP TERMINAL SUITE FEATURE TOGGLES ============" -ForegroundColor Cyan
        Write-Host ("  [1] Auto History Deduplication (ch)   : {0}" -f $(if ($cfg.AutoCleanHistory) { "ON" } else { "OFF" })) -ForegroundColor $(if ($cfg.AutoCleanHistory) { "Green" } else { "DarkGray" })
        Write-Host ("  [2] Fish-Style Auto-Suggestions       : {0}" -f $(if ($cfg.AutoSuggestions) { "ON" } else { "OFF" })) -ForegroundColor $(if ($cfg.AutoSuggestions) { "Green" } else { "DarkGray" })
        Write-Host ("  [3] Oh My Posh Custom Prompt          : {0}" -f $(if ($cfg.OhMyPoshEnabled) { "ON ($curThemeName)" } else { "OFF" })) -ForegroundColor $(if ($cfg.OhMyPoshEnabled) { "Green" } else { "DarkGray" })
        Write-Host ("  [4] Utility Aliases (bf / ip)         : {0}" -f $(if ($cfg.UtilityHelpers) { "ON" } else { "OFF" })) -ForegroundColor $(if ($cfg.UtilityHelpers) { "Green" } else { "DarkGray" })
        Write-Host ("  [5] Power Tools (port/sweep/x/sysinfo/j): {0}" -f $(if ($cfg.PowerTools) { "ON" } else { "OFF" })) -ForegroundColor $(if ($cfg.PowerTools) { "Green" } else { "DarkGray" })
        Write-Host "  [T] Open Theme Gallery   [R] Reset Default Theme   [D] Factory Reset   [Enter] Exit" -ForegroundColor Yellow
        $pick = (Read-Host "Choice").Trim().ToUpper()
        if ([string]::IsNullOrWhiteSpace($pick)) { return }
        switch ($pick) {
            "1" { $cfg.AutoCleanHistory = -not $cfg.AutoCleanHistory; Save-SysupSuiteConfig $cfg; Apply-SysupReadLineSettings -Cfg $cfg }
            "2" { $cfg.AutoSuggestions  = -not $cfg.AutoSuggestions;  Save-SysupSuiteConfig $cfg; Apply-SysupReadLineSettings -Cfg $cfg }
            "3" { $cfg.OhMyPoshEnabled  = -not $cfg.OhMyPoshEnabled;  Save-SysupSuiteConfig $cfg; Apply-SysupPromptTheme -Cfg $cfg }
            "4" {
                $cfg.UtilityHelpers = -not $cfg.UtilityHelpers; Save-SysupSuiteConfig $cfg
                if ($cfg.UtilityHelpers) { Set-Alias -Name bf -Value backup-file -Scope Global; Set-Alias -Name ip -Value my-ip -Scope Global }
                else { Remove-Item Alias:\bf, Alias:\ip -ErrorAction SilentlyContinue }
            }
            "5" { $cfg.PowerTools = -not $cfg.PowerTools; Save-SysupSuiteConfig $cfg; Register-SysupPowerTools -Enable ([bool]$cfg.PowerTools) }
            "T" { set-theme }
            "R" { set-theme -Reset }
            "D" {
                if ((Read-Host "Reset all toggles & theme to defaults? (Y/N)").Trim() -match "^(y|yes)$") {
                    Remove-Item $global:SysupConfigFile -Force -ErrorAction SilentlyContinue
                    $fresh = Get-SysupSuiteConfig
                    Apply-SysupReadLineSettings -Cfg $fresh
                    Apply-SysupPromptTheme -Cfg $fresh
                    Write-Host "Reset complete." -ForegroundColor Green
                }
            }
        }
    }
}

Set-Alias -Name toggles -Value sysup-config -Scope Global -ErrorAction SilentlyContinue
Apply-SysupPromptTheme -Cfg $global:SysupConfig

function sysup {
    [CmdletBinding()]
    param(
        [switch]$Help
    )

    $ErrorActionPreference = "Stop"

    # --- Detect System Manufacturer Dynamically ---
    $oemVendor = try {
        (Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).Manufacturer.Trim()
    } catch { "OEM" }
    if ([string]::IsNullOrWhiteSpace($oemVendor)) { $oemVendor = "OEM" }

    $oemToolHint = switch -Regex ($oemVendor) {
        "Lenovo"     { "Lenovo Vantage" }
        "Dell"       { "Dell Command | Update / SupportAssist" }
        "HP|Hewlett" { "HP Support Assistant" }
        "ASUS"       { "MyASUS" }
        "Acer"       { "Acer Care Center" }
        "MSI"        { "MSI Center" }
        "Microsoft"  { "Surface App / Windows Update" }
        default      { "your PC manufacturer official support utility" }
    }

    # --- Safe State Directory & Atomic File Helpers ---
    $stateDir    = Join-Path $HOME ".sysup"
    $ignoreFile  = Join-Path $stateDir "ignore.txt"
    $historyFile = Join-Path $stateDir "history.json"

    if (-not (Test-Path $stateDir)) { New-Item -ItemType Directory -Path $stateDir -Force | Out-Null }
    if (-not (Test-Path $ignoreFile)) { "" | Set-Content $ignoreFile -Encoding UTF8 }
    if (-not (Test-Path $historyFile)) { "[]" | Set-Content $historyFile -Encoding UTF8 }

    function Write-AtomicFile([string]$Path, [string]$Content) {
        $tmp = "$Path.tmp"
        $Content | Set-Content -Path $tmp -Encoding UTF8 -Force
        Move-Item -Path $tmp -Destination $Path -Force
    }

    function Get-IgnoreList {
        $lines = @(Get-Content $ignoreFile -ErrorAction SilentlyContinue)
        $clean = [System.Collections.Generic.List[string]]::new()
        foreach ($l in $lines) {
            if (-not [string]::IsNullOrWhiteSpace($l)) { $clean.Add($l.Trim()) }
        }
        return ,$clean.ToArray()
    }

    function Save-IgnoreList([string[]]$Items) {
        $unique = @($Items | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | ForEach-Object { $_.Trim() } | Select-Object -Unique)
        Write-AtomicFile -Path $ignoreFile -Content ($unique -join [Environment]::NewLine)
    }

    function Get-UpdateHistory {
        try {
            $json = Get-Content $historyFile -Raw -ErrorAction SilentlyContinue
            if ([string]::IsNullOrWhiteSpace($json)) { return ,@() }
            $parsed = $json | ConvertFrom-Json
            return ,@($parsed)
        } catch {
            Write-Host "  [WARN] History file was unreadable; resetting backup log safely." -ForegroundColor Yellow
            Write-AtomicFile -Path $historyFile -Content "[]"
            return ,@()
        }
    }

    function Save-UpdateHistory([object[]]$Entries) {
        if (-not $Entries -or $Entries.Count -eq 0) {
            Write-AtomicFile -Path $historyFile -Content "[]"
        } else {
            Write-AtomicFile -Path $historyFile -Content ($Entries | ConvertTo-Json -Depth 5)
        }
    }

    function Add-HistoryEntry([PSCustomObject]$Entry) {
        $hist = [System.Collections.Generic.List[object]]::new()
        foreach ($h in (Get-UpdateHistory)) { $hist.Add($h) }
        $hist.Insert(0, $Entry)
        if ($hist.Count -gt 50) { $hist.RemoveRange(50, $hist.Count - 50) }
        Save-UpdateHistory $hist.ToArray()
    }

    function Test-IsAdmin {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        return ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    }

    function Get-PendingRebootReasons {
        $reasons = [System.Collections.Generic.List[string]]::new()
        if (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending") {
            $reasons.Add("Windows Component Servicing (CBS)")
        }
        if (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired") {
            $reasons.Add("Windows Update / Driver Install")
        }
        try {
            $pfro = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
            if ($pfro.PendingFileRenameOperations) {
                $reasons.Add("Pending File Rename Operations")
            }
        } catch {}
        return ,$reasons.ToArray()
    }

    function Invoke-RestartMenu([string[]]$Reasons) {
        Write-Host ""
        Write-Host "================ SYSTEM RESTART CENTER ================" -ForegroundColor Yellow
        if ($Reasons -and $Reasons.Count -gt 0) {
            Write-Host "Pending Restart Triggered By:" -ForegroundColor White
            $Reasons | ForEach-Object { Write-Host "  * $_" -ForegroundColor Gray }
        } else {
            Write-Host "No pending system restart flags detected, or a manual reboot was requested." -ForegroundColor Gray
        }

        Write-Host ""
        Write-Host "Choose a safe restart option:" -ForegroundColor Yellow
        Write-Host "  [1] Restart Now        - Reboots Windows immediately (save your open files first!)" -ForegroundColor Yellow
        Write-Host "  [2] Restart in 60s     - Gives you 1 minute to close open apps/editors safely" -ForegroundColor Yellow
        Write-Host "  [3] Cancel Scheduled   - Cancels a pending 60-second timed restart" -ForegroundColor Yellow
        Write-Host "  [Enter] Restart Later  - Return to sysup without restarting" -ForegroundColor Yellow

        Write-Host ""
        $rChoice = (Read-Host "Restart Choice").Trim()
        switch ($rChoice) {
            "1" {
                if ((Read-Host "Confirm IMMEDIATE PC restart? Make sure all work is saved! (Y/N)").Trim() -match "^(y|yes)$") {
                    Write-Host "Restarting Windows now..." -ForegroundColor Cyan
                    Restart-Computer -Force
                } else {
                    Write-Host "  [CANCELLED] Restart aborted." -ForegroundColor DarkYellow
                }
            }
            "2" {
                if ((Read-Host "Schedule PC restart in 60 seconds? (Y/N)").Trim() -match "^(y|yes)$") {
                    shutdown.exe /r /t 60 /c "sysup: Restarting Windows in 60 seconds to finish applying updates."
                    Write-Host "  [SCHEDULED] Windows will restart in 60 seconds. Run shutdown /a or option [3] to abort." -ForegroundColor Green
                } else {
                    Write-Host "  [CANCELLED] Scheduled restart aborted." -ForegroundColor DarkYellow
                }
            }
            "3" {
                shutdown.exe /a 2>$null
                if ($LASTEXITCODE -eq 0) { Write-Host "  [ABORTED] Scheduled Windows restart has been cancelled." -ForegroundColor Green }
                else { Write-Host "  [INFO] No scheduled shutdown was active." -ForegroundColor DarkGray }
            }
            default {
                Write-Host "  [POSTPONED] Continuing without restart." -ForegroundColor DarkGray
            }
        }
    }

    function Show-PlainHelp {
        Write-Host ""
        Write-Host "==================== SYSUP USER GUIDE ====================" -ForegroundColor Cyan
        Write-Host "What is sysup? A safe control panel that checks for updates across:" -ForegroundColor White
        Write-Host "  1. Developer Tools : Node.js, npm, Rust, and WSL (if installed)" -ForegroundColor Gray
        Write-Host "  2. Windows Apps    : Programs installed via Winget / Microsoft Store" -ForegroundColor Gray
        Write-Host "  3. Hardware Drivers: Official graphics, Wi-Fi, audio & chipset drivers" -ForegroundColor Gray

        Write-Host ""
        Write-Host "Menu Options Explained:" -ForegroundColor Yellow
        Write-Host "  [U] Update   -> Pick specific items (e.g. 1,2) or all to install." -ForegroundColor White
        Write-Host "                  Shows Current -> Available versions, warns on OEM-sensitive" -ForegroundColor Gray
        Write-Host "                  drivers (Camera/USB/System), and asks Y/N before running." -ForegroundColor Gray
        Write-Host "  [I] Ignore   -> Hides updates you do not want right now so scans stay clean." -ForegroundColor White
        Write-Host "  [M] Manage   -> View your hidden/ignored list, add an ID, or un-ignore items." -ForegroundColor White
        Write-Host "  [R] Rollback -> Full Backup & Recovery Center: view all backed-up versions," -ForegroundColor White
        Write-Host "                  restore/downgrade apps, switch/remove old Rust toolchains," -ForegroundColor Gray
        Write-Host "                  restore/clean profile backups, or manage System Restore Points." -ForegroundColor Gray
        Write-Host "  [C] Config   -> Toggle terminal features On/Off (History Cleaner, Auto-Suggestions," -ForegroundColor White
        Write-Host "                  Oh My Posh Prompt, Utility Aliases) or reset theme to default." -ForegroundColor Gray
        Write-Host "  [P] Power    -> Safe Restart Center: restart immediately, schedule a 60-second" -ForegroundColor White
        Write-Host "                  graceful reboot, or cancel a scheduled restart." -ForegroundColor Gray
        Write-Host "  [S] Scan     -> Refreshes the list by checking the internet again." -ForegroundColor White
        Write-Host "  [H] Help     -> Shows this plain-English guide anytime." -ForegroundColor White
        Write-Host "  [Q] Quit     -> Closes sysup safely without making any changes." -ForegroundColor White

        Write-Host ""
        Write-Host "OEM Camera / USB Driver Protection ($oemVendor):" -ForegroundColor Magenta
        Write-Host "  * Generic Windows Update drivers for Camera, USB, Biometrics, or OtherHardware" -ForegroundColor Gray
        Write-Host "    can override factory hardware hooks on laptops and desktops." -ForegroundColor Gray
        Write-Host "  * sysup tags these as [CAUTION: OEM Sensitive], excludes them from all," -ForegroundColor Gray
        Write-Host "    and lets you [1] Ignore & Hide, [2] Skip for Now, or [3] Proceed Anyway." -ForegroundColor Gray
        Write-Host "==========================================================" -ForegroundColor Cyan
        Write-Host ""
    }

    function Select-FromList($list, $promptText, [switch]$AllowAll) {
        $items = @($list)
        $hint = if ($AllowAll) { "type numbers like 1,2 or all, or press Enter to go back" } else { "type numbers like 1,2, or press Enter to go back" }
        $rawIn = (Read-Host "$promptText ($hint)").Trim()
        if ([string]::IsNullOrWhiteSpace($rawIn)) { return ,@() }
        if ($AllowAll -and ($rawIn -match "^(all|a)$")) {
            $safeItems = @($items | Where-Object { -not $_.IsSensitive })
            if ($safeItems.Count -lt $items.Count) {
                Write-Host "  [SAFETY GUARD] Excluded OEM-sensitive driver(s) from all. Pick them by number if you still wish to review them." -ForegroundColor Yellow
            }
            return ,$safeItems
        }

        $picked = [System.Collections.Generic.List[object]]::new()
        foreach ($tok in ($rawIn -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })) {
            if ($tok -match "^\d+$" -and ([int]$tok -ge 1) -and ([int]$tok -le $items.Count)) {
                $obj = $items[[int]$tok - 1]
                if ($obj -notin $picked) { $picked.Add($obj) }
            } else {
                Write-Host "  [SKIP] $tok is not a valid number from the list." -ForegroundColor Yellow
            }
        }
        return ,$picked.ToArray()
    }

    function Invoke-RollbackMenu {
        while ($true) {
            Write-Host ""
            Write-Host "============ BACKUPS, SNAPSHOTS & ROLLBACK CENTER ============" -ForegroundColor Magenta
            $inventory = [System.Collections.Generic.List[PSCustomObject]]::new()
            $idx = 1

            $history = Get-UpdateHistory
            Write-Host ""
            Write-Host "  --- [A] Recorded Update History ($($history.Count) entries) ---" -ForegroundColor Cyan
            if ($history.Count -eq 0) {
                Write-Host "  (No updates recorded yet)" -ForegroundColor DarkGray
            } else {
                for ($i = 0; $i -lt $history.Count; $i++) {
                    $h = $history[$i]
                    $entryObj = [PSCustomObject]@{
                        Kind = "History"; RawIndex = $i; Title = "$($h.Name) ($($h.FromVersion) -> $($h.ToVersion))"
                        Detail = "$($h.Timestamp) | $($h.Type)"; Data = $h; Protected = $false
                    }
                    $inventory.Add($entryObj)
                    Write-Host ("  [{0}] {1} | {2} : {3} -> {4} [{5}]" -f $idx, $h.Timestamp, $h.Name, $h.FromVersion, $h.ToVersion, $h.Type)
                    $idx++
                }
            }

            if (Get-Command rustup -ErrorAction SilentlyContinue) {
                $tcLines = @(rustup toolchain list 2>$null | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
                Write-Host ""
                Write-Host "  --- [B] Backed-Up Rust Toolchains ($($tcLines.Count) installed) ---" -ForegroundColor Cyan
                if ($tcLines.Count -eq 0) {
                    Write-Host "  (None)" -ForegroundColor DarkGray
                } else {
                    foreach ($tc in $tcLines) {
                        $tcClean = $tc.Trim()
                        $isDefault = $tcClean -match "\((active,\s*)?default\)"
                        $tcName = ($tcClean -replace "\s*\(.*\)$", "").Trim()
                        $tcObj = [PSCustomObject]@{
                            Kind = "RustToolchain"; RawIndex = -1; Title = $tcClean
                            Detail = if ($isDefault) { "Active Default Toolchain" } else { "Inactive / Previous Version" }
                            Data = $tcName; Protected = $isDefault
                        }
                        $inventory.Add($tcObj)
                        $tag = if ($isDefault) { " [ACTIVE DEFAULT]" } else { " [BACKUP]" }
                        Write-Host ("  [{0}] {1}{2}" -f $idx, $tcClean, $tag) -ForegroundColor $(if ($isDefault) { "Green" } else { "White" })
                        $idx++
                    }
                }
            }

            $profDir = Split-Path $PROFILE -Parent
            $profName = Split-Path $PROFILE -Leaf
            $bakFiles = @(Get-ChildItem -Path $profDir -Filter "$profName.bak*" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
            Write-Host ""
            Write-Host "  --- [C] PowerShell Profile Backups ($($bakFiles.Count) file(s)) ---" -ForegroundColor Cyan
            if ($bakFiles.Count -eq 0) {
                Write-Host "  (No profile backup files found)" -ForegroundColor DarkGray
            } else {
                foreach ($bf in $bakFiles) {
                    $sizeKB = [Math]::Round($bf.Length / 1KB, 1)
                    $bfObj = [PSCustomObject]@{
                        Kind = "ProfileBackup"; RawIndex = -1; Title = $bf.Name
                        Detail = "$($bf.LastWriteTime.ToString('yyyy-MM-dd HH:mm')) ($sizeKB KB)"
                        Data = $bf.FullName; Protected = $false
                    }
                    $inventory.Add($bfObj)
                    Write-Host ("  [{0}] {1} ({2} KB, saved {3})" -f $idx, $bf.Name, $sizeKB, $bf.LastWriteTime.ToString("yyyy-MM-dd HH:mm"))
                    $idx++
                }
            }

            $rpList = @()
            try {
                $rpList = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Sort-Object SequenceNumber -Descending)
            } catch {}
            Write-Host ""
            Write-Host "  --- [D] Windows System Restore Points ($($rpList.Count) snapshot(s)) ---" -ForegroundColor Cyan
            if ($rpList.Count -eq 0) {
                Write-Host "  (None found or requires Administrator rights to query)" -ForegroundColor DarkGray
            } else {
                foreach ($rp in $rpList) {
                    $rpTime = try { [Management.ManagementDateTimeConverter]::ToDateTime($rp.CreationTime).ToString("yyyy-MM-dd HH:mm") } catch { $rp.CreationTime }
                    $rpObj = [PSCustomObject]@{
                        Kind = "RestorePoint"; RawIndex = $rp.SequenceNumber; Title = "Restore Point #$($rp.SequenceNumber): $($rp.Description)"
                        Detail = $rpTime; Data = $rp; Protected = $false
                    }
                    $inventory.Add($rpObj)
                    Write-Host ("  [{0}] #{1} | {2} ({3})" -f $idx, $rp.SequenceNumber, $rp.Description, $rpTime)
                    $idx++
                }
            }

            Write-Host ""
            Write-Host "What would you like to do?" -ForegroundColor Yellow
            if ($inventory.Count -gt 0) {
                Write-Host "  [R] Restore / Rollback  - Revert to a backed-up version or snapshot from above" -ForegroundColor Yellow
                Write-Host "  [C] Clean / Delete      - Remove old backups, unused toolchains, or history logs" -ForegroundColor Yellow
            }
            Write-Host "  [M] Device Manager      - Open Windows Device Manager to roll back any driver" -ForegroundColor Yellow
            Write-Host "  [W] System Restore UI   - Launch Windows System Restore wizard" -ForegroundColor Yellow
            Write-Host "  [Enter] Back            - Return to main menu" -ForegroundColor Yellow

            Write-Host ""
            $rbAct = (Read-Host "Choice").Trim().ToUpper()
            if ([string]::IsNullOrWhiteSpace($rbAct)) { return }

            if ($rbAct -eq "M") {
                Write-Host "  Opening Device Manager... (Right-click device -> Properties -> Driver -> Roll Back Driver)" -ForegroundColor Cyan
                Start-Process "devmgmt.msc"
                continue
            }
            if ($rbAct -eq "W") {
                Write-Host "  Opening Windows System Restore wizard..." -ForegroundColor Cyan
                Start-Process "rstrui.exe"
                continue
            }

            if ($rbAct -eq "R" -and $inventory.Count -gt 0) {
                $picked = Select-FromList $inventory "Which backup/version do you want to restore or roll back to?"
                if ($picked.Count -eq 0) { continue }
                if ($picked.Count -gt 1) {
                    Write-Host "  [SAFETY] Please roll back one item at a time so each step can be verified safely." -ForegroundColor Yellow
                    continue
                }

                $target = $picked[0]
                Write-Host ""
                Write-Host "Confirm Rollback Action:" -ForegroundColor Cyan
                Write-Host "  Category : $($target.Kind)"
                Write-Host "  Target   : $($target.Title)"
                if ((Read-Host "Proceed with rollback? (Y/N)").Trim() -notmatch "^(y|yes)$") {
                    Write-Host "  [CANCELLED] Rollback aborted." -ForegroundColor DarkYellow
                    continue
                }

                try {
                    switch ($target.Kind) {
                        "History" {
                            $h = $target.Data
                            switch ($h.Type) {
                                "Npm" {
                                    npm install -g "npm@$($h.FromVersion)"
                                    if ($LASTEXITCODE -eq 0) { Write-Host "  [SUCCESS] npm rolled back to $(npm -v)." -ForegroundColor Green }
                                    else { Write-Host "  [FAILED] npm exited with code $LASTEXITCODE." -ForegroundColor Red }
                                }
                                "Rustup" {
                                    $vMatch = [regex]::Match($h.FromVersion, "\d+\.\d+\.\d+")
                                    if ($vMatch.Success) {
                                        rustup toolchain install $vMatch.Value
                                        rustup default $vMatch.Value
                                        Write-Host "  [SUCCESS] Rust reverted to $(rustc --version)." -ForegroundColor Green
                                    } else {
                                        Write-Host "  [INFO] Select the toolchain directly under [B] Backed-Up Rust Toolchains." -ForegroundColor Yellow
                                    }
                                }
                                "Winget" {
                                    if ($h.FromVersion -match "^[<>]" -or $h.FromVersion -eq "Unknown") {
                                        Write-Host "  [LIMITATION] Exact prior version was unknown; cannot auto-downgrade." -ForegroundColor Yellow
                                    } else {
                                        winget install --id $h.Id --version $h.FromVersion --exact --force --accept-package-agreements --accept-source-agreements
                                        if ($LASTEXITCODE -eq 0) { Write-Host "  [SUCCESS] Reverted $($h.Name) to $($h.FromVersion)." -ForegroundColor Green }
                                        else { Write-Host "  [LIMITATION] Vendor repo does not host $($h.FromVersion) (Exit $LASTEXITCODE)." -ForegroundColor Yellow }
                                    }
                                }
                                "Driver" {
                                    Write-Host "  Opening Device Manager -> right-click device -> Properties -> Driver -> Roll Back Driver." -ForegroundColor Cyan
                                    Start-Process "devmgmt.msc"
                                }
                            }
                        }
                        "RustToolchain" {
                            if ($target.Protected) {
                                Write-Host "  [INFO] $($target.Data) is already your active default Rust toolchain." -ForegroundColor DarkGray
                            } else {
                                rustup default $target.Data
                                if ($LASTEXITCODE -eq 0) { Write-Host "  [SUCCESS] Switched active Rust toolchain to $(rustc --version)." -ForegroundColor Green }
                                else { Write-Host "  [FAILED] Could not switch toolchain (Exit $LASTEXITCODE)." -ForegroundColor Red }
                            }
                        }
                        "ProfileBackup" {
                            Copy-Item $PROFILE "$PROFILE.before-restore.bak" -Force
                            Copy-Item $target.Data $PROFILE -Force
                            Write-Host "  [SUCCESS] Restored $($target.Title) to your profile (saved current file as $profName.before-restore.bak)." -ForegroundColor Green
                            Write-Host "  Note: Reload your profile after exiting sysup to apply the restored profile." -ForegroundColor Yellow
                        }
                        "RestorePoint" {
                            Write-Host "  Launching Windows System Restore wizard so you can apply Restore Point #$($target.RawIndex)..." -ForegroundColor Cyan
                            Start-Process "rstrui.exe"
                        }
                    }
                } catch {
                    Write-Host "  [ERROR] Rollback error: $($_.Exception.Message)" -ForegroundColor Red
                }
                continue
            }

            if ($rbAct -eq "C" -and $inventory.Count -gt 0) {
                $toClean = Select-FromList $inventory "Which backup(s) or old version(s) do you want to delete/clean?" -AllowAll
                if ($toClean.Count -eq 0) { continue }

                $safeClean = [System.Collections.Generic.List[PSCustomObject]]::new()
                foreach ($item in $toClean) {
                    if ($item.Protected) {
                        Write-Host "  [PROTECTED] Skipping $($item.Title) because it is currently active/in use." -ForegroundColor Yellow
                    } else {
                        $safeClean.Add($item)
                    }
                }

                if ($safeClean.Count -eq 0) { continue }

                Write-Host ""
                Write-Host "Confirm PERMANENTLY deleting $($safeClean.Count) backup item(s):" -ForegroundColor Red
                $safeClean | ForEach-Object { Write-Host "  x [$($_.Kind)] $($_.Title)" }
                if ((Read-Host "Type YES to confirm permanent cleanup (or press Enter to cancel)").Trim() -ne "YES") {
                    Write-Host "  [CANCELLED] Cleanup aborted. Nothing was deleted." -ForegroundColor DarkYellow
                    continue
                }

                $histIndices = @($safeClean | Where-Object { $_.Kind -eq "History" } | ForEach-Object { $_.RawIndex } | Sort-Object -Descending)
                if ($histIndices.Count -gt 0) {
                    $hList = [System.Collections.Generic.List[object]]::new()
                    foreach ($h in (Get-UpdateHistory)) { $hList.Add($h) }
                    foreach ($hi in $histIndices) {
                        if ($hi -ge 0 -and $hi -lt $hList.Count) { $hList.RemoveAt($hi) }
                    }
                    Save-UpdateHistory $hList.ToArray()
                    Write-Host "  [CLEANED] Removed $($histIndices.Count) history record(s)." -ForegroundColor Green
                }

                foreach ($rt in ($safeClean | Where-Object { $_.Kind -eq "RustToolchain" })) {
                    rustup toolchain uninstall $rt.Data
                    if ($LASTEXITCODE -eq 0) { Write-Host "  [CLEANED] Uninstalled Rust toolchain $($rt.Data)." -ForegroundColor Green }
                    else { Write-Host "  [FAILED] Could not uninstall $($rt.Data)." -ForegroundColor Red }
                }

                foreach ($pb in ($safeClean | Where-Object { $_.Kind -eq "ProfileBackup" })) {
                    if (Test-Path $pb.Data) {
                        Remove-Item $pb.Data -Force
                        Write-Host "  [CLEANED] Deleted $($pb.Title)." -ForegroundColor Green
                    }
                }

                $rpsToClean = @($safeClean | Where-Object { $_.Kind -eq "RestorePoint" })
                if ($rpsToClean.Count -gt 0) {
                    if (-not (Test-IsAdmin)) {
                        Write-Host "  [ADMIN REQUIRED] Deleting Windows System Restore Points requires an Administrator PowerShell window." -ForegroundColor Yellow
                    } else {
                        try {
                            $srType = Add-Type -MemberDefinition '[DllImport("srclient.dll")] public static extern int SRRemoveRestorePoint(int dwRPNum);' -Name "SRClient" -Namespace "Win32" -PassThru -ErrorAction SilentlyContinue
                            foreach ($rpItem in $rpsToClean) {
                                $rc = $srType::SRRemoveRestorePoint([int]$rpItem.RawIndex)
                                if ($rc -eq 0) { Write-Host "  [CLEANED] Removed System Restore Point #$($rpItem.RawIndex)." -ForegroundColor Green }
                                else { Write-Host "  [WARN] Windows returned code $rc for Restore Point #$($rpItem.RawIndex)." -ForegroundColor Yellow }
                            }
                        } catch {
                            Write-Host "  [WARN] Could not invoke Windows Restore Point cleanup: $($_.Exception.Message)" -ForegroundColor Yellow
                        }
                    }
                }
                continue
            }

            Write-Host "Invalid choice. Type R, C, M, W, or press Enter." -ForegroundColor Yellow
        }
    }

    if ($Help) { Show-PlainHelp; return }

    # --- Pre-Flight Health & Integrity Checks ---
    $isAdmin = Test-IsAdmin
    $rebootReasons = Get-PendingRebootReasons
    $pendingReboot = $rebootReasons.Count -gt 0
    $sysDrive = Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':')) -ErrorAction SilentlyContinue
    $freeGB = if ($sysDrive) { [Math]::Round($sysDrive.Free / 1GB, 1) } else { 99 }

    if ($pendingReboot) {
        Write-Host ""
        Write-Host "[SYSTEM NOTICE] Windows has a pending restart ($($rebootReasons -join ', '))." -ForegroundColor Yellow
        Write-Host "                Use [P] in the menu below if you want to restart now or schedule a 60s reboot." -ForegroundColor Yellow
    }
    if ($freeGB -lt 2.0) {
        Write-Host ""
        Write-Host "[LOW DISK WARNING] Only $freeGB GB free on $($env:SystemDrive). Large updates may fail." -ForegroundColor Red
    }

    while ($true) {
        Write-Host ""
        Write-Host "[Stage 1/4] Scanning Developer Runtimes, Windows Apps, and Hardware Drivers ($oemVendor)..." -ForegroundColor Cyan
        $allUpdates = [System.Collections.Generic.List[PSCustomObject]]::new()
        $driverComCache = @{}

        # --- GROUP 1: Developer Runtimes ---
        if (Get-Command node -ErrorAction SilentlyContinue) {
            try {
                $nodeCur = (node -v).Trim()
                $url = "https://nodejs.org" + "/dist/index.json"
                $nodeLts = ((Invoke-WebRequest $url -UseBasicParsing -TimeoutSec 10).Content | ConvertFrom-Json | Where-Object { $_.lts -is [string] } | Select-Object -First 1).version
                if ($nodeLts -and ($nodeCur -ne $nodeLts)) {
                    $allUpdates.Add([PSCustomObject]@{ Group = "Runtimes"; Name = "Node.js (LTS)"; Type = "Winget"; Id = "OpenJS.NodeJS.LTS"; Current = $nodeCur; Available = $nodeLts; IsSensitive = $false; CautionReason = "" })
                } else {
                    Write-Host "  [OK] Node.js ($nodeCur)" -ForegroundColor DarkGray
                }
            } catch { Write-Host "  [WARN] Node.js check skipped (offline or timeout)" -ForegroundColor Yellow }
        }

        if (Get-Command npm -ErrorAction SilentlyContinue) {
            try {
                $npmCur = (npm -v).Trim()
                $npmLat = (npm view npm version 2>$null).Trim()
                if ($npmLat -and ($npmCur -ne $npmLat)) {
                    $allUpdates.Add([PSCustomObject]@{ Group = "Runtimes"; Name = "npm CLI"; Type = "Npm"; Id = "npm@latest"; Current = $npmCur; Available = $npmLat; IsSensitive = $false; CautionReason = "" })
                } else {
                    Write-Host "  [OK] npm ($npmCur)" -ForegroundColor DarkGray
                }
            } catch { Write-Host "  [WARN] npm check skipped" -ForegroundColor Yellow }
        }

        if (Get-Command rustup -ErrorAction SilentlyContinue) {
            try {
                $rustcBefore = (rustc --version 2>$null).Trim()
                $rustOut = rustup check 2>&1 | Out-String
                if ($rustOut -match "update available") {
                    $verLine = ($rustOut -split "`n" | Where-Object { $_ -match "update available" } | Select-Object -First 1).Trim()
                    $allUpdates.Add([PSCustomObject]@{ Group = "Runtimes"; Name = "Rust Toolchain & rustup"; Type = "Rustup"; Id = "rustup"; Current = $rustcBefore; Available = $verLine; IsSensitive = $false; CautionReason = "" })
                } else {
                    Write-Host "  [OK] Rust ($rustcBefore)" -ForegroundColor DarkGray
                }
            } catch { Write-Host "  [WARN] Rust check skipped" -ForegroundColor Yellow }
        }

        if (Get-Command wsl -ErrorAction SilentlyContinue) {
            Write-Host "  [INFO] $((wsl --version 2>$null | Select-Object -First 1))" -ForegroundColor DarkGray
        }

        # --- GROUP 2: Windows Applications (Winget) ---
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            try {
                $rawWinget = winget upgrade --include-unknown --accept-source-agreements 2>$null
                $headerIdx = -1
                for ($i = 0; $i -lt $rawWinget.Count; $i++) {
                    if ($rawWinget[$i] -match "^Name\s+Id\s+Version\s+Available") { $headerIdx = $i; break }
                }
                if ($headerIdx -ge 0) {
                    $header = $rawWinget[$headerIdx]
                    $idStart = $header.IndexOf("Id"); $verStart = $header.IndexOf("Version")
                    $availStart = $header.IndexOf("Available"); $srcStart = $header.IndexOf("Source")

                    for ($j = $headerIdx + 2; $j -lt $rawWinget.Count; $j++) {
                        $line = $rawWinget[$j]
                        if ([string]::IsNullOrWhiteSpace($line) -or $line -match "^\d+\s+upgrades?\s+available" -or $line -match "have version numbers that cannot be determined" -or $line.Length -lt $availStart) { continue }

                        $pName  = $line.Substring(0, $idStart).Trim()
                        $pkgId  = $line.Substring($idStart, $verStart - $idStart).Trim()
                        $pVer   = $line.Substring($verStart, $availStart - $verStart).Trim()
                        $pAvail = if ($srcStart -gt $availStart -and $line.Length -ge $srcStart) { $line.Substring($availStart, $srcStart - $availStart).Trim() } else { $line.Substring($availStart).Trim() }

                        if ($pkgId -and -not ($allUpdates | Where-Object { $_.Id -eq $pkgId })) {
                            $allUpdates.Add([PSCustomObject]@{ Group = "Apps"; Name = $pName; Type = "Winget"; Id = $pkgId; Current = $pVer; Available = $pAvail; IsSensitive = $false; CautionReason = "" })
                        }
                    }
                }
            } catch { Write-Host "  [WARN] Winget scan issue: $($_.Exception.Message)" -ForegroundColor Yellow }
        }

        # --- GROUP 3: Hardware Drivers (Windows Update COM API + WMI Installed Version Lookup) ---
        try {
            Write-Host "  [SCAN] Checking Windows Update for hardware drivers..." -ForegroundColor DarkGray
            $wuSession = New-Object -ComObject Microsoft.Update.Session
            $wuSearcher = $wuSession.CreateUpdateSearcher()
            $wuResult = $wuSearcher.Search("IsInstalled=0 and Type='Driver'")

            if ($wuResult.Updates.Count -eq 0) {
                Write-Host "  [OK] Hardware Drivers (all up to date)" -ForegroundColor DarkGray
            } else {
                $pnpDrivers = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue)
                $hwVerMap = @{}
                foreach ($pnp in $pnpDrivers) {
                    if ($pnp.HardWareID -and $pnp.DriverVersion) {
                        $hwVerMap[$pnp.HardWareID.ToLower()] = $pnp.DriverVersion
                    }
                }

                $oemRegex = [regex]::Escape($oemVendor)
                foreach ($drv in $wuResult.Updates) {
                    $drvId = "Driver:$($drv.Identity.UpdateID)"
                    $drvClass = if ($drv.DriverClass) { "[$($drv.DriverClass)] " } else { "" }
                    $driverComCache[$drvId] = $drv

                    $isSensitive = ($drv.DriverClass -match "Camera|Image|USB|Biometric|OtherHardware|Firmware") -or ($drv.Title -match "Camera|USB|System|Firmware|BIOS|$oemRegex")
                    $riskTag = if ($isSensitive) { "[CAUTION: OEM Sensitive] " } else { "" }
                    $reason = if ($isSensitive) {
                        "Generic Windows Update packages in $($drv.DriverClass) or OEM system bridges can overwrite $oemVendor factory Camera, USB, or sensor hooks and cause Camera or USB ports to malfunction."
                    } else { "" }

                    $titleVerMatch = [regex]::Match($drv.Title, "\(([\d\.]+)\)")
                    $availVerNum = if ($titleVerMatch.Success) { $titleVerMatch.Groups[1].Value } else { "" }
                    $availDate = if ($drv.DriverVerDate) { $drv.DriverVerDate.ToString("yyyy-MM-dd") } else { "" }
                    $availDisplay = if ($availVerNum -and $availDate) { "$availVerNum ($availDate)" } elseif ($availVerNum) { $availVerNum } elseif ($availDate) { $availDate } else { "Windows Update" }

                    $curDrvVer = "Not detected"
                    if ($drv.DriverHardwareID) {
                        $hwKey = $drv.DriverHardwareID.ToLower()
                        if ($hwVerMap.ContainsKey($hwKey)) {
                            $curDrvVer = $hwVerMap[$hwKey]
                        } else {
                            $partial = $pnpDrivers | Where-Object { $_.HardWareID -and $_.HardWareID.ToLower().Contains($hwKey) -and $_.DriverVersion } | Select-Object -First 1
                            if ($partial) { $curDrvVer = $partial.DriverVersion }
                        }
                    }

                    $allUpdates.Add([PSCustomObject]@{
                        Group         = "Drivers"
                        Name          = "$riskTag$drvClass$($drv.Title)"
                        Type          = "Driver"
                        Id            = $drvId
                        Current       = $curDrvVer
                        Available     = $availDisplay
                        IsSensitive   = $isSensitive
                        CautionReason = $reason
                    })
                }
            }
        } catch {
            Write-Host "  [WARN] Driver scan skipped (Windows Update service busy or disabled)" -ForegroundColor Yellow
        }

        # --- Inner Interactive Menu Loop ---
        while ($true) {
            $ignoreIds = Get-IgnoreList
            $visible = @($allUpdates | Where-Object { $_.Id -notin $ignoreIds })
            $rebootReasons = Get-PendingRebootReasons
            $pendingReboot = $rebootReasons.Count -gt 0

            Write-Host ""
            Write-Host "[Stage 2/4] Available Updates:" -ForegroundColor Cyan
            if ($visible.Count -eq 0) {
                Write-Host "  Everything is up to date across your runtimes, apps, and drivers!" -ForegroundColor Green
            } else {
                $indexedList = [System.Collections.Generic.List[PSCustomObject]]::new()
                $counter = 1

                $groups = @(
                    @{ Key = "Runtimes"; Label = "--- Developer Runtimes & Tools ---" },
                    @{ Key = "Apps";     Label = "--- Windows Applications (Winget) ---" },
                    @{ Key = "Drivers";  Label = "--- Hardware Drivers (Windows Update) ---" }
                )

                foreach ($g in $groups) {
                    $gItems = @($visible | Where-Object { $_.Group -eq $g.Key })
                    if ($gItems.Count -gt 0) {
                        Write-Host ""
                        Write-Host "  $($g.Label)" -ForegroundColor Magenta
                        foreach ($item in $gItems) {
                            $indexedList.Add($item)
                            $shortId = if ($item.Type -eq "Driver") { "Windows Driver" } else { $item.Id }
                            $rowColor = if ($item.IsSensitive) { "Yellow" } else { "White" }
                            Write-Host ("  [{0}] {1,-54} ({2}) : {3} -> {4}" -f $counter, $item.Name, $shortId, $item.Current, $item.Available) -ForegroundColor $rowColor
                            $counter++
                        }
                    }
                }
                $updates = $indexedList.ToArray()
            }

            Write-Host ""
            Write-Host "What would you like to do?" -ForegroundColor Yellow
            if ($visible.Count -gt 0) {
                Write-Host "  [U] Update     - Pick items to install (includes safety warnings & Y/N review)" -ForegroundColor Yellow
                Write-Host "  [I] Ignore     - Hide items you do not want to update right now" -ForegroundColor Yellow
            }
            Write-Host "  [M] Manage     - View, add, or un-ignore hidden items ($($ignoreIds.Count) ignored)" -ForegroundColor Yellow
            Write-Host "  [R] Rollback   - View all backed-up versions, restore/undo, or clean old backups" -ForegroundColor Yellow
            Write-Host "  [C] Config     - Toggle terminal features On/Off or reset theme to default" -ForegroundColor Yellow
            $rebootTag = if ($pendingReboot) { " [RESTART RECOMMENDED]" } else { "" }
            Write-Host "  [P] Power      - Restart PC now, schedule a 60s reboot, or cancel shutdown$rebootTag" -ForegroundColor $(if ($pendingReboot) { "Cyan" } else { "Yellow" })
            Write-Host "  [S] Scan       - Check for updates again" -ForegroundColor Yellow
            Write-Host "  [H] Help       - Plain-English guide for all options & safety rules" -ForegroundColor Yellow
            Write-Host "  [Q] Quit       - Exit safely (or press Enter)" -ForegroundColor Yellow

            Write-Host ""
            $action = (Read-Host "Choose a letter").Trim().ToUpper()

            if ([string]::IsNullOrWhiteSpace($action) -or $action -eq "Q") {
                Write-Host "Exited sysup safely." -ForegroundColor DarkYellow
                return
            }
            if ($action -eq "H") { Show-PlainHelp; continue }
            if ($action -eq "S") { break }
            if ($action -eq "R") { Invoke-RollbackMenu; continue }
            if ($action -eq "C") { sysup-config; continue }
            if ($action -eq "P") { Invoke-RestartMenu $rebootReasons; continue }

            # --- Ignore Action ---
            if ($action -eq "I" -and $visible.Count -gt 0) {
                $toIgnore = Select-FromList $updates "Which item(s) do you want to hide?"
                if ($toIgnore.Count -gt 0) {
                    Write-Host ""
                    Write-Host "Confirm hiding these items from future scans:" -ForegroundColor Magenta
                    $toIgnore | ForEach-Object { Write-Host "  + [$($_.Group)] $($_.Name)" }
                    if ((Read-Host "Save to ignore list? (Y/N)").Trim() -match "^(y|yes)$") {
                        $combined = @($ignoreIds) + @($toIgnore | ForEach-Object { $_.Id })
                        Save-IgnoreList $combined
                        Write-Host "  [SAVED] Hidden $($toIgnore.Count) item(s)." -ForegroundColor Green
                    } else {
                        Write-Host "  [CANCELLED] No changes made." -ForegroundColor DarkYellow
                    }
                }
                continue
            }

            # --- Manage Ignore List Action ---
            if ($action -eq "M") {
                while ($true) {
                    $curIgnore = Get-IgnoreList
                    Write-Host ""
                    Write-Host "--- Ignored Items ($($curIgnore.Count)) ---" -ForegroundColor Magenta
                    if ($curIgnore.Count -eq 0) {
                        Write-Host "  (Your ignore list is currently empty)" -ForegroundColor DarkGray
                    } else {
                        for ($m = 0; $m -lt $curIgnore.Count; $m++) {
                            Write-Host ("  [{0}] {1}" -f ($m + 1), $curIgnore[$m])
                        }
                    }
                    Write-Host ""
                    Write-Host "  [A] Add an ID manually   [R] Remove (un-ignore) items   [Enter] Go back" -ForegroundColor Yellow
                    $sub = (Read-Host "Choice").Trim().ToUpper()

                    if ([string]::IsNullOrWhiteSpace($sub)) { break }
                    elseif ($sub -eq "A") {
                        $newId = (Read-Host "Enter exact Package ID to ignore (e.g. Microsoft.Outlook)").Trim()
                        if (-not [string]::IsNullOrWhiteSpace($newId)) {
                            if ($newId -in $curIgnore) {
                                Write-Host "  [INFO] $newId is already ignored." -ForegroundColor DarkGray
                            } elseif ((Read-Host "Confirm hiding $newId? (Y/N)").Trim() -match "^(y|yes)$") {
                                Save-IgnoreList (@($curIgnore) + @($newId))
                                Write-Host "  [SAVED] Added $newId." -ForegroundColor Green
                            }
                        }
                    }
                    elseif ($sub -eq "R" -and $curIgnore.Count -gt 0) {
                        $toRem = Select-FromList $curIgnore "Which item(s) should reappear in scans?" -AllowAll
                        if ($toRem.Count -gt 0) {
                            Write-Host ""
                            Write-Host "Confirm un-ignoring:" -ForegroundColor Magenta
                            $toRem | ForEach-Object { Write-Host "  - $_" }
                            if ((Read-Host "Proceed? (Y/N)").Trim() -match "^(y|yes)$") {
                                $left = @($curIgnore | Where-Object { $_ -notin $toRem })
                                Save-IgnoreList $left
                                Write-Host "  [SAVED] Restored $($toRem.Count) item(s) to scan list." -ForegroundColor Green
                            }
                        }
                    }
                }
                continue
            }

            # --- Update Action with OEM Caution Advisory & Decision Menu ---
            if ($action -eq "U" -and $visible.Count -gt 0) {
                $selected = Select-FromList $updates "Which item(s) do you want to update?" -AllowAll
                if ($selected.Count -eq 0) { continue }

                $sensitivePicks = @($selected | Where-Object { $_.IsSensitive })
                if ($sensitivePicks.Count -gt 0) {
                    Write-Host ""
                    Write-Host "==================== OEM DRIVER SAFETY ADVISORY ====================" -ForegroundColor Yellow
                    Write-Host "You selected $($sensitivePicks.Count) OEM-sensitive driver(s) on your $oemVendor system:" -ForegroundColor White
                    foreach ($sp in $sensitivePicks) {
                        Write-Host "  * $($sp.Name) ($($sp.Current) -> $($sp.Available))" -ForegroundColor Yellow
                        Write-Host "    Why flagged: $($sp.CautionReason)" -ForegroundColor Gray
                    }
                    Write-Host ""
                    Write-Host "Recommended Action: Unless you are fixing an active hardware bug, hiding these" -ForegroundColor Cyan
                    Write-Host "or updating via $oemToolHint is safest." -ForegroundColor Cyan

                    Write-Host ""
                    Write-Host "How would you like to handle these sensitive driver(s)?" -ForegroundColor Yellow
                    Write-Host "  [1] Ignore & Hide   - Add them to your ignore list now (Safest / Recommended)" -ForegroundColor Green
                    Write-Host "  [2] Skip for Now    - Remove them from this batch, but keep other selected updates" -ForegroundColor Yellow
                    Write-Host "  [3] Proceed Anyway  - Include them in this installation (creates Restore Point first)" -ForegroundColor Red
                    Write-Host "  [Enter] Cancel      - Go back to the main menu without changing anything" -ForegroundColor Gray

                    Write-Host ""
                    $advChoice = (Read-Host "Advisory Choice").Trim()
                    switch ($advChoice) {
                        "1" {
                            if ((Read-Host "Confirm hiding these $($sensitivePicks.Count) driver(s) permanently from scans? (Y/N)").Trim() -match "^(y|yes)$") {
                                $combined = @($ignoreIds) + @($sensitivePicks | ForEach-Object { $_.Id })
                                Save-IgnoreList $combined
                                Write-Host "  [SAVED] Hidden $($sensitivePicks.Count) OEM-sensitive driver(s)." -ForegroundColor Green
                            }
                            $selected = @($selected | Where-Object { -not $_.IsSensitive })
                            if ($selected.Count -eq 0) { continue }
                        }
                        "2" {
                            $selected = @($selected | Where-Object { -not $_.IsSensitive })
                            Write-Host "  [SKIPPED] Removed sensitive driver(s) from this update batch." -ForegroundColor DarkYellow
                            if ($selected.Count -eq 0) { continue }
                        }
                        "3" {
                            Write-Host "  [ACKNOWLEDGED] Keeping sensitive driver(s) in update queue." -ForegroundColor Yellow
                        }
                        default {
                            Write-Host "  [CANCELLED] Returning to main menu." -ForegroundColor DarkYellow
                            continue
                        }
                    }
                }

                $hasDrivers = ($selected | Where-Object { $_.Type -eq "Driver" }).Count -gt 0
                if ($hasDrivers -and -not $isAdmin) {
                    Write-Host ""
                    Write-Host "[ADMIN REQUIRED] Hardware drivers can only be installed in an Administrator PowerShell window." -ForegroundColor Red
                    Write-Host "Tip: Right-click Windows Terminal -> Run as administrator, then run sysup." -ForegroundColor Yellow
                    continue
                }
                if ($hasDrivers -and $pendingReboot) {
                    Write-Host ""
                    Write-Host "[SAFETY BLOCK] Windows is currently waiting for a restart from a previous update." -ForegroundColor Red
                    Write-Host "Use [P] in the menu to restart your PC first so driver installations cannot conflict." -ForegroundColor Yellow
                    continue
                }

                Write-Host ""
                Write-Host "==================== FINAL UPDATE CONFIRMATION ====================" -ForegroundColor Cyan
                Write-Host "The following $($selected.Count) item(s) will be updated sequentially:" -ForegroundColor White
                foreach ($s in $selected) {
                    $impactNote = switch ($s.Type) {
                        "Driver" { "Modifies Windows Driver Store; creates System Restore Point; may require PC restart." }
                        "Winget" { "Upgrades application in place via official Windows Package Manager manifest." }
                        "Npm"    { "Updates global npm CLI; previous version logged for rollback." }
                        "Rustup" { "Updates active Rust compiler/cargo toolchain; previous toolchain kept." }
                    }
                    Write-Host ("  -> [{0}] {1}" -f $s.Group, $s.Name) -ForegroundColor White
                    Write-Host ("     Version : {0} ---> {1}" -f $s.Current, $s.Available) -ForegroundColor Green
                    Write-Host ("     Action  : {0}" -f $impactNote) -ForegroundColor Gray
                }

                Write-Host ""
                if ((Read-Host "Confirm and begin installation? (Y/N)").Trim() -notmatch "^(y|yes)$") {
                    Write-Host "Installation cancelled. Nothing was modified." -ForegroundColor DarkYellow
                    continue
                }

                if ($isAdmin) {
                    try {
                        Write-Host ""
                        Write-Host "[Safety Checkpoint] Creating Windows System Restore Point..." -ForegroundColor DarkGray
                        Enable-ComputerRestore -Drive $env:SystemDrive -ErrorAction SilentlyContinue
                        Checkpoint-Computer -Description "sysup pre-update $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
                        Write-Host "  [OK] System Restore Point created." -ForegroundColor Green
                    } catch {
                        Write-Host "  [INFO] Restore point skipped (Windows limits restore points to 1 per 24 hours)." -ForegroundColor DarkGray
                    }
                }

                # Stage 3: Sequential Execution
                Write-Host ""
                Write-Host "[Stage 3/4] Installing $($selected.Count) update(s) safely one by one..." -ForegroundColor Cyan
                $results = [System.Collections.Generic.List[PSCustomObject]]::new()
                $rebootNeeded = $false

                foreach ($item in $selected) {
                    Write-Host ""
                    Write-Host "---> Updating [$($item.Group)] $($item.Name)..." -ForegroundColor White
                    $status = "Unknown"; $detail = ""; $actualAfter = $item.Available

                    try {
                        switch ($item.Type) {
                            "Winget" {
                                winget upgrade --id $item.Id --exact --accept-package-agreements --accept-source-agreements
                                $code = $LASTEXITCODE
                                if ($code -eq 0) { $status = "Success"; $detail = "Installed $($item.Available)" }
                                elseif ($code -eq 3010 -or $code -eq 1641) { $status = "Reboot Required"; $detail = "Installed; restart PC to finish"; $rebootNeeded = $true }
                                elseif ($code -eq -1978335215) { $status = "Hash Mismatch"; $detail = "Vendor updated installer file; update inside app or wait" }
                                elseif ($code -eq -1978335189) { $status = "Already Latest"; $detail = "No newer package applicable" }
                                else { $status = "Failed"; $detail = "Winget exit code $code (close app or run as Admin)" }
                            }
                            "Npm" {
                                npm install -g npm@latest
                                if ($LASTEXITCODE -eq 0) { $actualAfter = (npm -v).Trim(); $status = "Success"; $detail = "npm is now $actualAfter" }
                                else { $status = "Failed"; $detail = "npm exited with code $LASTEXITCODE" }
                            }
                            "Rustup" {
                                rustup update
                                if ($LASTEXITCODE -eq 0) { $actualAfter = (rustc --version).Trim(); $status = "Success"; $detail = $actualAfter }
                                else { $status = "Failed"; $detail = "rustup exited with code $LASTEXITCODE" }
                            }
                            "Driver" {
                                $drvObj = $driverComCache[$item.Id]
                                if (-not $drvObj) {
                                    $status = "Error"; $detail = "Driver session expired; re-scan and try again"
                                } else {
                                    if (-not $drvObj.EulaAccepted) { $drvObj.AcceptEula() }
                                    $updColl = New-Object -ComObject Microsoft.Update.UpdateColl
                                    $updColl.Add($drvObj) | Out-Null

                                    Write-Host "     Downloading driver package..." -ForegroundColor DarkGray
                                    $downloader = $wuSession.CreateUpdateDownloader()
                                    $downloader.Updates = $updColl
                                    $dlRes = $downloader.Download()

                                    if ($dlRes.ResultCode -ne 2 -and $dlRes.ResultCode -ne 3) {
                                        $status = "Failed"; $detail = "Download failed (Windows Update code $($dlRes.ResultCode))"
                                    } else {
                                        Write-Host "     Installing driver package..." -ForegroundColor DarkGray
                                        $installer = $wuSession.CreateUpdateInstaller()
                                        $installer.Updates = $updColl
                                        $instRes = $installer.Install()

                                        if ($instRes.RebootRequired) { $rebootNeeded = $true }
                                        switch ($instRes.ResultCode) {
                                            2 {
                                                if ($instRes.RebootRequired) { $status = "Reboot Required"; $detail = "Driver installed; PC restart required" }
                                                else { $status = "Success"; $detail = "Driver installed cleanly" }
                                            }
                                            3 { $status = "Warning"; $detail = "Installed with warnings (HResult $($instRes.HResult))" }
                                            default { $status = "Failed"; $detail = "Install failed (Code $($instRes.ResultCode), HResult $($instRes.HResult))" }
                                        }
                                    }
                                }
                            }
                        }
                    } catch {
                        $status = "Error"; $detail = $_.Exception.Message
                    }

                    if ($status -in @("Success", "Reboot Required")) {
                        Add-HistoryEntry ([PSCustomObject]@{
                            Timestamp   = (Get-Date -Format "yyyy-MM-dd HH:mm")
                            Group       = $item.Group
                            Type        = $item.Type
                            Name        = $item.Name
                            Id          = $item.Id
                            FromVersion = $item.Current
                            ToVersion   = $actualAfter
                        })
                    }

                    $color = switch ($status) { "Success" { "Green" } "Already Latest" { "Green" } "Reboot Required" { "Yellow" } default { "Red" } }
                    Write-Host "     Result: [$status] $detail" -ForegroundColor $color
                    $results.Add([PSCustomObject]@{ Group = $item.Group; Name = $item.Name; Status = $status; Detail = $detail })
                }

                # Stage 4: Final Report + Interactive Restart Offer
                Write-Host ""
                Write-Host "[Stage 4/4] Final State Verification Report:" -ForegroundColor Cyan
                $results | Format-Table -AutoSize

                $finalReasons = Get-PendingRebootReasons
                if ($rebootNeeded -or $finalReasons.Count -gt 0) {
                    Write-Host "[RESTART REQUIRED] Windows needs a restart to complete these updates." -ForegroundColor Yellow
                    Invoke-RestartMenu $finalReasons
                }
                Write-Host "Tip: Run sysup and choose [R] anytime to view, restore, or clean up backups." -ForegroundColor DarkGray
                return
            }

            Write-Host "Invalid choice. Type U, I, M, R, P, S, H, or Q." -ForegroundColor Yellow
        }
    }
}

Set-Alias -Name sysupdate -Value sysup -Scope Global -ErrorAction SilentlyContinue
Set-Alias -Name manage-dev -Value sysup -Scope Global -ErrorAction SilentlyContinue

# --- Power Productivity Utilities: port, sweep, extract, sysinfo, jump ---
function port {
    param([int]$PortNumber)
    $conns = @(Get-NetTCPConnection -ErrorAction SilentlyContinue | Where-Object {
        if ($PortNumber) { $_.LocalPort -eq $PortNumber } else { $_.State -eq 'Listen' }
    } | Sort-Object LocalPort -Unique)

    if ($conns.Count -eq 0) {
        if ($PortNumber) { Write-Host "Port $PortNumber is currently free (no active process)." -ForegroundColor Green }
        else { Write-Host "No listening TCP ports found." -ForegroundColor DarkGray }
        return
    }

    $rows = foreach ($c in $conns) {
        $proc = Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue
        [PSCustomObject]@{
            Port        = $c.LocalPort
            State       = $c.State
            PID         = $c.OwningProcess
            ProcessName = if ($proc) { $proc.ProcessName } else { "System/Unknown" }
            MemoryMB    = if ($proc) { [Math]::Round($proc.WorkingSet64 / 1MB, 1) } else { 0 }
        }
    }
    $rows | Format-Table -AutoSize
}

function kill-port {
    param([Parameter(Mandatory)][int]$PortNumber)
    $conns = @(Get-NetTCPConnection -LocalPort $PortNumber -ErrorAction SilentlyContinue)
    if ($conns.Count -eq 0) {
        Write-Host "No process is using port $PortNumber." -ForegroundColor Yellow
        return
    }
    $pids = @($conns.OwningProcess | Select-Object -Unique)
    foreach ($targetPid in $pids) {
        $proc = Get-Process -Id $targetPid -ErrorAction SilentlyContinue
        $pName = if ($proc) { $proc.ProcessName } else { "PID $targetPid" }
        Write-Host "Found '$pName' (PID: $targetPid) listening on port $PortNumber." -ForegroundColor Cyan
        if ((Read-Host "Terminate this process? (Y/N)").Trim() -match "^(y|yes)$") {
            Stop-Process -Id $targetPid -Force -ErrorAction SilentlyContinue
            Write-Host "  [KILLED] Stopped $pName (PID: $targetPid)." -ForegroundColor Green
        } else {
            Write-Host "  [CANCELLED] Left $pName running." -ForegroundColor DarkYellow
        }
    }
}

function sweep {
    param([switch]$IncludeDevCaches)
    Write-Host ""
    Write-Host "================ SAFE DISK & CACHE CLEANER ================" -ForegroundColor Cyan

    $targets = [System.Collections.Generic.List[PSCustomObject]]::new()
    $userTemp = $env:TEMP
    if (Test-Path $userTemp) {
        $items = @(Get-ChildItem $userTemp -Recurse -Force -ErrorAction SilentlyContinue)
        $bytes = ($items | Where-Object { -not $_.PSIsContainer } | Measure-Object Length -Sum).Sum
        $targets.Add([PSCustomObject]@{ Name = "Windows User Temp ($userTemp)"; Path = $userTemp; SizeMB = [Math]::Round($bytes / 1MB, 2); Kind = "Folder" })
    }

    if ($IncludeDevCaches) {
        $npmCache = Join-Path $env:LOCALAPPDATA "npm-cache"
        if (Test-Path $npmCache) {
            $bytes = (Get-ChildItem $npmCache -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer } | Measure-Object Length -Sum).Sum
            $targets.Add([PSCustomObject]@{ Name = "npm Package Cache"; Path = $npmCache; SizeMB = [Math]::Round($bytes / 1MB, 2); Kind = "Npm" })
        }
        $pipCache = Join-Path $env:LOCALAPPDATA "pip\Cache"
        if (Test-Path $pipCache) {
            $bytes = (Get-ChildItem $pipCache -Recurse -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer } | Measure-Object Length -Sum).Sum
            $targets.Add([PSCustomObject]@{ Name = "Python pip Cache"; Path = $pipCache; SizeMB = [Math]::Round($bytes / 1MB, 2); Kind = "Folder" })
        }
    }

    $targets | Format-Table Name, @{Label="Reclaimable (MB)"; Expression={$_.SizeMB}} -AutoSize
    Write-Host "Note: Running processes' locked temp files are automatically skipped." -ForegroundColor DarkGray
    if ((Read-Host "Clean these temporary files now? (Y/N)").Trim() -notmatch "^(y|yes)$") {
        Write-Host "Cleanup cancelled." -ForegroundColor DarkYellow
        return
    }

    foreach ($t in $targets) {
        if ($t.Kind -eq "Npm" -and (Get-Command npm -ErrorAction SilentlyContinue)) {
            npm cache clean --force 2>$null | Out-Null
            Write-Host "  [CLEANED] $($t.Name)" -ForegroundColor Green
        } elseif (Test-Path $t.Path) {
            Get-ChildItem $t.Path -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "  [CLEANED] $($t.Name)" -ForegroundColor Green
        }
    }
    Write-Host "Sweep complete!" -ForegroundColor Cyan
}

function extract {
    param([Parameter(Mandatory)][string]$ArchivePath, [string]$Destination)
    if (-not (Test-Path $ArchivePath)) {
        Write-Host "Archive not found: $ArchivePath" -ForegroundColor Red
        return
    }
    $resolved = (Resolve-Path $ArchivePath).Path
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($resolved)
    if ($baseName -match '\.tar$') { $baseName = [System.IO.Path]::GetFileNameWithoutExtension($baseName) }
    if (-not $Destination) { $Destination = Join-Path (Split-Path $resolved -Parent) $baseName }

    New-Item -ItemType Directory -Path $Destination -Force | Out-Null

    if ($resolved -match '\.zip$') {
        Expand-Archive -Path $resolved -DestinationPath $Destination -Force
        Write-Host "Extracted ZIP to: $Destination" -ForegroundColor Green
    } elseif ($resolved -match '\.(tar|gz|tgz|bz2|xz)$' -and (Get-Command tar -ErrorAction SilentlyContinue)) {
        tar -xf $resolved -C $Destination
        Write-Host "Extracted TAR archive to: $Destination" -ForegroundColor Green
    } elseif (Get-Command 7z -ErrorAction SilentlyContinue) {
        7z x $resolved "-o$Destination" -y | Out-Null
        Write-Host "Extracted archive via 7-Zip to: $Destination" -ForegroundColor Green
    } else {
        Write-Host "Unsupported format or missing extractor for: $resolved" -ForegroundColor Yellow
    }
}

function sysinfo {
    $os   = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $cs   = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $cpu  = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $bat  = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
    $disk = Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':')) -ErrorAction SilentlyContinue

    $totalRamGB = if ($cs) { [Math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { 0 }
    $freeRamGB  = if ($os) { [Math]::Round($os.FreePhysicalMemory / 1MB, 1) } else { 0 }
    $usedRamGB  = [Math]::Round($totalRamGB - $freeRamGB, 1)
    $freeDiskGB = if ($disk) { [Math]::Round($disk.Free / 1GB, 1) } else { 0 }
    $uptime     = if ($os) { (Get-Date) - $os.LastBootUpTime } else { [TimeSpan]::Zero }
    $localIp    = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress

    Write-Host ""
    Write-Host "================ SYSTEM HEALTH SNAPSHOT ================" -ForegroundColor Cyan
    Write-Host ("  Device / OEM : {0} ({1})" -f $cs.Name, $cs.Manufacturer) -ForegroundColor White
    Write-Host ("  OS / Build   : {0} (Build {1})" -f $os.Caption, $os.BuildNumber) -ForegroundColor White
    Write-Host ("  Processor    : {0} ({1}% Load)" -f $cpu.Name.Trim(), $cpu.LoadPercentage) -ForegroundColor White
    Write-Host ("  Memory (RAM) : {0} GB used / {1} GB total ({2} GB free)" -f $usedRamGB, $totalRamGB, $freeRamGB) -ForegroundColor Green
    Write-Host ("  System Drive : {0} GB free on {1}" -f $freeDiskGB, $env:SystemDrive) -ForegroundColor Green
    if ($bat) {
        Write-Host ("  Battery      : {0}% ({1})" -f $bat.EstimatedChargeRemaining, $(if ($bat.BatteryStatus -eq 2) { "Charging" } else { "On Battery" })) -ForegroundColor Yellow
    }
    Write-Host ("  Uptime       : {0}d {1}h {2}m" -f $uptime.Days, $uptime.Hours, $uptime.Minutes) -ForegroundColor Gray
    Write-Host ("  Local IPv4   : {0}" -f $(if ($localIp) { $localIp } else { "Disconnected" })) -ForegroundColor Gray
    Write-Host "========================================================" -ForegroundColor Cyan
    Write-Host ""
}

function jump {
    param(
        [string]$Name,
        [switch]$Save,
        [switch]$Remove,
        [switch]$List
    )
    $bmFile = Join-Path $global:SysupStateDir "bookmarks.json"
    if (-not (Test-Path $bmFile)) { "{}" | Set-Content $bmFile -Encoding UTF8 }

    $rawJson = Get-Content $bmFile -Raw -ErrorAction SilentlyContinue
    $map = @{}
    if (-not [string]::IsNullOrWhiteSpace($rawJson)) {
        $obj = $rawJson | ConvertFrom-Json
        foreach ($p in $obj.PSObject.Properties) { $map[$p.Name] = $p.Value }
    }

    if ($Save) {
        if ([string]::IsNullOrWhiteSpace($Name)) { $Name = Split-Path -Leaf (Get-Location) }
        $map[$Name] = (Get-Location).Path
        $tmp = "$bmFile.tmp"
        ($map | ConvertTo-Json -Depth 3) | Set-Content $tmp -Encoding UTF8 -Force
        Move-Item $tmp $bmFile -Force
        Write-Host "Saved bookmark '$Name' -> $($map[$Name])" -ForegroundColor Green
        return
    }

    if ($Remove) {
        if ($Name -and $map.ContainsKey($Name)) {
            $map.Remove($Name)
            $tmp = "$bmFile.tmp"
            ($map | ConvertTo-Json -Depth 3) | Set-Content $tmp -Encoding UTF8 -Force
            Move-Item $tmp $bmFile -Force
            Write-Host "Removed bookmark '$Name'." -ForegroundColor Yellow
        } else {
            Write-Host "Bookmark '$Name' not found." -ForegroundColor Yellow
        }
        return
    }

    if ($List -or [string]::IsNullOrWhiteSpace($Name)) {
        Write-Host ""
        Write-Host "=== SAVED DIRECTORY BOOKMARKS (Use: j <name> | j -Save <name>) ===" -ForegroundColor Cyan
        if ($map.Count -eq 0) {
            Write-Host "  (No bookmarks saved yet. Navigate to any folder and run: j -Save dev)" -ForegroundColor DarkGray
        } else {
            foreach ($k in ($map.Keys | Sort-Object)) {
                Write-Host ("  {0,-15} -> {1}" -f $k, $map[$k]) -ForegroundColor White
            }
        }
        Write-Host ""
        return
    }

    if ($map.ContainsKey($Name)) {
        if (Test-Path $map[$Name]) {
            Set-Location $map[$Name]
        } else {
            Write-Host "Saved path no longer exists: $($map[$Name])" -ForegroundColor Red
        }
    } else {
        Write-Host "Unknown bookmark '$Name'. Run 'j' to list saved bookmarks." -ForegroundColor Yellow
    }
}

function Register-SysupPowerTools([bool]$Enable) {
    if ($Enable) {
        Set-Alias -Name clean-temp -Value sweep -Scope Global -ErrorAction SilentlyContinue
        Set-Alias -Name x          -Value extract -Scope Global -ErrorAction SilentlyContinue
        Set-Alias -Name health     -Value sysinfo -Scope Global -ErrorAction SilentlyContinue
        Set-Alias -Name j          -Value jump -Scope Global -ErrorAction SilentlyContinue
    } else {
        Remove-Item Alias:\clean-temp, Alias:\x, Alias:\health, Alias:\j -ErrorAction SilentlyContinue
    }
}

Register-SysupPowerTools -Enable ([bool]$global:SysupConfig.PowerTools)




