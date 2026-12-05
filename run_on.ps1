$ErrorActionPreference = "SilentlyContinue"
$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host ""
Write-Host "===============================================================================" -ForegroundColor Cyan
Write-Host "  OMNIQUANT FX x AMATERASU X - 1-CLICK VPS SYNC & ACTIVATE (ALL 3 ACCOUNTS ON) " -ForegroundColor Cyan
Write-Host "===============================================================================" -ForegroundColor Cyan

git -C $RepoDir config core.hooksPath .githooks 2>$null

# 1. Locate Python / Pythonw dynamically on VPS (ignoring Microsoft Store 0-byte stub)
$PyWin = $null
$cmdPyw = Get-Command "pythonw.exe" -ErrorAction SilentlyContinue
if ($cmdPyw -and $cmdPyw.Source -and ($cmdPyw.Source -notmatch "WindowsApps")) { $PyWin = $cmdPyw.Source }
if (-not $PyWin) {
    $cmdPy = Get-Command "python.exe" -ErrorAction SilentlyContinue
    if ($cmdPy -and $cmdPy.Source -and ($cmdPy.Source -notmatch "WindowsApps")) {
        $candPyw = Join-Path (Split-Path -Parent $cmdPy.Source) "pythonw.exe"
        $PyWin = if (Test-Path $candPyw) { $candPyw } else { $cmdPy.Source }
    }
}
if (-not $PyWin) {
    foreach ($pc in @(
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python313\pythonw.exe",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python312\pythonw.exe",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python311\pythonw.exe",
        "C:\Users\Administrator\AppData\Local\Programs\Python\Python310\pythonw.exe",
        "C:\Program Files\Python313\pythonw.exe",
        "C:\Program Files\Python312\pythonw.exe",
        "C:\Program Files\Python311\pythonw.exe",
        "C:\Program Files\Python310\pythonw.exe"
    )) {
        if (Test-Path $pc) { $PyWin = $pc; break }
    }
}

# 2. Stop old MT5 Bridge processes AND retired MT5 Terminals (Acc 2, 3, 4 ONLY)
Write-Host "[1/6] Menutup Bridge lama & mematikan terminal Akaun 2, 3, 4..." -ForegroundColor Yellow
Get-WmiObject Win32_Process -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match "amaterasu_mt5_bridge\.py" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
Get-Process -Name "pythonw" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Get-Process -Name "terminal64" -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -match "VersusTrade_Acc[234]|MetaTrader 5.*Acc[234]" } |
    ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 2

# 3. Clean retired Account 2, 3, 4 directories
Write-Host "[2/6] Memastikan folder lama Akaun 2, 3, 4 bersih..." -ForegroundColor Yellow
foreach ($dd in @(
    "C:\AmaterasuX_Acc2", "C:\AmaterasuX_Acc3", "C:\AmaterasuX_Acc4",
    "C:\VersusTrade_Acc2", "C:\VersusTrade_Acc3", "C:\VersusTrade_Acc4",
    "C:\Users\Administrator\Desktop\AMATERASU_VPS_PACKAGE\Master2_Cent",
    "C:\Users\Administrator\Desktop\AMATERASU_VPS_PACKAGE\Master3_Standard"
)) {
    if (Test-Path $dd) { Remove-Item -Path $dd -Recurse -Force -ErrorAction SilentlyContinue }
}

# 4. Auto-Provision Account 6 (#5100143596 USC) & Ensure MT5 Terminals 5 & 6 are open
Write-Host "[3/6] Menyediakan Terminal & Konfigurasi Akaun 6 (#5100143596 USC)..." -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $RepoDir "setup_acc6.ps1")

$t5Exe = "C:\VersusTrade_Acc5\terminal64.exe"
if (Test-Path $t5Exe) {
    $runT5 = Get-Process -Name "terminal64" -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $t5Exe }
    if (-not $runT5) {
        Start-Process -FilePath $t5Exe -ArgumentList "/portable" -WorkingDirectory "C:\VersusTrade_Acc5" -WindowStyle Minimized
        Start-Sleep -Seconds 4
    }
}

# 5. Sync Account 5 Last-Week Winning Engine (Pure Amaterasu X SNR/SMC) -> Acc 1 OFF (Manual), Acc 5 & 6 ON!
Write-Host "[4/6] Menyelaraskan Enjin Juara Minggu Lepas Akaun 5 (Akaun 5 & 6 ON, Akaun 1 OFF Manual)..." -ForegroundColor Green
$ctrlPath = Join-Path $RepoDir "omniquant-fx\backend\account_controls.json"
[System.IO.File]::WriteAllText($ctrlPath, '{"5100221532": false, "5100242908": true, "5100143596": true}')

