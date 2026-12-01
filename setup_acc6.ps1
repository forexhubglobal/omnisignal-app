$ErrorActionPreference = "SilentlyContinue"
$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path

$t6 = "C:\VersusTrade_Acc6"
$t6Exe = Join-Path $t6 "terminal64.exe"

if (-not (Test-Path $t6Exe)) {
    Write-Host "[1/4] Mengklon Terminal MT5 bersih ke C:\VersusTrade_Acc6..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Force -Path $t6 | Out-Null
    if (Test-Path "C:\Program Files\Versus Trade MetaTrader 5 Terminal\terminal64.exe") {
        Copy-Item "C:\Program Files\Versus Trade MetaTrader 5 Terminal\*" $t6 -Recurse -Force
    } elseif (Test-Path "C:\VersusTrade_Acc5\terminal64.exe") {
        foreach ($fn in @("terminal64.exe", "metatester64.exe", "MetaEditor64.exe", "terminal.ico")) {
            $sp = Join-Path "C:\VersusTrade_Acc5" $fn
            if (Test-Path $sp) { Copy-Item $sp (Join-Path $t6 $fn) -Force }
        }
    } elseif (Test-Path "C:\Program Files\MetaTrader 5\terminal64.exe") {
        Copy-Item "C:\Program Files\MetaTrader 5\*" $t6 -Recurse -Force
    }
}

$cfgDir = Join-Path $t6 "Config"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
foreach ($srvSrc in @(
    "C:\VersusTrade_Acc5\Config\servers.dat",
    "C:\VersusTrade_Acc1\Config\servers.dat",
    "C:\Program Files\Versus Trade MetaTrader 5 Terminal\Config\servers.dat"
)) {
    if (Test-Path $srvSrc) {
        Copy-Item $srvSrc (Join-Path $cfgDir "servers.dat") -Force
        break
    }
}

$iniPath = Join-Path $cfgDir "startup.ini"
$needRelogin = $true
if (Test-Path $iniPath) {
    $oldIni = [System.IO.File]::ReadAllText($iniPath)
    if ($oldIni -match "Login=5100143596") {
        $needRelogin = $false
    }
}

$iniLines = @(
    "[Common]",
    "Login=5100143596",
    "Password=!Kf0dd4w",
    "Server=VersusTrade-Live1",
    "KeepPrivate=1",
    "NewsEnable=0",
    "[Experts]",
    "AllowLiveTrading=1",
    "AllowDllImport=1",
    "Enabled=1",
    "Account=0",
    "Profile=0"
)
[System.IO.File]::WriteAllLines($iniPath, $iniLines)

$runningT6 = Get-Process -Name "terminal64" -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $t6Exe }
if ($runningT6 -and $needRelogin) {
    Write-Host "[2/4] Menukar sesi MT5 Akaun 6 lama ke Akaun Baharu (#5100143596 USC)..." -ForegroundColor Yellow
    $runningT6 | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    $runningT6 = $null
}

if ((-not $runningT6) -and (Test-Path $t6Exe)) {
    Write-Host "[2/4] Melancarkan MT5 Akaun 6 (#5100143596 USC) dengan Algo Trading AKTIF..." -ForegroundColor Green
    Start-Process -FilePath $t6Exe -ArgumentList "/portable /config:`"$iniPath`"" -WorkingDirectory $t6 -WindowStyle Minimized
    Start-Sleep -Seconds 6
}

$b6 = "C:\AmaterasuX_Acc6"
New-Item -ItemType Directory -Force -Path $b6 | Out-Null
$srcBridge = Join-Path $RepoDir "amaterasu_mt5_bridge.py"
if (Test-Path $srcBridge) {
    Copy-Item $srcBridge (Join-Path $b6 "amaterasu_mt5_bridge.py") -Force
}

$bCfg = [ordered]@{
    server_url                   = "https://amaterasux.com"
    lot_size                     = 0.20
    auto_scale_acc5_ratio        = $true
    execution_mode               = "SPLIT_TP"
    auto_breakeven               = $true
    gold_min_be_pips             = 35.0
    max_concurrent_pairs         = 4
    max_gold_positions           = 10
    max_symbol_positions         = 4
    max_account_positions        = 12
    max_account_lots             = 2.50
    ny_gold_multiplier_active    = $true
    daily_profit_target_pct      = 25.0
    max_slippage_pips            = 10
    magic_number                 = 888996
    mt5_login                    = 5100143596
    mt5_password                 = '!Kf0dd4w'
    mt5_server                   = "VersusTrade-Live1"
    mt5_terminal_path            = $t6Exe
    allowed_pairs                = @("XAUUSD", "USDCHF", "EURUSD")
    custom_lot_map               = @{ XAUUSD = 0.20; USDCHF = 0.20; EURUSD = 0.20 }
    dynamic_floating_atr         = $true
    omniquant_gatekeeper_enabled = $false
    omni_auto_scalp_enabled      = $false
    omniquant_url                = "http://127.0.0.1:8005"
    omniquant_news_shield        = $false
}
[System.IO.File]::WriteAllText((Join-Path $b6 "bridge_config.json"), ($bCfg | ConvertTo-Json -Depth 10))
Write-Host "[OK] Akaun 6 (#5100143596 · Cent USC · Strategi 100% Sebijik Akaun 5 · TRADE: ON) siap sepenuhnya!" -ForegroundColor Green
