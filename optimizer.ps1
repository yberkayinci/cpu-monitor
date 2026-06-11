# ============================================================
#  CPU Optimizer — Gereksiz Servisleri Devre Dışı Bırakan Script
#  Intel Core Ultra 9 275HX — MSI Laptop
#  Yönetici (Admin) olarak çalıştırılmalıdır!
# ============================================================

# Admin kontrolü
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════╗" -ForegroundColor Red
    Write-Host "  ║  BU SCRIPT YÖNETİCİ OLARAK ÇALIŞTIRILMALIDIR!  ║" -ForegroundColor Red
    Write-Host "  ╚══════════════════════════════════════════════════╝" -ForegroundColor Red
    Write-Host ""
    Write-Host "  PowerShell'i sağ tık > 'Yönetici olarak çalıştır' ile açın." -ForegroundColor Yellow
    Write-Host ""
    Read-Host "Çıkmak için Enter'a basın"
    exit 1
}

Write-Host ""
Write-Host "  ╔══════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "  ║          CPU OPTIMIZER v1.0                     ║" -ForegroundColor Cyan
Write-Host "  ║    Gereksiz Arka Plan Servislerini Temizle      ║" -ForegroundColor Cyan
Write-Host "  ╚══════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Yedek alma - mevcut servis durumlarını kaydet
$backupFile = Join-Path $PSScriptRoot "service_backup_$(Get-Date -Format 'yyyyMMdd_HHmmss').json"
Write-Host "[*] Mevcut servis durumları yedekleniyor..." -ForegroundColor Yellow

$allServices = Get-Service | Select-Object Name, DisplayName, Status, StartType
$allServices | ConvertTo-Json -Depth 3 | Out-File $backupFile -Encoding UTF8
Write-Host "[✓] Yedek kaydedildi: $backupFile" -ForegroundColor Green
Write-Host ""

# ============================================================
#  Devre dışı bırakılacak servisler
#  Her biri araştırılmış ve gereksiz olduğu doğrulanmıştır
# ============================================================

$servicesToDisable = @(
    # --- MSI Bloatware ---
    # MSI Center: Sadece fan/LED/overclock kontrolü yapar.
    # BIOS'tan fan kontrolü zaten yapılabilir.
    @{ Name = "MSI_Center_Service";     Reason = "MSI Center arka plan servisi - sürekli sensör yoklaması yapar" }
    @{ Name = "MSI Foundation Service"; Reason = "MSI Center altyapı servisi - Center kapalıyken gereksiz" }
    @{ Name = "MSI_Companion_Service";  Reason = "MSI Companion - bildirim/reklam servisi" }
    @{ Name = "Mystic_Light_Service";   Reason = "RGB LED aydınlatma kontrolü - sürekli USB yoklama yapar" }
    @{ Name = "LightKeeperService";     Reason = "LED kontrol servisi - Mystic Light ile birlikte çalışır" }
    @{ Name = "MSI Sendevsvc";          Reason = "MSI sensör servisi - sürekli donanım okuma yapar" }

    # --- Nahimic Audio Bloatware ---
    # Nahimic sadece yazılımsal ses efekti ekler.
    # Windows'un kendi ses sistemi gayet yeterli.
    @{ Name = "NahimicService";         Reason = "Nahimic ses efekti servisi - gereksiz CPU tüketimi" }

    # --- Razer Servisleri ---
    # Razer Chroma SDK: Sadece Razer cihazlarıyla RGB senkronizasyonu.
    # Razer cihaz bağlı olmasa bile arka planda çalışır.
    @{ Name = "Razer Chroma SDK Service";            Reason = "Razer RGB - aktif Razer cihaz yoksa gereksiz" }
    @{ Name = "Razer Chroma SDK Server";             Reason = "Razer RGB sunucusu - aktif cihaz yoksa gereksiz" }
    @{ Name = "Razer Chroma SDK Diagnostic Service"; Reason = "Razer tanılama - tamamen gereksiz" }
    @{ Name = "Razer Chroma Stream Server";          Reason = "Razer stream servisi - gereksiz" }
    @{ Name = "Razer Game Manager Service 3";        Reason = "Razer oyun yöneticisi - gereksiz" }

    # --- Killer Network Bloatware ---
    # Killer Analytics sadece telemetri gönderir.
    # Killer Network Service WiFi için GEREKLİ olabilir - onu DOKUNMUYORUZ.
    @{ Name = "Killer Analytics Service";              Reason = "Killer telemetri - veri toplar, gereksiz" }
    @{ Name = "Killer Provider Data Helper Service";   Reason = "Killer veri yardımcısı - gereksiz" }
    @{ Name = "KillerSmartphoneSleepService";          Reason = "Killer telefon uyku servisi - gereksiz" }
    @{ Name = "KAPSService";                           Reason = "Killer AP seçim servisi - gereksiz" }
)

