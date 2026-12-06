param(
  [string]$Out = "C:\Users\26332\Desktop\蓝牙小车\硬件\原理图_v2_实际板.png",
  [int]$W = 3400, [int]$H = 2100
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$g.Clear([System.Drawing.Color]::White)

function Br([int]$r,[int]$gg,[int]$b,[int]$a=255){ New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($a,$r,$gg,$b)) }
function Pn([int]$r,[int]$gg,[int]$b,[single]$w=1){ New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb($r,$gg,$b), $w) }

$fTitle = New-Object System.Drawing.Font("Microsoft YaHei", 24, [System.Drawing.FontStyle]::Bold)
$fSub   = New-Object System.Drawing.Font("Microsoft YaHei", 12)
$fRef   = New-Object System.Drawing.Font("Consolas", 16, [System.Drawing.FontStyle]::Bold)
$fPart  = New-Object System.Drawing.Font("Microsoft YaHei", 13, [System.Drawing.FontStyle]::Bold)
$fPin   = New-Object System.Drawing.Font("Consolas", 11)
$fNet   = New-Object System.Drawing.Font("Consolas", 11, [System.Drawing.FontStyle]::Bold)
$fBlk   = New-Object System.Drawing.Font("Microsoft YaHei", 15, [System.Drawing.FontStyle]::Bold)
$fNote  = New-Object System.Drawing.Font("Microsoft YaHei", 12)
$fTbl   = New-Object System.Drawing.Font("Consolas", 12)

$NETC = @{
  'VM'=@(200,50,30); 'VCC'=@(205,110,0); 'GND'=@(45,45,45)
  'PWMA'=@(15,85,205);'PWMB'=@(15,85,205)
  'AIN1'=@(0,135,120);'AIN2'=@(0,135,120);'BIN1'=@(0,135,120);'BIN2'=@(0,135,120)
  'TXD'=@(140,30,160);'RXD'=@(140,30,160)
  'AO1'=@(190,15,85);'AO2'=@(190,15,85);'BO1'=@(190,15,85);'BO2'=@(190,15,85)
}
function NetPen([string]$n){ $c=$NETC[$n]; if(-not $c){ $c=@(110,110,110) }; Pn $c[0] $c[1] $c[2] 2.4 }
function NetBr([string]$n){ $c=$NETC[$n]; if(-not $c){ $c=@(110,110,110) }; Br $c[0] $c[1] $c[2] }

$STUB = 48

function DrawComp($ref,$name,$x,$y,$w,$h,$pins,$accent){
  $g.FillRectangle((Br 253 253 251), $x, $y, $w, $h)
  $g.DrawRectangle((Pn $accent[0] $accent[1] $accent[2] 3), $x, $y, $w, $h)
  $g.DrawString($ref, $fRef, (Br $accent[0] $accent[1] $accent[2]), [single]($x+8), [single]($y+4))
  $s = $g.MeasureString($name, $fPart)
  $g.DrawString($name, $fPart, (Br 70 70 70), [single]($x+$w/2-$s.Width/2), [single]($y+$h/2-$s.Height/2))

  foreach($side in 'L','R','T','B'){
    $ps = @($pins | Where-Object { $_.side -eq $side })
    if($ps.Count -eq 0){ continue }
    $n = $ps.Count
    for($i=0;$i -lt $n;$i++){
      $p = $ps[$i]
      $label = if($p.num -ne ''){ "$($p.num) $($p.name)" } else { $p.name }
      $lw = $g.MeasureString($label, $fPin).Width
      $nw = $g.MeasureString($p.net, $fNet).Width
      switch($side){
        'L' {
          $py = $y + ($h*0.5) - (($n-1)*$STUB*1.05)/2 + $i*$STUB*1.05
          $g.DrawLine((NetPen $p.net), $x, $py, $x-$STUB, $py)
          $g.DrawString($label, $fPin, (Br 40 40 40), [single]($x+8), [single]($py-12))
          $g.DrawString($p.net, $fNet, (NetBr $p.net), [single]($x-$STUB-$nw-8), [single]($py-11))
        }
        'R' {
          $py = $y + ($h*0.5) - (($n-1)*$STUB*1.05)/2 + $i*$STUB*1.05
          $g.DrawLine((NetPen $p.net), $x+$w, $py, $x+$w+$STUB, $py)
          $g.DrawString($label, $fPin, (Br 40 40 40), [single]($x+$w-$lw-8), [single]($py-12))
          $g.DrawString($p.net, $fNet, (NetBr $p.net), [single]($x+$w+$STUB+8), [single]($py-11))
        }
        'T' {
          $step = ($w-60)/[Math]::Max(1,$n)
          $px = $x + 30 + $step*($i+0.5)
          $g.DrawLine((NetPen $p.net), $px, $y, $px, $y-$STUB)
          $g.DrawString($label, $fPin, (Br 40 40 40), [single]($px-$lw/2), [single]($y-$STUB+4))
          $g.DrawString($p.net, $fNet, (NetBr $p.net), [single]($px-$nw/2), [single]($y-$STUB-20))
        }
        'B' {
          $step = ($w-60)/[Math]::Max(1,$n)
          $px = $x + 30 + $step*($i+0.5)
          $g.DrawLine((NetPen $p.net), $px, $y+$h, $px, $y+$h+$STUB)
          $g.DrawString($label, $fPin, (Br 40 40 40), [single]($px-$lw/2), [single]($y+$h-$STUB-20))
          $g.DrawString($p.net, $fNet, (NetBr $p.net), [single]($px-$nw/2), [single]($y+$h+$STUB+6))
        }
      }
    }
  }
}

