# =====================================================================
# OMNIQUANT FX x AMATERASU X - MASTER 24/7 VPS WATCHDOG
# Auto-heals EVERY 15 SECONDS:
#   1. Cloudflare Tunnel (`cloudflared.exe`) -> Prevents Error 1033!
#   2. Amaterasu X Web Server (`:3000`)      -> amaterasux.com
#   3. OMNIQUANT FX Unified (`:3005 & :8005`)-> quant.amaterasux.com (Prevents 502!)
# =====================================================================

try { $Host.UI.RawUI.WindowTitle = "OMNIQUANT-24-7-WATCHDOG" } catch {}
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $RootDir
$BackendDir = Join-Path $RootDir "backend"
$VenvPython = Join-Path $BackendDir ".venv\Scripts\python.exe"

$TunnelToken = "eyJhIjoiZDJkMTY3OWU2MGQwZmQzMzVlMTU5ZTQyYTBmMjZkMjAiLCJ0IjoiZTkxZmFiYzYtNzA0NC00ODJkLWJlYzktMDA3MjI1OWMyMzJiIiwicyI6Ik5tTTVPVEZtTkdRdE1XSXhOaTAwT0RjNExXSmpNR0l0T1dJMVptRmlOelEyWVdVNCJ9"

function Test-LocalPort($Port) {
    try {
        $tcp = New-Object System.Net.Sockets.TcpClient
        $iar = $tcp.BeginConnect("127.0.0.1", $Port, $null, $null)
        $wait = $iar.AsyncWaitHandle.WaitOne(1200, $false)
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

function Find-RealPython($PreferWindowless = $false) {
    $exeName = if ($PreferWindowless) { "pythonw.exe" } else { "python.exe" }
    $candidates = @()
    $cmdP = Get-Command $exeName -ErrorAction SilentlyContinue
    if ($cmdP -and $cmdP.Source -and ($cmdP.Source -notmatch "WindowsApps")) {
        $candidates += $cmdP.Source
    }
    $candidates += @(
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python313\$exeName",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python312\$exeName",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python311\$exeName",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python310\$exeName",
        "C:\Users\US\AppData\Local\Programs\Python\Python312\$exeName",
        "C:\Users\US\AppData\Local\Programs\Python\Python311\$exeName",
        "C:\Program Files\Python313\$exeName",
        "C:\Program Files\Python312\$exeName",
        "C:\Program Files\Python311\$exeName",
        "C:\Program Files\Python310\$exeName"
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c) -and ($c -notmatch "WindowsApps")) {
            return $c
        }
    }
    $globP = Get-ChildItem -Path "C:\Users\*\AppData\Local\Programs\Python\Python*\$exeName", "C:\Program Files\Python*\$exeName", "C:\Python*\$exeName" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($globP) { return $globP.FullName }
    if ($PreferWindowless) { return (Find-RealPython $false) }
    return $null
}

function Get-CloudflaredExe {
    foreach ($cand in @(
        "C:\AmaterasuX\tools\cloudflared.exe",
        (Join-Path $RepoRoot "cloudflared.exe"),
        "C:\Program Files (x86)\cloudflared\cloudflared.exe",
        "C:\Program Files\cloudflared\cloudflared.exe"
    )) {
        if (Test-Path $cand) { return $cand }
    }
    return $null
}

while ($true) {
    $ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")

    # 1. Auto-Heal Cloudflare Tunnel (Fixes Error 1033 / 530!)
    $cfProc = Get-Process -Name "cloudflared" -ErrorAction SilentlyContinue
    if (-not $cfProc) {
        $cfExe = Get-CloudflaredExe
        if ($cfExe) {
            Write-Host "[$ts] [TUNNEL] Menghidupkan semula Cloudflare Tunnel (cloudflared.exe)..." -ForegroundColor Yellow
            Start-Process -FilePath $cfExe `
                -ArgumentList "tunnel run --token $TunnelToken" `
                -WindowStyle Hidden
            Start-Sleep -Seconds 3
        }
    }

    # 2. Auto-Heal Amaterasu Main Server (:3000) if installed in C:\AmaterasuX
    if ((-not (Test-LocalPort 3000)) -and (Test-Path "C:\AmaterasuX\server.js")) {
        $nodeBin = if (Test-Path "C:\AmaterasuX\node.exe") { "C:\AmaterasuX\node.exe" } else { "node" }
        Write-Host "[$ts] [AMATERASU] Menghidupkan semula server.js (:3000)..." -ForegroundColor Yellow
        Start-Process -FilePath $nodeBin `
            -ArgumentList "server.js" `
            -WorkingDirectory "C:\AmaterasuX" `
            -WindowStyle Hidden
        Start-Sleep -Seconds 2
    }

    # 3. Auto-Heal OMNIQUANT FX Unified Server (:3005 & :8005)
    if (-not (Test-LocalPort 3005)) {
        $existingSrv = Get-WmiObject Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match "serve_vps\.py" }
        if (-not $existingSrv) {
            $srvPy = if (Test-Path $VenvPython) { $VenvPython } else { Find-RealPython $false }
            if ($srvPy) {
                Write-Host "[$ts] [WATCHDOG] Menghidupkan Unified OMNIQUANT Server (:3005 & :8005)..." -ForegroundColor Yellow
                Start-Process -FilePath $srvPy `
                    -ArgumentList "`"$(Join-Path $BackendDir 'serve_vps.py')`"" `
                    -WorkingDirectory $BackendDir `
                    -WindowStyle Hidden
                Start-Sleep -Seconds 5
            }
        }
    }

    # 4. Auto-Heal MT5 Terminal 6 & Bridges (Master 1, Master 5 & Master 6) if stopped
    $t6Exe = "C:\VersusTrade_Acc6\terminal64.exe"
    $t6Ini = "C:\VersusTrade_Acc6\Config\startup.ini"
    if (Test-Path $t6Exe) {
        $runT6 = Get-Process -Name "terminal64" -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $t6Exe }
        if (-not $runT6) {
            $t6Args = if (Test-Path $t6Ini) { "/portable /config:`"$t6Ini`"" } else { "/portable" }
            Start-Process -FilePath $t6Exe -ArgumentList $t6Args -WorkingDirectory "C:\VersusTrade_Acc6" -WindowStyle Minimized
            Start-Sleep -Seconds 4
        }
    }

    $pyWin = Find-RealPython $true
    if ($pyWin) {
        $allBridges = Get-WmiObject Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match "amaterasu_mt5_bridge\.py" }
        foreach ($bDir in @("C:\AmaterasuX", "C:\AmaterasuX_Acc5", "C:\AmaterasuX_Acc6")) {
            $bScript = Join-Path $bDir "amaterasu_mt5_bridge.py"
            if (Test-Path $bScript) {
                $isUp = $false
                foreach ($bp in $allBridges) {
                    $exeCmd = [string]$bp.CommandLine
                    if ($exeCmd -like "*$bDir*") { $isUp = $true; break }
                }
                if (-not $isUp) {
                    Start-Process -FilePath $pyWin -ArgumentList "`"$bScript`"" -WorkingDirectory $bDir -WindowStyle Hidden
                }
            }
        }
    }

    Start-Sleep -Seconds 15
}
