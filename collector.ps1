# CPU Monitor - Combined Static File Server + API
# Serves dashboard at http://localhost:8765
# Provides real-time system data via /api/snapshot and /api/quick

$port = 8765
$webRoot = $PSScriptRoot

$mimeTypes = @{
    '.html'  = 'text/html; charset=utf-8'
    '.css'   = 'text/css; charset=utf-8'
    '.js'    = 'application/javascript; charset=utf-8'
    '.json'  = 'application/json; charset=utf-8'
    '.png'   = 'image/png'
    '.jpg'   = 'image/jpeg'
    '.svg'   = 'image/svg+xml'
    '.ico'   = 'image/x-icon'
    '.woff2' = 'font/woff2'
    '.woff'  = 'font/woff'
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")

try {
    $listener.Start()
    Write-Host ''
    Write-Host '  CPU Monitor Server v1.0' -ForegroundColor Cyan
    Write-Host "  Dashboard:  http://localhost:$port" -ForegroundColor Green
    Write-Host "  API Full:   http://localhost:$port/api/snapshot" -ForegroundColor Yellow
    Write-Host "  API Quick:  http://localhost:$port/api/quick" -ForegroundColor Yellow
    Write-Host '  Press Ctrl+C to stop...' -ForegroundColor Gray
    Write-Host ''
}
catch {
    $msg = $_.Exception.Message
    Write-Host "Error starting listener: $msg" -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------
#  Data Collection Functions
# ---------------------------------------------------------------

function Get-SystemSnapshot {
    $cpu = Get-CimInstance -ClassName Win32_Processor
    $os  = Get-CimInstance -ClassName Win32_OperatingSystem

    $totalRAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $freeRAM  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $usedRAM  = [math]::Round($totalRAM - $freeRAM, 1)

    # Per-process CPU via performance counters
    $perfData = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.Name -ne '_Total' -and $_.Name -ne 'Idle' } |
        Sort-Object PercentProcessorTime -Descending |
        Select-Object -First 50

    $processes = @()
    foreach ($p in $perfData) {
        $proc  = Get-Process -Id $p.IDProcess -ErrorAction SilentlyContinue
        $ppath = ''
        if ($proc) { try { $ppath = $proc.Path } catch {} }

        $processes += @{
            name          = $p.Name
            pid           = $p.IDProcess
            cpuPercent    = [math]::Round($p.PercentProcessorTime / $cpu.NumberOfLogicalProcessors, 1)
            cpuPercentRaw = $p.PercentProcessorTime
            ramMB         = [math]::Round($p.WorkingSetPrivate / 1MB, 1)
            threads       = $p.ThreadCount
            path          = $ppath
        }
    }

    # Running services
    $services = @()
    Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' } | ForEach-Object {
        $services += @{
            name        = $_.Name
            displayName = $_.DisplayName
            pid         = $_.ProcessId
            startMode   = $_.StartMode
        }
    }

    # Running scheduled tasks
    $tasks = @()
    Get-ScheduledTask | Where-Object { $_.State -eq 'Running' } | ForEach-Object {
        $tasks += @{
            name  = $_.TaskName
            path  = $_.TaskPath
            state = $_.State.ToString()
        }
    }

    # Startup items
    $startups = @()
    Get-CimInstance Win32_StartupCommand | ForEach-Object {
        $startups += @{
            name     = $_.Name
            command  = $_.Command
            location = $_.Location
        }
    }

    # Power plan
    $powerRaw  = powercfg /getactivescheme
    $powerPlan = ($powerRaw -replace '.*\(|\)', '').Trim()

    # Build snapshot
    $snapshot = @{
        timestamp      = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss.fffZ')
        cpu            = @{
            name              = $cpu.Name
            currentMHz        = $cpu.CurrentClockSpeed
            maxMHz            = $cpu.MaxClockSpeed
            loadPercent       = $cpu.LoadPercentage
            cores             = $cpu.NumberOfCores
            logicalProcessors = $cpu.NumberOfLogicalProcessors
        }
        memory         = @{
            totalGB     = $totalRAM
            usedGB      = $usedRAM
            freeGB      = $freeRAM
            usedPercent = [math]::Round(($usedRAM / $totalRAM) * 100, 1)
        }
        powerPlan      = $powerPlan
        processes      = $processes
        services       = $services
        scheduledTasks = $tasks
        startupItems   = $startups
    }

    return $snapshot
}

