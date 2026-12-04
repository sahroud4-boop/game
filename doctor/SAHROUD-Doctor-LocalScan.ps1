# SAHROUD Windows Doctor - Local Read-only Diagnostic
# No repairs, cleanup, service changes, or registry writes are performed.
$ErrorActionPreference = "SilentlyContinue"
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$outDir = Join-Path $env:USERPROFILE "Desktop"
if (!(Test-Path $outDir)) { $outDir = $env:TEMP }
$outFile = Join-Path $outDir ("SAHROUD-Windows-Doctor-" + $stamp + ".txt")
$lines = New-Object System.Collections.Generic.List[string]
function Add-Section([string]$title) { $lines.Add(""); $lines.Add("==== " + $title + " ====") }
function Add-Line([string]$text) { $lines.Add($text) }
Add-Section "Report metadata and scope"
Add-Line "SAHROUD Windows Doctor local scan | Script version: 1.2.0"
Add-Line ("Report generated: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz"))
Add-Line ("Collection window for event logs: last 14 days (from " + (Get-Date).AddDays(-14).ToString("yyyy-MM-dd HH:mm:ss") + ")")
Add-Line "Mode: read-only inventory; no repair, cleanup, registry write, service modification, or update installation."
Add-Line "Coverage: system/RAM, short CPU-process sample, volumes, disk/SMART if supported, startup, services, devices/drivers, scheduled tasks, installed apps, recent event logs, boot performance, and Windows Update inventory."
Add-Line "Coverage is best-effort and varies by Windows version, permissions, enabled logs, and provider support; absence of a result is not proof of absence of a problem."
function Get-WmiCompat([string]$className) {
  try { return Get-CimInstance -ClassName $className -ErrorAction Stop } catch {
    try { return Get-WmiObject -Class $className -ErrorAction Stop } catch { return $null }
  }
}
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "جمع‌آوری مشخصات پایه" -PercentComplete 10
Add-Section "System"
Add-Line ("Computer: " + $env:COMPUTERNAME)
Add-Line ("User: " + $env:USERNAME)
Add-Line ("OS: " + (Get-WmiCompat "Win32_OperatingSystem" | Select-Object -ExpandProperty Caption))
Add-Line ("OS Version: " + (Get-WmiCompat "Win32_OperatingSystem" | Select-Object -ExpandProperty Version))
Add-Line ("Last Boot: " + (Get-WmiCompat "Win32_OperatingSystem" | Select-Object -ExpandProperty LastBootUpTime))
Add-Line ("PowerShell: " + $PSVersionTable.PSVersion.ToString())
Add-Line ("OS Architecture: " + (Get-WmiCompat "Win32_OperatingSystem" | Select-Object -ExpandProperty OSArchitecture))
Add-Line ("PowerShell Process Architecture: " + [IntPtr]::Size * 8 + "-bit")
try {
  $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $currentPrincipal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)
  $isAdmin = $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  Add-Line ("Running with Administrator rights: " + $isAdmin)
  if (!$isAdmin) { Add-Line "NOTE: Running without elevation can limit access to some device, event, and system inventories; the launcher does not request UAC automatically." }
} catch { Add-Line "Administrator privilege status could not be determined." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی حافظه" -PercentComplete 25
Add-Section "Physical Memory"
$ram = Get-WmiCompat "Win32_PhysicalMemory"
if ($ram) {
  $total = ($ram | Measure-Object -Property Capacity -Sum).Sum
  Add-Line ("Total RAM (GB): " + [math]::Round(($total / 1GB),2))
  foreach ($m in $ram) { Add-Line ("Module: " + $m.Manufacturer + " | " + $m.PartNumber + " | " + [math]::Round(($m.Capacity/1GB),2) + " GB | " + $m.Speed + " MHz") }
} else { Add-Line "RAM details unavailable through WMI/CIM." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "نمونه‌برداری مصرف CPU و پردازش‌ها (۳ ثانیه)" -PercentComplete 32
Add-Section "Live resource snapshot (short sample)"
try {
  $logicalCpu = [int](Get-WmiCompat "Win32_ComputerSystem" | Select-Object -ExpandProperty NumberOfLogicalProcessors)
  if ($logicalCpu -lt 1) { $logicalCpu = 1 }
  $procStart = Get-Process | Select-Object Id, ProcessName, CPU, WorkingSet
  Start-Sleep -Seconds 3
  $procEnd = Get-Process | Select-Object Id, ProcessName, CPU, WorkingSet
  $startById = @{}
  foreach ($p in $procStart) { $startById[[int]$p.Id] = $p }
  $cpuRows = @()
  foreach ($p in $procEnd) {
    if ($startById.ContainsKey([int]$p.Id) -and $null -ne $p.CPU -and $null -ne $startById[[int]$p.Id].CPU) {
      $delta = [double]$p.CPU - [double]$startById[[int]$p.Id].CPU
      if ($delta -ge 0) {
        $cpuRows += New-Object PSObject -Property @{ Name=$p.ProcessName; Id=$p.Id; CpuPct=[math]::Round(($delta / 3 / $logicalCpu * 100),1); MemoryMB=[math]::Round(($p.WorkingSet / 1MB),1) }
      }
    }
  }
  Add-Line "CPU ranking uses process CPU-time delta over a 3-second sample; percentages are normalized by logical processor count and may vary."
  Add-Line "Top CPU processes:"
  foreach ($p in ($cpuRows | Sort-Object CpuPct -Descending | Select-Object -First 8)) { Add-Line ("  " + $p.Name + " (PID " + $p.Id + ") | CPU approx " + $p.CpuPct + "% | RAM " + $p.MemoryMB + " MB") }
  Add-Line "Top memory processes:"
  foreach ($p in ($cpuRows | Sort-Object MemoryMB -Descending | Select-Object -First 8)) { Add-Line ("  " + $p.Name + " (PID " + $p.Id + ") | RAM " + $p.MemoryMB + " MB | sampled CPU " + $p.CpuPct + "%") }
} catch { Add-Line "Process resource sampling unavailable on this system/session." }
Add-Section "Logical volumes free space"
try {
  $volumes = Get-WmiCompat "Win32_LogicalDisk" | Where-Object { $_.DriveType -eq 3 -and $_.Size -gt 0 }
  foreach ($v in $volumes) {
    $freePct = [math]::Round(($v.FreeSpace / $v.Size * 100),1)
    Add-Line ($v.DeviceID + " | " + $v.VolumeName + " | Free " + [math]::Round(($v.FreeSpace/1GB),2) + " GB of " + [math]::Round(($v.Size/1GB),2) + " GB (" + $freePct + "% free)")
  }
} catch { Add-Line "Logical volume free-space query unavailable." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی دیسک‌ها و SMART" -PercentComplete 40
Add-Section "Disk / SMART"
$disks = Get-WmiCompat "Win32_DiskDrive"
foreach ($d in $disks) { Add-Line ("Disk: " + $d.Model + " | " + [math]::Round(($d.Size/1GB),2) + " GB | Interface: " + $d.InterfaceType + " | Status: " + $d.Status) }
$smart = Get-WmiCompat "MSStorageDriver_FailurePredictStatus"
if ($smart) { foreach ($s in $smart) { Add-Line ("SMART PredictFailure: " + $s.PredictFailure + " | Reason code: " + $s.Reason) } } else { Add-Line "SMART predictive status unavailable; this does not prove disk health." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "فهرست Startup" -PercentComplete 55
Add-Section "Startup entries (read-only)"
$runPaths = @("HKLM:\Software\Microsoft\Windows\CurrentVersion\Run","HKCU:\Software\Microsoft\Windows\CurrentVersion\Run","HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Run")
foreach ($p in $runPaths) {
  if (Test-Path $p) { Add-Line ("Registry key: " + $p); $props = Get-ItemProperty $p; if ($props) { $props.PSObject.Properties | Where-Object { $_.Name -notmatch "^PS" } | ForEach-Object { Add-Line ("  " + $_.Name + " = " + $_.Value) } } }
}
$startupFolders = @("$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup","$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Startup")
foreach ($folder in $startupFolders) { if (Test-Path $folder) { Get-ChildItem $folder | ForEach-Object { Add-Line ("Startup folder item: " + $_.FullName) } }  }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "تحلیل فهرست Startup" -PercentComplete 62
Add-Section "Startup inventory and preliminary review (read-only)"
try {
  $startupCmds = @(Get-WmiCompat "Win32_StartupCommand")
  Add-Line ("Startup commands discovered through WMI: " + $startupCmds.Count)
  foreach ($entry in $startupCmds) {
    Add-Line ("Name: " + $entry.Name + " | User: " + $entry.User + " | Location: " + $entry.Location + " | Command: " + $entry.Command)
  }
  $nameGroups = @($startupCmds | Group-Object -Property Name | Where-Object { $_.Count -gt 1 })
  if ($nameGroups.Count -gt 0) {
    Add-Line "Potential duplicate startup names (review manually; duplicates can be legitimate):"
    foreach ($g in $nameGroups) { Add-Line ("  " + $g.Name + " | entries: " + $g.Count) }
  } else { Add-Line "No duplicate startup names detected in this WMI inventory." }
  Add-Line "Startup count alone does not establish boot impact. Check Task Manager > Startup apps for measured Startup impact and disable only entries you recognize and do not need."
} catch { Add-Line "WMI startup command inventory unavailable." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی سرویس‌ها" -PercentComplete 64
Add-Section "Services (automatic start, read-only)"
$services = Get-WmiCompat "Win32_Service" | Where-Object { $_.StartMode -eq "Auto" }
foreach ($svc in $services) { Add-Line ($svc.Name + " | State: " + $svc.State + " | Start: " + $svc.StartMode + " | " + $svc.DisplayName) }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی وضعیت دستگاه‌ها و درایورها" -PercentComplete 68
Add-Section "Device and driver inventory (read-only)"
$problemDevices = @()
try {
  $pnp = @(Get-WmiCompat "Win32_PnPEntity")
  $problemDevices = @($pnp | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
  Add-Line ("Plug-and-play devices inventoried: " + $pnp.Count)
  if ($problemDevices.Count -gt 0) {
    Add-Line "Devices reporting nonzero Configuration Manager codes (review device manager; codes do not alone prove driver conflict):"
    foreach ($dev in $problemDevices) {
      Add-Line ("Name: " + $dev.Name + " | Code: " + $dev.ConfigManagerErrorCode + " | PNP ID: " + $dev.PNPDeviceID)
    }
  } else { Add-Line "No devices with nonzero Configuration Manager codes were returned by WMI." }
} catch { Add-Line "Plug-and-play device inventory unavailable." }
try {
  $signedDrivers = @(Get-WmiCompat "Win32_PnPSignedDriver")
  Add-Line ("Signed PnP drivers inventoried: " + $signedDrivers.Count)
  foreach ($drv in ($signedDrivers | Where-Object { $_.DeviceName -and $_.DriverVersion } | Select-Object -First 40)) {
    Add-Line ("Device: " + $drv.DeviceName + " | Provider: " + $drv.DriverProviderName + " | Version: " + $drv.DriverVersion + " | Date: " + $drv.DriverDate + " | INF: " + $drv.InfName)
  }
  if ($signedDrivers.Count -gt 40) { Add-Line "Driver listing capped at 40 entries to keep the report concise." }
} catch { Add-Line "Signed driver inventory unavailable." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی وظایف زمان‌بندی‌شده و برنامه‌های نصب‌شده" -PercentComplete 71
Add-Section "Third-party scheduled tasks (read-only inventory)"
try {
  $scheduled = @(Get-ScheduledTask | Where-Object { $_.TaskPath -notlike "\Microsoft\Windows\*" -and $_.TaskName -notlike "\Microsoft\*" })
  Add-Line ("Non-Microsoft task entries found: " + $scheduled.Count)
  foreach ($task in ($scheduled | Select-Object -First 50)) {
    $taskState = "Unknown"
    try { $taskState = (Get-ScheduledTaskInfo -TaskName $task.TaskName -TaskPath $task.TaskPath).State } catch {}
    Add-Line ("Task: " + $task.TaskPath + $task.TaskName + " | State: " + $taskState)
  }
  if ($scheduled.Count -gt 50) { Add-Line "Scheduled-task listing capped at 50 entries; inventory is not exhaustive." }
  Add-Line "Task entries are listed for review only; a task being present or enabled does not imply it is harmful or slows the system."
} catch { Add-Line "Scheduled-task inventory unavailable on this Windows version/session." }
Add-Section "Installed application inventory (read-only)"
try {
  $appPaths = @("HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*","HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*","HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*")
  $apps = @()
  foreach ($path in $appPaths) {
    $apps += @(Get-ItemProperty $path | Where-Object { $_.DisplayName -and $_.DisplayName.Trim() -ne "" } | Select-Object DisplayName, DisplayVersion, Publisher, InstallDate)
  }
  $apps = @($apps | Sort-Object DisplayName -Unique)
  Add-Line ("Installed app entries discovered: " + $apps.Count)
  foreach ($app in ($apps | Select-Object -First 60)) {
    Add-Line ("App: " + $app.DisplayName + " | Version: " + $app.DisplayVersion + " | Publisher: " + $app.Publisher + " | Install date: " + $app.InstallDate)
  }
  if ($apps.Count -gt 60) { Add-Line "Installed-app listing capped at 60 entries; inventory is not exhaustive." }
  Add-Line "Publisher/name inventory does not assess trustworthiness, compatibility, or resource impact."
} catch { Add-Line "Installed application registry inventory unavailable." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی رخدادهای خطا" -PercentComplete 72
Add-Section "Recent system/application errors (last 14 days)"
$since = (Get-Date).AddDays(-14)
try {
  $events = Get-WinEvent -FilterHashtable @{LogName=@("System","Application"); Level=2; StartTime=$since} -MaxEvents 150 -ErrorAction Stop
  foreach ($e in $events) { Add-Line ($e.TimeCreated.ToString() + " | " + $e.LogName + " | ID " + $e.Id + " | " + $e.ProviderName + " | " + (($e.Message -replace "\s+"," ").Substring(0,[math]::Min(250,(($e.Message -replace "\s+"," ").Length))))) }
} catch {
  try {
    $legacyEvents = @(Get-EventLog -LogName System -EntryType Error -After $since -Newest 100)
    $events = @($legacyEvents | ForEach-Object { New-Object PSObject -Property @{ LogName="System"; Id=$_.EventID; ProviderName=$_.Source; TimeCreated=$_.TimeGenerated; Message=$_.Message } })
    foreach ($e in $events) { Add-Line ($e.TimeCreated.ToString() + " | " + $e.LogName + " | ID " + $e.Id + " | " + $e.ProviderName + " | " + $e.Message) }
  } catch { Add-Line "Event log query unavailable or access denied." }
}
Add-Section "Repeated error event summary (last 14 days)"
try {
  if ($events) {
    $eventGroups = @($events | Group-Object -Property LogName, Id, ProviderName | Where-Object { $_.Count -ge 3 } | Sort-Object Count -Descending | Select-Object -First 15)
    if ($eventGroups.Count -gt 0) {
      Add-Line "Repeated event groups (3+ occurrences; investigate context, repetition alone is not proof of root cause):"
      foreach ($g in $eventGroups) {
        $sample = $g.Group | Select-Object -First 1
        $datedGroup = @($g.Group | Where-Object { $_.TimeCreated } | Sort-Object -Property TimeCreated)
        $firstSeen = "unknown"
        $lastSeen = "unknown"
        if ($datedGroup.Count -gt 0) {
          $firstSeen = $datedGroup[0].TimeCreated.ToString("yyyy-MM-dd HH:mm")
          $lastSeen = $datedGroup[$datedGroup.Count - 1].TimeCreated.ToString("yyyy-MM-dd HH:mm")
        }
        Add-Line ("Count: " + $g.Count + " | First: " + $firstSeen + " | Last: " + $lastSeen + " | Log: " + $sample.LogName + " | ID: " + $sample.Id + " | Provider: " + $sample.ProviderName)
      }
    } else { Add-Line "No event group with 3 or more occurrences found in the retrieved error sample." }
  } else { Add-Line "Error event collection is unavailable; repeated-event summary skipped." }
} catch { Add-Line "Repeated-event aggregation unavailable." }
Add-Section "Boot and application startup performance events (read-only)"
try {
  $perfLog = "Microsoft-Windows-Diagnostics-Performance/Operational"
  $perfEvents = @(Get-WinEvent -FilterHashtable @{LogName=$perfLog; StartTime=$since; Id=@(100,101,102,103,106,107,109,110,111,200,201)} -MaxEvents 40 -ErrorAction Stop)
  if ($perfEvents.Count -gt 0) {
    Add-Line "Windows Diagnostics-Performance events from the last 14 days (up to 40):"
    foreach ($e in $perfEvents) {
      $msg = ($e.Message -replace "\s+"," ")
      Add-Line ($e.TimeCreated.ToString() + " | ID " + $e.Id + " | " + $e.ProviderName + " | " + $msg.Substring(0,[math]::Min(300,$msg.Length)))
    }
    $bootEvents = @($perfEvents | Where-Object { $_.Id -eq 100 } | Sort-Object TimeCreated -Descending | Select-Object -First 5)
    if ($bootEvents.Count -gt 0) { Add-Line "Recent boot-performance event 100 records are included above; review duration fields in event details/message where available." }
  } else { Add-Line "No matching boot/startup performance events found in the returned time window." }
} catch { Add-Line "Diagnostics-Performance log unavailable, disabled, or access denied (common on some Windows editions/configurations)." }
Add-Section "Daily event timeline for cautious correlation (last 14 days)"
try {
  $dailyRows = @()
  if ($events) {
    foreach ($e in $events) {
      if ($e.TimeCreated) {
        $dayKey = $e.TimeCreated.ToString("yyyy-MM-dd")
        $dailyRows += New-Object PSObject -Property @{ Day=$dayKey; Kind="System/Application error"; EventId=$e.Id }
      }
    }
  }
  if ($perfEvents) {
    foreach ($e in $perfEvents) {
      if ($e.TimeCreated) {
        $dayKey = $e.TimeCreated.ToString("yyyy-MM-dd")
        $dailyRows += New-Object PSObject -Property @{ Day=$dayKey; Kind="Boot/startup performance"; EventId=$e.Id }
      }
    }
  }
  if ($dailyRows.Count -gt 0) {
    $dayGroups = @($dailyRows | Group-Object -Property Day | Sort-Object Name -Descending | Select-Object -First 14)
    Add-Line "Counts by calendar day from the retrieved event samples (limited samples may omit records):"
    foreach ($dayGroup in $dayGroups) {
      $errorCount = @($dayGroup.Group | Where-Object { $_.Kind -eq "System/Application error" }).Count
      $perfCount = @($dayGroup.Group | Where-Object { $_.Kind -eq "Boot/startup performance" }).Count
      Add-Line ($dayGroup.Name + " | System/Application error events: " + $errorCount + " | Boot/startup performance events: " + $perfCount)
    }
    Add-Line "Same-day occurrence is a temporal clue only, not proof that an error caused a slow boot or application delay. Compare event details and repeat under the affected scenario."
  } else { Add-Line "No usable timestamps from the collected event samples; daily timeline skipped." }
} catch { Add-Line "Daily event timeline could not be generated." }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی وضعیت Windows Update" -PercentComplete 78
Add-Section "Windows Update inventory (read-only)"
try {
  $wuSvc = Get-WmiCompat "Win32_Service" | Where-Object { $_.Name -eq "wuauserv" } | Select-Object -First 1
  if ($wuSvc) { Add-Line ("Windows Update service | State: " + $wuSvc.State + " | Start mode: " + $wuSvc.StartMode) }
  else { Add-Line "Windows Update service details unavailable." }
} catch { Add-Line "Windows Update service query unavailable." }
try {
  $hotfixes = Get-WmiCompat "Win32_QuickFixEngineering" | Sort-Object -Property InstalledOn -Descending | Select-Object -First 10
  Add-Line "Recent installed hotfixes (up to 10; does not show whether updates are currently pending):"
  foreach ($h in $hotfixes) { Add-Line ("  " + $h.HotFixID + " | " + $h.InstalledOn + " | " + $h.Description) }
} catch { Add-Line "Installed hotfix inventory unavailable." }
try {
  $wuLog = "Microsoft-Windows-WindowsUpdateClient/Operational"
  $wuEvents = Get-WinEvent -FilterHashtable @{LogName=$wuLog; StartTime=$since} -MaxEvents 40 -ErrorAction Stop
  Add-Line "Windows Update Client operational events (last 14 days; recent 40):"
  foreach ($e in $wuEvents) {
    $msg = ($e.Message -replace "\s+"," ")
    Add-Line ($e.TimeCreated.ToString() + " | ID " + $e.Id + " | " + $msg.Substring(0,[math]::Min(220,$msg.Length)))
  }
} catch { Add-Line "Windows Update operational log unavailable, disabled, or access denied." }
Add-Line "This section inventories service state, installed hotfix history, and logged events. It does not determine pending updates or initiate update/repair operations."
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "تحلیل اولیه یافته‌ها" -PercentComplete 92
Add-Section "Rule-based preliminary findings"
$findings = New-Object System.Collections.Generic.List[string]
# Correlate repeated error groups into actionable but cautious findings.
try {
  if ($eventGroups) {
    foreach ($g in $eventGroups) {
      $sample = $g.Group | Select-Object -First 1
      if ($g.Count -ge 5) {
        $findings.Add("WARNING: Repeated event group: $($g.Count) occurrences | Log '$($sample.LogName)' | Event ID $($sample.Id) | Provider '$($sample.ProviderName)'. Inspect the full event details and correlate with the affected time/workload; repetition is not root-cause proof.")
      } elseif ($g.Count -ge 3) {
        $findings.Add("INFO: Event group repeated $($g.Count) times | Log '$($sample.LogName)' | Event ID $($sample.Id) | Provider '$($sample.ProviderName)'. Review context if symptoms match.")
      }
    }
  }
} catch {}
try {
  if ($startupCmds) {
    $startupCount = @($startupCmds).Count
    if ($startupCount -ge 25) {
      $findings.Add("INFO: $startupCount startup command entries were inventoried. This is a review cue only; count does not establish boot slowdown. Check measured Startup impact in Task Manager.")
    }
  }
} catch {}
try {
  $ramTotalGB = [math]::Round(((($ram | Measure-Object -Property Capacity -Sum).Sum) / 1GB),2)
  if ($ramTotalGB -gt 0 -and $ramTotalGB -lt 4) { $findings.Add("WARNING: RAM is below 4 GB; memory pressure may contribute to slowness. Confirm with Task Manager before upgrading.") }
  elseif ($ramTotalGB -ge 4) { $findings.Add("INFO: RAM inventory is $ramTotalGB GB. Capacity alone does not establish whether memory is a bottleneck.") }
} catch {}
try {
  if ($cpuRows -and $cpuRows.Count -gt 0) {
    $peakCpu = @($cpuRows | Sort-Object CpuPct -Descending | Select-Object -First 3)
    foreach ($candidate in $peakCpu) {
      if ([double]$candidate.CpuPct -ge 20) {
        $findings.Add("INFO: Process $($candidate.Name) (PID $($candidate.Id)) reached about $($candidate.CpuPct)% normalized CPU during the 3-second snapshot. This is a brief sample, not proof it caused overall slowness; repeat under the affected workload and compare Task Manager.")
      }
    }
    if (@($peakCpu | Where-Object { [double]$_.CpuPct -ge 20 }).Count -eq 0) {
      $findings.Add("INFO: No process in the top-3 CPU snapshot reached 20% normalized CPU. Short sampling may miss intermittent or disk/memory bottlenecks.")
    }
  }
} catch {}
try {
  if ($scheduled.Count -gt 0) { $findings.Add("INFO: $($scheduled.Count) non-Microsoft scheduled task(s) were inventoried. Review task names and actions with Task Scheduler; presence alone is not evidence of conflict or malware.") }
} catch {}
try {
  if ($problemDevices.Count -gt 0) { $findings.Add("WARNING: $($problemDevices.Count) device(s) report nonzero device configuration codes. Open Device Manager and inspect device status/code; do not install drivers from untrusted sources.") }
} catch {}
try {
  if ($perfEvents) {
    $appDelayIds = @(101,102,103,106,110,111)
    $appDelay = @($perfEvents | Where-Object { $appDelayIds -contains $_.Id })
    if ($appDelay.Count -gt 0) { $findings.Add("INFO: $($appDelay.Count) startup/application performance degradation event(s) were logged in the collected sample. Review event details to identify the specific app, service, driver, or task; do not disable components based only on event count.") }
    $bootPerf = @($perfEvents | Where-Object { $_.Id -eq 100 })
    if ($bootPerf.Count -gt 0) { $findings.Add("INFO: $($bootPerf.Count) boot-performance event 100 record(s) were found in the sample. Compare boot duration and event data across dates to establish a trend.") }
  }
} catch {}
try {
  foreach ($v in $volumes) {
    $freePct = [double]($v.FreeSpace / $v.Size * 100)
    if ($freePct -lt 10) { $findings.Add("WARNING: Drive $($v.DeviceID) has only $([math]::Round($freePct,1))% free space. Review files and backups before cleanup; no files were deleted.") }
    elseif ($freePct -lt 15) { $findings.Add("INFO: Drive $($v.DeviceID) is low on free space ($([math]::Round($freePct,1))%). Monitor storage usage.") }
  }
} catch {}
try {
  foreach ($d in $disks) {
    if ($d.Status -and $d.Status -notmatch "^OK$") { $findings.Add("WARNING: Disk reports status '$($d.Status)' for '$($d.Model)'; run a vendor diagnostic and back up important data.") }
  }
} catch {}
try {
  foreach ($s in $smart) {
    if ($s.PredictFailure -eq $true) { $findings.Add("CRITICAL: SMART predicts disk failure. Back up important files promptly and confirm with a manufacturer diagnostic.") }
  }
} catch {}
# Add context-aware clues for selected Windows event IDs; these remain indicators, not diagnoses.
try {
  if ($events) {
    $targetEventRules = @(
      @{ Id=41; Name="Kernel-Power unexpected restart"; Level="WARNING"; Advice="Check power delivery, sudden shutdowns, and crash/bugcheck records; event 41 alone does not identify the cause." },
      @{ Id=7; Name="Disk bad block"; Level="WARNING"; Advice="Back up important data and run the disk manufacturer's diagnostic; inspect the full event and device path." },
      @{ Id=51; Name="Disk I/O paging error"; Level="WARNING"; Advice="Review disk/connection/controller health and correlate with freezes; back up important data." },
      @{ Id=153; Name="Disk I/O retry"; Level="INFO"; Advice="Correlate with storage latency, cable/controller, and workload; repeated retries may indicate storage trouble." },
      @{ Id=1002; Name="Application hang"; Level="INFO"; Advice="Identify the application and repeat under the same scenario; check its updates and related events." },
      @{ Id=1000; Name="Application crash"; Level="INFO"; Advice="Review faulting application/module details and compare recurring occurrences; event ID alone is insufficient." },
      @{ Id=17; Name="WHEA corrected hardware error"; Level="INFO"; Advice="Review WHEA details (component/bus) and recurrence; corrected errors are clues, not proof of a failing component." },
      @{ Id=18; Name="WHEA hardware error"; Level="WARNING"; Advice="Inspect full WHEA record and back up data; consider qualified hardware diagnostics." },
      @{ Id=19; Name="WHEA corrected machine check"; Level="INFO"; Advice="Review full WHEA record and recurrence for component-specific clues." }
    )
    foreach ($rule in $targetEventRules) {
      $matched = @($events | Where-Object { [int]$_.Id -eq $rule.Id -and ($_.ProviderName -match "Kernel-Power|Disk|WHEA|Application Error|Application Hang") })
      if ($matched.Count -ge 3) {
        $findings.Add("$($rule.Level): $($rule.Name) event ID $($rule.Id) occurred $($matched.Count) times in the retrieved sample. $($rule.Advice)")
      }
    }
  }
} catch {}
try {
  $stoppedAuto = @($services | Where-Object { $_.State -ne "Running" })
  if ($stoppedAuto.Count -gt 0) { $findings.Add("INFO: $($stoppedAuto.Count) automatic-start services are not running. This can be normal; do not enable/disable services solely from this count.") }
} catch {}
if ($findings.Count -eq 0) { $findings.Add("No high-confidence rule-based warning was detected from the available inventory. This is not a clean bill of health.") }
Add-Line "Finding display order: CRITICAL, WARNING, then INFO (severity is heuristic, not a confirmed diagnosis)."
$sortedFindings = @($findings | Sort-Object { if ($_ -like "CRITICAL:*") { 0 } elseif ($_ -like "WARNING:*") { 1 } else { 2 } })
foreach ($finding in $sortedFindings) { Add-Line $finding }
Add-Line "Interpretation: these are preliminary heuristics. Correlate with Task Manager (CPU, Memory, Disk), workload, and repeated event IDs before taking action."
Add-Section "Safety notes"
Add-Line "This report gathers read-only inventory and recent error data. It has not changed system settings."
Add-Line "SMART results can be unavailable or incomplete; use the disk vendor diagnostic for confirmation."
Add-Line "No SFC/DISM repair, registry cleanup, service disabling, or startup removal was performed."
$lines | Out-File -FilePath $outFile -Encoding UTF8
Write-Progress -Activity "SAHROUD Windows Doctor" -Completed
Write-Host ""
Write-Host "گزارش ذخیره شد: $outFile" -ForegroundColor Green
Write-Host "این اسکریپت فقط اطلاعات را خوانده و هیچ تعمیر یا تغییری اعمال نکرده است."
Read-Host "برای خروج Enter را بزنید"
