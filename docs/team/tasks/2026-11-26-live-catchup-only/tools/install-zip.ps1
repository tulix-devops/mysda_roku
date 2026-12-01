<#
  Installs a given sideload zip on the dev Roku exactly as it is (no repack),
  so a QA bundle can be proven by installing the very file that is shared.
  Reads ROKU_DEV_TARGET / ROKU_DEV_PASSWORD from the repo's .env (the same way
  tools/capture.ps1 does) and passes the password through tools/_curlauth.ps1,
  never on the command line.
  Usage: ./install-zip.ps1 -Zip <path>
#>
param([Parameter(Mandatory = $true)][string]$Zip)
$ErrorActionPreference = 'Stop'
$root = 'D:\Roku\mysdatv'
. (Join-Path $root 'tools\_curlauth.ps1')
$Target = $null; $Password = $null
Get-Content (Join-Path $root '.env') | ForEach-Object {
    if ($_ -match '^\s*([A-Z_]+)\s*=\s*(.+?)\s*$') {
        if ($Matches[1] -eq 'ROKU_DEV_TARGET')   { $Target   = $Matches[2] }
        if ($Matches[1] -eq 'ROKU_DEV_PASSWORD') { $Password = $Matches[2] }
    }
}
if (-not $Target -or -not $Password) { throw 'ROKU_DEV_TARGET / ROKU_DEV_PASSWORD missing in .env.' }
$authFile = New-CurlAuthFile -Password $Password
try {
    # Remove the dev channel first, so the Roku really installs this file
    # instead of answering "Identical to previous version".
    $null = & curl.exe -s --digest --config $authFile `
        -F 'mysubmit=Delete' -F 'archive=' -F 'passwd=' "http://$Target/plugin_install"
    $response = & curl.exe -s --digest --config $authFile `
        -F 'mysubmit=Replace' -F "archive=@$Zip" -F 'passwd=' "http://$Target/plugin_install"
} finally {
    Remove-CurlAuthFile $authFile
}
if ($response -match 'Install Success|Identical to previous version') {
    $m = [regex]::Match($response, 'Install Success|Identical to previous version').Value
    Write-Host "installed: $m"
    exit 0
}
$detail = [regex]::Matches($response, '<font color="red">(.*?)</font>') | ForEach-Object { $_.Groups[1].Value.Trim() } | Where-Object { $_ }
Write-Host 'INSTALL FAILED'; $detail | ForEach-Object { Write-Host "  $_" }
exit 1
