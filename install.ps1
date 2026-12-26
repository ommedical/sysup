<#
.SYNOPSIS
    Installs sysup into the current user's PowerShell profile safely.
.DESCRIPTION
    Creates a backup of $PROFILE ($PROFILE.bak), removes any older sysup or manage-dev
    definitions cleanly via PowerShell's AST parser, and appends the full sysup suite.
#>
$ErrorActionPreference = "Stop"

$scriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceFile = Join-Path $scriptDir "sysup.ps1"

if (-not (Test-Path $sourceFile)) {
    Write-Error "sysup.ps1 was not found in $scriptDir."
    exit 1
}

$profileDir = Split-Path -Parent $PROFILE
if (-not (Test-Path $profileDir)) {
    New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
}
if (-not (Test-Path $PROFILE)) {
    "" | Set-Content $PROFILE -Encoding UTF8
}

# Back up existing profile before modifying
Copy-Item $PROFILE "$PROFILE.bak" -Force

# Remove older definitions safely using PowerShell's AST parser
$raw = Get-Content $PROFILE -Raw
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($raw, [ref]$tokens, [ref]$errors)
$oldFuncs = $ast.FindAll({
    param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -in @('manage-dev', 'sysup')
}, $true) | Sort-Object { $_.Extent.StartOffset } -Descending

foreach ($f in $oldFuncs) {
    $raw = $raw.Remove($f.Extent.StartOffset, $f.Extent.EndOffset - $f.Extent.StartOffset)
}
$raw = ($raw -replace "(?m)^Set-Alias\s+-Name\s+(sysupdate|manage-dev)\b.*$", "").Trim()

# Append full sysup.ps1
$sysupBody = Get-Content $sourceFile -Raw
($raw + [Environment]::NewLine + [Environment]::NewLine + $sysupBody.Trim()) | Set-Content $PROFILE -Encoding UTF8

Write-Host "Successfully installed 'sysup' into $PROFILE (backup saved to $PROFILE.bak)." -ForegroundColor Green
Write-Host "Run '. `$PROFILE' and then type 'sysup' to launch!" -ForegroundColor Cyan
