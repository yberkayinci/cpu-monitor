# ============================================================
#  Servis Geri Yükleme Scripti
#  optimizer.ps1 tarafından devre dışı bırakılan servisleri
#  eski haline getirir.
# ============================================================

$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Bu script yönetici olarak çalıştırılmalıdır!" -ForegroundColor Red
    Read-Host "Çıkmak için Enter"
    exit 1
}

# En son yedek dosyasını bul
$backupFiles = Get-ChildItem -Path $PSScriptRoot -Filter "service_backup_*.json" | Sort-Object LastWriteTime -Descending
if ($backupFiles.Count -eq 0) {
    Write-Host "Yedek dosyası bulunamadı!" -ForegroundColor Red
    exit 1
}

$latestBackup = $backupFiles[0].FullName
Write-Host "Yedek dosyası bulundu: $latestBackup" -ForegroundColor Green
Write-Host ""

$backup = Get-Content $latestBackup | ConvertFrom-Json

$servicesToRestore = @(
    "MSI_Center_Service", "MSI Foundation Service", "MSI_Companion_Service",
    "Mystic_Light_Service", "LightKeeperService", "MSI Sendevsvc",
    "NahimicService",
    "Razer Chroma SDK Service", "Razer Chroma SDK Server",
    "Razer Chroma SDK Diagnostic Service", "Razer Chroma Stream Server",
    "Razer Game Manager Service 3",
    "Killer Analytics Service", "Killer Provider Data Helper Service",
    "KillerSmartphoneSleepService", "KAPSService"
)

foreach ($svcName in $servicesToRestore) {
    $original = $backup | Where-Object { $_.Name -eq $svcName }
    if ($original) {
        try {
            $startType = switch ($original.StartType) {
                0 { "Boot" }
                1 { "System" }
                2 { "Automatic" }
                3 { "Manual" }
                4 { "Disabled" }
                default { $original.StartType.ToString() }
            }
            Set-Service -Name $svcName -StartupType $startType -ErrorAction Stop
            Write-Host "[✓] $svcName → $startType" -ForegroundColor Green
        } catch {
            Write-Host "[✗] $svcName → Hata: $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

# Zamanlanmış görevleri geri aç
$tasksToRestore = @("NahimicTask32", "NahimicTask64", "iGoAudioTaskSession", "OmApSvcBroker")
foreach ($taskName in $tasksToRestore) {
    try {
        Enable-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue | Out-Null
        Write-Host "[✓] Görev: $taskName → Etkin" -ForegroundColor Green
    } catch {
        Write-Host "[✗] Görev: $taskName → Hata" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "Geri yükleme tamamlandı. Yeniden başlatma önerilir." -ForegroundColor Cyan
Read-Host "Çıkmak için Enter"
