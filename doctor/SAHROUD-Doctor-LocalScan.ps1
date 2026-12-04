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
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی حافظه" -PercentComplete 25
Add-Section "Physical Memory"
$ram = Get-WmiCompat "Win32_PhysicalMemory"
if ($ram) {
  $total = ($ram | Measure-Object -Property Capacity -Sum).Sum
  Add-Line ("Total RAM (GB): " + [math]::Round(($total / 1GB),2))
  foreach ($m in $ram) { Add-Line ("Module: " + $m.Manufacturer + " | " + $m.PartNumber + " | " + [math]::Round(($m.Capacity/1GB),2) + " GB | " + $m.Speed + " MHz") }
} else { Add-Line "RAM details unavailable through WMI/CIM." }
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
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی سرویس‌ها" -PercentComplete 70
Add-Section "Services (automatic start, read-only)"
$services = Get-WmiCompat "Win32_Service" | Where-Object { $_.StartMode -eq "Auto" }
foreach ($svc in $services) { Add-Line ($svc.Name + " | State: " + $svc.State + " | Start: " + $svc.StartMode + " | " + $svc.DisplayName) }
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "بررسی رخدادهای خطا" -PercentComplete 85
Add-Section "Recent system/application errors (last 14 days)"
$since = (Get-Date).AddDays(-14)
try {
  $events = Get-WinEvent -FilterHashtable @{LogName=@("System","Application"); Level=2; StartTime=$since} -MaxEvents 150 -ErrorAction Stop
  foreach ($e in $events) { Add-Line ($e.TimeCreated.ToString() + " | " + $e.LogName + " | ID " + $e.Id + " | " + $e.ProviderName + " | " + (($e.Message -replace "\s+"," ").Substring(0,[math]::Min(250,(($e.Message -replace "\s+"," ").Length))))) }
} catch {
  try { $events = Get-EventLog -LogName System -EntryType Error -After $since -Newest 100; foreach ($e in $events) { Add-Line ($e.TimeGenerated.ToString() + " | System | ID " + $e.EventID + " | " + $e.Source + " | " + $e.Message) } } catch { Add-Line "Event log query unavailable or access denied." }
}
Write-Progress -Activity "SAHROUD Windows Doctor" -Status "تکمیل گزارش" -PercentComplete 100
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