function Block($x,$y,$w,$h,$title){
  $g.FillRectangle((Br 247 250 253), $x, $y, $w, $h)
  $g.DrawRectangle((Pn 175 195 218 2), $x, $y, $w, $h)
  $g.DrawString($title, $fBlk, (Br 55 85 125), [single]($x+12), [single]($y+6))
}

# ================= 标题 =================
$g.DrawString("蓝牙小车主板 · 原理图 v2.0（实际板）", $fTitle, (Br 20 20 20), 60, 20)
$g.DrawString("依据 PCB1.epcb2 实测焊盘网络重画 ｜ 2026-11-24 ｜ 10 个元件 ｜ 网络标签同名即相连 ｜ 无晶振 / 无电阻 / 无 LED 蜂鸣器按键", $fSub, (Br 100 100 100), 62, 62)

# ================= ① 电源 =================
Block 60 110 900 560 "① 电源：电池 → 降压模块 → VCC(3.3V)"
DrawComp "J1" "电池座 1×2" 110 190 210 150 @(
  @{num='2';name='+';net='VM'; side='R'},
  @{num='1';name='-';net='GND';side='R'}
) @(200,50,30)

DrawComp "MP1" "降压模块" 610 190 230 230 @(
  @{num='1';name='IN+'; net='VM'; side='L'},
  @{num='4';name='OUT+';net='VCC';side='R'},
  @{num='2';name='IN-'; net='GND';side='B'},
  @{num='3';name='OUT-';net='GND';side='B'}
) @(205,110,0)

DrawComp "C1" "电解 100uF" 120 450 160 130 @(
  @{num='1';name='+';net='VM'; side='T'},
  @{num='2';name='-';net='GND';side='B'}
) @(90,90,90)
DrawComp "C2" "0603 0.1uF" 320 450 160 130 @(
  @{num='1';name='';net='VM'; side='T'},
  @{num='2';name='';net='GND';side='B'}
) @(90,90,90)
DrawComp "C3" "0603 0.1uF" 520 450 160 130 @(
  @{num='1';name='';net='VCC';side='T'},
  @{num='2';name='';net='GND';side='B'}
) @(90,90,90)

# ================= ② 主控 =================
Block 60 700 900 650 "② 主控 STM32F103C8T6（LQFP-48 直焊）"
DrawComp "U1" "STM32F103C8T6" 150 780 580 440 @(
  @{num='9'; name='VDDA'; net='VCC';side='L'},
  @{num='24';name='VDD_1';net='VCC';side='L'},
  @{num='36';name='VDD_2';net='VCC';side='L'},
  @{num='48';name='VDD_3';net='VCC';side='L'},
  @{num='8'; name='VSSA'; net='GND';side='R'},
  @{num='23';name='VSS_1';net='GND';side='R'},
  @{num='35';name='VSS_2';net='GND';side='R'},
  @{num='47';name='VSS_3';net='GND';side='R'},
  @{num='31';name='PA10'; net='PWMA';side='B'},
  @{num='32';name='PA11'; net='PWMB';side='B'},
  @{num='25';name='PB12'; net='AIN1';side='B'},
  @{num='26';name='PB13'; net='AIN2';side='B'},
  @{num='27';name='PB14'; net='BIN1';side='B'},
  @{num='28';name='PB15'; net='BIN2';side='B'},
  @{num='21';name='PB10'; net='TXD'; side='B'},
  @{num='22';name='PB11'; net='RXD'; side='B'}
) @(30,90,160)

