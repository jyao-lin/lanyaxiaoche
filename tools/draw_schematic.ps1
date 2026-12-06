# draw_schematic.ps1 v3 —— 对齐的方块拉实线（单标签），跨行用同名网标
# 用法：Invoke-Expression (Get-Content .\tools\draw_schematic.ps1 -Raw -Encoding UTF8); New-SchematicPng -Out "硬件\原理框图_v1.png"

function New-SchematicPng {
    param([string]$Out = "schematic.png")

    Add-Type -AssemblyName System.Drawing | Out-Null

    $W = 2600; $H = 2320
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear([System.Drawing.Color]::White)

    $cInk  = [System.Drawing.Color]::FromArgb(28, 52, 94)
    $cSig  = [System.Drawing.Color]::FromArgb(30, 70, 130)
    $cPwr  = [System.Drawing.Color]::FromArgb(178, 34, 34)
    $cGnd  = [System.Drawing.Color]::FromArgb(95, 95, 95)
    $cFill = [System.Drawing.Color]::FromArgb(238, 243, 250)
    $cFill2= [System.Drawing.Color]::FromArgb(255, 249, 232)
    $cWhite= [System.Drawing.Color]::White

    $fHead  = New-Object System.Drawing.Font("微软雅黑", 30, [System.Drawing.FontStyle]::Bold)
    $fBox   = New-Object System.Drawing.Font("微软雅黑", 16, [System.Drawing.FontStyle]::Bold)
    $fBody  = New-Object System.Drawing.Font("微软雅黑", 13)
    $fSmall = New-Object System.Drawing.Font("微软雅黑", 11.5)
    $fNet   = New-Object System.Drawing.Font("Consolas", 12, [System.Drawing.FontStyle]::Bold)
    $fMono  = New-Object System.Drawing.Font("Consolas", 11.5)

    $penBox = New-Object System.Drawing.Pen($cInk, 2.2)
    $penSig = New-Object System.Drawing.Pen($cSig, 2.0)
    $penPwr = New-Object System.Drawing.Pen($cPwr, 3.6)
    $penGnd = New-Object System.Drawing.Pen($cGnd, 2.0)

    $sfC = New-Object System.Drawing.StringFormat
    $sfC.Alignment = [System.Drawing.StringAlignment]::Center
    $sfC.LineAlignment = [System.Drawing.StringAlignment]::Center

    $bInk = New-Object System.Drawing.SolidBrush($cInk)
    $bSig = New-Object System.Drawing.SolidBrush($cSig)
    $bPwr = New-Object System.Drawing.SolidBrush($cPwr)
    $bGnd = New-Object System.Drawing.SolidBrush($cGnd)
    $bFill = New-Object System.Drawing.SolidBrush($cFill)
    $bFill2 = New-Object System.Drawing.SolidBrush($cFill2)
    $bWhite = New-Object System.Drawing.SolidBrush($cWhite)

    function Box($x, $y, $w, $h, $title, $lines, $fill) {
        $rect = New-Object System.Drawing.Rectangle($x, $y, $w, $h)
        $g.FillRectangle($fill, $rect)
        $g.DrawRectangle($penBox, $rect)
        $g.DrawString($title, $fBox, $bInk, ($x + $w / 2), ($y + 28), $sfC)
        $yy = $y + 64
        foreach ($ln in $lines) { $g.DrawString($ln, $fBody, $bInk, ($x + 18), $yy); $yy += 30 }
    }

    # 单标签：沿着一条水平线，居中放，白底防穿字
    function LabelOn($cx, $y, $text, $style) {
        $sz = $g.MeasureString($text, $fNet)
        $bx = $cx - $sz.Width / 2 - 5
        $by = $y - $sz.Height / 2
        $g.FillRectangle($bWhite, $bx, $by, ($sz.Width + 10), $sz.Height)
        $br = if ($style -eq 'pwr') { $bPwr } else { $bSig }
        $g.DrawString($text, $fNet, $br, ($bx + 5), $by)
    }

    # 端点标签（贴在方块边缘外）
    function TagEnd($x, $y, $text, $style, $side) {
        $sz = $g.MeasureString($text, $fNet)
        $bx = if ($side -eq 'r') { $x + 5 } else { $x - $sz.Width - 5 }
        $g.FillRectangle($bWhite, $bx, ($y - $sz.Height / 2), ($sz.Width + 10), $sz.Height)
        $br = if ($style -eq 'pwr') { $bPwr } else { $bSig }
        $g.DrawString($text, $fNet, $br, ($bx + 5), ($y - $sz.Height / 2))
    }

    function VStub($x, $y1, $y2, $text, $style, $below) {
        $pen = if ($style -eq 'pwr') { $penPwr } else { $penSig }
        $g.DrawLine($pen, $x, $y1, $x, $y2)
        $sz = $g.MeasureString($text, $fNet)
        $ty = if ($below) { $y2 + 2 } else { $y2 - $sz.Height - 2 }
        $bx = $x - $sz.Width / 2 - 5
        $g.FillRectangle($bWhite, $bx, $ty, ($sz.Width + 10), $sz.Height)
        $br = if ($style -eq 'pwr') { $bPwr } else { $bSig }
        $g.DrawString($text, $fNet, $br, ($bx + 5), $ty)
    }

    # ---------- 页眉 ----------
    $g.DrawString("蓝牙小车 · 主板原理框图  v1.0", $fHead, $bInk, 70, 44)
    $g.DrawString("依据 08_原理图施工单（引脚分配）+ 10_板子焊接布局方案（布局与焊接）　｜　2026-11-23", $fSmall, $bGnd, 72, 96)
    $g.DrawLine($penBox, 70, 126, 2530, 126)
    $g.DrawLine($penPwr, 1990, 104, 2040, 104); $g.DrawString("电源（粗线）", $fSmall, $bPwr, 2048, 95)
    $g.DrawLine($penSig, 2170, 104, 2220, 104); $g.DrawString("信号", $fSmall, $bSig, 2228, 95)
    $g.DrawString("同名网标即相连（跨行连接用）", $fSmall, $bGnd, 1560, 95)

    # ---------- 第一行 ----------
    Box 60 186 330 240 "① 电池与保护" @(
        "J1 电池座 2P",
        "   4×1.5V = 6.0V",
        "F1 PPTC 5A / 16V",
        "Q1 PMOS AO3401A",
        "C1 100µF + C2 0.1µF"
    ) $bFill

    Box 560 186 330 240 "② 降压 DCDC" @(
        "U1 MP1584（课程同款）",
        "L1 10µH 屏蔽电感",
        "C3 22µF + C4 0.1µF",
        "R2/R3 100k→5.0V",
        "输入耐压 ≥16V"
    ) $bFill

    # ① → ②  VBAT
    $g.DrawLine($penPwr, 390, 276, 560, 276)
    LabelOn 475 276 'VBAT' 'pwr'
    # ① VIN_PROT 出去
    $g.DrawLine($penPwr, 390, 366, 500, 366); TagEnd 500 366 'VIN_PROT' 'pwr' 'r'
    # ② V5V 出去
    $g.DrawLine($penPwr, 890, 366, 980, 366); TagEnd 980 366 'V5V' 'pwr' 'r'

    Box 1130 186 360 240 "⑤ 蓝牙 HC-05" @(
        "VCC = V5V（自带 LDO）",
        "RXD ← PA9（主控 TX）",
        "TXD → PA10（主控 RX）",
        "天线朝外，5mm 净空",
        "KEY / STATE 标 NC"
    ) $bFill
    $g.DrawLine($penPwr, 1490, 250, 1560, 250); TagEnd 1560 250 'V5V' 'pwr' 'r'
    $g.DrawLine($penSig, 1490, 320, 1560, 320); TagEnd 1560 320 'BLE_TX' 'sig' 'r'
    $g.DrawLine($penSig, 1490, 390, 1560, 390); TagEnd 1560 390 'BLE_RX' 'sig' 'r'

    # ---------- 主控 ----------
    Box 60 560 860 420 "③ 主控 STM32F103C8T6（2×20 排母，插最小系统板）" @(
        "供电：5V 进，板上 LDO 出 3V3（不要另加 LDO）",
        "去耦：每个电源脚 100nF；VDDA 加 100nF + 10µF",
        "PWM：PA9(TIM1_CH2) 左轮 / PA10(TIM1_CH3) 右轮",
        "方向：PB12/PB13 → AIN1/AIN2；PB14/PB15 → BIN1/BIN2",
        "ADC：PA4 ← 电池分压（VSENSE）",
        "SWD：PA13(SWDIO) / PA14(SWCLK)",
        "串口：USART3  PB10(TX) / PB11(RX)"
    ) $bFill
    $g.DrawString("⚠ 绝不要用 PB3 / PB4 / PA15（JTAG），占用后程序不运行", $fSmall, $bPwr, 78, 925)

    VStub 690 560 500 'V5V' 'pwr' $false
    VStub 810 560 500 'BLE_TX' 'sig' $false
    VStub 900 560 500 'BLE_RX' 'sig' $false
    VStub 300 980 1040 'VSENSE' 'sig' $true

    # ---------- 驱动 ----------
    Box 1150 560 400 300 "④ 电机驱动 TB6612" @(
        "VM = VIN_PROT（不再降压）",
        "VCC = 3V3（逻辑电源）",
        "STBY → 10kΩ 上拉到 3V3",
        "AO1/AO2 → 左电机端子",
        "BO1/BO2 → 右电机端子",
        "GND / PGND1 / PGND2 → 地"
    ) $bFill
    VStub 1250 560 500 'VIN_PROT' 'pwr' $false
    VStub 1400 560 500 'V3V3' 'sig' $false

    # ③ → ④ 四条信号（一条线一个标签）
    $sigY = @(620, 660, 700, 740)
    $sigN = @('PWM_L', 'PWM_R', 'AIN1/2', 'BIN1/2')
    for ($i = 0; $i -lt 4; $i++) {
        $yy = $sigY[$i]
        $g.DrawLine($penSig, 920, $yy, 1150, $yy)
        LabelOn 1035 $yy $sigN[$i] 'sig'
    }

    # ④ → 电机
    Box 1700 560 300 120 "⑧ 左电机端子" @("KF301-2P", "MOT_L1 / MOT_L2") $bFill2
    $g.DrawLine($penPwr, 1550, 620, 1700, 620); LabelOn 1625 620 'MOT_L' 'pwr'
    Box 1700 720 300 120 "⑨ 右电机端子" @("KF301-2P", "MOT_R1 / MOT_R2") $bFill2
    $g.DrawLine($penPwr, 1550, 780, 1700, 780); LabelOn 1625 780 'MOT_R' 'pwr'

    # ---------- 采样 / 指示 / SWD ----------
    Box 1150 900 400 200 "⑥ 电压采样" @(
        "R4 100k / R5 56k 分压",
        "C5 0.1µF 滤波",
        "6.4V → 2.30V　8.4V → 3.01V",
        "中点 → PA4（VSENSE）"
    ) $bFill
    $g.DrawLine($penPwr, 1150, 960, 1085, 960); TagEnd 1085 960 'VIN_PROT' 'pwr' 'l'

    Box 1700 900 360 170 "⑦ 指示与按键" @(
        "LED 状态灯 → PB9（1kΩ）",
        "蜂鸣器 → PB8（S8050）",
        "急停键 → PB0（10kΩ 上拉）"
    ) $bFill2

    Box 1700 1120 360 110 "⑩ SWD 调试口" @("3V3 / SWDIO / SWCLK / GND") $bFill2

    # ---------- GND ----------
    $g.DrawLine($penGnd, 90, 1290, 2000, 1290)
    foreach ($x in 225, 725, 1350, 1880) { $g.DrawLine($penGnd, $x, 1230, $x, 1290) }
    $g.DrawString("GND：电机地（PGND）与信号地（GND）只在 J1 处单点汇合", $fBody, $bGnd, 780, 1300)

    # ---------- 网表 ----------
    $g.DrawLine($penBox, 70, 1360, 2530, 1360)
    $g.DrawString("网表：画原理图按这个连，参数按这个填", $fBox, $bInk, 72, 1372)

    $rows = @(
        @('VBAT',      'J1-1 / F1-1',                       '保险前，6.0–6.4V',      '≤5A'),
        @('VIN_PROT',  'F1-2 / Q1-S / U1-VIN / TB6612-VM',  '防反接后，给驱动与 DCDC', '≥1.0 mm'),
        @('V5V',       'U1-VOUT / 主控5V / HC-05 VCC',       '逻辑电源 5.0±0.2V',     '0.6 mm'),
        @('V3V3',      '主控3V3 / TB6612-VCC / STBY上拉',   '由主控板 LDO 产生',     '0.4 mm'),
        @('PWM_L',     'PA9 → TB6612-PWMA',                 'TIM1_CH2，20kHz',       '0.3 mm'),
        @('PWM_R',     'PA10 → TB6612-PWMB',                'TIM1_CH3，20kHz',       '0.3 mm'),
        @('AIN1/AIN2', 'PB12/PB13 → TB6612-AIN1/AIN2',      '方向控制',              '0.3 mm'),
        @('BIN1/BIN2', 'PB14/PB15 → TB6612-BIN1/BIN2',      '方向控制',              '0.3 mm'),
        @('BLE_TX/RX', 'PB10/PB11 ↔ HC-05 RXD/TXD（交叉）', 'USART3，115200',        '0.3 mm'),
        @('VSENSE',    'R4/R5 中点 → PA4',                  '分压 100k/56k',         '0.3 mm'),
        @('MOT_L1/L2', 'TB6612-AO1/AO2 → J2',               '左电机',                '0.6 mm'),
        @('MOT_R1/R2', 'TB6612-BO1/BO2 → J3',               '右电机',                '0.6 mm')
    )

    $cx = @(110, 300, 1000, 1960)
    $hy = 1428
    $g.DrawString("网络", $fSmall, $bGnd, $cx[0], ($hy - 24))
    $g.DrawString("连接点", $fSmall, $bGnd, $cx[1], ($hy - 24))
    $g.DrawString("说明", $fSmall, $bGnd, $cx[2], ($hy - 24))
    $g.DrawString("走线", $fSmall, $bGnd, $cx[3], ($hy - 24))

    $y = $hy
    foreach ($r in $rows) {
        $br = $bInk
        if ($r[0] -match 'VBAT|VIN_PROT|MOT_') { $br = $bPwr }
        $g.DrawString($r[0], $fMono, $br, $cx[0], $y)
        $g.DrawString($r[1], $fSmall, $bInk, $cx[1], ($y + 2))
        $g.DrawString($r[2], $fSmall, $bInk, $cx[2], ($y + 2))
        $g.DrawString($r[3], $fSmall, $bGnd, $cx[3], ($y + 2))
        $y += 32
    }

    # ---------- 规则 ----------
    $ry = $y + 26
    $g.DrawString("画板必须守住的 6 条", $fBox, $bInk, 72, $ry)
    $rules = @(
        "1. VM 与电池路径 ≥1.0 mm（40 mil），双面并行或开窗加锡；细线发热压降，车会越跑越慢",
        "2. 电机地（PGND）与信号地（GND）只在 J1 处汇合，电机电流不得穿过主控地",
        "3. 每个 IC 电源脚旁 0.1 µF；DCDC 输入 100 µF + 0.1 µF，输出 22 µF",
        "4. HC-05 天线下方与正前方 5 mm 不铺铜、不走线；模块放板边",
        "5. 蓝牙交叉：主控 PA9(TX) → 模块 RXD；PA10(RX) ← 模块 TXD",
        "6. 排母丝印标 PIN1 与 USB→；40 脚焊反 180° 整板报废"
    )
    $yy = $ry + 44
    foreach ($r in $rules) { $g.DrawString($r, $fBody, $bInk, 90, $yy); $yy += 32 }

    # ---------- 图签 ----------
    $ty = $yy + 30
    $g.DrawRectangle($penBox, 70, $ty, 1200, 140)
    $g.DrawString("图名：蓝牙小车主板原理框图　　版本 v1.0　　单页", $fBody, $bInk, 90, ($ty + 14))
    $g.DrawString("2026-11-23　｜　绘制：本人（单人参赛）　｜　程序化绘制，非 AI 生图", $fSmall, $bGnd, 90, ($ty + 50))
    $g.DrawString("注：本图为网标级框图，逐脚网表以 08_原理图施工单.md 为准", $fSmall, $bGnd, 90, ($ty + 84))

    $full = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    Write-Host ("PNG: {0}  ({1} KB, {2}×{3})" -f $full, [math]::Round((Get-Item $full).Length / 1KB, 1), $W, $H)
}
