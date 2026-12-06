# draw_schematic3.ps1 v5 —— 管脚自带网名（PA9 → PWM_L），无外部标签，彻底避免标签打架
# 用法：Invoke-Expression (Get-Content .\tools\draw_schematic3.ps1 -Raw -Encoding UTF8); New-SchPng -Out "硬件\原理图_v1.png"

function New-SchPng {
    param([string]$Out = "schematic.png")

    Add-Type -AssemblyName System.Drawing | Out-Null

    $W = 3400; $H = 2000
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear([System.Drawing.Color]::White)

    $cInk  = [System.Drawing.Color]::FromArgb(18, 36, 64)
    $cWire = [System.Drawing.Color]::FromArgb(20, 60, 120)
    $cPwr  = [System.Drawing.Color]::FromArgb(170, 30, 30)
    $cGnd  = [System.Drawing.Color]::FromArgb(70, 70, 70)
    $cBox  = [System.Drawing.Color]::FromArgb(130, 150, 180)
    $cFill = [System.Drawing.Color]::FromArgb(252, 252, 254)
    $cTag  = [System.Drawing.Color]::FromArgb(0, 100, 90)

    $fTitle = New-Object System.Drawing.Font("微软雅黑", 26, [System.Drawing.FontStyle]::Bold)
    $fGrp   = New-Object System.Drawing.Font("微软雅黑", 15, [System.Drawing.FontStyle]::Bold)
    $fPin   = New-Object System.Drawing.Font("微软雅黑", 12.5)
    $fNet   = New-Object System.Drawing.Font("Consolas", 12.5, [System.Drawing.FontStyle]::Bold)
    $fVal   = New-Object System.Drawing.Font("Consolas", 11.5)
    $fSmall = New-Object System.Drawing.Font("微软雅黑", 11)

    $penW = New-Object System.Drawing.Pen($cWire, 2.2)
    $penP = New-Object System.Drawing.Pen($cPwr, 2.8)
    $penG = New-Object System.Drawing.Pen($cGnd, 2.0)
    $penB = New-Object System.Drawing.Pen($cBox, 1.5)
    $penB.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
    $penS = New-Object System.Drawing.Pen($cInk, 2.0)

    $bInk = New-Object System.Drawing.SolidBrush($cInk)
    $bWire= New-Object System.Drawing.SolidBrush($cWire)
    $bPwr = New-Object System.Drawing.SolidBrush($cPwr)
    $bGnd = New-Object System.Drawing.SolidBrush($cGnd)
    $bFill= New-Object System.Drawing.SolidBrush($cFill)
    $bTag = New-Object System.Drawing.SolidBrush($cTag)
    $bWhite = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)

    $sfC = New-Object System.Drawing.StringFormat
    $sfC.Alignment = [System.Drawing.StringAlignment]::Center
    $sfC.LineAlignment = [System.Drawing.StringAlignment]::Center
    $sfR = New-Object System.Drawing.StringFormat
    $sfR.Alignment = [System.Drawing.StringAlignment]::Far

    function L($x1, $y1, $x2, $y2, $style) {
        switch ($style) {
            'pwr' { $g.DrawLine($penP, $x1, $y1, $x2, $y2) }
            'gnd' { $g.DrawLine($penG, $x1, $y1, $x2, $y2) }
            default { $g.DrawLine($penW, $x1, $y1, $x2, $y2) }
        }
    }
    function Dot($x, $y) { $g.FillEllipse($bWire, ($x - 4), ($y - 4), 8, 8) }

    function Tag($x, $y, $text, $style) {
        $br = if ($style -eq 'pwr') { $bPwr } else { $bTag }
        $sz = $g.MeasureString($text, $fNet)
        $g.FillRectangle($bWhite, ($x - 3), ($y - $sz.Height / 2 - 2), ($sz.Width + 6), ($sz.Height + 4))
        $g.DrawString($text, $fNet, $br, $x, ($y - $sz.Height / 2))
    }

    function ResH($x, $y, $len, $name, $val) {
        $seg = $len / 6
        $pts = @([System.Drawing.PointF]::new($x, $y), [System.Drawing.PointF]::new(($x + $seg * 0.5), $y))
        for ($i = 1; $i -le 5; $i++) {
            $pts += [System.Drawing.PointF]::new(($x + $seg * 0.5 + $seg * $i), $(if ($i % 2 -eq 1) { $y - 12 } else { $y + 12 }))
        }
        $pts += [System.Drawing.PointF]::new(($x + $len), $y)
        $g.DrawLines($penS, $pts)
        $g.DrawString($name, $fVal, $bInk, ($x + $len / 2 - 14), ($y - 42))
        $g.DrawString($val, $fVal, $bInk, ($x + $len / 2 - 20), ($y + 18))
    }

    function ResV($x, $y, $len, $name, $val) {
        $seg = $len / 6
        $pts = @([System.Drawing.PointF]::new($x, $y), [System.Drawing.PointF]::new($x, ($y + $seg * 0.5)))
        for ($i = 1; $i -le 5; $i++) {
            $pts += [System.Drawing.PointF]::new($(if ($i % 2 -eq 1) { $x - 12 } else { $x + 12 }), ($y + $seg * 0.5 + $seg * $i))
        }
        $pts += [System.Drawing.PointF]::new($x, ($y + $len))
        $g.DrawLines($penS, $pts)
        $g.DrawString($name, $fVal, $bInk, ($x + 20), ($y - 8))
        $g.DrawString($val, $fVal, $bInk, ($x + 20), ($y + 12))
    }

    function CapV($x, $y, $name, $val) {
        L $x $y $x ($y + 28)
        $g.DrawLine($penS, ($x - 20), ($y + 28), ($x + 20), ($y + 28))
        $g.DrawLine($penS, ($x - 20), ($y + 40), ($x + 20), ($y + 40))
        L $x ($y + 40) $x ($y + 68)
        $g.DrawString($name, $fVal, $bInk, ($x + 26), ($y + 16))
        $g.DrawString($val, $fVal, $bInk, ($x + 26), ($y + 34))
    }

    function CapPolV($x, $y, $name, $val) {
        L $x $y $x ($y + 28)
        $g.DrawLine($penS, ($x - 20), ($y + 28), ($x + 20), ($y + 28))
        $g.DrawArc($penS, ($x - 20), ($y + 34), 40, 24, 0, 180)
        L $x ($y + 58) $x ($y + 72)
        $g.DrawString("+", $fVal, $bInk, ($x - 32), ($y + 10))
        $g.DrawString($name, $fVal, $bInk, ($x + 26), ($y + 14))
        $g.DrawString($val, $fVal, $bInk, ($x + 26), ($y + 32))
    }

    function IndH($x, $y, $len, $name, $val) {
        L $x $y ($x + 14) $y
        $aw = ($len - 28) / 3
        for ($i = 0; $i -lt 3; $i++) { $g.DrawArc($penS, ($x + 14 + $aw * $i), ($y - $aw / 2), $aw, $aw, 180, 180) }
        L ($x + $len - 14) $y ($x + $len) $y
        $g.DrawString($name, $fVal, $bInk, ($x + $len / 2 - 12), ($y - 42))
        $g.DrawString($val, $fVal, $bInk, ($x + $len / 2 - 18), ($y + 14))
    }

    function GndSym($x, $y, $label) {
        L $x $y $x ($y + 12) 'gnd'
        $g.DrawLine($penG, ($x - 18), ($y + 12), ($x + 18), ($y + 12))
        $g.DrawLine($penG, ($x - 12), ($y + 20), ($x + 12), ($y + 20))
        $g.DrawLine($penG, ($x - 6), ($y + 28), ($x + 6), ($y + 28))
        if ($label) { $g.DrawString("GND", $fSmall, $bGnd, ($x + 24), ($y + 6)) }
    }

    # 管脚文字自带网名，不需要外部标签
    function PinBox($x, $y, $w, $h, $title, $sub, $left, $right) {
        $g.FillRectangle($bFill, (New-Object System.Drawing.Rectangle($x, $y, $w, $h)))
        $g.DrawRectangle($penS, $x, $y, $w, $h)
        $g.DrawString($title, $fGrp, $bInk, ($x + $w / 2), ($y + 24), $sfC)
        if ($sub) { $g.DrawString($sub, $fSmall, $bGnd, ($x + $w / 2), ($y + 50), $sfC) }
        $i = 0
        foreach ($p in $left) {
            $py = $y + 92 + $i * 32
            L ($x - 24) $py $x $py 'sig'
            $g.DrawString($p, $fPin, $bInk, ($x + 14), ($py - 13))
            $i++
        }
        $i = 0
        foreach ($p in $right) {
            $py = $y + 92 + $i * 32
            L ($x + $w) $py ($x + $w + 24) $py 'sig'
            $g.DrawString($p, $fPin, $bInk, ($x + $w - 14), ($py - 13), $sfR)
            $i++
        }
    }

    function GroupBox($x, $y, $w, $h, $title) {
        $g.DrawRectangle($penB, $x, $y, $w, $h)
        $sz = $g.MeasureString($title, $fGrp)
        $g.FillRectangle($bWhite, ($x + 12), ($y - 2), ($sz.Width + 8), 24)
        $g.DrawString($title, $fGrp, $bGnd, ($x + 16), ($y + 1))
    }

    # ================= 页框 =================
    $g.DrawRectangle($penS, 60, 60, 3280, 1880)
    $g.DrawRectangle($penS, 80, 80, 3240, 1840)
    $g.DrawString("蓝牙小车主板 · 原理图", $fTitle, $bInk, 110, 84)
    $g.DrawString("v1.0　2026-11-23　单人参赛　｜　管脚文字已含网名（如 PA9 → PWM_L），同名即相连", $fSmall, $bGnd, 112, 126)

    # ================= ① 电源 =================
    GroupBox 100 160 940 590 "① 电源输入与防反接"
    $g.DrawRectangle($penS, 150, 280, 60, 120)
    $g.DrawString("J1", $fVal, $bInk, 158, 252)
    $g.DrawString("电池 2P", $fSmall, $bGnd, 138, 408)
    L 210 310 300 310 'pwr'; $g.DrawString("+", $fVal, $bInk, 216, 282)
    L 210 380 300 380 'pwr'; $g.DrawString("−", $fVal, $bInk, 216, 352)

    $g.DrawRectangle($penS, 300, 296, 90, 28)
    $g.DrawString("F1", $fVal, $bInk, 306, 266)
    $g.DrawString("PPTC 5A", $fVal, $bInk, 286, 332)
    L 390 310 470 310 'pwr'

    $g.DrawRectangle($penS, 470, 258, 130, 110)
    $g.DrawString("Q1", $fVal, $bInk, 478, 232)
    $g.DrawString("PMOS", $fPin, $bInk, 520, 270)
    $g.DrawString("AO3401A", $fVal, $bInk, 476, 298)
    $g.DrawString("S", $fPin, $bInk, 480, 330); $g.DrawString("G", $fPin, $bInk, 522, 330); $g.DrawString("D", $fPin, $bInk, 566, 330)
    L 600 310 690 310 'pwr'
    Dot 690 310
    Tag 660 284 "VIN_PROT" 'pwr'

    L 535 368 535 396 'sig'
    ResV 535 396 80 "R1" "100k"
    L 535 476 535 500 'sig'
    GndSym 535 500 $true

    L 760 310 760 330 'pwr'; Dot 760 310
    CapPolV 760 330 "C1" "100uF/16V"
    L 760 402 760 500 'gnd'
    L 870 310 870 320 'pwr'; Dot 870 310
    CapV 870 320 "C2" "0.1uF"
    L 870 388 870 500 'gnd'
    L 690 310 870 310 'pwr'
    L 210 380 210 500 'gnd'
    L 210 500 870 500 'gnd'
    GndSym 700 500 $false

    # ================= ② DCDC =================
    GroupBox 1100 160 880 590 "② 降压 DCDC（U1 = 课程第二节同款）"
    PinBox 1180 260 250 200 "U1" "MP1584" @("VIN", "EN", "GND") @("SW", "FB", "BST")
    L 1156 352 1112 352 'pwr'
    Tag 1046 352 "VIN_PROT" 'pwr'

    L 1156 384 1136 384 'sig'; L 1136 384 1136 352 'sig'; Dot 1136 352

    L 1454 352 1490 352 'sig'
    IndH 1490 352 140 "L1" "10uH"
    L 1630 352 1700 352 'sig'
    Dot 1660 352
    Tag 1706 352 "V5V" 'pwr'

    L 1370 260 1370 214 'sig'
    L 1370 214 1450 214 'sig'
    CapV 1450 172 "C6" "0.1uF"

    L 1660 352 1660 372 'sig'
    CapV 1660 372 "C3" "22uF"
    L 1660 440 1660 500 'gnd'
    L 1760 352 1760 372 'sig'; Dot 1760 352
    CapV 1760 372 "C4" "0.1uF"
    L 1760 440 1760 500 'gnd'

    L 1870 352 1870 372 'sig'; Dot 1870 340
    ResV 1870 372 80 "R2" "100k"
    Dot 1870 452
    L 1810 452 1870 452 'sig'
    L 1810 452 1810 420 'sig'
    L 1810 420 1454 420 'sig'
    ResV 1870 452 80 "R3" "19.1k"
    L 1870 532 1870 560 'gnd'
    GndSym 1870 560 $false

    L 1305 460 1305 500 'gnd'
    L 1170 500 1930 500 'gnd'
    GndSym 1340 500 $false

    # ================= ③ 采样 =================
    GroupBox 100 790 940 290 "③ 电池电压采样"
    L 150 850 190 850 'pwr'
    Tag 100 850 "VIN_PROT" 'pwr'
    ResH 190 850 150 "R4" "100k"
    Dot 380 850
    L 380 850 470 850 'sig'
    Tag 476 850 "VSENSE → PA4" 'sig'
    ResV 380 850 110 "R5" "56k"
    L 380 960 380 1010 'gnd'
    L 500 850 500 870 'sig'
    CapV 500 870 "C5" "0.1uF"
    L 500 938 500 1010 'gnd'
    L 380 1010 560 1010 'gnd'
    GndSym 450 1010 $false

    # ================= ⑦ 蓝牙 =================
    GroupBox 1100 790 880 290 "⑦ HC-05 蓝牙（经典 SPP，115200）"
    PinBox 1260 850 420 210 "HC-05" "6P 模块" @(
        "VCC ← V5V", "GND", "RXD ← BLE_TX（PB10）",
        "TXD → BLE_RX（PB11）", "KEY（NC）", "STATE（NC）"
    ) @()

    # ================= ④ 主控 =================
    $mcuL = @(
        "V5V（5V 供电）", "GND", "3V3（板上 LDO 输出）",
        "PA9  → PWM_L（TIM1_CH2）", "PA10 → PWM_R（TIM1_CH3）",
        "PB12 → AIN1", "PB13 → AIN2", "PB14 → BIN1", "PB15 → BIN2"
    )
    $mcuR = @(
        "PB10 → BLE_TX", "PB11 ← BLE_RX", "PA4  ← VSENSE",
        "PA13 SWDIO", "PA14 SWCLK", "PB8  → BUZZ", "PB9  → LED_STAT", "PB0  ← KEY"
    )
    PinBox 2060 160 560 570 "④ 主控 STM32F103C8T6" "2×20 排母（插最小系统板）" $mcuL $mcuR
    $g.DrawString("⚠ 禁用 PB3 / PB4 / PA15（JTAG）", $fSmall, $bPwr, 2080, 680)

    # ================= ⑤ 驱动 =================
    $drvL = @(
        "VM ← VIN_PROT", "VCC ← 3V3", "STBY（10k 上拉 3V3）",
        "PWMA ← PWM_L", "AIN1 ← AIN1", "AIN2 ← AIN2",
        "PWMB ← PWM_R", "BIN1 ← BIN1", "BIN2 ← BIN2", "GND"
    )
    $drvR = @("AO1", "AO2", "BO1", "BO2")
    PinBox 2760 160 520 520 "⑤ TB6612FNG" "电机驱动模块" $drvL $drvR

    # ================= ⑥ 端子 =================
    GroupBox 2760 730 520 320 "⑥ 电机端子（两驱）"
    $g.DrawRectangle($penS, 2820, 790, 80, 80)
    $g.DrawString("J2", $fVal, $bInk, 2830, 762)
    $g.DrawString("左", $fPin, $bInk, 2846, 818)
    L 2900 806 2970 806 'pwr'; Tag 2976 806 "AO1" 'pwr'
    L 2900 856 2970 856 'pwr'; Tag 2976 856 "AO2" 'pwr'

    $g.DrawRectangle($penS, 2820, 920, 80, 80)
    $g.DrawString("J3", $fVal, $bInk, 2830, 892)
    $g.DrawString("右", $fPin, $bInk, 2846, 948)
    L 2900 936 2970 936 'pwr'; Tag 2976 936 "BO1" 'pwr'
    L 2900 986 2970 986 'pwr'; Tag 2976 986 "BO2" 'pwr'

    # ================= ⑧ 指示 =================
    GroupBox 100 1120 940 360 "⑧ 指示与按键（net 名见文字）"
    # LED
    L 170 1190 210 1190 'sig'
    ResH 210 1190 120 "R7" "1k"
    L 330 1190 380 1190 'sig'
    $g.DrawEllipse($penS, 380, 1176, 34, 26)
    $g.DrawLine($penS, 383, 1176, 383, 1202)
    $g.DrawLine($penS, 394, 1202, 412, 1176)
    L 412 1190 500 1190 'sig'
    GndSym 500 1190 $false
    $g.DrawString("D1：LED_STAT ← PB9（1kΩ 限流）", $fSmall, $bGnd, 168, 1232)

    # 蜂鸣器
    L 170 1330 230 1330 'sig'
    $g.DrawRectangle($penS, 230, 1306, 90, 48)
    $g.DrawString("BZ1", $fVal, $bInk, 240, 1314)
    L 320 1330 400 1330 'sig'
    $g.DrawRectangle($penS, 400, 1302, 86, 56)
    $g.DrawString("Q2", $fVal, $bInk, 410, 1276)
    $g.DrawString("S8050", $fPin, $bInk, 372, 1316)
    L 486 1330 550 1330 'sig'
    GndSym 550 1330 $false
    $g.DrawString("BZ1：BUZZ ← PB8，Q2 基极 1kΩ + 10kΩ 下拉", $fSmall, $bGnd, 168, 1372)

    # 按键
    L 170 1450 230 1450 'sig'
    $g.DrawRectangle($penS, 230, 1426, 90, 48)
    $g.DrawString("SW1", $fVal, $bInk, 234, 1400)
    $g.DrawString("KEY", $fPin, $bInk, 246, 1440)
    L 320 1450 420 1450 'sig'
    GndSym 420 1450 $false
    $g.DrawString("SW1：KEY ← PB0（10kΩ 上拉，按下接地）", $fSmall, $bGnd, 450, 1440)

    # ================= 要点 =================
    $ty = 1520
    $g.DrawLine($penS, 100, $ty, 3240, $ty)
    $g.DrawString("接线要点", $fGrp, $bInk, 106, ($ty + 10))
    $notes = @(
        "1. VIN_PROT = 保险 + PMOS 之后，同时给 TB6612 的 VM 与 U1 的 VIN；不要再降压",
        "2. V5V 只给主控 5V 与 HC-05 的 VCC；V3V3 由主控板自带 LDO 产生，板子只引出",
        "3. 所有地汇到 J1 负端单点汇合（星形接地），电机电流不得穿过主控地",
        "4. 蓝牙交叉：PB10(TX) 接模块 RXD，PB11(RX) 接模块 TXD",
        "5. 采样 100k/56k：6.4V→2.30V，8.4V→3.01V（ADC 满量程 3.3V）",
        "6. PMOS 的 S 接电池侧、D 接负载侧；模块管脚号以实物丝印为准"
    )
    $yy = $ty + 50
    foreach ($n in $notes) { $g.DrawString($n, $fPin, $bInk, 120, $yy); $yy += 30 }

    $g.DrawRectangle($penS, 100, ($yy + 16), 1400, 110)
    $g.DrawString("图名：蓝牙小车主板原理图　｜　v1.0　｜　A3　｜　2026-11-23", $fPin, $bInk, 118, ($yy + 28))
    $g.DrawString("单人参赛　｜　依据 08_原理图施工单　｜　模块管脚号以实物丝印为准", $fSmall, $bGnd, 118, ($yy + 62))

    $full = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Host ("PNG: {0}  ({1} KB, {2}×{3})" -f $full, [math]::Round((Get-Item $full).Length / 1KB, 1), $W, $H)
}
