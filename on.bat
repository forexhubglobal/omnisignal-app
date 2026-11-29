@echo off
title OMNIQUANT FX x AMATERASU X - 1-CLICK VPS SYNC, CLEANUP & ACTIVATE
color 0A

git -C "%~dp0" config core.hooksPath .githooks >nul 2>&1

:: 1. Stop old MT5 Bridge processes AND retired MT5 Terminals (Acc 2, 3, 4 ONLY)
echo [1/6] Menutup Bridge lama ^& mematikan terminal Akaun 2, 3, 4 di VPS...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
"Get-WmiObject Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'amaterasu_mt5_bridge\.py' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; ^
Get-Process -Name terminal64 -ErrorAction SilentlyContinue | Where-Object { $_.Path -match 'VersusTrade_Acc[234]|MetaTrader 5.*Acc[234]' } | ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }"
taskkill /F /IM pythonw.exe >nul 2>&1
timeout /t 2 >nul

:: 2. Delete retired Account 2, 3, 4 folders & shortcuts on VPS (keeps Acc 1, Acc 5 & Acc 6 100% safe!)
echo [2/6] Memadam folder Akaun 2, 3, 4 dari VPS...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
"$deadDirs = @( ^
    'C:\AmaterasuX_Acc2', 'C:\AmaterasuX_Acc3', 'C:\AmaterasuX_Acc4', ^
    'C:\VersusTrade_Acc2', 'C:\VersusTrade_Acc3', 'C:\VersusTrade_Acc4', ^
    'C:\Users\Administrator\Desktop\AMATERASU_VPS_PACKAGE\Master2_Cent', ^
    'C:\Users\Administrator\Desktop\AMATERASU_VPS_PACKAGE\Master3_Standard' ^
); ^
foreach ($dd in $deadDirs) { ^
    if (Test-Path $dd) { ^
        Remove-Item -Path $dd -Recurse -Force -ErrorAction SilentlyContinue; ^
        Write-Host ('[DIPADAM] ' + $dd) -ForegroundColor Yellow; ^
    } ^
} ^
foreach ($desk in @('C:\Users\Administrator\Desktop', 'C:\Users\Public\Desktop')) { ^
    if (Test-Path $desk) { ^
        Get-ChildItem -Path $desk -Filter '*.lnk' -ErrorAction SilentlyContinue | ^
            Where-Object { $_.Name -match 'Acc\s*[234]|Master\s*[234]|Mantis|Tiger|MEZ' } | ^
            ForEach-Object { Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue }; ^
    } ^
}"

