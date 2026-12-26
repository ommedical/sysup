<#
.SYNOPSIS
    Installs the full sysup Terminal Suite & Updater into the current user's PowerShell profile safely.
.DESCRIPTION
    1. Creates a backup of $PROFILE ($PROFILE.bak).
    2. Bootstraps dependencies dynamically (Oh My Posh via Winget, CaskaydiaCove Nerd Font, and 123 Oh My Posh themes).
    3. Configures Windows Terminal's default font face to 'CaskaydiaCove Nerd Font' if Windows Terminal is installed.
    4. Cleans any older suite functions/aliases from $PROFILE via PowerShell's AST parser and installs sysup.ps1.
#>
[CmdletBinding()]
param(
    [switch]$SkipDependencies
)

$ErrorActionPreference = "Stop"

$scriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceFile = Join-Path $scriptDir "sysup.ps1"

if (-not (Test-Path $sourceFile)) {
    Write-Error "sysup.ps1 was not found in $scriptDir."
    exit 1
}

Write-Host ""
Write-Host "================ SYSUP SUITE INSTALLER ================" -ForegroundColor Cyan

# --- Step 1: Bootstrap Dependencies (Oh My Posh, Nerd Font & Themes) ---
if (-not $SkipDependencies) {
    # 1A. Install Oh My Posh if missing
    if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            Write-Host "[1/4] Installing Oh My Posh via Winget..." -ForegroundColor Cyan
            winget install JanDeDobbeleer.OhMyPosh --source winget --scope user --force --accept-package-agreements --accept-source-agreements
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
        } else {
            Write-Host "[WARN] Winget not found; skipping automatic Oh My Posh install." -ForegroundColor Yellow
        }
    } else {
        Write-Host "[1/4] Oh My Posh is already installed." -ForegroundColor Green
    }

    # 1B. Download & Register CaskaydiaCove Nerd Font if not already installed
    $fontInstalled = (Test-Path "$env:LOCALAPPDATA\Microsoft\Windows\Fonts\CaskaydiaCoveNerdFont-Regular.ttf") -or
                     (Test-Path "$env:WINDIR\Fonts\CaskaydiaCoveNerdFont-Regular.ttf")

    if (-not $fontInstalled) {
        try {
            Write-Host "[2/4] Downloading & installing CaskaydiaCove Nerd Font..." -ForegroundColor Cyan
            $zip      = "$env:TEMP\CascadiaCodeNF_$(Get-Random).zip"
            $dir      = "$env:TEMP\CascadiaCodeNF_$(Get-Random)"
            $ghHost   = "github.com"
            $nfPath   = "ryanoasis/nerd-fonts/releases/latest/download/CascadiaCode.zip"
            $fullUrl  = "https://$ghHost/$nfPath"

            Invoke-WebRequest -Uri $fullUrl -OutFile $zip -UseBasicParsing -TimeoutSec 60
            Expand-Archive $zip -DestinationPath $dir -Force

            $fontsFolder = (New-Object -ComObject Shell.Application).Namespace(0x14)
            $ttfFiles = Get-ChildItem "$dir\*.ttf" | Where-Object { $_.Name -match "CaskaydiaCoveNerdFont-" }
            foreach ($font in $ttfFiles) {
                $fontsFolder.CopyHere($font.FullName, 0x10)
            }

            Remove-Item $zip, $dir -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "      Installed $($ttfFiles.Count) CaskaydiaCove Nerd Font files." -ForegroundColor Green
        } catch {
            Write-Host "      [WARN] Could not auto-install Nerd Font ($($_.Exception.Message))." -ForegroundColor Yellow
        }
    } else {
        Write-Host "[2/4] CaskaydiaCove Nerd Font is already installed." -ForegroundColor Green
    }

    # 1C. Download Official Oh My Posh Themes to ~/.poshthemes
    $themesDir = Join-Path $HOME ".poshthemes"
    $existingThemes = @(Get-ChildItem "$themesDir\*.omp.json" -ErrorAction SilentlyContinue)
    if ($existingThemes.Count -lt 10) {
        try {
            Write-Host "[3/4] Downloading official Oh My Posh themes to $themesDir..." -ForegroundColor Cyan
            New-Item -ItemType Directory -Path $themesDir -Force | Out-Null
            $tZip      = "$env:TEMP\poshthemes_$(Get-Random).zip"
            $ghHost    = "github.com"
            $ompPath   = "JanDeDobbeleer/oh-my-posh/releases/latest/download/themes.zip"
            $fullUrl   = "https://$ghHost/$ompPath"

            Invoke-WebRequest -Uri $fullUrl -OutFile $tZip -UseBasicParsing -TimeoutSec 60
            Expand-Archive $tZip -DestinationPath $themesDir -Force
            Remove-Item $tZip -Force -ErrorAction SilentlyContinue
            $count = (Get-ChildItem "$themesDir\*.omp.json").Count
            Write-Host "      Installed $count themes locally." -ForegroundColor Green
        } catch {
            Write-Host "      [WARN] Could not download themes bundle ($($_.Exception.Message))." -ForegroundColor Yellow
        }
    } else {
        Write-Host "[3/4] Oh My Posh themes already present ($($existingThemes.Count) themes)." -ForegroundColor Green
    }

    # 1D. Configure Windows Terminal Default Font Face Safely
    $wtSettingsPaths = @(
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"
    )
    foreach ($wtPath in $wtSettingsPaths) {
        if (Test-Path $wtPath) {
            try {
                Copy-Item $wtPath "$wtPath.bak" -Force
                $wtJson = Get-Content $wtPath -Raw | ConvertFrom-Json
                if (-not $wtJson.profiles) { $wtJson | Add-Member -NotePropertyName "profiles" -NotePropertyValue ([PSCustomObject]@{}) }
                if (-not $wtJson.profiles.defaults) { $wtJson.profiles | Add-Member -NotePropertyName "defaults" -NotePropertyValue ([PSCustomObject]@{}) }
                if (-not $wtJson.profiles.defaults.font) { $wtJson.profiles.defaults | Add-Member -NotePropertyName "font" -NotePropertyValue ([PSCustomObject]@{}) }
                $wtJson.profiles.defaults.font | Add-Member -NotePropertyName "face" -NotePropertyValue "CaskaydiaCove Nerd Font" -Force
                $wtJson | ConvertTo-Json -Depth 15 | Set-Content $wtPath -Encoding UTF8
                Write-Host "[4/4] Configured Windows Terminal default font to 'CaskaydiaCove Nerd Font'." -ForegroundColor Green
            } catch {
                Write-Host "      [INFO] Skipped auto-updating Windows Terminal settings.json (set font manually in Ctrl+, -> Appearance)." -ForegroundColor DarkGray
            }
        }
    }
}

