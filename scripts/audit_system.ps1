<#
.SYNOPSIS
    Read-only Windows 11 system audit for disk space, caches, startup apps, and services.msc RAM usage.
.DESCRIPTION
    Performs zero modifications. Collects all metrics needed to present a categorized cleanup
    and optimization plan to the user before deleting or disabling anything.
#>
param(
    [switch]$IncludeDismAnalyze
)

$ErrorActionPreference = 'SilentlyContinue'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem

Write-Output "=== 1. SYSTEM & MEMORY ==="
[PSCustomObject]@{
    OS          = $os.Caption
    Version     = $os.Version
    IsAdmin     = $isAdmin
    TotalRAM_GB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
    FreeRAM_GB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    UsedRAM_GB  = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 2)
} | Format-List

Write-Output "=== 2. DRIVES & SYSTEM FILES ==="
Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Used -gt 0 -or $_.Free -gt 0 } | Select-Object Name,
    @{N='UsedGB';E={[math]::Round($_.Used/1GB,2)}},
    @{N='FreeGB';E={[math]::Round($_.Free/1GB,2)}},
    @{N='TotalGB';E={[math]::Round(($_.Used+$_.Free)/1GB,2)}} | Format-Table -AutoSize

Get-ChildItem C:\ -Force -File | Where-Object { $_.Length -gt 50MB } | Select-Object Name,
    @{N='SizeGB';E={[math]::Round($_.Length/1GB,2)}} | Format-Table -AutoSize

if ($isAdmin) {
    $resStorage = dism.exe /Online /Get-ReservedStorageState 2>&1 | Out-String
    Write-Output ($resStorage.Trim())
}
$rm = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\ReserveManager"
if ($rm) {
    [PSCustomObject]@{
        HardReserveGB = [math]::Round($rm.BaseHardReserveSize / 1GB, 2)
        SoftReserveGB = [math]::Round($rm.BaseSoftReserveSize / 1GB, 2)
    } | Format-Table -AutoSize
}

Write-Output "=== 3. USER PROFILE TOP FOLDERS (EXCLUDING AppData) ==="
$userFolders = Get-ChildItem -Path $env:USERPROFILE -Force | Where-Object { $_.PSIsContainer -and $_.Name -ne 'AppData' } | ForEach-Object {
    $s = (Get-ChildItem $_.FullName -Recurse -Force -File | Measure-Object -Property Length -Sum).Sum
    [PSCustomObject]@{ Folder = $_.Name; SizeGB = [math]::Round($s/1GB, 2); SizeMB = [math]::Round($s/1MB, 1) }
}
$userFolders | Where-Object { $_.SizeMB -ge 50 } | Sort-Object SizeMB -Descending | Format-Table -AutoSize

Write-Output "=== 4. APPDATA TOP FOLDERS & UPDATERS ==="
foreach ($base in @($env:LOCALAPPDATA, $env:APPDATA)) {
    Write-Output "--- $base ---"
    $items = Get-ChildItem -Path $base -Directory -Force | ForEach-Object {
        $s = (Get-ChildItem $_.FullName -Recurse -Force -File | Measure-Object -Property Length -Sum).Sum
        [PSCustomObject]@{ Folder = $_.Name; SizeGB = [math]::Round($s/1GB, 2) }
    }
    $items | Where-Object { $_.SizeGB -ge 0.25 } | Sort-Object SizeGB -Descending | Select-Object -First 12 | Format-Table -AutoSize
}

Write-Output "--- Residual *-updater folders ---"
$updaters = Get-ChildItem "$env:LOCALAPPDATA" -Directory -Filter "*-updater" | ForEach-Object {
    $s = (Get-ChildItem $_.FullName -Recurse -Force -File | Measure-Object -Property Length -Sum).Sum
    [PSCustomObject]@{ Folder = $_.Name; SizeMB = [math]::Round($s/1MB, 1) }
}
$updaters | Where-Object { $_.SizeMB -ge 1 } | Sort-Object SizeMB -Descending | Format-Table -AutoSize

