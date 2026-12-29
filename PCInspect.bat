@echo off
setlocal
title PCInspect - Hardware Health and Benchmark Inspector
set "SELF_BAT=%~f0"

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [INFO] Requesting Administrator privileges for full hardware diagnostics...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath $env:SELF_BAT -Verb RunAs"
    if %errorlevel% neq 0 (
        echo [WARN] Running without Administrator rights. Some SMART or BIOS details may be limited.
        powershell -NoProfile -ExecutionPolicy Bypass -Command "$raw = [System.IO.File]::ReadAllText($env:SELF_BAT, [System.Text.Encoding]::ASCII); $parts = [regex]::Split($raw, '(?m)^#__PS_START__\r?$'); if ($parts.Length -lt 2) { Write-Host '[ERROR] Marker not found.'; pause; exit 1 }; Invoke-Expression $parts[1]"
        exit /b
    )
    exit /b
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "$raw = [System.IO.File]::ReadAllText($env:SELF_BAT, [System.Text.Encoding]::ASCII); $parts = [regex]::Split($raw, '(?m)^#__PS_START__\r?$'); if ($parts.Length -lt 2) { Write-Host '[ERROR] Marker not found.'; pause; exit 1 }; Invoke-Expression $parts[1]"
exit /b

#__PS_START__
$ErrorActionPreference = "SilentlyContinue"
$Host.UI.RawUI.WindowTitle = "PCInspect - Hardware Health and Benchmark Inspector"

function Pause-Return {
    Write-Host ""
    Write-Host "Press any key to return to menu..." -ForegroundColor DarkGray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
}

function Show-Header {
    Clear-Host
    Write-Host "==================================================================" -ForegroundColor Cyan
    Write-Host "     PCInspect - Used PC Hardware Health & Benchmark Tool         " -ForegroundColor Cyan
    Write-Host "==================================================================" -ForegroundColor Cyan
    Write-Host ("  Time: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")) -ForegroundColor DarkGray
    Write-Host ""
}

function Get-BatteryInfo {
    $bat = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $bat) {
        return [pscustomobject]@{
            IsLaptop = $false
            DeviceType = "Desktop / No Battery Detected"
            ChargePct = $null
            Status = "N/A"
            DesignMWh = $null
            FullMWh = $null
            HealthPct = $null
            Cycles = $null
        }
    }

    $design = $null
    $full = $null
    $cycles = $null
    try {
        $sd = Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction Stop | Select-Object -First 1
        if ($sd -and $sd.DesignedCapacity -gt 0) { $design = [double]$sd.DesignedCapacity }
    } catch {}
    try {
        $fc = Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop | Select-Object -First 1
        if ($fc -and $fc.FullChargedCapacity -gt 0) { $full = [double]$fc.FullChargedCapacity }
    } catch {}
    try {
        $cc = Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount -ErrorAction Stop | Select-Object -First 1
        if ($cc -and $cc.CycleCount -gt 0) { $cycles = [int]$cc.CycleCount }
    } catch {}

    $health = $null
    if ($design -and $full -and $design -gt 0) {
        $health = [Math]::Round([Math]::Min(100.0, ($full / $design) * 100.0), 1)
    }

    return [pscustomobject]@{
        IsLaptop = $true
        DeviceType = "Laptop / Portable (Battery Present)"
        ChargePct = $bat.EstimatedChargeRemaining
        Status = $bat.BatteryStatus
        DesignMWh = $design
        FullMWh = $full
        HealthPct = $health
        Cycles = $cycles
    }
}

