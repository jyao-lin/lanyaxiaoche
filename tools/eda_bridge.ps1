# eda_bridge.ps1 —— 嘉立创 EDA API bridge 的启停与状态检查
#
# 用法：
#   Invoke-Expression (Get-Content .\tools\eda_bridge.ps1 -Raw -Encoding UTF8)
#   Get-EdaStatus / Start-EdaBridge / Stop-EdaBridge

$script:EdaNode = "C:\Users\26332\Tools\node22\node.exe"
$script:EdaSkill = "C:\Users\26332\AppData\Roaming\CherryStudio\Data\Skills\skills-sh-bXTZKB"
$script:EdaPorts = 49620..49629

function Get-EdaPort {
    foreach ($p in $script:EdaPorts) {
        try {
            $r = Invoke-RestMethod -Uri "http://127.0.0.1:$p/health" -TimeoutSec 2
            if ($r.service -eq 'easyeda-bridge') { return $p }
        } catch { }
    }
    return $null
}

function Get-EdaStatus {
    $port = Get-EdaPort
    if (-not $port) {
        Write-Host "bridge：未运行" -ForegroundColor Yellow
        return
    }
    $h = Invoke-RestMethod "http://127.0.0.1:$port/health" -TimeoutSec 3
    Write-Host "bridge：运行中  端口 $port" -ForegroundColor Green
    if ($h.edaConnected) {
        Write-Host "EDA   ：已连接  窗口数 $($h.edaWindowCount)" -ForegroundColor Green
        try {
            $w = Invoke-RestMethod "http://127.0.0.1:$port/eda-windows" -TimeoutSec 3
            $w.windows | ForEach-Object { "         - $($_.windowId)  active=$($_.active)" }
        } catch { }
    } else {
        Write-Host "EDA   ：未连接（需要在 EDA 里安装并启用 run-api-gateway 扩展，并勾选「外部交互」权限）" -ForegroundColor Yellow
    }
}

function Start-EdaBridge {
    if (Get-EdaPort) { Write-Host "bridge 已在运行，跳过启动"; Get-EdaStatus; return }
    if (-not (Test-Path $script:EdaNode)) { throw "找不到 node：$script:EdaNode" }
    $out = Join-Path $env:TEMP "eda_bridge_out.log"
    $err = Join-Path $env:TEMP "eda_bridge_err.log"
    $p = Start-Process -FilePath $script:EdaNode `
        -ArgumentList (Join-Path $script:EdaSkill "scripts\bridge-server.mjs") `
        -WorkingDirectory $script:EdaSkill -NoNewWindow -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError $err
    Start-Sleep -Seconds 3
    $port = Get-EdaPort
    if ($port) {
        Write-Host "bridge 已启动：PID $($p.Id)，端口 $port" -ForegroundColor Green
        Get-EdaStatus
    } else {
        Write-Host "启动失败，日志：" -ForegroundColor Red
        Get-Content $err -ErrorAction SilentlyContinue | Select-Object -Last 10
    }
}

function Stop-EdaBridge {
    $stopped = $false
    Get-Process node -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.MainWindowTitle -eq "" ) {
            try { Stop-Process -Id $_.Id -Force; $stopped = $true } catch { }
        }
    }
    if ($stopped) { Write-Host "已停止 bridge（node 进程）" -ForegroundColor Green }
    else { Write-Host "没有找到运行中的 bridge" -ForegroundColor Yellow }
}
