# =====================================================================
# OMNIQUANT FX - ZERO-NODE PURE-PYTHON VPS INSTALLER (SERVER 2016/2019+)
# =====================================================================
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RootDir
$BackendDir = Join-Path $RootDir "backend"
$VenvPython = Join-Path $BackendDir ".venv\Scripts\python.exe"
$WatchdogScript = Join-Path $RootDir "vps_watchdog.ps1"

Write-Host ""
Write-Host "===============================================================================" -ForegroundColor Cyan
Write-Host "  [OMNIQUANT FX] MENJALANKAN PURE-PYTHON VPS AUTO-SETUP (:3005 & :8005)...     " -ForegroundColor Cyan
Write-Host "===============================================================================" -ForegroundColor Cyan

try {
    git -C $RepoRoot config core.hooksPath .githooks 2>$null
} catch {}

function Find-RealPython {
    $candidates = @()
    $cmdPy = Get-Command "python.exe" -ErrorAction SilentlyContinue
    if ($cmdPy -and $cmdPy.Source -and ($cmdPy.Source -notmatch "WindowsApps")) {
        $candidates += $cmdPy.Source
    }
    $candidates += @(
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python313\python.exe",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python312\python.exe",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python311\python.exe",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python310\python.exe",
        "C:\Users\US\AppData\Local\Programs\Python\Python312\python.exe",
        "C:\Users\US\AppData\Local\Programs\Python\Python311\python.exe",
        "C:\Program Files\Python313\python.exe",
        "C:\Program Files\Python312\python.exe",
        "C:\Program Files\Python311\python.exe",
        "C:\Program Files\Python310\python.exe"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c) -and ($c -notmatch "WindowsApps")) {
            return $c
        }
    }
    $globPy = Get-ChildItem -Path "C:\Users\*\AppData\Local\Programs\Python\Python*\python.exe", "C:\Program Files\Python*\python.exe", "C:\Python*\python.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($globPy) { return $globPy.FullName }
    return $null
}

function Test-LocalPort($Port) {
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $iar = $tcp.BeginConnect("127.0.0.1", $Port, $null, $null)
        $wait = $iar.AsyncWaitHandle.WaitOne(1000, $false)
        if ($wait -and $tcp.Connected) {
            $tcp.Close()
            return $true
        }
        $tcp.Close()
        return $false
    } catch {
        return $false
    }
}

function Start-DetachedProcess($CommandLine, $WorkDir) {
    try {
        $startup = ([WMIClass]"Win32_ProcessStartup").CreateInstance()
        $startup.ShowWindow = 0
        $res = ([WMIClass]"Win32_Process").Create($CommandLine, $WorkDir, $startup)
        if ($res -and $res.ReturnValue -eq 0) { return $true }
    } catch {}
    return $false
}

# 1. Locate real Python 3 on VPS (ignoring Microsoft Store 0-byte stub)
$SysPython = Find-RealPython
if (-not $SysPython) {
    Write-Host "[RALAT] Python 3 sebenar tidak ditemui di VPS!" -ForegroundColor Red
    exit 1
}

# 2. Setup Python Virtual Environment & Verify Core Server Imports
if (-not (Test-Path $VenvPython)) {
    Write-Host "[1/3] Membina persekitaran Python (.venv) untuk OMNIQUANT FX..." -ForegroundColor Yellow
    & $SysPython -m venv (Join-Path $BackendDir ".venv") 2>$null
}

$RunPython = if (Test-Path $VenvPython) { $VenvPython } else { $SysPython }
& $RunPython -c "import fastapi, uvicorn, sqlalchemy, apscheduler, httpx, numpy, pydantic_settings" 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[2/3] Memasang pakej pelayan OMNIQUANT FX (fastapi, uvicorn, sqlalchemy, apscheduler)..." -ForegroundColor Yellow
    & $RunPython -m pip install --quiet --upgrade pip 2>$null
    & $RunPython -m pip install --quiet -r (Join-Path $BackendDir "requirements.txt")
    & $RunPython -c "import fastapi, uvicorn, sqlalchemy, apscheduler, httpx, numpy, pydantic_settings" 2>$null
    if ($LASTEXITCODE -ne 0 -and ($RunPython -ne $SysPython)) {
        $RunPython = $SysPython
        & $RunPython -m pip install --quiet -r (Join-Path $BackendDir "requirements.txt")
    }
} else {
    Write-Host "[2/3] Semua pakej pelayan Python disahkan lengkap (fast start)." -ForegroundColor Green
}