# --- Step 2: Inject Suite Cleanly into $PROFILE via AST Parser ---
$profileDir = Split-Path -Parent $PROFILE
if (-not (Test-Path $profileDir)) { New-Item -ItemType Directory -Path $profileDir -Force | Out-Null }
if (-not (Test-Path $PROFILE)) { "" | Set-Content $PROFILE -Encoding UTF8 }

Copy-Item $PROFILE "$PROFILE.bak" -Force

$raw = Get-Content $PROFILE -Raw
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($raw, [ref]$tokens, [ref]$errors)

$suiteFuncs = @(
    'manage-dev', 'sysup', 'sysup-config', 'set-theme', 'clean-history',
    'backup-file', 'my-ip', 'Get-SysupSuiteConfig', 'Save-SysupSuiteConfig',
    'Apply-SysupReadLineSettings', 'Reset-DefaultPrompt', 'Apply-SysupPromptTheme', 'port', 'kill-port', 'sweep', 'extract', 'sysinfo', 'jump', 'Register-SysupPowerTools'
)

$oldFuncs = $ast.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -in $suiteFuncs
}, $true) | Sort-Object { $_.Extent.StartOffset } -Descending

foreach ($f in $oldFuncs) {
    $raw = $raw.Remove($f.Extent.StartOffset, $f.Extent.EndOffset - $f.Extent.StartOffset)
}

$raw = $raw -replace "(?m)^Set-Alias\s+-Name\s+(sysupdate|manage-dev|toggles|theme|ch|bf|ip|clean-temp|x|health|j)\b.*$", ""
$raw = $raw -replace "(?m)^Set-PSReadLineOption\s+-HistoryNoDuplicates.*$", ""
$raw = $raw -replace "(?m)^Set-PSReadLineOption\s+-Prediction(Source|ViewStyle).*$", ""
$raw = $raw -replace "(?m)^Set-PSReadLineKeyHandler\s+-Key\s+(Tab|UpArrow|DownArrow).*$", ""
$raw = $raw -replace "(?m)^clean-history\s+-Quiet.*$", ""
$raw = $raw -replace '(?ms)if\s*\(\s*Test-Path\s+\\$global:PoshActiveConfig\s*\)\s*\{[^}]*\}', ''
$raw = $raw -replace "(?m)^Apply-Sysup(ReadLineSettings|PromptTheme).*$", ""
$raw = $raw -replace "(?m)^\`$global:(PoshThemesDir|PoshActiveConfig|SysupStateDir|SysupConfigFile|SysupConfig)\b.*$", ""
$raw = $raw -replace "(?m)^if\s*\(-not\s*\(Test-Path\s+\`$global:SysupStateDir\)\)\s*\{[\s\S]*?\}", ""
$raw = $raw -replace "(?m)^if\s*\(\`$global:SysupConfig\.UtilityHelpers\)\s*\{[\s\S]*?\}", ""
$raw = $raw.Trim()

$sysupBody = Get-Content $sourceFile -Raw
if ([string]::IsNullOrWhiteSpace($raw)) {
    $sysupBody.Trim() | Set-Content $PROFILE -Encoding UTF8
} else {
    ($raw + [Environment]::NewLine + [Environment]::NewLine + $sysupBody.Trim()) | Set-Content $PROFILE -Encoding UTF8
}

Write-Host ""
Write-Host "Successfully installed 'sysup' Terminal Suite into $PROFILE (backup saved to $PROFILE.bak)." -ForegroundColor Green
Write-Host "Restart Windows Terminal (or run '. `$PROFILE') and try: sysup, theme, toggles, ch, bf, ip!" -ForegroundColor Cyan