# ============================================================
#  Devre dışı bırakılacak zamanlanmış görevler
# ============================================================

$tasksToDisable = @(
    @{ Name = "NahimicTask32";       Reason = "Nahimic 32-bit görev - ses efekti, gereksiz" }
    @{ Name = "NahimicTask64";       Reason = "Nahimic 64-bit görev - ses efekti, gereksiz" }
    @{ Name = "iGoAudioTaskSession"; Reason = "Intel Go Audio oturumu - Nahimic ile ilişkili" }
    @{ Name = "OmApSvcBroker";       Reason = "MSI broker görevi - MSI Center yoksa gereksiz" }
)

# ============================================================
#  İşlem başlıyor
# ============================================================

$disabledCount = 0
$failedCount = 0
$skippedCount = 0

Write-Host "═══════════════════════════════════════════════════" -ForegroundColor DarkGray
Write-Host "  SERVİSLERİ DEVRE DIŞI BIRAKMA" -ForegroundColor Yellow
Write-Host "═══════════════════════════════════════════════════" -ForegroundColor DarkGray
Write-Host ""

foreach ($svc in $servicesToDisable) {
    $service = Get-Service -Name $svc.Name -ErrorAction SilentlyContinue
    
    if (-not $service) {
        Write-Host "  [—] $($svc.Name)" -ForegroundColor DarkGray -NoNewline
        Write-Host " → Bulunamadı (zaten yok)" -ForegroundColor DarkGray
        $skippedCount++
        continue
    }

    if ($service.StartType -eq 'Disabled') {
        Write-Host "  [—] $($svc.Name)" -ForegroundColor DarkGray -NoNewline
        Write-Host " → Zaten devre dışı" -ForegroundColor DarkGray
        $skippedCount++
        continue
    }

    try {
        # Önce servisi durdur
        if ($service.Status -eq 'Running') {
            Stop-Service -Name $svc.Name -Force -ErrorAction Stop
            Write-Host "  [■] $($svc.Name)" -ForegroundColor Red -NoNewline
            Write-Host " → Durduruldu" -ForegroundColor Red
        }

        # Servisi devre dışı bırak
        Set-Service -Name $svc.Name -StartupType Disabled -ErrorAction Stop
        Write-Host "  [✓] $($svc.Name)" -ForegroundColor Green -NoNewline
        Write-Host " → Devre dışı bırakıldı" -ForegroundColor Green
        Write-Host "      └─ $($svc.Reason)" -ForegroundColor DarkGray
        $disabledCount++
    }
    catch {
        Write-Host "  [✗] $($svc.Name)" -ForegroundColor Red -NoNewline
        Write-Host " → HATA: $($_.Exception.Message)" -ForegroundColor Red
        $failedCount++
    }
}

Write-Host ""
Write-Host "═══════════════════════════════════════════════════" -ForegroundColor DarkGray
Write-Host "  ZAMANLANMIŞ GÖREVLERİ DEVRE DIŞI BIRAKMA" -ForegroundColor Yellow
Write-Host "═══════════════════════════════════════════════════" -ForegroundColor DarkGray
Write-Host ""

foreach ($task in $tasksToDisable) {
    try {
        $scheduledTask = Get-ScheduledTask -TaskName $task.Name -ErrorAction SilentlyContinue
        
        if (-not $scheduledTask) {
            Write-Host "  [—] $($task.Name)" -ForegroundColor DarkGray -NoNewline
            Write-Host " → Bulunamadı" -ForegroundColor DarkGray
            $skippedCount++
            continue
        }

        if ($scheduledTask.State -eq 'Disabled') {
            Write-Host "  [—] $($task.Name)" -ForegroundColor DarkGray -NoNewline
            Write-Host " → Zaten devre dışı" -ForegroundColor DarkGray
            $skippedCount++
            continue
        }

        Disable-ScheduledTask -TaskName $task.Name -ErrorAction Stop | Out-Null
        Write-Host "  [✓] $($task.Name)" -ForegroundColor Green -NoNewline
        Write-Host " → Devre dışı bırakıldı" -ForegroundColor Green
        Write-Host "      └─ $($task.Reason)" -ForegroundColor DarkGray
        $disabledCount++
    }
    catch {
        Write-Host "  [✗] $($task.Name)" -ForegroundColor Red -NoNewline
        Write-Host " → HATA: $($_.Exception.Message)" -ForegroundColor Red
        $failedCount++
    }
}

# ============================================================
#  NVIDIA Overlay devre dışı bırakma (registry)
# ============================================================