# 3. Stop any previous OMNIQUANT Watchdog or serve_vps.py / listeners on 3005 / 8005
Get-WmiObject Win32_Process -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match "vps_watchdog\.ps1|serve_vps\.py" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$netstatLines = netstat -ano | Select-String -Pattern ":(3005|8005)\s+.*LISTENING"
foreach ($line in $netstatLines) {
    $parts = ($line.ToString().Trim() -split "\s+")
    $pidVal = [int]$parts[-1]
    if ($pidVal -gt 4) {
        Stop-Process -Id $pidVal -Force -ErrorAction SilentlyContinue
    }
}
Start-Sleep -Seconds 1

# 4. Ensure cloudflared.exe binary exists in C:\AmaterasuX\tools
$CfDir = "C:\AmaterasuX\tools"
$CfExe = Join-Path $CfDir "cloudflared.exe"
if ((-not (Test-Path $CfExe)) -and (-not (Test-Path (Join-Path $RepoRoot "cloudflared.exe")))) {
    Write-Host "[TUNNEL] Memuat turun cloudflared.exe rasmi ke $CfExe..." -ForegroundColor Yellow
    New-Item -ItemType Directory -Force -Path $CfDir | Out-Null
    try {
        (New-Object Net.WebClient).DownloadFile(
            "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe",
            $CfExe
        )
    } catch {}
}

# 5. Launch serve_vps.py IMMEDIATELY as a 100% detached OS process so Port 3005 opens right away!
Write-Host "[3/3] Melancarkan OMNIQUANT FX Unified Server (:3005 & :8005) & Watchdog 24/7..." -ForegroundColor Green
$ServeScript = Join-Path $BackendDir "serve_vps.py"
$srvCmd = "`"$RunPython`" `"$ServeScript`""
if (-not (Start-DetachedProcess $srvCmd $BackendDir)) {
    Start-Process -FilePath $RunPython -ArgumentList "`"$ServeScript`"" -WorkingDirectory $BackendDir -WindowStyle Hidden
}

# 6. Register & trigger 24/7 Watchdog via Task Scheduler / WMI (survives Git hook exit 100%!)
schtasks /Create /TN "OmniQuantFX_24_7" /TR "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$WatchdogScript`"" /SC ONLOGON /RL HIGHEST /F >$null 2>&1
$wdCmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$WatchdogScript`""
if (-not (Start-DetachedProcess $wdCmd $RootDir)) {
    schtasks /Run /TN "OmniQuantFX_24_7" >$null 2>&1
}

# 7. Verify Port 3005 is actively listening before returning (prevents Cloudflare 502!)
$portReady = $false
for ($i = 0; $i -lt 20; $i++) {
    if (Test-LocalPort 3005) {
        $portReady = $true
        break
    }
    Start-Sleep -Milliseconds 500
}

Write-Host "===============================================================================" -ForegroundColor Green
if ($portReady) {
    Write-Host "  [SIAP & DISAHKAN!] Port 3005 HIDUP -> https://quant.amaterasux.com AKTIF!    " -ForegroundColor Green
} else {
    Write-Host "  [INFO] Pelayan sedang dimulakan oleh Watchdog. Semak omniquant_server.log.   " -ForegroundColor Yellow
    $logP = Join-Path $BackendDir "omniquant_server.log"
    if (Test-Path $logP) { Get-Content $logP -Tail 15 }
}
Write-Host "===============================================================================" -ForegroundColor Green