$srcBridge = Join-Path $RepoDir "amaterasu_mt5_bridge.py"
if (Test-Path $srcBridge) {
    $code = [System.IO.File]::ReadAllText($srcBridge)
    foreach ($d in @("C:\AmaterasuX", "C:\AmaterasuX_Acc1", "C:\AmaterasuX_Acc5", "C:\AmaterasuX_Acc6")) {
        if (Test-Path $d) {
            [System.IO.File]::WriteAllText((Join-Path $d "amaterasu_mt5_bridge.py"), $code)
            $cfgPath = Join-Path $d "bridge_config.json"
            if (Test-Path $cfgPath) {
                try {
                    $c = ConvertFrom-Json ([System.IO.File]::ReadAllText($cfgPath))
                    $c | Add-Member -NotePropertyName server_url -NotePropertyValue "https://amaterasux.com" -Force
                    $c | Add-Member -NotePropertyName execution_mode -NotePropertyValue "SPLIT_TP" -Force
                    $c | Add-Member -NotePropertyName auto_breakeven -NotePropertyValue $true -Force
                    $c | Add-Member -NotePropertyName gold_min_be_pips -NotePropertyValue 55.0 -Force
                    $c | Add-Member -NotePropertyName dynamic_floating_atr -NotePropertyValue $true -Force
                    $c | Add-Member -NotePropertyName allowed_pairs -NotePropertyValue @("XAUUSD", "USDCHF", "EURUSD") -Force
                    $c | Add-Member -NotePropertyName omniquant_gatekeeper_enabled -NotePropertyValue $false -Force
                    $c | Add-Member -NotePropertyName omni_auto_scalp_enabled -NotePropertyValue $false -Force
                    $c | Add-Member -NotePropertyName omniquant_url -NotePropertyValue "http://127.0.0.1:8005" -Force
                    $c | Add-Member -NotePropertyName omniquant_news_shield -NotePropertyValue $false -Force

                    $lgStr = [string]$c.mt5_login
                    if ($lgStr -match "5100221532") {
                        $c | Add-Member -NotePropertyName lot_size -NotePropertyValue 0.20 -Force
                        $c | Add-Member -NotePropertyName custom_lot_map -NotePropertyValue @{ XAUUSD = 0.20; USDCHF = 0.20; EURUSD = 0.20 } -Force
                        $c | Add-Member -NotePropertyName ny_gold_multiplier_active -NotePropertyValue $false -Force
                        $c | Add-Member -NotePropertyName max_gold_positions -NotePropertyValue 7 -Force
                        $c | Add-Member -NotePropertyName max_symbol_positions -NotePropertyValue 3 -Force
                        $c | Add-Member -NotePropertyName max_account_positions -NotePropertyValue 13 -Force
                        $c | Add-Member -NotePropertyName max_account_lots -NotePropertyValue 2.60 -Force
                        $c | Add-Member -NotePropertyName daily_profit_target_pct -NotePropertyValue 25.0 -Force
                        if ($c.PSObject.Properties["daily_profit_target_usc"]) { $c.PSObject.Properties.Remove("daily_profit_target_usc") }
                    } elseif ($lgStr -match "5100242908") {
                        $c | Add-Member -NotePropertyName lot_size -NotePropertyValue 0.05 -Force
                        $c | Add-Member -NotePropertyName custom_lot_map -NotePropertyValue @{ XAUUSD = 0.05; USDCHF = 0.05; EURUSD = 0.05 } -Force
                        $c | Add-Member -NotePropertyName max_gold_positions -NotePropertyValue 10 -Force
                        $c | Add-Member -NotePropertyName max_account_positions -NotePropertyValue 12 -Force
                        $c | Add-Member -NotePropertyName max_account_lots -NotePropertyValue 1.00 -Force
                        $c | Add-Member -NotePropertyName daily_profit_target_pct -NotePropertyValue 25.0 -Force
                        if ($c.PSObject.Properties["daily_profit_target_usd"]) { $c.PSObject.Properties.Remove("daily_profit_target_usd") }
                    } elseif ($lgStr -match "5100143596|5100256422") {
                        $c | Add-Member -NotePropertyName mt5_login -NotePropertyValue 5100143596 -Force
                        $c | Add-Member -NotePropertyName mt5_password -NotePropertyValue '!Kf0dd4w' -Force
                        $c | Add-Member -NotePropertyName mt5_server -NotePropertyValue "VersusTrade-Live1" -Force
                        $c | Add-Member -NotePropertyName lot_size -NotePropertyValue 0.20 -Force
                        $c | Add-Member -NotePropertyName auto_scale_acc5_ratio -NotePropertyValue $true -Force
                        $c | Add-Member -NotePropertyName custom_lot_map -NotePropertyValue @{ XAUUSD = 0.20; USDCHF = 0.20; EURUSD = 0.20 } -Force
                        $c | Add-Member -NotePropertyName max_concurrent_pairs -NotePropertyValue 4 -Force
                        $c | Add-Member -NotePropertyName max_gold_positions -NotePropertyValue 10 -Force
                        $c | Add-Member -NotePropertyName max_symbol_positions -NotePropertyValue 4 -Force
                        $c | Add-Member -NotePropertyName max_account_positions -NotePropertyValue 12 -Force
                        $c | Add-Member -NotePropertyName max_account_lots -NotePropertyValue 2.50 -Force
                        $c | Add-Member -NotePropertyName daily_profit_target_pct -NotePropertyValue 25.0 -Force
                        $c | Add-Member -NotePropertyName ny_gold_multiplier_active -NotePropertyValue $true -Force
                        if ($c.PSObject.Properties["daily_profit_target_usd"]) { $c.PSObject.Properties.Remove("daily_profit_target_usd") }
                    }
                    [System.IO.File]::WriteAllText($cfgPath, ($c | ConvertTo-Json -Depth 10))
                } catch {}
            }
            Write-Host ("[OK] Enjin Akaun 5 diselaraskan ke: " + $d) -ForegroundColor Green
        }
    }
}

