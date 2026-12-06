# draw_app_layout.ps1 —— 画出横屏 App 的界面布局示意（与实际代码一致）
# 用法：Invoke-Expression (Get-Content .\tools\draw_app_layout.ps1 -Raw -Encoding UTF8); New-AppLayoutPng -Out "硬件\App布局.png"

function New-AppLayoutPng {
    param([string]$Out = "app_layout.png")

    Add-Type -AssemblyName System.Drawing | Out-Null

    $W = 1800; $H = 900
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear([System.Drawing.Color]::White)

    $bg     = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(16, 20, 24))
    $white  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
    $grey   = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(176, 190, 197))
    $blue   = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(21, 101, 192))
    $red    = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(198, 40, 40))
    $green  = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(46, 125, 50))
    $dark   = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(55, 71, 79))
    $purple = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(106, 27, 154))

    $fTitle = New-Object System.Drawing.Font("微软雅黑", 26, [System.Drawing.FontStyle]::Bold)
    $fKey    = New-Object System.Drawing.Font("微软雅黑", 34, [System.Drawing.FontStyle]::Bold)
    $fSub    = New-Object System.Drawing.Font("微软雅黑", 15)
    $fTop    = New-Object System.Drawing.Font("微软雅黑", 18, [System.Drawing.FontStyle]::Bold)
    $fSmall  = New-Object System.Drawing.Font("微软雅黑", 13)

    $sfC = New-Object System.Drawing.StringFormat
    $sfC.Alignment = [System.Drawing.StringAlignment]::Center
    $sfC.LineAlignment = [System.Drawing.StringAlignment]::Center

    # 外框（手机横屏）
    $g.FillRectangle($bg, 40, 40, ($W - 80), ($H - 80))
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(60, 80, 90), 3)
    $g.DrawRectangle($pen, 40, 40, ($W - 80), ($H - 80))

    # 顶栏
    $g.FillRectangle($blue, 60, 60, 210, 66)
    $g.DrawString("连接设备", $fTop, $white, 165, 93, $sfC)
    $g.DrawString("已连接 HC-05", $fSub, $grey, 300, 93)
    $g.FillRectangle($red, ($W - 250), 60, 190, 66)
    $g.DrawString("■ 停止", $fTop, $white, ($W - 155), 93, $sfC)

    # 左半区：上 前进 / 下 后退
    $lw = 820; $lx = 60; $ly = 150; $lh = 640
    $g.FillRectangle($green, $lx, $ly, $lw, (($lh - 16) / 2))
    $g.DrawString("↑", $fKey, $white, ($lx + 120), ($ly + 150), $sfC)
    $g.DrawString("前进", $fKey, $white, ($lx + 330), ($ly + 150), $sfC)
    $g.DrawString("F　按下走 / 松手停", $fSmall, $grey, ($lx + 330), ($ly + 250))

    $y2 = $ly + (($lh - 16) / 2) + 16
    $g.FillRectangle($dark, $lx, $y2, $lw, (($lh - 16) / 2))
    $g.DrawString("↓", $fKey, $white, ($lx + 120), ($y2 + 150), $sfC)
    $g.DrawString("后退", $fKey, $white, ($lx + 330), ($y2 + 150), $sfC)
    $g.DrawString("B　按下走 / 松手停", $fSmall, $grey, ($lx + 330), ($y2 + 250))

    # 右半区：左 左转 / 右 右转
    $rx = $lx + $lw + 24; $rw = ($W - 60 - 40) - $rx; $rh = $lh
    $half = ($rw - 16) / 2
    $g.FillRectangle($purple, $rx, $ly, $half, $rh)
    $g.DrawString("←", $fKey, $white, ($rx + $half / 2), ($ly + 260), $sfC)
    $g.DrawString("左转", $fKey, $white, ($rx + $half / 2), ($ly + 360), $sfC)
    $g.DrawString("L", $fSub, $grey, ($rx + $half / 2), ($ly + 430), $sfC)

    $rx2 = $rx + $half + 16
    $g.FillRectangle($purple, $rx2, $ly, $half, $rh)
    $g.DrawString("→", $fKey, $white, ($rx2 + $half / 2), ($ly + 260), $sfC)
    $g.DrawString("右转", $fKey, $white, ($rx2 + $half / 2), ($ly + 360), $sfC)
    $g.DrawString("R", $fSub, $grey, ($rx2 + $half / 2), ($ly + 430), $sfC)

    # 日志
    $g.DrawString("指令日志：F 前进 → S 停止 → L 左转 → S 停止 →", $fSmall, $grey, 62, 790)

    # 说明
    $g.DrawString("横屏 · 左半区上下 = 前进/后退　右半区左右 = 左转/右转　（APK v1.1）", $fSmall, $grey, 62, 826)

    $full = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Host ("PNG: {0}  ({1} KB)" -f $full, [math]::Round((Get-Item $full).Length / 1KB, 1))
}
