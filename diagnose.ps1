# CPU Diagnosis Script
# Shows what's consuming CPU resources

Write-Host "============================================" -ForegroundColor Cyan
Write-Host "  CPU DIAGNOSIS REPORT" -ForegroundColor Cyan
Write-Host "  $(Get-Date)" -ForegroundColor Gray
Write-Host "============================================" -ForegroundColor Cyan

# CPU Info
Write-Host "`n--- CPU INFO ---" -ForegroundColor Yellow
$cpu = Get-CimInstance -ClassName Win32_Processor
Write-Host "Processor: $($cpu.Name)"
Write-Host "Current Clock: $($cpu.CurrentClockSpeed) MHz"
Write-Host "Max Clock: $($cpu.MaxClockSpeed) MHz"
Write-Host "Load: $($cpu.LoadPercentage)%"
Write-Host "Cores: $($cpu.NumberOfCores) | Logical: $($cpu.NumberOfLogicalProcessors)"

# Power Plan
Write-Host "`n--- POWER PLAN ---" -ForegroundColor Yellow
powercfg /getactivescheme

# Top 30 Processes by CPU time
Write-Host "`n--- TOP 30 PROCESSES (by CPU time) ---" -ForegroundColor Yellow
Get-Process | Sort-Object CPU -Descending | Select-Object -First 30 `
    Name, Id, CPU, `
    @{N='Threads';E={$_.Threads.Count}}, `
    @{N='RAM_MB';E={[math]::Round($_.WorkingSet64/1MB,1)}}, `
    Path | Format-Table -AutoSize

# Running Services
Write-Host "`n--- RUNNING SERVICES ---" -ForegroundColor Yellow
Get-CimInstance Win32_Service | Where-Object {$_.State -eq 'Running'} | 
    Select-Object Name, DisplayName, ProcessId, StartMode | 
    Sort-Object DisplayName | Format-Table -AutoSize

# Startup Programs
Write-Host "`n--- STARTUP PROGRAMS ---" -ForegroundColor Yellow
Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location | Format-Table -AutoSize

# Running Scheduled Tasks
Write-Host "`n--- RUNNING SCHEDULED TASKS ---" -ForegroundColor Yellow
Get-ScheduledTask | Where-Object {$_.State -eq 'Running'} | 
    Select-Object TaskName, TaskPath, State | Format-Table -AutoSize

# Background processes that often cause high clock speeds
Write-Host "`n--- KNOWN CPU-HEAVY BACKGROUND ITEMS ---" -ForegroundColor Yellow
$suspects = @(
    'Windows Update', 'SearchIndexer', 'MsMpEng', 'OneDrive', 
    'Teams', 'Dropbox', 'iCloudServices', 'GoogleUpdate',
    'NahimicSvc', 'LEDKeeper', 'DCv2', 'nvcontainer',
    'igfxEM', 'RtkAudUService', 'WmiPrvSE', 'svchost',
    'audiodg', 'csrss', 'dwm'
)
foreach ($name in $suspects) {
    $procs = Get-Process -Name "*$name*" -ErrorAction SilentlyContinue
    if ($procs) {
        foreach ($p in $procs) {
            Write-Host "  [FOUND] $($p.Name) (PID: $($p.Id)) - CPU: $([math]::Round($p.CPU,2))s - RAM: $([math]::Round($p.WorkingSet64/1MB,1))MB" -ForegroundColor Red
        }
    }
}

Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host "  DIAGNOSIS COMPLETE" -ForegroundColor Cyan
Write-Host "============================================" -ForegroundColor Cyan