function Get-QuickSnapshot {
    $cpu = Get-CimInstance -ClassName Win32_Processor

    $perfData = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.Name -ne '_Total' -and $_.Name -ne 'Idle' -and $_.PercentProcessorTime -gt 0 } |
        Sort-Object PercentProcessorTime -Descending |
        Select-Object -First 15

    $procs = @()
    foreach ($p in $perfData) {
        $proc     = Get-Process -Id $p.IDProcess -ErrorAction SilentlyContinue
        $procPath = ''
        if ($proc) { try { $procPath = $proc.Path } catch {} }

        $procs += @{
            name          = $p.Name
            pid           = $p.IDProcess
            cpuPercent    = [math]::Round($p.PercentProcessorTime / $cpu.NumberOfLogicalProcessors, 1)
            cpuPercentRaw = $p.PercentProcessorTime
            ramMB         = [math]::Round($p.WorkingSetPrivate / 1MB, 1)
            threads       = $p.ThreadCount
            path          = $procPath
        }
    }

    return @{
        timestamp  = (Get-Date -Format 'yyyy-MM-ddTHH:mm:ss.fffZ')
        cpuLoad    = $cpu.LoadPercentage
        currentMHz = $cpu.CurrentClockSpeed
        processes  = $procs
    }
}

# ---------------------------------------------------------------
#  Request Handler Loop
# ---------------------------------------------------------------

while ($listener.IsListening) {
    try {
        $context  = $listener.GetContext()
        $request  = $context.Request
        $response = $context.Response

        # CORS headers
        $response.Headers.Add('Access-Control-Allow-Origin', '*')
        $response.Headers.Add('Access-Control-Allow-Methods', 'GET, OPTIONS')
        $response.Headers.Add('Access-Control-Allow-Headers', 'Content-Type')

        if ($request.HttpMethod -eq 'OPTIONS') {
            $response.StatusCode = 200
            $response.Close()
            continue
        }

        $reqPath = $request.Url.LocalPath
        $handled = $false

        # --- API: Full Snapshot ---
        if ($reqPath -eq '/api/snapshot') {
            $snapshot = Get-SystemSnapshot
            $json    = $snapshot | ConvertTo-Json -Depth 5 -Compress
            $buffer  = [System.Text.Encoding]::UTF8.GetBytes($json)
            $response.ContentType    = 'application/json; charset=utf-8'
            $response.ContentLength64 = $buffer.Length
            $response.OutputStream.Write($buffer, 0, $buffer.Length)
            $handled = $true
        }
        # --- API: Quick Snapshot ---
        elseif ($reqPath -eq '/api/quick') {
            $quick  = Get-QuickSnapshot
            $json   = $quick | ConvertTo-Json -Depth 4 -Compress
            $buffer = [System.Text.Encoding]::UTF8.GetBytes($json)
            $response.ContentType    = 'application/json; charset=utf-8'
            $response.ContentLength64 = $buffer.Length
            $response.OutputStream.Write($buffer, 0, $buffer.Length)
            $handled = $true
        }
        # --- API: Health Check ---
        elseif ($reqPath -eq '/health') {
            $buffer = [System.Text.Encoding]::UTF8.GetBytes('{"status":"ok"}')
            $response.ContentType    = 'application/json'
            $response.ContentLength64 = $buffer.Length
            $response.OutputStream.Write($buffer, 0, $buffer.Length)
            $handled = $true
        }

        # --- Static File Serving ---
        if (-not $handled) {
            if ($reqPath -eq '/' -or $reqPath -eq '') {
                $reqPath = '/index.html'
            }

            $filePath = Join-Path $webRoot ($reqPath.TrimStart('/').Replace('/', '\'))

            if (Test-Path $filePath -PathType Leaf) {
                $ext         = [System.IO.Path]::GetExtension($filePath).ToLower()
                $contentType = $mimeTypes[$ext]
                if (-not $contentType) { $contentType = 'application/octet-stream' }

                $fileBytes = [System.IO.File]::ReadAllBytes($filePath)
                $response.ContentType    = $contentType
                $response.ContentLength64 = $fileBytes.Length
                $response.OutputStream.Write($fileBytes, 0, $fileBytes.Length)
                $handled = $true
            }
        }

        # --- 404 ---
        if (-not $handled) {
            $response.StatusCode = 404
            $buffer = [System.Text.Encoding]::UTF8.GetBytes('{"error":"not found"}')
            $response.ContentType    = 'application/json'
            $response.ContentLength64 = $buffer.Length
            $response.OutputStream.Write($buffer, 0, $buffer.Length)
        }

        $response.Close()
    }
    catch {
        $errMsg = $_.Exception.Message
        Write-Host "  [ERROR] $errMsg" -ForegroundColor Red
    }
}

$listener.Stop()