# ================= ③ 驱动 =================
Block 1000 700 880 800 "③ 电机驱动 TB6612FNG（SSOP-24 直焊）"
DrawComp "U2" "TB6612FNG" 1120 800 420 420 @(
  @{num='13';name='VM1'; net='VM'; side='T'},
  @{num='14';name='VM2'; net='VM'; side='T'},
  @{num='24';name='VM3'; net='VM'; side='T'},
  @{num='20';name='VCC'; net='VCC';side='T'},
  @{num='19';name='STBY';net='VCC';side='T'},
  @{num='23';name='PWMA';net='PWMA';side='L'},
  @{num='15';name='PWMB';net='PWMB';side='L'},
  @{num='21';name='AIN1';net='AIN1';side='L'},
  @{num='22';name='AIN2';net='AIN2';side='L'},
  @{num='17';name='BIN1';net='BIN1';side='L'},
  @{num='16';name='BIN2';net='BIN2';side='L'},
  @{num='3'; name='GND1';net='GND';side='B'},
  @{num='4'; name='GND2';net='GND';side='B'},
  @{num='9'; name='GND3';net='GND';side='B'},
  @{num='10';name='GND4';net='GND';side='B'},
  @{num='18';name='GND5';net='GND';side='B'},
  @{num='1,2';  name='AO1';net='AO1';side='R'},
  @{num='5,6';  name='AO2';net='AO2';side='R'},
  @{num='11,12';name='BO1';net='BO1';side='R'},
  @{num='7,8';  name='BO2';net='BO2';side='R'}
) @(160,40,30)

# ================= ④ 蓝牙 =================
Block 1000 110 880 500 "④ 蓝牙 HC-05（1×5 排针 P2.0）"
DrawComp "J2" "蓝牙座 1×5" 1060 200 210 300 @(
  @{num='1';name='KEY';net='GND';side='R'},
  @{num='2';name='VCC';net='VCC';side='R'},
  @{num='3';name='GND';net='GND';side='R'},
  @{num='4';name='RXD';net='TXD';side='R'},
  @{num='5';name='TXD';net='RXD';side='R'}
) @(140,30,160)
$x2 = 1460
$g.DrawString("座子 RXD ← 车子 TXD，座子 TXD → 车子 RXD（必须交叉）", $fNote, (Br 190 50 50), $x2, 230)
$g.DrawString("KEY 拉低 = 正常通信模式（不是 AT 模式）", $fNote, (Br 190 50 50), $x2, 275)
$g.DrawString("第 1 脚和第 3 脚都是 GND，两个都要接", $fNote, (Br 190 50 50), $x2, 320)
$g.DrawString("VCC 接 3.3V，不是 5V（和主控同一路）", $fNote, (Br 190 50 50), $x2, 365)

# ================= ⑤ 电机 =================
Block 60 1380 1820 440 "⑤ 电机端子（XH2.54 带卡扣）"
DrawComp "J3" "左电机" 130 1450 190 160 @(
  @{num='1';name='';net='AO2';side='R'},
  @{num='2';name='';net='AO1';side='R'}
) @(190,15,85)
DrawComp "J4" "右电机" 560 1450 190 160 @(
  @{num='1';name='';net='BO2';side='R'},
  @{num='2';name='';net='BO1';side='R'}
) @(190,15,85)
$g.DrawString("电机线没有极性：转反了把两根线对调，或改 config.h 的 L_INVERT / R_INVERT", $fNote, (Br 90 90 90), 910, 1480)
$g.DrawString("XH2.54 有防呆卡扣，插不反 —— 这是本板唯一的防误接措施", $fNote, (Br 190 50 50), 910, 1525)
$g.DrawString("电池座目前仍是 2.54 排母（可插反），强烈建议换成 XH2.54", $fNote, (Br 190 50 50), 910, 1570)
$g.DrawString("JP1/JP2 类扩展口：本板没有，不要再找", $fNote, (Br 140 140 140), 910, 1615)

