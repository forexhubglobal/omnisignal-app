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
$iniLines = @(
    "[Common]",
    "Login=5100256422",
    "Password=f95d2x!E",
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
if ((-not $runningT6) -and (Test-Path $t6Exe)) {
    Write-Host "[2/4] Melancarkan MT5 Akaun 6 (#5100256422) dengan Algo Trading AKTIF..." -ForegroundColor Green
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
    lot_size                     = 0.03
    execution_mode               = "SPLIT_TP"
    omni_scalp_positions_per_pair = 3
    auto_breakeven               = $true
    gold_min_be_pips             = 35.0
    max_concurrent_pairs         = 3
    max_gold_positions           = 3
    max_symbol_positions         = 3
    max_account_positions        = 9
    max_account_lots             = 0.45
    ny_gold_multiplier_active    = $false
    daily_profit_target_pct      = 25.0
    daily_profit_target_usd      = 1000.0
    max_slippage_pips            = 10
    magic_number                 = 888996
    mt5_login                    = 5100256422
    mt5_password                 = 'f95d2x!E'
    mt5_server                   = "VersusTrade-Live1"
    mt5_terminal_path            = $t6Exe
    allowed_pairs                = @("XAUUSD", "USDCHF", "EURUSD")
    custom_lot_map               = @{ XAUUSD = 0.03; USDCHF = 0.03; EURUSD = 0.03 }
    dynamic_floating_atr         = $true
    omniquant_gatekeeper_enabled = $false
    omni_auto_scalp_enabled      = $false
    omniquant_url                = "http://127.0.0.1:8005"
    omniquant_news_shield        = $false
}
[System.IO.File]::WriteAllText((Join-Path $b6 "bridge_config.json"), ($bCfg | ConvertTo-Json -Depth 10))
Write-Host "[OK] Akaun 6 (#5100256422 · Standard · 0.03 lot x 3 pos/pair · TRADE: ON) siap sepenuhnya!" -ForegroundColor Green
