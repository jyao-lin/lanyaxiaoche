param(
  [string]$Json = "C:\Users\26332\AppData\Roaming\CherryStudio\Data\Agents\system\2026-11-22\a6cfd760-b40a-43a7-a479-7a7b65b64607\_attach\routed.json",
  [string]$Out  = "C:\Users\26332\Desktop\蓝牙小车\硬件\PCB成品板_预览.png",
  [int]$Scale = 9
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$R = Get-Content $Json -Encoding UTF8 -Raw | ConvertFrom-Json

$BW = [double]$R.board.w; $BH = [double]$R.board.h
$mT = 56; $mL = 56; $mR = 300; $mB = 46
$W = [int]($mL + $BW * $Scale + $mR); $H = [int]($mT + $BH * $Scale + $mB)
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$g.Clear([System.Drawing.Color]::White)

function P([double]$x, [double]$y) {
  New-Object System.Drawing.PointF([single]($mL + $x * $Scale), [single]($mT + $y * $Scale))
}
function Br([int]$r, [int]$gr, [int]$b, [int]$a = 255) { New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($a, $r, $gr, $b)) }
function Pn([int]$r, [int]$gr, [int]$b, [single]$wd = 1) { New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb($r, $gr, $b), $wd) }

$fTitle = New-Object System.Drawing.Font("Microsoft YaHei", 15, [System.Drawing.FontStyle]::Bold)
$fSub = New-Object System.Drawing.Font("Microsoft YaHei", 9)
$fLeg = New-Object System.Drawing.Font("Microsoft YaHei", 9)
$fRef = New-Object System.Drawing.Font("Consolas", 8, [System.Drawing.FontStyle]::Bold)

$g.DrawString("蓝牙小车 · PCB 成品板（自动布线结果）", $fTitle, (Br 20 20 20), [single]($mL - 12), [single]12)
$g.DrawString("板框 $BW×$BH mm ｜ 2 层 ｜ 走线 $($R.tracks.Count) 段 ｜ 元件 $($R.comps.Count) 个 ｜ 蓝=顶层 红=底层", $fSub, (Br 100 100 100), [single]($mL - 12), [single]40)

# 板框
$p0 = P 0 0; $p1 = P $BW $BH
$g.FillRectangle((Br 236 246 236), [single]$p0.X, [single]$p0.Y, [single]($BW * $Scale), [single]($BH * $Scale))
$g.DrawRectangle((Pn 30 110 45 2.2), [single]$p0.X, [single]$p0.Y, [single]($BW * $Scale), [single]($BH * $Scale))

# 铺铜范围
$ins = 0.6
$q0 = P $ins $ins; $q1 = P ($BW - $ins) ($BH - $ins)
$g.FillRectangle((Br 200 235 205 90), [single]$q0.X, [single]$q0.Y, [single]($q1.X - $q0.X), [single]($q1.Y - $q0.Y))

# 走线
foreach ($t in $R.tracks) {
  if ($t.via) {
    $c = P ([double]$t.x) ([double]$t.y)
    $r = 0.3 * $Scale
    $g.FillEllipse((Br 210 210 210), [single]($c.X - $r), [single]($c.Y - $r), [single](2 * $r), [single](2 * $r))
    $g.DrawEllipse((Pn 60 60 60 0.8), [single]($c.X - $r), [single]($c.Y - $r), [single](2 * $r), [single](2 * $r))
    continue
  }
  $a = P ([double]$t.x1) ([double]$t.y1); $b = P ([double]$t.x2) ([double]$t.y2)
  $wpx = [Math]::Max(1.0, [double]$t.w * $Scale)
  if ([int]$t.layer -eq 1) { $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 40, 90, 210), [single]$wpx) }
  else { $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 210, 50, 50), [single]$wpx) }
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawLine($pen, $a.X, $a.Y, $b.X, $b.Y)
  $pen.Dispose()
}

# 焊盘 + 元件名
foreach ($c in $R.comps) {
  $xs = @(); $ys = @()
  foreach ($p in $c.pads) {
    $hw = [double]$p.hw; $hh = [double]$p.hh
    $a = P ([double]$p.mmX - $hw) ([double]$p.mmY - $hh)
    $g.FillRectangle((Br 200 190 120), [single]$a.X, [single]$a.Y, [single](2 * $hw * $Scale), [single](2 * $hh * $Scale))
    $xs += [double]$p.mmX; $ys += [double]$p.mmY
  }
  if ($xs.Count) {
    $cx = ($xs | Measure-Object -Average).Average
    $cy = ($ys | Measure-Object -Average).Average
    $pt = P $cx $cy
    $name = [string]$c.key
    if ($name.Length -gt 16) { $name = $name.Substring(0, 16) }
    $g.DrawString($name, $fRef, (Br 20 20 20), [single]($pt.X - 20), [single]($pt.Y - 6))
  }
}

# 安装孔
foreach ($hp in @(@(6, 6), @(94, 6), @(6, 74), @(94, 74))) {
  $c = P $hp[0] $hp[1]
  $g.FillEllipse((Br 255 255 255), [single]($c.X - 1.6 * $Scale), [single]($c.Y - 1.6 * $Scale), [single](3.2 * $Scale), [single](3.2 * $Scale))
  $g.DrawEllipse((Pn 90 90 90 1.2), [single]($c.X - 1.6 * $Scale), [single]($c.Y - 1.6 * $Scale), [single](3.2 * $Scale), [single](3.2 * $Scale))
}

# 图例
$lx = [single]($mL + $BW * $Scale + 24); $ly = [single]($mT)
$g.DrawString("图例", (New-Object System.Drawing.Font("Microsoft YaHei", 11, [System.Drawing.FontStyle]::Bold)), (Br 30 30 30), $lx, $ly); $ly += 30
$g.DrawLine((New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 40, 90, 210), 3)), $lx, $ly, $lx + 30, $ly); $g.DrawString("顶层走线", $fLeg, (Br 40 40 40), [single]($lx + 38), [single]($ly - 8)); $ly += 26
$g.DrawLine((New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(230, 210, 50, 50), 3)), $lx, $ly, $lx + 30, $ly); $g.DrawString("底层走线", $fLeg, (Br 40 40 40), [single]($lx + 38), [single]($ly - 8)); $ly += 26
$g.FillRectangle((Br 200 190 120), $lx + 4, $ly - 4, 22, 10); $g.DrawString("焊盘", $fLeg, (Br 40 40 40), [single]($lx + 38), [single]($ly - 8)); $ly += 26
$g.FillRectangle((Br 200 235 205), $lx + 4, $ly - 4, 22, 10); $g.DrawString("GND 铺铜（双面）", $fLeg, (Br 40 40 40), [single]($lx + 38), [single]($ly - 8)); $ly += 26
$g.DrawEllipse((Pn 60 60 60 1), $lx + 10, $ly - 5, 12, 12); $g.DrawString("过孔 44 个", $fLeg, (Br 40 40 40), [single]($lx + 38), [single]($ly - 8)); $ly += 30

$ly += 10
$g.DrawString("网络:", $fLeg, (Br 40 40 40), $lx, $ly); $ly += 20
$netList = ($R.tracks | Where-Object { -not $_.via } | Select-Object -ExpandProperty net -Unique | Sort-Object) -join ' '
$g.DrawString($netList, (New-Object System.Drawing.Font("Consolas", 8)), (Br 60 60 60), $lx, $ly)

$dir = Split-Path $Out -Parent
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"OK -> $Out ($([math]::Round((Get-Item $Out).Length/1KB)) KB)"