foreach ($pf in @(
    "C:\AmaterasuX\pause_trading.flag",
    "C:\AmaterasuX_Acc1\pause_trading.flag",
    "C:\AmaterasuX_Acc5\pause_trading.flag",
    "C:\AmaterasuX_Acc6\pause_trading.flag"
)) {
    if (Test-Path $pf) { Remove-Item $pf -Force -ErrorAction SilentlyContinue }
}

# 5.5 Sync & Auto-Restart Amaterasu X Main Server (:3000 -> amaterasux.com & AI News Engine)
$srcServerJs = Join-Path $RepoDir "server.js"
if ((Test-Path $srcServerJs) -and (Test-Path "C:\AmaterasuX")) {
    if ((Resolve-Path $RepoDir).Path -ne (Resolve-Path "C:\AmaterasuX").Path) {
        Copy-Item $srcServerJs "C:\AmaterasuX\server.js" -Force -ErrorAction SilentlyContinue
    }
    $n3000 = netstat -ano | Select-String -Pattern ":3000\s+.*LISTENING"
    foreach ($nl in $n3000) {
        $nPid = [int](($nl.ToString().Trim() -split "\s+")[-1])
        if ($nPid -gt 4) { Stop-Process -Id $nPid -Force -ErrorAction SilentlyContinue }
    }
    Start-Sleep -Milliseconds 600
    $nodeExe = if (Test-Path "C:\AmaterasuX\node.exe") { "C:\AmaterasuX\node.exe" } else { "node.exe" }
    try {
        $stNode = ([WMIClass]"Win32_ProcessStartup").CreateInstance()
        $stNode.ShowWindow = 0
        [void]([WMIClass]"Win32_Process").Create("`"$nodeExe`" server.js", "C:\AmaterasuX", $stNode)
    } catch {}
    Write-Host "[OK] Pelayan Amaterasu X & AI News (:3000) disegar semula." -ForegroundColor Green
}

# 6. Restart OMNIQUANT FX Unified Server (:3005 & :8005) + 24/7 Watchdog
Write-Host "[5/6] Menghidupkan pelayan OMNIQUANT FX (:3005 & :8005)..." -ForegroundColor Cyan
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $RepoDir "omniquant-fx\auto_setup_vps.ps1")

# 7. Launch ALL 3 MT5 Bridges cleanly in RAM (100% detached via WMI so Git hook exit never kills bridges)
Write-Host "[6/6] Memulakan semula Bridge MT5 untuk Akaun 1, Akaun 5 & Akaun 6..." -ForegroundColor Green
if ($PyWin) {
    foreach ($bDir in @("C:\AmaterasuX", "C:\AmaterasuX_Acc5", "C:\AmaterasuX_Acc6")) {
        $bScript = Join-Path $bDir "amaterasu_mt5_bridge.py"
        if (Test-Path $bScript) {
            $launchedWmi = $false
            try {
                $st = ([WMIClass]"Win32_ProcessStartup").CreateInstance()
                $st.ShowWindow = 0
                $rWmi = ([WMIClass]"Win32_Process").Create("`"$PyWin`" `"$bScript`"", $bDir, $st)
                if ($rWmi -and $rWmi.ReturnValue -eq 0) { $launchedWmi = $true }
            } catch {}
            if (-not $launchedWmi) {
                Start-Process -FilePath $PyWin -ArgumentList "`"$bScript`"" -WorkingDirectory $bDir -WindowStyle Hidden
            }
            Write-Host ("[AKTIF] Bridge dimulakan: " + $bScript) -ForegroundColor Green
            Start-Sleep -Milliseconds 600
        }
    }
}

Write-Host ""
Write-Host "[SIAP 100%] ENJIN JUARA MINGGU LEPAS AKTIF! (AKAUN 5 & 6: AUTO ON | AKAUN 1: MANUAL OFF)" -ForegroundColor Green