:: 3. Auto-Provision Account 6 (#5100256422 · 0.03 lot x 3 pos/pair · Algo Trading ON)
echo [3/6] Menyediakan Terminal ^& Konfigurasi Akaun 6 (#5100256422)...
call "%~dp0acc6.bat"

:: 4. Sync latest Bridge & Web UI to C:\AmaterasuX, C:\AmaterasuX_Acc5, and C:\AmaterasuX_Acc6
echo [4/6] Mengemas kini Bridge ^& UI untuk Akaun 1, Akaun 5 ^& Akaun 6...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
"$repo = '%~dp0'; ^
$src = Join-Path $repo 'amaterasu_mt5_bridge.py'; ^
if (Test-Path $src) { ^
    $code = [System.IO.File]::ReadAllText($src); ^
    $dirs = @('C:\AmaterasuX', 'C:\AmaterasuX_Acc1', 'C:\AmaterasuX_Acc5', 'C:\AmaterasuX_Acc6'); ^
    foreach ($d in $dirs) { ^
        if (Test-Path $d) { ^
            [System.IO.File]::WriteAllText((Join-Path $d 'amaterasu_mt5_bridge.py'), $code); ^
            $cfgPath = Join-Path $d 'bridge_config.json'; ^
            if (Test-Path $cfgPath) { ^
                try { ^
                    $c = ConvertFrom-Json ([System.IO.File]::ReadAllText($cfgPath)); ^
                    $c | Add-Member -NotePropertyName omniquant_gatekeeper_enabled -NotePropertyValue $true -Force; ^
                    $c | Add-Member -NotePropertyName omniquant_url -NotePropertyValue 'http://127.0.0.1:8005' -Force; ^
                    $c | Add-Member -NotePropertyName omniquant_news_shield -NotePropertyValue $false -Force; ^
                    if ([string]$c.mt5_login -match '5100242908') { ^
                        $c | Add-Member -NotePropertyName max_gold_positions -NotePropertyValue 16 -Force; ^
                        $c | Add-Member -NotePropertyName max_account_positions -NotePropertyValue 24 -Force; ^
                        $c | Add-Member -NotePropertyName max_account_lots -NotePropertyValue 1.50 -Force; ^
                        $c | Add-Member -NotePropertyName daily_profit_target_pct -NotePropertyValue 25.0 -Force; ^
                        $c | Add-Member -NotePropertyName daily_profit_target_usd -NotePropertyValue 1250.0 -Force; ^
                    } elseif ([string]$c.mt5_login -match '5100256422') { ^
                        $c | Add-Member -NotePropertyName lot_size -NotePropertyValue 0.03 -Force; ^
                        $c | Add-Member -NotePropertyName omni_scalp_positions_per_pair -NotePropertyValue 3 -Force; ^
                        $c | Add-Member -NotePropertyName max_gold_positions -NotePropertyValue 3 -Force; ^
                        $c | Add-Member -NotePropertyName max_symbol_positions -NotePropertyValue 3 -Force; ^
                        $c | Add-Member -NotePropertyName max_account_positions -NotePropertyValue 9 -Force; ^
                        $c | Add-Member -NotePropertyName max_account_lots -NotePropertyValue 0.45 -Force; ^
                        $c | Add-Member -NotePropertyName ny_gold_multiplier_active -NotePropertyValue $false -Force; ^
                    } ^
                    [System.IO.File]::WriteAllText($cfgPath, (ConvertTo-Json $c -Depth 10)); ^
                } catch {} ^
            } ^
            Write-Host ('[OK] Bridge synced: ' + $d) -ForegroundColor Green; ^
        } ^
    } ^
} ^
if (Test-Path 'C:\AmaterasuX\js') { ^
    foreach ($jf in @('core.js', 'pages-main.js')) { ^
        $jSrc = Join-Path $repo ('js\' + $jf); ^
        if (Test-Path $jSrc) { Copy-Item $jSrc (Join-Path 'C:\AmaterasuX\js' $jf) -Force -ErrorAction SilentlyContinue } ^
    } ^
} ^
foreach ($pf in @('C:\AmaterasuX_Acc5\pause_trading.flag', 'C:\AmaterasuX_Acc6\pause_trading.flag')) { ^
    if (Test-Path $pf) { Remove-Item $pf -Force -ErrorAction SilentlyContinue } ^
}"

:: 5. Launch / Restart OMNIQUANT FX Unified Server (:3005 & :8005) + 24/7 Watchdog
echo [5/6] Menghidupkan pelayan OMNIQUANT FX (:3005 ^& :8005)...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0omniquant-fx\auto_setup_vps.ps1"

:: 6. Start fresh MT5 Bridges in RAM (Acc 1 = OFF, Acc 5 = ON, Acc 6 = ON)
echo [6/6] Memulakan semula Bridge MT5 (Akaun 1, Akaun 5 ^& Akaun 6)...
set "PY=C:\Users\Administrator\AppData\Local\Programs\Python\Python311\pythonw.exe"
if not exist "%PY%" set "PY=C:\Users\US\AppData\Local\Programs\Python\Python311\pythonw.exe"
if not exist "%PY%" set "PY=C:\Program Files\Python311\pythonw.exe"
if not exist "%PY%" set "PY=python.exe"

if exist "C:\AmaterasuX\amaterasu_mt5_bridge.py" (
    start "BRIDGE MASTER 1" /D "C:\AmaterasuX" "%PY%" "C:\AmaterasuX\amaterasu_mt5_bridge.py"
    echo [OK] Bridge Master 1 dimulakan ^(TRADE: OFF^)
)
if exist "C:\AmaterasuX_Acc5\amaterasu_mt5_bridge.py" (
    start "BRIDGE MASTER 5" /D "C:\AmaterasuX_Acc5" "%PY%" "C:\AmaterasuX_Acc5\amaterasu_mt5_bridge.py"
    echo [OK] Bridge Master 5 dimulakan ^(TRADE: ON^)
)
if exist "C:\AmaterasuX_Acc6\amaterasu_mt5_bridge.py" (
    start "BRIDGE MASTER 6" /D "C:\AmaterasuX_Acc6" "%PY%" "C:\AmaterasuX_Acc6\amaterasu_mt5_bridge.py"
    echo [OK] Bridge Master 6 (#5100256422) dimulakan ^(TRADE: ON · 0.03 lot x 3 pos/pair!^)
)

echo.
echo [SIAP 100%%] Akaun 1 (OFF), Akaun 5 (ON) ^& Akaun 6 #5100256422 (ON · 0.03x3) kini aktif!
timeout /t 3 >nul