Write-Output "=== 5. DEV, GPU, BROWSER & WINDOWS CACHES ==="
$cachePaths = @(
    @{Name="User Temp"; Path=$env:TEMP},
    @{Name="Windows Temp"; Path="C:\Windows\Temp"},
    @{Name="Windows Update Cache"; Path="C:\Windows\SoftwareDistribution\Download"},
    @{Name="LiveKernelReports"; Path="C:\Windows\LiveKernelReports"},
    @{Name="CrashDumps"; Path="$env:LOCALAPPDATA\CrashDumps"},
    @{Name="npm cache"; Path="$env:LOCALAPPDATA\npm-cache"},
    @{Name="pnpm store"; Path="$env:LOCALAPPDATA\pnpm\store"},
    @{Name="Yarn cache"; Path="$env:LOCALAPPDATA\Yarn\Cache"},
    @{Name="uv cache"; Path="$env:LOCALAPPDATA\uv\cache"},
    @{Name="pip cache"; Path="$env:LOCALAPPDATA\pip\cache"},
    @{Name="NuGet cache"; Path="$env:USERPROFILE\.nuget\packages"},
    @{Name="Gradle cache"; Path="$env:USERPROFILE\.gradle\caches"},
    @{Name="HuggingFace cache"; Path="$env:USERPROFILE\.cache\huggingface"},
    @{Name="OpenCode cache"; Path="$env:USERPROFILE\.cache\opencode"},
    @{Name="Firebase cache"; Path="$env:USERPROFILE\.cache\firebase"},
    @{Name="AMD DxcCache"; Path="$env:LOCALAPPDATA\AMD\DxcCache"},
    @{Name="AMD DxCache"; Path="$env:LOCALAPPDATA\AMD\DxCache"},
    @{Name="AMD OglCache"; Path="$env:LOCALAPPDATA\AMD\OglCache"},
    @{Name="NVIDIA DXCache"; Path="$env:LOCALAPPDATA\NVIDIA\DXCache"},
    @{Name="Edge Cache"; Path="$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"},
    @{Name="Edge Code Cache"; Path="$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Code Cache"},
    @{Name="Chrome Cache"; Path="$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache"},
    @{Name="Chrome Code Cache"; Path="$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Code Cache"}
)
$cacheResults = foreach ($c in $cachePaths) {
    if (Test-Path $c.Path) {
        $s = (Get-ChildItem $c.Path -Recurse -Force -File | Measure-Object -Property Length -Sum).Sum
        if ($s -gt 1MB) {
            [PSCustomObject]@{ Name=$c.Name; SizeMB=[math]::Round($s/1MB,1); SizeGB=[math]::Round($s/1GB,2); Path=$c.Path }
        }
    }
}
$cacheResults | Sort-Object SizeMB -Descending | Format-Table -AutoSize

Write-Output "=== 6. TOP INSTALLED PROGRAMS & GAMES ==="
$regPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*"
)
Get-ItemProperty $regPaths | Where-Object { $_.DisplayName -and $_.EstimatedSize -gt 102400 } |
    Select-Object DisplayName, @{N='SizeGB';E={[math]::Round($_.EstimatedSize/1048576, 2)}}, Publisher |
    Sort-Object SizeGB -Descending | Select-Object -First 20 | Format-Table -AutoSize

Write-Output "=== 7. REMOVABLE UWP BLOATWARE CANDIDATES ==="
Get-AppxPackage | Where-Object {
    $_.Name -match 'Clipchamp|Teams|Bing|News|Weather|Solitaire|Xbox|YourPhone|Zune|People|Feedback|GetHelp|Getstarted|3DViewer|MixedReality|OneNote|Todos|PowerAutomate|QuickAssist|DevHome|Copilot|OutlookForWindows|WebExperience|CrossDevice'
} | Select-Object Name | Sort-Object Name | Format-Table -AutoSize

Write-Output "=== 8. STARTUP REGISTRY ENTRIES ==="
foreach ($runPath in @(
    "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
)) {
    if (Test-Path $runPath) {
        Write-Output "--- $runPath ---"
        Get-ItemProperty $runPath | Select-Object * -ExcludeProperty PSPath, PSParentPath, PSChildName, PSDrive, PSProvider | Format-List
    }
}

Write-Output "=== 9. RUNNING & AUTO SERVICES (TOP 30 BY RAM) ==="
$procs = @{}
Get-Process | ForEach-Object { $procs[$_.Id] = $_ }
$svcList = Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' -or $_.StartMode -eq 'Auto' } | ForEach-Object {
    $ramMB = 0
    $procName = ''
    if ($_.ProcessId -gt 0 -and $procs.ContainsKey([int]$_.ProcessId)) {
        $p = $procs[[int]$_.ProcessId]
        $ramMB = [math]::Round($p.WorkingSet64 / 1MB, 1)
        $procName = $p.ProcessName
    }
    [PSCustomObject]@{
        Name        = $_.Name
        State       = $_.State
        StartMode   = $_.StartMode
        RAM_MB      = $ramMB
        Proc        = $procName
        DisplayName = $_.DisplayName
    }
}
$svcList | Sort-Object RAM_MB -Descending | Select-Object -First 30 | Format-Table -AutoSize

if ($IncludeDismAnalyze -and $isAdmin) {
    Write-Output "=== 10. DISM ANALYZE COMPONENT STORE (WinSxS) ==="
    dism.exe /Online /Cleanup-Image /AnalyzeComponentStore
}
