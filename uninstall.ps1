<#
.SYNOPSIS
    Safely removes the sysup Terminal Suite and its aliases from the current user's PowerShell profile.
#>
[CmdletBinding()]
param(
    [switch]$PurgeData
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $PROFILE)) {
    Write-Host "No PowerShell profile found at $PROFILE." -ForegroundColor Yellow
    exit 0
}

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

$raw | Set-Content $PROFILE -Encoding UTF8

Remove-Item Function:\sysup, Function:\sysup-config, Function:\set-theme, Function:\clean-history, Function:\backup-file, Function:\my-ip -ErrorAction SilentlyContinue
Remove-Item Alias:\sysupdate, Alias:\manage-dev, Alias:\toggles, Alias:\theme, Alias:\ch, Alias:\bf, Alias:\ip -ErrorAction SilentlyContinue

if ($PurgeData) {
    Remove-Item "$HOME\.sysup", "$HOME\.poshthemes" -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Removed 'sysup' from $PROFILE and purged ~/.sysup and ~/.poshthemes." -ForegroundColor Green
} else {
    Write-Host "Removed 'sysup' from $PROFILE (backup saved to $PROFILE.bak)." -ForegroundColor Green
    Write-Host "Note: Your logs, config, and themes in '~/.sysup' and '~/.poshthemes' were preserved (use -PurgeData to delete them)." -ForegroundColor DarkGray
}


