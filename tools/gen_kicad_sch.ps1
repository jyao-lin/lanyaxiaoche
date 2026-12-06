# gen_kicad_sch.ps1 —— 生成 KiCad 7 原理图（自包含 lib_symbols，可被嘉立创专业版导入）
# 用法：Invoke-Expression (Get-Content .\tools\gen_kicad_sch.ps1 -Raw -Encoding UTF8); New-KicadSch -Out "硬件\蓝牙小车主板.kicad_sch"

function New-KicadSch {
    param([string]$Out = "bluecar.kicad_sch")

    $script:sb = New-Object System.Text.StringBuilder
    function Add([string]$s) { [void]$script:sb.AppendLine($s) }
    function G { [guid]::NewGuid().ToString() }
    function N([double]$v) { $v.ToString([System.Globalization.CultureInfo]::InvariantCulture) }

    # ---------------- 头 ----------------
    Add '(kicad_sch (version 20230121) (generator eeschema)'
    Add "  (uuid $(G))"
    Add '  (paper "A3")'
    Add '  (title_block'
    Add '    (title "蓝牙小车主板原理图")'
    Add '    (date "2026-11-23")'
    Add '    (rev "1.0")'
    Add '    (company "单人参赛")'
    Add '    (comment 1 "STM32F103C8T6 + TB6612 两驱 + HC-05，模块直焊")'
    Add '  )'

    # ---------------- 符号库 ----------------
    # 通用无源器件
    $passive = @{
        'Device:R' = @{ h = 2.54; ref = 'R'; val = 'R' }
        'Device:C' = @{ h = 2.54; ref = 'C'; val = 'C' }
        'Device:L' = @{ h = 2.54; ref = 'L'; val = 'L' }
    }

    Add '  (lib_symbols'

    # R
    Add '    (symbol "Device:R" (pin_numbers hide) (pin_names (offset 0)) (in_bom yes) (on_board yes)'
    Add '      (property "Reference" "R" (at 2.032 0 90) (effects (font (size 1.27 1.27))))'
    Add '      (property "Value" "R" (at 0 0 90) (effects (font (size 1.27 1.27))))'
    Add '      (property "Footprint" "" (at -1.778 0 90) (effects (font (size 1.27 1.27)) hide))'
    Add '      (property "Datasheet" "~" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (symbol "R_0_1" (rectangle (start -1.016 -2.54) (end 1.016 2.54) (stroke (width 0.254) (type default)) (fill (type none))))'
    Add '      (symbol "R_1_1"'
    Add '        (pin passive line (at 0 3.81 270) (length 1.27) (name "~" (effects (font (size 1.27 1.27)))) (number "1" (effects (font (size 1.27 1.27)))))'
    Add '        (pin passive line (at 0 -3.81 90) (length 1.27) (name "~" (effects (font (size 1.27 1.27)))) (number "2" (effects (font (size 1.27 1.27)))))'
    Add '      )'
    Add '    )'

    # C
    Add '    (symbol "Device:C" (pin_numbers hide) (pin_names (offset 0.254)) (in_bom yes) (on_board yes)'
    Add '      (property "Reference" "C" (at 0.635 2.54 0) (effects (font (size 1.27 1.27)) (justify left)))'
    Add '      (property "Value" "C" (at 0.635 -2.54 0) (effects (font (size 1.27 1.27)) (justify left)))'
    Add '      (property "Footprint" "" (at 0.9652 -3.81 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (property "Datasheet" "~" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (symbol "C_0_1"'
    Add '        (polyline (pts (xy -2.032 -0.762) (xy 2.032 -0.762)) (stroke (width 0.508) (type default)) (fill (type none)))'
    Add '        (polyline (pts (xy -2.032 0.762) (xy 2.032 0.762)) (stroke (width 0.508) (type default)) (fill (type none)))'
    Add '      )'
    Add '      (symbol "C_1_1"'
    Add '        (pin passive line (at 0 3.81 270) (length 2.794) (name "~" (effects (font (size 1.27 1.27)))) (number "1" (effects (font (size 1.27 1.27)))))'
    Add '        (pin passive line (at 0 -3.81 90) (length 2.794) (name "~" (effects (font (size 1.27 1.27)))) (number "2" (effects (font (size 1.27 1.27)))))'
    Add '      )'
    Add '    )'

    # L
    Add '    (symbol "Device:L" (pin_numbers hide) (pin_names (offset 1.016)) (in_bom yes) (on_board yes)'
    Add '      (property "Reference" "L" (at -1.27 0 90) (effects (font (size 1.27 1.27))))'
    Add '      (property "Value" "L" (at 1.905 0 90) (effects (font (size 1.27 1.27))))'
    Add '      (property "Footprint" "" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (property "Datasheet" "~" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (symbol "L_0_1"'
    Add '        (arc (start 0 -2.54) (mid 0.6323 -1.905) (end 0 -1.27) (stroke (width 0) (type default)) (fill (type none)))'
    Add '        (arc (start 0 -1.27) (mid 0.6323 -0.635) (end 0 0) (stroke (width 0) (type default)) (fill (type none)))'
    Add '        (arc (start 0 0) (mid 0.6323 0.635) (end 0 1.27) (stroke (width 0) (type default)) (fill (type none)))'
    Add '        (arc (start 0 1.27) (mid 0.6323 1.905) (end 0 2.54) (stroke (width 0) (type default)) (fill (type none)))'
    Add '      )'
    Add '      (symbol "L_1_1"'
    Add '        (pin passive line (at 0 3.81 270) (length 1.27) (name "1" (effects (font (size 1.27 1.27)))) (number "1" (effects (font (size 1.27 1.27)))))'
    Add '        (pin passive line (at 0 -3.81 90) (length 1.27) (name "2" (effects (font (size 1.27 1.27)))) (number "2" (effects (font (size 1.27 1.27)))))'
    Add '      )'
    Add '    )'

    # GND
    Add '    (symbol "power:GND" (power) (pin_names (offset 0)) (in_bom yes) (on_board yes)'
    Add '      (property "Reference" "#PWR" (at 0 -6.35 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (property "Value" "GND" (at 0 -3.81 0) (effects (font (size 1.27 1.27))))'
    Add '      (property "Footprint" "" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (property "Datasheet" "" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
    Add '      (symbol "GND_0_1"'
    Add '        (polyline (pts (xy 0 0) (xy 0 -1.27) (xy 1.27 -1.27) (xy 0 -2.54) (xy -1.27 -1.27) (xy 0 -1.27)) (stroke (width 0) (type default)) (fill (type none)))'
    Add '      )'
    Add '      (symbol "GND_1_1"'
    Add '        (pin power_in line (at 0 0 270) (length 0) hide (name "GND" (effects (font (size 1.27 1.27)))) (number "1" (effects (font (size 1.27 1.27)))))'
    Add '      )'
    Add '    )'

    # ---------------- 自定义方块符号 ----------------
    # $defs: 名称 -> @{ W=; Pins=@( @(num,name,side) ... ) }
    $defs = [ordered]@{}
    $defs['bluecar:MP1584'] = @{
        W = 22.86
        Pins = @(
            @('1', 'VIN', 'L'), @('2', 'EN', 'L'), @('5', 'GND', 'L'),
            @('3', 'SW', 'R'), @('4', 'FB', 'R'), @('6', 'BST', 'R')
        )
    }
    $defs['bluecar:TB6612'] = @{
        W = 33.02
        Pins = @(
            @('1', 'VM', 'L'), @('2', 'VCC', 'L'), @('3', 'STBY', 'L'), @('4', 'PWMA', 'L'),
            @('5', 'AIN1', 'L'), @('6', 'AIN2', 'L'), @('7', 'PWMB', 'L'), @('8', 'BIN1', 'L'),
            @('9', 'BIN2', 'L'), @('10', 'GND', 'L'),
            @('11', 'AO1', 'R'), @('12', 'AO2', 'R'), @('13', 'BO1', 'R'), @('14', 'BO2', 'R')
        )
    }
    $defs['bluecar:MCU'] = @{
        W = 38.1
        Pins = @(
            @('1', 'V5V', 'L'), @('2', 'GND', 'L'), @('3', 'V3V3', 'L'),
            @('4', 'PA9', 'L'), @('5', 'PA10', 'L'), @('6', 'PB12', 'L'), @('7', 'PB13', 'L'),
            @('8', 'PB14', 'L'), @('9', 'PB15', 'L'),
            @('10', 'PB10', 'R'), @('11', 'PB11', 'R'), @('12', 'PA4', 'R'), @('13', 'PA13', 'R'),
            @('14', 'PA14', 'R'), @('15', 'PB8', 'R'), @('16', 'PB9', 'R'), @('17', 'PB0', 'R')
        )
    }
    $defs['bluecar:HC05'] = @{
        W = 20.32
        Pins = @(
            @('1', 'VCC', 'L'), @('2', 'GND', 'L'), @('3', 'RXD', 'L'),
            @('4', 'TXD', 'L'), @('5', 'KEY', 'L'), @('6', 'STATE', 'L')
        )
    }
    $defs['bluecar:Q_PMOS'] = @{
        W = 15.24
        Pins = @(@('1', 'S', 'L'), @('2', 'G', 'L'), @('3', 'D', 'R'))
    }
    $defs['bluecar:J_2P'] = @{
        W = 10.16
        Pins = @(@('1', '1', 'R'), @('2', '2', 'R'))
    }

    foreach ($name in $defs.Keys) {
        $d = $defs[$name]
        $left = @($d.Pins | Where-Object { $_[2] -eq 'L' })
        $right = @($d.Pins | Where-Object { $_[2] -eq 'R' })
        $n = [Math]::Max($left.Count, $right.Count)
        $h = [Math]::Max(10.16, ($n * 2.54 + 5.08))
        Add ('    (symbol "' + $name + '" (pin_names (offset 1.016)) (in_bom yes) (on_board yes)')
        Add ('      (property "Reference" "U" (at 0 ' + (N ($h / 2 + 2.54)) + ' 0) (effects (font (size 1.27 1.27))))')
        Add ('      (property "Value" "' + $name.Split(':')[1] + '" (at 0 ' + (N (- $h / 2 - 2.54)) + ' 0) (effects (font (size 1.27 1.27))))')
        Add '      (property "Footprint" "" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
        Add '      (property "Datasheet" "~" (at 0 0 0) (effects (font (size 1.27 1.27)) hide))'
        Add ('      (symbol "' + $name.Split(':')[1] + '_0_1"')
        Add ('        (rectangle (start ' + (N (- $d.W / 2)) + ' ' + (N ($h / 2)) + ') (end ' + (N ($d.W / 2)) + ' ' + (N (- $h / 2)) + ') (stroke (width 0.254) (type default)) (fill (type background)))')
        Add '      )'
        Add ('      (symbol "' + $name.Split(':')[1] + '_1_1"')
        foreach ($p in $left) {
            $i = [array]::IndexOf($left, $p)
            $py = ($left.Count - 1) / 2 * 2.54 - $i * 2.54
            Add ('        (pin bidirectional line (at ' + (N (- $d.W / 2 - 5.08)) + ' ' + (N $py) + ' 0) (length 5.08) (name "' + $p[1] + '" (effects (font (size 1.27 1.27)))) (number "' + $p[0] + '" (effects (font (size 1.27 1.27)))))')
        }
        foreach ($p in $right) {
            $i = [array]::IndexOf($right, $p)
            $py = ($right.Count - 1) / 2 * 2.54 - $i * 2.54
            Add ('        (pin bidirectional line (at ' + (N ($d.W / 2 + 5.08)) + ' ' + (N $py) + ' 180) (length 5.08) (name "' + $p[1] + '" (effects (font (size 1.27 1.27)))) (number "' + $p[0] + '" (effects (font (size 1.27 1.27)))))')
        }
        Add '      )'
        Add '    )'
    }

    Add '  )'

    # ---------------- 实例与标签 ----------------
    $script:body = New-Object System.Text.StringBuilder
    function B([string]$s) { [void]$script:body.AppendLine($s) }

    function Text($x, $y, $s, $size) {
        B ('  (text "' + $s + '" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size ' + (N $size) + ' ' + (N $size) + ') (thickness 0.3)) (justify left bottom)) (uuid ' + (G) + '))')
    }
    function Label($x, $y, $s) {
        B ('  (label "' + $s + '" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) (justify left bottom)) (uuid ' + (G) + '))')
    }
    function Wire($x1, $y1, $x2, $y2) {
        B ('  (wire (pts (xy ' + (N $x1) + ' ' + (N $y1) + ') (xy ' + (N $x2) + ' ' + (N $y2) + ')) (stroke (width 0) (type default)) (uuid ' + (G) + '))')
    }
    function Junction($x, $y) {
        B ('  (junction (at ' + (N $x) + ' ' + (N $y) + ') (diameter 0) (color 0 0 0 0) (uuid ' + (G) + '))')
    }

    # 通用元件放置（无源器件：引脚在 y∓3.81）
    function PlacePassive($libId, $ref, $val, $x, $y) {
        B ('  (symbol (lib_id "' + $libId + '") (at ' + (N $x) + ' ' + (N $y) + ' 0) (unit 1) (in_bom yes) (on_board yes) (dnp no) (uuid ' + (G) + ')')
        B ('    (property "Reference" "' + $ref + '" (at ' + (N ($x + 2.54)) + ' ' + (N ($y - 1.27)) + ' 0) (effects (font (size 1.27 1.27)) (justify left)))')
        B ('    (property "Value" "' + $val + '" (at ' + (N ($x + 2.54)) + ' ' + (N ($y + 1.27)) + ' 0) (effects (font (size 1.27 1.27)) (justify left)))')
        B ('    (property "Footprint" "" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        B ('    (property "Datasheet" "~" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        B ('    (pin "1" (uuid ' + (G) + '))')
        B ('    (pin "2" (uuid ' + (G) + '))')
        B ('    (instances (project "" (path "/" (reference "' + $ref + '") (unit 1))))')
        B '  )'
        return @(@($x, ($y - 3.81)), @($x, ($y + 3.81)))
    }

    function PlaceGnd($x, $y, $ref) {
        B ('  (symbol (lib_id "power:GND") (at ' + (N $x) + ' ' + (N $y) + ' 0) (unit 1) (in_bom yes) (on_board yes) (dnp no) (uuid ' + (G) + ')')
        B ('    (property "Reference" "' + $ref + '" (at ' + (N $x) + ' ' + (N ($y - 6.35)) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        B ('    (property "Value" "GND" (at ' + (N $x) + ' ' + (N ($y + 5.08)) + ' 0) (effects (font (size 1.27 1.27))))')
        B ('    (property "Footprint" "" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        B ('    (property "Datasheet" "" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        B ('    (pin "1" (uuid ' + (G) + '))')
        B ('    (instances (project "" (path "/" (reference "' + $ref + '") (unit 1))))')
        B '  )'
    }

    # 方块符号放置，返回每个引脚的绝对坐标
    function PlaceBlock($libId, $ref, $x, $y, $labelMap) {
        $d = $defs[$libId]
        $left = @($d.Pins | Where-Object { $_[2] -eq 'L' })
        $right = @($d.Pins | Where-Object { $_[2] -eq 'R' })
        $n = [Math]::Max($left.Count, $right.Count)
        $h = [Math]::Max(10.16, ($n * 2.54 + 5.08))

        B ('  (symbol (lib_id "' + $libId + '") (at ' + (N $x) + ' ' + (N $y) + ' 0) (unit 1) (in_bom yes) (on_board yes) (dnp no) (uuid ' + (G) + ')')
        B ('    (property "Reference" "' + $ref + '" (at ' + (N ($x - $d.W / 2)) + ' ' + (N ($y - $h / 2 - 3.81)) + ' 0) (effects (font (size 1.27 1.27)) (justify left)))')
        B ('    (property "Value" "' + $libId.Split(':')[1] + '" (at ' + (N ($x - $d.W / 2)) + ' ' + (N ($y - $h / 2 - 6.35)) + ' 0) (effects (font (size 1.27 1.27)) (justify left)))')
        B ('    (property "Footprint" "" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        B ('    (property "Datasheet" "~" (at ' + (N $x) + ' ' + (N $y) + ' 0) (effects (font (size 1.27 1.27)) hide))')
        foreach ($p in $d.Pins) { B ('    (pin "' + $p[0] + '" (uuid ' + (G) + '))') }
        B ('    (instances (project "" (path "/" (reference "' + $ref + '") (unit 1))))')
        B '  )'

        # 引脚坐标 + 网标
        foreach ($p in $d.Pins) {
            if ($p[2] -eq 'L') {
                $i = [array]::IndexOf($left, $p)
                $py = ($left.Count - 1) / 2 * 2.54 - $i * 2.54
                $px = $x - $d.W / 2 - 5.08
            } else {
                $i = [array]::IndexOf($right, $p)
                $py = ($right.Count - 1) / 2 * 2.54 - $i * 2.54
                $px = $x + $d.W / 2 + 5.08
            }
            $ax = $px; $ay = $y - $py
            $net = $labelMap[$p[1]]
            if ($net) {
                if ($p[2] -eq 'L') { Label ($ax - 1.27) $ay $net } else { Label ($ax + 1.27) $ay $net }
            }
        }
    }

    # ================= 布局 =================
    Text 20 20 "蓝牙小车主板原理图  v1.0  (2026-11-23)" 3.5

    Text 20 35 "① 电源输入与防反接" 2.5
    PlaceBlock 'bluecar:J_2P' 'J1' 40 55 @{ '1' = 'VBAT+'; '2' = 'GND' }
    # F1 用电阻符号代表 PPTC
    $f1 = PlacePassive 'Device:R' 'F1' 'PPTC 5A' 65 60
    Label 60 52 'VBAT+'
    Label 60 68.5 'VIN_PROT'
    # Q1
    PlaceBlock 'bluecar:Q_PMOS' 'Q1' 95 60 @{ 'S' = 'VIN_Q'; 'G' = 'GND'; 'D' = 'VIN_PROT' }
    # 电容
    $c1 = PlacePassive 'Device:C' 'C1' '100uF/16V' 120 60
    Label 116 52 'VIN_PROT'
    Label 116 68.5 'GND'
    $c2 = PlacePassive 'Device:C' 'C2' '0.1uF' 140 60
    Label 136 52 'VIN_PROT'
    Label 136 68.5 'GND'
    # 栅极下拉
    $r1 = PlacePassive 'Device:R' 'R1' '100k' 95 85
    Label 90 77 'VIN_Q'
    Label 90 93 'GND'

    Text 20 105 "② 降压 DCDC" 2.5
    PlaceBlock 'bluecar:MP1584' 'U1' 75 135 @{
        'VIN' = 'VIN_PROT'; 'EN' = 'VIN_PROT'; 'GND' = 'GND';
        'SW' = 'SW_NODE'; 'FB' = 'FB_NODE'; 'BST' = 'BST_NODE'
    }
    $l1 = PlacePassive 'Device:L' 'L1' '10uH' 125 125
    Label 120 117 'SW_NODE'
    Label 120 133 'V5V'
    $c3 = PlacePassive 'Device:C' 'C3' '22uF' 150 135
    Label 146 127 'V5V'; Label 146 143 'GND'
    $c4 = PlacePassive 'Device:C' 'C4' '0.1uF' 168 135
    Label 164 127 'V5V'; Label 164 143 'GND'
    $r2 = PlacePassive 'Device:R' 'R2' '100k' 190 130
    Label 186 122 'V5V'; Label 186 138 'FB_NODE'
    $r3 = PlacePassive 'Device:R' 'R3' '19.1k' 190 150
    Label 186 142 'FB_NODE'; Label 186 158 'GND'
    $c6 = PlacePassive 'Device:C' 'C6' '0.1uF' 105 110
    Label 100 102 'BST_NODE'; Label 100 118 'SW_NODE'

    Text 20 175 "③ 电池电压采样" 2.5
    $r4 = PlacePassive 'Device:R' 'R4' '100k' 50 195
    Label 46 187 'VIN_PROT'; Label 46 203 'VSENSE'
    $r5 = PlacePassive 'Device:R' 'R5' '56k' 50 215
    Label 46 207 'VSENSE'; Label 46 223 'GND'
    $c5 = PlacePassive 'Device:C' 'C5' '0.1uF' 75 215
    Label 71 207 'VSENSE'; Label 71 223 'GND'

    Text 20 245 "④ 主控 STM32F103C8T6（2×20 排母）" 2.5
    PlaceBlock 'bluecar:MCU' 'U2' 110 250 @{
        'V5V' = 'V5V'; 'GND' = 'GND'; 'V3V3' = 'V3V3';
        'PA9' = 'PWM_L'; 'PA10' = 'PWM_R';
        'PB12' = 'AIN1'; 'PB13' = 'AIN2'; 'PB14' = 'BIN1'; 'PB15' = 'BIN2';
        'PB10' = 'BLE_TX'; 'PB11' = 'BLE_RX'; 'PA4' = 'VSENSE';
        'PA13' = 'SWDIO'; 'PA14' = 'SWCLK';
        'PB8' = 'BUZZ'; 'PB9' = 'LED_STAT'; 'PB0' = 'KEY'
    }

    Text 240 145 "⑤ 电机驱动 TB6612（两驱）" 2.5
    PlaceBlock 'bluecar:TB6612' 'U3' 290 200 @{
        'VM' = 'VIN_PROT'; 'VCC' = 'V3V3'; 'STBY' = 'V3V3';
        'PWMA' = 'PWM_L'; 'AIN1' = 'AIN1'; 'AIN2' = 'AIN2';
        'PWMB' = 'PWM_R'; 'BIN1' = 'BIN1'; 'BIN2' = 'BIN2'; 'GND' = 'GND';
        'AO1' = 'MOT_L1'; 'AO2' = 'MOT_L2'; 'BO1' = 'MOT_R1'; 'BO2' = 'MOT_R2'
    }

    Text 240 245 "⑥ 电机端子" 2.5
    PlaceBlock 'bluecar:J_2P' 'J2' 265 258 @{ '1' = 'MOT_L1'; '2' = 'MOT_L2' }
    PlaceBlock 'bluecar:J_2P' 'J3' 265 275 @{ '1' = 'MOT_R1'; '2' = 'MOT_R2' }

    Text 330 40 "⑦ 蓝牙 HC-05（115200，交叉）" 2.5
    PlaceBlock 'bluecar:HC05' 'U4' 375 70 @{
        'VCC' = 'V5V'; 'GND' = 'GND'; 'RXD' = 'BLE_TX'; 'TXD' = 'BLE_RX'
    }

    Text 330 175 "⑧ 指示与按键" 2.5
    $r7 = PlacePassive 'Device:R' 'R7' '1k' 355 195
    Label 351 187 'LED_STAT'; Label 351 203 'LED_A'
    $r9 = PlacePassive 'Device:R' 'R9' '1k' 355 225
    Label 351 217 'BUZZ'; Label 351 233 'Q2_B'

    # 说明
    Text 20 285 "连接规则：同名网络标签即相连（VIN_PROT / V5V / V3V3 / GND / PWM_L / PWM_R / AIN1·2 / BIN1·2 / BLE_TX·RX / VSENSE / MOT_L1·2 / MOT_R1·2）" 1.8
    Text 20 290 "注意：VIN_PROT 为保险+PMOS 之后，直接给 TB6612 的 VM 与 U1 的 VIN；所有地单点汇合到 J1 负端" 1.8
    Text 20 295 "模块管脚号以实物丝印为准；禁用 PB3/PB4/PA15（JTAG）" 1.8

    Add $script:body.ToString()
    Add '  (sheet_instances (path "/" (page "1")))'
    Add ')'

    $text = $script:sb.ToString()
    $full = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host ("SCH: {0}  ({1} KB, {2} 行)" -f $full, [math]::Round((Get-Item $full).Length / 1KB, 1), ($text -split "`n").Count)
}
