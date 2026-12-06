# draw_schematic2.ps1 —— 元件符号级原理图（电阻/电容/电感画真符号，模块画管脚框）
# 用法：Invoke-Expression (Get-Content .\tools\draw_schematic2.ps1 -Raw -Encoding UTF8); New-SchPng -Out "硬件\原理图_v1.png"

function New-SchPng {
    param([string]$Out = "schematic.png")

    Add-Type -AssemblyName System.Drawing | Out-Null

    $W = 3400; $H = 2400
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear([System.Drawing.Color]::White)

    $cInk  = [System.Drawing.Color]::FromArgb(20, 40, 70)
    $cWire = [System.Drawing.Color]::FromArgb(20, 60, 120)
    $cPwr  = [System.Drawing.Color]::FromArgb(170, 30, 30)
    $cGnd  = [System.Drawing.Color]::FromArgb(70, 70, 70)
    $cBox  = [System.Drawing.Color]::FromArgb(120, 140, 170)
    $cFill = [System.Drawing.Color]::FromArgb(250, 250, 252)
    $cWhite= [System.Drawing.Color]::White

    $fTitle = New-Object System.Drawing.Font("微软雅黑", 26, [System.Drawing.FontStyle]::Bold)
    $fGrp   = New-Object System.Drawing.Font("微软雅黑", 15, [System.Drawing.FontStyle]::Bold)
    $fPin   = New-Object System.Drawing.Font("微软雅黑", 13)
    $fNet   = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
    $fVal   = New-Object System.Drawing.Font("Consolas", 12)
    $fSmall = New-Object System.Drawing.Font("微软雅黑", 11)

    $penW  = New-Object System.Drawing.Pen($cWire, 2.2)
    $penP  = New-Object System.Drawing.Pen($cPwr, 2.6)
    $penG  = New-Object System.Drawing.Pen($cGnd, 2.0)
    $penB  = New-Object System.Drawing.Pen($cBox, 1.6)
    $penB.DashStyle = [System.Drawing.Drawing2D.DashStyle]::Dash
    $penS  = New-Object System.Drawing.Pen($cInk, 2.2)

    $bInk = New-Object System.Drawing.SolidBrush($cInk)
    $bWire= New-Object System.Drawing.SolidBrush($cWire)
    $bPwr = New-Object System.Drawing.SolidBrush($cPwr)
    $bGnd = New-Object System.Drawing.SolidBrush($cGnd)
    $bFill= New-Object System.Drawing.SolidBrush($cFill)
    $bWhite = New-Object System.Drawing.SolidBrush($cWhite)

    $sfC = New-Object System.Drawing.StringFormat
    $sfC.Alignment = [System.Drawing.StringAlignment]::Center
    $sfC.LineAlignment = [System.Drawing.StringAlignment]::Center
    $sfR = New-Object System.Drawing.StringFormat
    $sfR.Alignment = [System.Drawing.StringAlignment]::Far

    # ---------- 基本图元 ----------
    function L($x1, $y1, $x2, $y2, $style) {
        switch ($style) {
            'pwr' { $g.DrawLine($penP, $x1, $y1, $x2, $y2) }
            'gnd' { $g.DrawLine($penG, $x1, $y1, $x2, $y2) }
            default { $g.DrawLine($penW, $x1, $y1, $x2, $y2) }
        }
    }
    function Dot($x, $y) { $g.FillEllipse($bWire, ($x - 5), ($y - 5), 10, 10) }

    function NetLabel($x, $y, $text, $style, $side) {
        $sz = $g.MeasureString($text, $fNet)
        $bx = if ($side -eq 'r') { $x - $sz.Width - 8 } else { $x + 8 }
        $g.FillRectangle($bWhite, ($bx - 2), ($y - $sz.Height / 2 - 2), ($sz.Width + 6), ($sz.Height + 4))
        $br = if ($style -eq 'pwr') { $bPwr } else { $bWire }
        $g.DrawString($text, $fNet, $br, $bx, ($y - $sz.Height / 2))
    }

    function ResH($x, $y, $len, $name, $val) {
        $seg = $len / 6
        $pts = @()
        $pts += New-Object System.Drawing.PointF($x, $y)
        $pts += New-Object System.Drawing.PointF(($x + $seg * 0.5), $y)
        for ($i = 1; $i -le 5; $i++) {
            $px = $x + $seg * 0.5 + $seg * $i
            $py = if ($i % 2 -eq 1) { $y - 12 } else { $y + 12 }
            $pts += New-Object System.Drawing.PointF($px, $py)
        }
        $pts += New-Object System.Drawing.PointF(($x + $len), $y)
        $g.DrawLines($penS, $pts)
        $g.DrawString($name, $fVal, $bInk, ($x + $len / 2 - 10), ($y - 40))
        $g.DrawString($val, $fVal, $bInk, ($x + $len / 2 - 12), ($y + 20))
    }

    function ResV($x, $y, $len, $name, $val) {
        $seg = $len / 6
        $pts = @()
        $pts += New-Object System.Drawing.PointF($x, $y)
        $pts += New-Object System.Drawing.PointF($x, ($y + $seg * 0.5))
        for ($i = 1; $i -le 5; $i++) {
            $py = $y + $seg * 0.5 + $seg * $i
            $px = if ($i % 2 -eq 1) { $x - 12 } else { $x + 12 }
            $pts += New-Object System.Drawing.PointF($px, $py)
        }
        $pts += New-Object System.Drawing.PointF($x, ($y + $len))
        $g.DrawLines($penS, $pts)
        $g.DrawString($name, $fVal, $bInk, ($x + 20), ($y - 4))
        $g.DrawString($val, $fVal, $bInk, ($x + 20), ($y + $len - 18))
    }

    function CapV($x, $y, $name, $val) {
        # 上引线 -> 极板 -> 下极板 -> 下引线
        L $x $y $x ($y + 30)
        $g.DrawLine($penS, ($x - 22), ($y + 30), ($x + 22), ($y + 30))
        $g.DrawLine($penS, ($x - 22), ($y + 42), ($x + 22), ($y + 42))
        L $x ($y + 42) $x ($y + 72)
        $g.DrawString($name, $fVal, $bInk, ($x + 30), ($y + 18))
        $g.DrawString($val, $fVal, $bInk, ($x + 30), ($y + 40))
    }

    function CapPolV($x, $y, $name, $val) {
        L $x $y $x ($y + 30)
        $g.DrawLine($penS, ($x - 22), ($y + 30), ($x + 22), ($y + 30))
        $g.DrawArc($penS, ($x - 22), ($y + 36), 44, 26, 0, 180)
        L $x ($y + 62) $x ($y + 76)
        $g.DrawString("+", $fVal, $bInk, ($x - 34), ($y + 10))
        $g.DrawString($name, $fVal, $bInk, ($x + 30), ($y + 16))
        $g.DrawString($val, $fVal, $bInk, ($x + 30), ($y + 40))
    }

    function IndH($x, $y, $len, $name, $val) {
        L $x $y ($x + 16) $y
        $arcW = ($len - 32) / 3
        for ($i = 0; $i -lt 3; $i++) {
            $ax = $x + 16 + $arcW * $i
            $g.DrawArc($penS, $ax, ($y - $arcW / 2), $arcW, $arcW, 180, 180)
        }
        L ($x + $len - 16) $y ($x + $len) $y
        $g.DrawString($name, $fVal, $bInk, ($x + $len / 2 - 12), ($y - 42))
        $g.DrawString($val, $fVal, $bInk, ($x + $len / 2 - 16), ($y + 16))
    }

    function GndSym($x, $y, $label) {
        L $x $y $x ($y + 14) 'gnd'
        $g.DrawLine($penG, ($x - 18), ($y + 14), ($x + 18), ($y + 14))
        $g.DrawLine($penG, ($x - 12), ($y + 22), ($x + 12), ($y + 22))
        $g.DrawLine($penG, ($x - 6), ($y + 30), ($x + 6), ($y + 30))
        if ($label) { $g.DrawString("GND", $fSmall, $bGnd, ($x + 22), ($y + 8)) }
    }

    # 带管脚的模块框
    function PinBox($x, $y, $w, $h, $title, $sub, $left, $right) {
        $r = New-Object System.Drawing.Rectangle($x, $y, $w, $h)
        $g.FillRectangle($bFill, $r)
        $g.DrawRectangle($penS, $r)
        $g.DrawString($title, $fGrp, $bInk, ($x + $w / 2), ($y + 22), $sfC)
        if ($sub) { $g.DrawString($sub, $fSmall, $bGnd, ($x + $w / 2), ($y + 48), $sfC) }
        $i = 0
        foreach ($p in $left) {
            $py = $y + 86 + $i * 32
            L ($x - 26) $py $x $py 'sig'
            $g.DrawString($p, $fPin, $bInk, ($x + 10), ($py - 11))
            $i++
        }
        $i = 0
        foreach ($p in $right) {
            $py = $y + 86 + $i * 32
            L ($x + $w) $py ($x + $w + 26) $py 'sig'
            $g.DrawString($p, $fPin, $bInk, ($x + $w - 10), ($py - 11), $sfR)
            $i++
        }
    }

    function GroupBox($x, $y, $w, $h, $title) {
        $r = New-Object System.Drawing.Rectangle($x, $y, $w, $h)
        $g.DrawRectangle($penB, $r)
        $g.DrawString($title, $fGrp, $bGnd, ($x + 14), ($y + 8))
    }

    # ================= 页框与标题 =================
    $g.DrawRectangle($penS, 60, 60, 3280, 2280)
    $g.DrawRectangle($penS, 80, 80, 3240, 2240)
    $g.DrawString("蓝牙小车主板 · 原理图", $fTitle, $bInk, 110, 92)
    $g.DrawString("v1.0　｜　2026-11-23　｜　单人参赛　｜　符号：电阻/电容/电感为电气符号，模块为管脚框", $fSmall, $bGnd, 112, 134)

    # ================= ① 电源输入与保护 =================
    GroupBox 100 170 840 540 "① 电源输入与防反接"
    # J1 端子
    $g.DrawRectangle($penS, 150, 260, 60, 130)
    $g.DrawString("J1", $fVal, $bInk, 158, 232)
    $g.DrawString("电池 2P", $fSmall, $bGnd, 146, 396)
    L 210 290 300 290 'pwr'
    $g.DrawString("+", $fVal, $bInk, 216, 264)
    L 210 360 300 360 'pwr'
    $g.DrawString("−", $fVal, $bInk, 216, 336)

    # F1 保险（矩形符号）
    $g.DrawRectangle($penS, 300, 276, 90, 28)
    L 300 290 300 290
    $g.DrawString("F1", $fVal, $bInk, 306, 244)
    $g.DrawString("PPTC 5A/16V", $fVal, $bInk, 288, 312)
    L 390 290 460 290 'pwr'

    # Q1 PMOS（管脚框式，标注 S/D/G）
    $g.DrawRectangle($penS, 460, 240, 120, 110)
    $g.DrawString("Q1", $fVal, $bInk, 468, 214)
    $g.DrawString("PMOS", $fPin, $bInk, 476, 258)
    $g.DrawString("AO3401A", $fVal, $bInk, 466, 288)
    $g.DrawString("S  G  D", $fPin, $bInk, 470, 318)
    L 580 290 700 290 'pwr'
    NetLabel 706 290 "VIN_PROT" 'pwr' 'l'

    # 栅极电阻到地
    L 520 350 520 372 'sig'
    ResV 520 372 90 "R1" "100k"
    L 520 462 520 486 'sig'
    GndSym 520 486 $true

    # 输入电容
    L 640 290 640 300 'pwr'; Dot 640 290
    CapPolV 640 300 "C1" "100uF/16V"
    L 640 376 640 430 'gnd'
    L 740 290 740 300 'pwr'; Dot 740 290
    CapV 740 300 "C2" "0.1uF"
    L 740 372 740 430 'gnd'
    L 210 360 210 430 'gnd'
    L 210 430 740 430 'gnd'
    GndSym 640 430 $false

    # ================= ② 降压 DCDC =================
    GroupBox 1000 170 900 540 "② 降压 DCDC（U1 与课程第二节同款）"
    PinBox 1090 250 250 210 "U1" "MP1584 / 课程芯片" @("VIN", "EN", "GND") @("SW", "FB", "BST")
    L 1064 336 1020 336 'pwr'
    NetLabel 1014 336 "VIN_PROT" 'pwr' 'r'

    # EN 接 VIN
    L 1064 368 1040 368 'sig'
    L 1040 368 1040 336 'sig'
    Dot 1040 336

    # SW -> L1 -> V5V
    L 1366 336 1420 336 'sig'
    IndH 1420 336 130 "L1" "10uH"
    L 1550 336 1640 336 'sig'
    Dot 1600 336
    NetLabel 1646 336 "V5V" 'pwr' 'l'

    # BST 电容到 SW
    L 1290 250 1290 210 'sig'
    L 1290 210 1380 210 'sig'
    CapV 1380 178 "C6" "0.1uF"
    L 1380 210 1380 210 'sig'

    # 输出电容
    L 1600 336 1600 356 'sig'
    CapV 1600 356 "C3" "22uF"
    L 1600 428 1600 470 'gnd'
    L 1680 336 1680 356 'sig'; Dot 1680 336
    CapV 1680 356 "C4" "0.1uF"
    L 1680 428 1680 470 'gnd'

    # 反馈分压 R2/R3
    L 1760 336 1760 356 'sig'; Dot 1760 336
    ResV 1760 356 90 "R2" "100k"
    Dot 1760 446
    L 1700 446 1760 446 'sig'
    L 1700 446 1700 400 'sig'
    L 1700 400 1366 400 'sig'
    ResV 1760 446 90 "R3" "19.1k"
    L 1760 536 1760 560 'gnd'
    GndSym 1760 560 $false

    # U1 GND
    L 1215 460 1215 500 'gnd'
    L 1150 470 1800 470 'gnd'
    GndSym 1290 500 $false

    # ================= ③ 电压采样 =================
    GroupBox 100 750 840 330 "③ 电池电压采样（给 PA4）"
    L 160 830 200 830 'pwr'
    NetLabel 154 830 "VIN_PROT" 'pwr' 'r'
    ResH 200 830 150 "R4" "100k"
    Dot 380 830
    L 380 830 470 830 'sig'
    NetLabel 476 830 "VSENSE → PA4" 'sig' 'l'
    ResV 380 830 120 "R5" "56k"
    L 380 950 380 990 'gnd'
    L 500 830 500 850 'sig'
    CapV 500 850 "C5" "0.1uF"
    L 500 922 500 990 'gnd'
    L 380 990 560 990 'gnd'
    GndSym 470 990 $false

    # ================= ④ 主控 =================
    $mcuL = @("V5V", "GND", "3V3", "PA9  PWM_L", "PA10 PWM_R", "PB12 AIN1", "PB13 AIN2", "PB14 BIN1", "PB15 BIN2")
    $mcuR = @("PB10 BLE_TX", "PB11 BLE_RX", "PA4  VSENSE", "PA13 SWDIO", "PA14 SWCLK", "PB8  BUZZ", "PB9  LED", "PB0  KEY")
    PinBox 1960 170 620 560 "④ 主控 STM32F103C8T6" "2×20 排母（插最小系统板）" $mcuL $mcuR
    $g.DrawString("⚠ 禁用 PB3 / PB4 / PA15（JTAG）", $fSmall, $bPwr, 1980, 690)

    # 左侧网标
    $names = @("V5V", "GND", "3V3", "PWM_L", "PWM_R", "AIN1", "AIN2", "BIN1", "BIN2")
    $styles = @('pwr', 'gnd', 'sig', 'sig', 'sig', 'sig', 'sig', 'sig', 'sig')
    for ($i = 0; $i -lt 9; $i++) { NetLabel 1934 (256 + $i * 32) $names[$i] $styles[$i] 'r' }
    $namesR = @("BLE_TX", "BLE_RX", "VSENSE", "SWDIO", "SWCLK", "BUZZ", "LED", "KEY")
    for ($i = 0; $i -lt 8; $i++) { NetLabel 2606 (256 + $i * 32) $namesR[$i] 'sig' 'l' }

    # ================= ⑤ 驱动 =================
    $drvL = @("VM", "VCC 3V3", "STBY", "PWMA", "AIN1", "AIN2", "PWMB", "BIN1", "BIN2", "GND")
    $drvR = @("AO1", "AO2", "BO1", "BO2")
    PinBox 2700 170 540 500 "⑤ TB6612FNG" "电机驱动模块" $drvL $drvR
    $nl = @("VIN_PROT", "V3V3", "STBY", "PWM_L", "AIN1", "AIN2", "PWM_R", "BIN1", "BIN2", "GND")
    for ($i = 0; $i -lt 10; $i++) { NetLabel 2674 (256 + $i * 32) $nl[$i] 'sig' 'r' }

    # STBY 上拉
    $g.DrawString("STBY 经 10kΩ 上拉到 3V3", $fSmall, $bGnd, 2720, 640)

    # ================= ⑥ 电机端子 =================
    GroupBox 2700 730 540 300 "⑥ 电机端子（两驱）"
    $g.DrawRectangle($penS, 2760, 790, 70, 80)
    $g.DrawString("J2", $fVal, $bInk, 2770, 764)
    $g.DrawString("左", $fPin, $bInk, 2772, 820)
    L 2830 806 2900 806 'pwr'; NetLabel 2906 806 "AO1" 'pwr' 'l'
    L 2830 856 2900 856 'pwr'; NetLabel 2906 856 "AO2" 'pwr' 'l'

    $g.DrawRectangle($penS, 2760, 920, 70, 80)
    $g.DrawString("J3", $fVal, $bInk, 2770, 894)
    $g.DrawString("右", $fPin, $bInk, 2772, 950)
    L 2830 936 2900 936 'pwr'; NetLabel 2906 936 "BO1" 'pwr' 'l'
    L 2830 986 2900 986 'pwr'; NetLabel 2906 986 "BO2" 'pwr' 'l'

    # ================= ⑦ 蓝牙 =================
    $ble = @("VCC", "GND", "RXD", "TXD", "KEY", "STATE")
    PinBox 2700 1080 540 300 "⑦ HC-05 蓝牙" "经典蓝牙 SPP" $ble @()
    $bn = @("V5V", "GND", "BLE_TX", "BLE_RX", "NC", "NC")
    for ($i = 0; $i -lt 6; $i++) { NetLabel 2674 (1166 + $i * 32) $bn[$i] 'sig' 'r' }

    # ================= ⑧ 指示 =================
    GroupBox 100 1140 840 380 "⑧ 指示与按键"
    # LED
    L 200 1230 240 1230 'sig'
    ResH 240 1230 120 "R7" "1k"
    L 360 1230 400 1230 'sig'
    $g.DrawEllipse($penS, 400, 1216, 34, 28)
    $g.DrawLine($penS, 404, 1216, 404, 1244)
    L 434 1230 520 1230 'sig'
    GndSym 520 1230 $false
    $g.DrawString("D1 状态灯 → LED(PB9)", $fSmall, $bGnd, 200, 1268)

    # 蜂鸣器（用方框 + BZ 表示）
    L 200 1330 250 1330 'sig'
    $g.DrawRectangle($penS, 250, 1310, 80, 40)
    $g.DrawString("BZ1", $fVal, $bInk, 262, 1318)
    L 330 1330 400 1330 'sig'
    # 三极管 Q2
    $g.DrawRectangle($penS, 400, 1300, 80, 60)
    $g.DrawString("Q2", $fVal, $bInk, 408, 1278)
    $g.DrawString("S8050", $fPin, $bInk, 398, 1316)
    L 480 1330 540 1330 'sig'
    GndSym 540 1330 $false
    $g.DrawString("蜂鸣器 → BUZZ(PB8)，基极 1k + 10k 下拉", $fSmall, $bGnd, 200, 1372)

    # 急停键
    L 200 1430 240 1430 'sig'
    $g.DrawRectangle($penS, 240, 1408, 70, 44)
    $g.DrawString("SW1", $fVal, $bInk, 246, 1386)
    $g.DrawString("KEY", $fPin, $bInk, 250, 1416)
    L 310 1430 420 1430 'sig'
    GndSym 420 1430 $false
    $g.DrawString("急停键 → PB0，10kΩ 上拉到 3V3", $fSmall, $bGnd, 200, 1470)

    # ================= 网表与规则 =================
    $ty = 1580
    $g.DrawLine($penS, 100, $ty, 3240, $ty)
    $g.DrawString("接线要点（画 EDA 时照这个连）", $fGrp, $bInk, 106, ($ty + 10))
    $notes = @(
        "1. VIN_PROT = 保险 + PMOS 之后，直接给 TB6612 的 VM 和 U1 的 VIN；不要再降压",
        "2. V5V 只给主控 5V 与 HC-05 VCC；V3V3 由主控板自带 LDO 产生，板子只引出不产生",
        "3. 三个模块的 GND 与 DCDC 的 GND 全部汇到 J1 的负端，单点汇合（星形接地）",
        "4. 蓝牙必须交叉：主控 PB10(TX) → 模块 RXD；PB11(RX) ← 模块 TXD",
        "5. 采样分压 100k/56k：6.4V→2.30V，8.4V→3.01V，落在 ADC 3.3V 量程内",
        "6. PMOS 的 S 接电池侧、D 接负载侧；接反则反接保护失效（引脚号以数据手册为准）"
    )
    $yy = $ty + 48
    foreach ($n in $notes) { $g.DrawString($n, $fPin, $bInk, 120, $yy); $yy += 30 }

    # 图签
    $g.DrawRectangle($penS, 100, ($yy + 20), 1200, 120)
    $g.DrawString("图名：蓝牙小车主板原理图　｜　版本 v1.0　｜　A3　｜　2026-11-23", $fPin, $bInk, 118, ($yy + 34))
    $g.DrawString("单人完成　｜　依据：08_原理图施工单 网表　｜　模块管脚号以实物丝印为准", $fSmall, $bGnd, 118, ($yy + 68))

    $full = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Host ("PNG: {0}  ({1} KB, {2}×{3})" -f $full, [math]::Round((Get-Item $full).Length / 1KB, 1), $W, $H)
}