# ================= ⑥ 网络表 =================
Block 1920 110 1420 1890 "⑥ 网络表（= 全部电气连接，与 PCB 网表逐条一致）"
$g.DrawString("网络", $fBlk, (Br 55 85 125), 1950, 165)
$g.DrawString("连接的引脚", $fBlk, (Br 55 85 125), 2130, 165)

$netTable = @(
  @('VM',  'J1.2  MP1.1  C1.1  C2.1  U2.13  U2.14  U2.24'),
  @('VCC', 'MP1.4  C3.1  U1.9  U1.24  U1.36  U1.48  U2.20  U2.19  J2.2'),
  @('GND', 'J1.1  MP1.2  MP1.3  C1.2  C2.2  C3.2  U1.8  U1.23  U1.35  U1.47'),
  @('',    'U2.3  U2.4  U2.9  U2.10  U2.18  J2.1  J2.3'),
  @('PWMA','U1.31 (PA10)   U2.23'),
  @('PWMB','U1.32 (PA11)   U2.15'),
  @('AIN1','U1.25 (PB12)   U2.21'),
  @('AIN2','U1.26 (PB13)   U2.22'),
  @('BIN1','U1.27 (PB14)   U2.17'),
  @('BIN2','U1.28 (PB15)   U2.16'),
  @('TXD', 'U1.21 (PB10)   J2.4'),
  @('RXD', 'U1.22 (PB11)   J2.5'),
  @('AO1', 'U2.1,2   J3.2'),
  @('AO2', 'U2.5,6   J3.1'),
  @('BO1', 'U2.11,12 J4.2'),
  @('BO2', 'U2.7,8   J4.1')
)
$ty = 205
foreach($r in $netTable){
  if($r[0] -ne ''){
    $g.FillRectangle((NetBr $r[0]), 1946, $ty+3, 13, 13)
    $g.DrawString($r[0], $fTbl, (NetBr $r[0]), 1966, $ty)
  }
  $g.DrawString($r[1], $fTbl, (Br 40 40 40), 2130, $ty)
  $g.DrawLine((Pn 228 231 235 1), 1946, $ty+27, 3300, $ty+27)
  $ty += 34
}

$ty += 20
$g.DrawString("统计：10 个元件，14 个网络", $fNote, (Br 60 60 60), 1946, $ty); $ty += 40
$g.DrawString("已归并的空网络：", $fBlk, (Br 55 85 125), 1946, $ty); $ty += 34
foreach($s in @('+5V → 并入 VCC（原只有降压模块 4 脚一个焊盘）','KEY → 并入 GND（HC-05 的 EN 拉低）','STBY → 并入 VCC（否则驱动永远休眠，车不动）')){
  $g.DrawString("· " + $s, $fNote, (Br 80 80 80), 1946, $ty); $ty += 30
}

$ty += 26
$g.DrawString("本板没有的东西（老图纸上有，这块板上没有）", $fBlk, (Br 190 45 45), 1946, $ty); $ty += 36
foreach($s in @('✗ 晶振 — PD0/PD1 空着，固件必须走内部 HSI 64MHz','✗ 电阻 — 一个都没有：无上拉/下拉/限流/分压','✗ 电压采样 — PA4 悬空，低压保护已关闭','✗ LED / 蜂鸣器 / 按键 — 没有声光反馈','✗ PPTC 保险 / 防反接 PMOS — 靠 XH2.54 卡扣','✗ SWD 排针 — 烧录要飞线焊到引脚上')){
  $g.DrawString($s, $fNote, (Br 95 95 95), 1946, $ty); $ty += 30
}

$ty += 26
$g.DrawString("烧录接线（焊完拆掉）", $fBlk, (Br 55 85 125), 1946, $ty); $ty += 34
$g.DrawString("3V3=pin24   GND=pin23   SWDIO=pin34(PA13)   SWCLK=pin37(PA14)", $fTbl, (Br 40 40 40), 1946, $ty); $ty += 28
$g.DrawString("BOOT0(pin44) 板上已拉地，不用管", $fTbl, (Br 40 40 40), 1946, $ty)

$dir = Split-Path $Out -Parent
if(-not (Test-Path $dir)){ New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"OK -> $Out ($([math]::Round((Get-Item $Out).Length/1KB)) KB)"
