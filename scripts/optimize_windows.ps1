<#
.SYNOPSIS
    Parameterized Level 2 & RAM/Services optimizer for Windows 11.
.DESCRIPTION
    Executes ONLY the specific flags and target names explicitly approved by the user.
    Always verify changes with Get-PSDrive, Win32_OperatingSystem, and Get-Service.
#>
param(
    [switch]$DisableHibernation,
    [switch]$DisableReservedStorage,
    [string[]]$DisableOptionalFeatures = @(),
    [string[]]$RemoveCapabilities = @(),
    [string[]]$RemoveAppxPackages = @(),
    [string[]]$DisableServices = @(),
    [string[]]$ManualServices = @(),
    [string[]]$RemoveStartupRunKeys = @()
)

$ErrorActionPreference = 'Continue'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Error "This script requires Administrator privileges."
    exit 1
}

$freeDiskBefore = [math]::Round((Get-PSDrive C -PSProvider FileSystem).Free / 1GB, 2)
$osBefore = Get-CimInstance Win32_OperatingSystem
$freeRamBefore = [math]::Round($osBefore.FreePhysicalMemory / 1MB, 2)

if ($DisableHibernation) {
    Write-Host "[..] Disabling hibernation (powercfg /h off)..." -ForegroundColor Cyan
    powercfg /h off
}

if ($DisableReservedStorage) {
    Write-Host "[..] Disabling Windows Reserved Storage..." -ForegroundColor Cyan
    dism.exe /Online /Set-ReservedStorageState /State:Disabled
}

if ($DisableOptionalFeatures.Count -gt 0) {
    Write-Host "[..] Disabling optional features: $($DisableOptionalFeatures -join ', ')" -ForegroundColor Cyan
    Disable-WindowsOptionalFeature -Online -FeatureName $DisableOptionalFeatures -NoRestart
}

foreach ($cap in $RemoveCapabilities) {
    Write-Host "[..] Removing capability: $cap" -ForegroundColor Cyan
    Remove-WindowsCapability -Online -Name $cap -ErrorAction SilentlyContinue
}

foreach ($app in $RemoveAppxPackages) {
    $pkg = Get-AppxPackage -Name $app -ErrorAction SilentlyContinue
    if ($pkg) {
        Write-Host "[..] Removing Appx package: $app" -ForegroundColor Cyan
        $pkg | Remove-AppxPackage -ErrorAction SilentlyContinue
    }
}

foreach ($svcName in $DisableServices) {
    $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($svc) {
        Set-Service -Name $svcName -StartupType Disabled
        if ($svc.Status -ne 'Stopped') { Stop-Service -Name $svcName -Force -ErrorAction SilentlyContinue }
        Write-Host "[OK] Service $svcName -> Disabled & Stopped" -ForegroundColor Green
    }
}

foreach ($svcName in $ManualServices) {
    $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
    if ($svc) {
        Set-Service -Name $svcName -StartupType Manual
        if ($svc.Status -ne 'Stopped') { Stop-Service -Name $svcName -Force -ErrorAction SilentlyContinue }
        Write-Host "[OK] Service $svcName -> Manual & Stopped" -ForegroundColor Green
    }
}

foreach ($keyName in $RemoveStartupRunKeys) {
    foreach ($runPath in @(
        "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
    )) {
        if (Get-ItemProperty -Path $runPath -Name $keyName -ErrorAction SilentlyContinue) {
            Remove-ItemProperty -Path $runPath -Name $keyName -ErrorAction SilentlyContinue
            Write-Host "[OK] Removed startup key '$keyName' from $runPath" -ForegroundColor Green
        }
    }
}

Start-Sleep -Seconds 2
$freeDiskAfter = [math]::Round((Get-PSDrive C -PSProvider FileSystem).Free / 1GB, 2)
$osAfter = Get-CimInstance Win32_OperatingSystem
$freeRamAfter = [math]::Round($osAfter.FreePhysicalMemory / 1MB, 2)

Write-Host "`n=== OPTIMIZATION SUMMARY ===" -ForegroundColor Cyan
[PSCustomObject]@{
    DiskFreeBefore_GB = $freeDiskBefore
    DiskFreeAfter_GB  = $freeDiskAfter
    DiskFreed_GB      = [math]::Round($freeDiskAfter - $freeDiskBefore, 2)
    RamFreeBefore_GB  = $freeRamBefore
    RamFreeAfter_GB   = $freeRamAfter
    RamFreed_MB       = [math]::Round(($freeRamAfter - $freeRamBefore) * 1024, 1)
} | Format-Table -AutoSize