Write-Host ""
Write-Host "═══════════════════════════════════════════════════" -ForegroundColor DarkGray
Write-Host "  EK İŞLEMLER" -ForegroundColor Yellow
Write-Host "═══════════════════════════════════════════════════" -ForegroundColor DarkGray
Write-Host ""

# LEDKeeper2 işlemini durdur
$ledKeeper = Get-Process -Name "LEDKeeper2" -ErrorAction SilentlyContinue
if ($ledKeeper) {
    try {
        Stop-Process -Name "LEDKeeper2" -Force -ErrorAction Stop
        Write-Host "  [✓] LEDKeeper2 işlemi sonlandırıldı" -ForegroundColor Green
    } catch {
        Write-Host "  [✗] LEDKeeper2 durdurulamadı" -ForegroundColor Red
    }
}

# DCv2 işlemini durdur
$dcv2 = Get-Process -Name "DCv2" -ErrorAction SilentlyContinue
if ($dcv2) {
    try {
        Stop-Process -Name "DCv2" -Force -ErrorAction Stop
        Write-Host "  [✓] DCv2 (MSI Center) işlemi sonlandırıldı" -ForegroundColor Green
    } catch {
        Write-Host "  [✗] DCv2 durdurulamadı" -ForegroundColor Red
    }
}

# NVIDIA Overlay işlemlerini durdur
$nvOverlay = Get-Process -Name "NVIDIA Overlay" -ErrorAction SilentlyContinue
if ($nvOverlay) {
    try {
        Stop-Process -Name "NVIDIA Overlay" -Force -ErrorAction Stop
        Write-Host "  [✓] NVIDIA Overlay işlemleri sonlandırıldı ($($nvOverlay.Count) adet)" -ForegroundColor Green
    } catch {
        Write-Host "  [✗] NVIDIA Overlay durdurulamadı" -ForegroundColor Red
    }
}

# Nahimic işlemlerini durdur
$nahimic = Get-Process -Name "NahimicSvc*" -ErrorAction SilentlyContinue
if ($nahimic) {
    try {
        $nahimic | Stop-Process -Force -ErrorAction Stop
        Write-Host "  [✓] Nahimic işlemleri sonlandırıldı ($($nahimic.Count) adet)" -ForegroundColor Green
    } catch {
        Write-Host "  [✗] Nahimic durdurulamadı" -ForegroundColor Red
    }
}

# nvsphelper64 durdur
$nvsp = Get-Process -Name "nvsphelper64" -ErrorAction SilentlyContinue
if ($nvsp) {
    try {
        Stop-Process -Name "nvsphelper64" -Force -ErrorAction Stop
        Write-Host "  [✓] nvsphelper64 sonlandırıldı" -ForegroundColor Green
    } catch {
        Write-Host "  [✗] nvsphelper64 durdurulamadı" -ForegroundColor Red
    }
}

# OmApSvcBroker işlemini durdur
$omap = Get-Process -Name "OmApSvcBroker" -ErrorAction SilentlyContinue
if ($omap) {
    try {
        Stop-Process -Name "OmApSvcBroker" -Force -ErrorAction Stop
        Write-Host "  [✓] OmApSvcBroker sonlandırıldı" -ForegroundColor Green
    } catch {
        Write-Host "  [✗] OmApSvcBroker durdurulamadı" -ForegroundColor Red
    }
}

# ============================================================
#  Sonuç raporu
# ============================================================

Write-Host ""
Write-Host "  ╔══════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "  ║                  SONUÇ RAPORU                   ║" -ForegroundColor Cyan
Write-Host "  ╠══════════════════════════════════════════════════╣" -ForegroundColor Cyan
Write-Host "  ║  Devre dışı bırakılan : $disabledCount                         ║" -ForegroundColor Green
Write-Host "  ║  Atlanan (zaten kapalı): $skippedCount                         ║" -ForegroundColor DarkGray
Write-Host "  ║  Başarısız             : $failedCount                          ║" -ForegroundColor Red
Write-Host "  ╠══════════════════════════════════════════════════╣" -ForegroundColor Cyan
Write-Host "  ║  Yedek dosya: $(Split-Path $backupFile -Leaf)     ║" -ForegroundColor Yellow
Write-Host "  ╚══════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""
Write-Host "  [!] Değişikliklerin tam etkisi için bilgisayarı" -ForegroundColor Yellow
Write-Host "      yeniden başlatmanız önerilir." -ForegroundColor Yellow
Write-Host ""
Write-Host "  [i] Geri almak için restore.ps1 scriptini" -ForegroundColor Gray
Write-Host "      kullanabilirsiniz." -ForegroundColor Gray
Write-Host ""

Read-Host "Devam etmek için Enter'a basın"
