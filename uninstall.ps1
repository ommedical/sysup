<#
.SYNOPSIS
    Safely removes sysup and its aliases from the current user's PowerShell profile.
#>
$ErrorActionPreference = "Stop"

if (-not (Test-Path $PROFILE)) {
    Write-Host "No PowerShell profile found at $PROFILE." -ForegroundColor Yellow
    exit 0
}

Copy-Item $PROFILE "$PROFILE.bak" -Force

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
$raw | Set-Content $PROFILE -Encoding UTF8

Remove-Item Function:\sysup -ErrorAction SilentlyContinue
Remove-Item Alias:\sysupdate, Alias:\manage-dev -ErrorAction SilentlyContinue

Write-Host "Removed 'sysup' from $PROFILE (backup saved to $PROFILE.bak)." -ForegroundColor Green
Write-Host "Note: Your logs and ignore list in '$HOME\.sysup' were preserved; delete that folder manually if desired." -ForegroundColor DarkGray