function Run-CpuBenchmark {
    param([int]$Iterations = 2500000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $acc = 0.0
    for ($i = 1; $i -le $Iterations; $i++) {
        $acc += [Math]::Sqrt($i) * 1.000001
    }
    $sw.Stop()
    $sec = [Math]::Max(0.001, $sw.Elapsed.TotalSeconds)
    $score = [int][Math]::Round(($Iterations / $sec) / 1000.0)
    return [pscustomobject]@{
        Seconds = [Math]::Round($sec, 2)
        Score   = $score
        Check   = [Math]::Round($acc, 2)
    }
}

function Run-RamBenchmark {
    param([int]$SizeMB = 128)
    $bytes = New-Object byte[] ($SizeMB * 1MB)
    $swWrite = [System.Diagnostics.Stopwatch]::StartNew()
    for ($i = 0; $i -lt $bytes.Length; $i += 4096) {
        $bytes[$i] = 0x5A
    }
    $swWrite.Stop()
    $swRead = [System.Diagnostics.Stopwatch]::StartNew()
    $sum = 0
    for ($i = 0; $i -lt $bytes.Length; $i += 4096) {
        $sum += $bytes[$i]
    }
    $swRead.Stop()
    $copy = New-Object byte[] ($SizeMB * 1MB)
    $swCopy = [System.Diagnostics.Stopwatch]::StartNew()
    [System.Buffer]::BlockCopy($bytes, 0, $copy, 0, $bytes.Length)
    $swCopy.Stop()
    $copyMBs = [Math]::Round($SizeMB / [Math]::Max(0.001, $swCopy.Elapsed.TotalSeconds), 0)
    return [pscustomobject]@{
        SizeMB   = $SizeMB
        CopyMBs  = $copyMBs
        CopySec  = [Math]::Round($swCopy.Elapsed.TotalSeconds, 3)
        Checksum = $sum
    }
}

function Run-DiskBenchmark {
    param([string]$DriveLetter = $env:SystemDrive, [int]$SizeMB = 128)
    $tempFile = Join-Path ($DriveLetter + "\") ("pcinspect_bench_" + [Guid]::NewGuid().ToString("N") + ".tmp")
    try {
        $chunk = New-Object byte[] (1MB)
        (New-Object Random).NextBytes($chunk)
        $swW = [System.Diagnostics.Stopwatch]::StartNew()
        $fs = [System.IO.File]::Open($tempFile, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        for ($i = 0; $i -lt $SizeMB; $i++) { $fs.Write($chunk, 0, $chunk.Length) }
        $fs.Flush($true)
        $fs.Close()
        $swW.Stop()
        $writeMBs = [Math]::Round($SizeMB / [Math]::Max(0.001, $swW.Elapsed.TotalSeconds), 1)

        $swR = [System.Diagnostics.Stopwatch]::StartNew()
        $fs2 = [System.IO.File]::OpenRead($tempFile)
        $buf = New-Object byte[] (1MB)
        while ($fs2.Read($buf, 0, $buf.Length) -gt 0) {}
        $fs2.Close()
        $swR.Stop()
        $readMBs = [Math]::Round($SizeMB / [Math]::Max(0.001, $swR.Elapsed.TotalSeconds), 1)

        return [pscustomobject]@{
            Drive    = $DriveLetter
            SizeMB   = $SizeMB
            WriteMBs = $writeMBs
            ReadMBs  = $readMBs
            Error    = $null
        }
    } catch {
        return [pscustomobject]@{
            Drive    = $DriveLetter
            SizeMB   = $SizeMB
            WriteMBs = 0
            ReadMBs  = 0
            Error    = $_.Exception.Message
        }
    } finally {
        if (Test-Path $tempFile) { Remove-Item $tempFile -Force -ErrorAction SilentlyContinue }
    }
}

function Get-FullReportText {
    $lines = @()
    $lines += "=================================================================="
    $lines += "            PCInspect - Hardware Health & Audit Report            "
    $lines += "=================================================================="
    $lines += ("Generated: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
    $lines += ""

    $cs   = Get-CimInstance Win32_ComputerSystem
    $os   = Get-CimInstance Win32_OperatingSystem
    $bios = Get-CimInstance Win32_BIOS
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu  = Get-CimInstance Win32_VideoController
    $bat  = Get-BatteryInfo

    $lines += "[SYSTEM & DEVICE TYPE]"
    $lines += ("  Device Type    : " + $bat.DeviceType)
    $lines += ("  Manufacturer   : " + $cs.Manufacturer)
    $lines += ("  Model          : " + $cs.Model)
    $lines += ("  BIOS Version   : " + $bios.SMBIOSBIOSVersion)
    if ($bios.ReleaseDate) {
        $ageYears = [Math]::Round(((Get-Date) - $bios.ReleaseDate).TotalDays / 365.25, 1)
        $lines += ("  BIOS Date      : " + $bios.ReleaseDate.ToString("yyyy-MM-dd") + " (~$ageYears yrs since BIOS release)")
    }
    $lines += ("  OS             : " + $os.Caption + " (" + $os.OSArchitecture + ")")
    if ($os.InstallDate) {
        $lines += ("  OS Install Date: " + $os.InstallDate.ToString("yyyy-MM-dd"))
    }
    $uptime = (Get-Date) - $os.LastBootUpTime
    $lines += ("  Uptime         : {0}d {1}h {2}m" -f $uptime.Days, $uptime.Hours, $uptime.Minutes)
    $lines += ""

    $lines += "[BATTERY HEALTH]"
    if (-not $bat.IsLaptop) {
        $lines += "  No battery detected (Desktop system)."
    } else {
        $lines += ("  Current Charge : " + $bat.ChargePct + "%")
        if ($bat.DesignMWh) { $lines += ("  Design Capacity: " + [Math]::Round($bat.DesignMWh, 0) + " mWh") }
        if ($bat.FullMWh)   { $lines += ("  Full Capacity  : " + [Math]::Round($bat.FullMWh, 0) + " mWh") }
        if ($bat.HealthPct) { $lines += ("  Battery Health : " + $bat.HealthPct + "%") }
        if ($bat.Cycles)    { $lines += ("  Cycle Count    : " + $bat.Cycles) }
    }
    $lines += ""

    $lines += "[CPU]"
    $lines += ("  Model          : " + $cpu.Name.Trim())
    $lines += ("  Cores / Threads: " + $cpu.NumberOfCores + " / " + $cpu.NumberOfLogicalProcessors)
    $lines += ("  Max Clock      : " + $cpu.MaxClockSpeed + " MHz")
    $lines += ""

    $lines += "[MEMORY (RAM)]"
    $totalRamGB = [Math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
    $freeRamGB  = [Math]::Round(($os.FreePhysicalMemory * 1KB) / 1GB, 2)
    $lines += ("  Total / Free   : $totalRamGB GB / $freeRamGB GB")
    $sticks = @(Get-CimInstance Win32_PhysicalMemory)
    $lines += ("  Installed Sticks: " + $sticks.Count)
    foreach ($s in $sticks) {
        $capGB = [Math]::Round($s.Capacity / 1GB, 1)
        $lines += ("    - $capGB GB | $($s.Speed) MHz | $($s.Manufacturer) | $($s.DeviceLocator)")
    }
    $lines += ""

    $lines += "[STORAGE & DISK HEALTH]"
    $disks = Get-PhysicalDisk -ErrorAction SilentlyContinue
    if ($disks) {
        foreach ($d in $disks) {
            $szGB = [Math]::Round($d.Size / 1GB, 1)
            $lines += ("  - {0} | {1} | {2} GB | Health: {3} | Status: {4}" -f $d.FriendlyName, $d.MediaType, $szGB, $d.HealthStatus, $d.OperationalStatus)
        }
    } else {
        Get-CimInstance Win32_DiskDrive | ForEach-Object {
            $szGB = [Math]::Round($_.Size / 1GB, 1)
            $lines += ("  - {0} | {1} GB | Status: {2}" -f $_.Model, $szGB, $_.Status)
        }
    }
    $lines += ""

    $lines += "[GRAPHICS (GPU)]"
    foreach ($g in $gpu) {
        $vramMB = if ($g.AdapterRAM) { [Math]::Round($g.AdapterRAM / 1MB, 0) } else { 0 }
        $lines += ("  - {0} | Driver: {1} | VRAM: {2} MB" -f $g.Name, $g.DriverVersion, $vramMB)
    }

    return ($lines -join "`r`n")
}

function Action-FullOverview {
    Show-Header
    Write-Host "--- [1] FULL HARDWARE & SYSTEM OVERVIEW ---" -ForegroundColor White
    Write-Host ""
    Write-Host (Get-FullReportText) -ForegroundColor Gray
    Pause-Return
}

function Action-BatteryHealth {
    Show-Header
    Write-Host "--- [2] BATTERY & DEVICE TYPE CHECK ---" -ForegroundColor White
    Write-Host ""
    $bat = Get-BatteryInfo
    if (-not $bat.IsLaptop) {
        Write-Host "  [DESKTOP] No battery detected. This machine appears to be a Desktop PC." -ForegroundColor Cyan
    } else {
        Write-Host "  [LAPTOP] Battery detected." -ForegroundColor Green
        Write-Host ("  Current Charge  : {0}%" -f $bat.ChargePct) -ForegroundColor White
        if ($bat.DesignMWh) { Write-Host ("  Design Capacity : {0:N0} mWh" -f $bat.DesignMWh) -ForegroundColor Gray }
        if ($bat.FullMWh)   { Write-Host ("  Full Charge Cap : {0:N0} mWh" -f $bat.FullMWh) -ForegroundColor Gray }
        if ($bat.HealthPct) {
            $col = if ($bat.HealthPct -ge 80) { "Green" } elseif ($bat.HealthPct -ge 60) { "Yellow" } else { "Red" }
            $verdict = if ($bat.HealthPct -ge 80) { "GOOD" } elseif ($bat.HealthPct -ge 60) { "FAIR (some wear)" } else { "POOR (consider replacing)" }
            Write-Host ("  Battery Health  : {0}%  [{1}]" -f $bat.HealthPct, $verdict) -ForegroundColor $col
        } else {
            Write-Host "  Battery Health  : Capacity data unavailable via WMI." -ForegroundColor Yellow
        }
        if ($bat.Cycles) { Write-Host ("  Cycle Count     : {0}" -f $bat.Cycles) -ForegroundColor Cyan }
        Write-Host ""
        $ans = Read-Host "Generate official Windows HTML Battery Report (powercfg /batteryreport)? (Y/N)"
        if ($ans -in @("Y", "y")) {
            $repPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "PCInspect-BatteryReport.html"
            powercfg /batteryreport /output "$repPath" | Out-Null
            if (Test-Path $repPath) {
                Write-Host "[SUCCESS] Saved to: $repPath" -ForegroundColor Green
                Start-Process "$repPath"
            }
        }
    }
    Pause-Return
}

function Action-DiskHealth {
    Show-Header
    Write-Host "--- [3] DISK HEALTH & SMART STATUS ---" -ForegroundColor White
    Write-Host ""
    $disks = Get-PhysicalDisk -ErrorAction SilentlyContinue
    if ($disks) {
        foreach ($d in $disks) {
            $col = if ($d.HealthStatus -eq "Healthy") { "Green" } else { "Red" }
            $szGB = [Math]::Round($d.Size / 1GB, 1)
            Write-Host ("  {0} ({1}, {2} GB, {3})" -f $d.FriendlyName, $d.MediaType, $szGB, $d.BusType) -ForegroundColor White
            Write-Host ("     Health: {0}   Status: {1}" -f $d.HealthStatus, $d.OperationalStatus) -ForegroundColor $col
            $rel = Get-StorageReliabilityCounter -PhysicalDisk $d -ErrorAction SilentlyContinue
            if ($rel) {
                $parts = @()
                if ($null -ne $rel.Temperature)     { $parts += "Temp: $($rel.Temperature) C" }
                if ($null -ne $rel.Wear)            { $parts += "Wear: $($rel.Wear)%" }
                if ($null -ne $rel.PowerOnHours)    { $parts += "PowerOn: $($rel.PowerOnHours) hrs" }
                if ($null -ne $rel.ReadErrorsTotal) { $parts += "ReadErr: $($rel.ReadErrorsTotal)" }
                if ($parts.Count -gt 0) {
                    Write-Host ("     " + ($parts -join " | ")) -ForegroundColor Cyan
                }
            }
        }
    } else {
        Get-CimInstance Win32_DiskDrive | Format-Table Model, InterfaceType, Size, Status -AutoSize
    }
    Pause-Return
}

function Action-RunBenchmarks {
    Show-Header
    Write-Host "--- [4] QUICK BENCHMARK (CPU + RAM + DISK) ---" -ForegroundColor White
    Write-Host ""
    Write-Host "[*] Running CPU compute benchmark..." -ForegroundColor Yellow
    $cpuRes = Run-CpuBenchmark -Iterations 2500000
    $cpuRating = if ($cpuRes.Score -ge 1500) { "FAST" } elseif ($cpuRes.Score -ge 800) { "GOOD" } else { "ENTRY / OLDER" }
    Write-Host ("    CPU Score : {0} pts ({1} s) [{2}]" -f $cpuRes.Score, $cpuRes.Seconds, $cpuRating) -ForegroundColor Green

    Write-Host "[*] Running RAM memory-copy benchmark (128 MB)..." -ForegroundColor Yellow
    $ramRes = Run-RamBenchmark -SizeMB 128
    Write-Host ("    RAM Copy  : {0:N0} MB/s ({1} s)" -f $ramRes.CopyMBs, $ramRes.CopySec) -ForegroundColor Cyan

    Write-Host "[*] Running Disk sequential write/read benchmark (128 MB on $env:SystemDrive)..." -ForegroundColor Yellow
    $diskRes = Run-DiskBenchmark -DriveLetter $env:SystemDrive -SizeMB 128
    if ($diskRes.Error) {
        Write-Host ("    Disk Bench: FAILED ({0})" -f $diskRes.Error) -ForegroundColor Red
    } else {
        $dType = if ($diskRes.ReadMBs -ge 1000) { "NVMe SSD" } elseif ($diskRes.ReadMBs -ge 250) { "SATA SSD" } else { "HDD / Slow Storage" }
        Write-Host ("    Disk Write: {0:N1} MB/s | Read: {1:N1} MB/s [{2}]" -f $diskRes.WriteMBs, $diskRes.ReadMBs, $dType) -ForegroundColor Green
    }
    Pause-Return
}

function Action-RamDetails {
    Show-Header
    Write-Host "--- [5] MEMORY (RAM) STICKS & DETAILS ---" -ForegroundColor White
    Write-Host ""
    $cs = Get-CimInstance Win32_ComputerSystem
    $os = Get-CimInstance Win32_OperatingSystem
    Write-Host ("  Total Installed: {0:N2} GB" -f ($cs.TotalPhysicalMemory / 1GB)) -ForegroundColor Cyan
    Write-Host ("  Currently Free : {0:N2} GB" -f (($os.FreePhysicalMemory * 1KB) / 1GB)) -ForegroundColor Green
    Write-Host ""
    $sticks = Get-CimInstance Win32_PhysicalMemory
    foreach ($s in $sticks) {
        Write-Host ("  Slot: {0,-12} | {1,4:N1} GB | {2} MHz | {3} | Part: {4}" -f $s.DeviceLocator, ($s.Capacity / 1GB), $s.Speed, $s.Manufacturer, $s.PartNumber.Trim()) -ForegroundColor Gray
    }
    Pause-Return
}

function Action-ExportReport {
    Show-Header
    Write-Host "--- [6] EXPORT FULL HEALTH REPORT (.TXT) ---" -ForegroundColor White
    Write-Host ""
    $reportPath = Join-Path ([Environment]::GetFolderPath("Desktop")) ("PCInspect-Report-" + (Get-Date -Format "yyyyMMdd-HHmmss") + ".txt")
    $content = Get-FullReportText
    [System.IO.File]::WriteAllText($reportPath, $content, [System.Text.Encoding]::ASCII)
    Write-Host "[SUCCESS] Report saved to:" -ForegroundColor Green
    Write-Host "  $reportPath" -ForegroundColor Cyan
    Pause-Return
}

function Action-CreateShortcut {
    Show-Header
    Write-Host "--- [7] CREATE DESKTOP SHORTCUT WITH PCINSPECT ICON ---" -ForegroundColor White
    Write-Host ""
    $scriptPath = $env:SELF_BAT
    $scriptDir = Split-Path -Parent $scriptPath
    $iconPath = Join-Path $scriptDir "assets\icon.ico"
    $shortcutPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "PCInspect.lnk"

    $wsh = New-Object -ComObject WScript.Shell
    $sc = $wsh.CreateShortcut($shortcutPath)
    $sc.TargetPath = $scriptPath
    $sc.WorkingDirectory = $scriptDir
    $sc.Description = "PCInspect - Hardware Health and Benchmark Inspector"
    if (Test-Path $iconPath) { $sc.IconLocation = "$iconPath,0" }
    $sc.Save()

    $bytes = [System.IO.File]::ReadAllBytes($shortcutPath)
    $bytes[0x15] = $bytes[0x15] -bor 0x20
    [System.IO.File]::WriteAllBytes($shortcutPath, $bytes)

    Write-Host "[SUCCESS] Desktop shortcut created: $shortcutPath" -ForegroundColor Green
    Pause-Return
}

while ($true) {
    Show-Header
    Write-Host "  [1] Full Hardware & System Age Overview" -ForegroundColor Green
    Write-Host "  [2] Battery Health & Laptop/Desktop Detection" -ForegroundColor Cyan
    Write-Host "  [3] Disk Health, SMART & Power-On Hours"
    Write-Host "  [4] Quick Benchmark (CPU + RAM + Disk Read/Write)" -ForegroundColor Yellow
    Write-Host "  [5] Memory (RAM) Slots & Speed Details"
    Write-Host "  [6] Export Full Health Report to Desktop (.txt)"
    Write-Host "  [7] Create Desktop Shortcut with PCInspect Icon"
    Write-Host "  [0] Exit" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "==================================================================" -ForegroundColor Cyan
    $choice = (Read-Host "Select an option (0-7)").Trim()
    switch ($choice) {
        "1" { Action-FullOverview }
        "2" { Action-BatteryHealth }
        "3" { Action-DiskHealth }
        "4" { Action-RunBenchmarks }
        "5" { Action-RamDetails }
        "6" { Action-ExportReport }
        "7" { Action-CreateShortcut }
        "0" { Write-Host "Bye." -ForegroundColor Gray; exit 0 }
        default { Write-Host "[WARN] Invalid selection: '$choice'" -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
}
