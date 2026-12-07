<#
.SYNOPSIS
    Safe Level 1 cleanup for Windows 11 (caches, temp files, residual updaters, LiveKernelReports, Recycle Bin, DISM).
.DESCRIPTION
    Removes only regenerable caches, temporary files, and already-applied updater installers.
    If executed as Administrator, also cleans Windows\Temp, SoftwareDistribution\Download, LiveKernelReports, and WinSxS.
#>

$ErrorActionPreference = 'SilentlyContinue'

function Get-FreeSpaceGB {
    $drive = Get-PSDrive -Name C -PSProvider FileSystem
    return [math]::Round($drive.Free / 1GB, 2)
}

function Clear-FolderContents {
    param(
        [string]$Label,
        [string]$Path
    )
    if (Test-Path -LiteralPath $Path) {
        $beforeBytes = (Get-ChildItem -LiteralPath $Path -Recurse -Force -File | Measure-Object -Property Length -Sum).Sum
        if (-not $beforeBytes) { $beforeBytes = 0 }
        Get-ChildItem -LiteralPath $Path -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        $afterBytes = (Get-ChildItem -LiteralPath $Path -Recurse -Force -File | Measure-Object -Property Length -Sum).Sum
        if (-not $afterBytes) { $afterBytes = 0 }
        $freedMB = [math]::Round(($beforeBytes - $afterBytes) / 1MB, 1)
        Write-Host ("[OK] {0}: {1} MB freed ({2})" -f $Label, $freedMB, $Path) -ForegroundColor Green
    } else {
        Write-Host ("[--] {0}: not found ({1})" -f $Label, $Path) -ForegroundColor DarkGray
    }
}

$initialFreeGB = Get-FreeSpaceGB
Write-Host "=== LEVEL 1 SAFE CLEANUP ===" -ForegroundColor Cyan
Write-Host ("Initial free space on C:: {0} GB`n" -f $initialFreeGB)

# 1. User temp
Clear-FolderContents -Label "User Temp" -Path $env:TEMP

# 2. Dev & package manager caches
Clear-FolderContents -Label "npm-cache" -Path "$env:LOCALAPPDATA\npm-cache"
Clear-FolderContents -Label "uv cache" -Path "$env:LOCALAPPDATA\uv\cache"
Clear-FolderContents -Label "pip cache" -Path "$env:LOCALAPPDATA\pip\cache"
Clear-FolderContents -Label "NuGet packages" -Path "$env:USERPROFILE\.nuget\packages"
Clear-FolderContents -Label "HuggingFace cache" -Path "$env:USERPROFILE\.cache\huggingface"
Clear-FolderContents -Label "OpenCode cache" -Path "$env:USERPROFILE\.cache\opencode"
Clear-FolderContents -Label "Firebase cache" -Path "$env:USERPROFILE\.cache\firebase"

# 3. GPU shader caches (regenerated automatically)
Clear-FolderContents -Label "AMD DxcCache" -Path "$env:LOCALAPPDATA\AMD\DxcCache"
Clear-FolderContents -Label "AMD DxCache" -Path "$env:LOCALAPPDATA\AMD\DxCache"
Clear-FolderContents -Label "AMD OglCache" -Path "$env:LOCALAPPDATA\AMD\OglCache"
Clear-FolderContents -Label "NVIDIA DXCache" -Path "$env:LOCALAPPDATA\NVIDIA\DXCache"

# 4. Browser static caches (preserves sessions, passwords, and history)
Clear-FolderContents -Label "Edge Cache" -Path "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"
Clear-FolderContents -Label "Edge Code Cache" -Path "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Code Cache"
Clear-FolderContents -Label "Chrome Cache" -Path "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache"
Clear-FolderContents -Label "Chrome Code Cache" -Path "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Code Cache"

# 5. Residual *-updater installers
Get-ChildItem "$env:LOCALAPPDATA" -Directory -Filter "*-updater" | ForEach-Object {
    Clear-FolderContents -Label $_.Name -Path $_.FullName
}

# 6. Recycle Bin
try {
    Clear-RecycleBin -DriveLetter C -Force -ErrorAction Stop
    Write-Host "[OK] Recycle Bin emptied" -ForegroundColor Green
} catch {
    Write-Host "[--] Recycle Bin already empty or locked" -ForegroundColor DarkGray
}

# 7. Admin-only system cleanup
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    Write-Host "`n=== SYSTEM CLEANUP (ADMIN) ===" -ForegroundColor Cyan
    Clear-FolderContents -Label "Windows Temp" -Path "C:\Windows\Temp"
    Clear-FolderContents -Label "Windows Update Download" -Path "C:\Windows\SoftwareDistribution\Download"
    Clear-FolderContents -Label "LiveKernelReports" -Path "C:\Windows\LiveKernelReports"
    Write-Host "[..] Running DISM StartComponentCleanup..." -ForegroundColor Yellow
    dism.exe /Online /Cleanup-Image /StartComponentCleanup
} else {
    Write-Host "`n[INFO] Not running as Administrator: skipped Windows\Temp, SoftwareDistribution, LiveKernelReports, and DISM." -ForegroundColor Yellow
}

$finalFreeGB = Get-FreeSpaceGB
$totalFreedGB = [math]::Round($finalFreeGB - $initialFreeGB, 2)
Write-Host "`n=== SUMMARY ===" -ForegroundColor Cyan
Write-Host ("Initial free space: {0} GB" -f $initialFreeGB)
Write-Host ("Final free space:   {0} GB" -f $finalFreeGB)
Write-Host ("Total freed:        {0} GB" -f $totalFreedGB) -ForegroundColor Green
