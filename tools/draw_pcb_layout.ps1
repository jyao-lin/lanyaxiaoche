param(
  [string]$Csv  = "C:\Users\26332\Desktop\蓝牙小车\tools\pcb_layout.csv",
  [string]$Out  = "C:\Users\26332\Desktop\蓝牙小车\硬件\PCB排版蓝图_v1.png",
  [double]$BoardW = 100,
  [double]$BoardH = 80,
  [int]$Scale = 9
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$rows = Import-Csv -Path $Csv -Encoding UTF8
if (-not $rows) { throw "CSV 读取为空: $Csv" }

$marginL = 78; $marginT = 66; $marginR = 46; $marginB = 62
$legendW = 310
$W = [int]($marginL + $BoardW*$Scale + $marginR + $legendW)
$H = [int]($marginT + $BoardH*$Scale + $marginB)

$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$g.Clear([System.Drawing.Color]::White)

function P([double]$x,[double]$y){
  New-Object System.Drawing.PointF([single]($marginL + $x*$Scale), [single]($marginT + ($BoardH - $y)*$Scale))
}
function Brush([int]$r,[int]$gg,[int]$b,[int]$a=255){ New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($a,$r,$gg,$b)) }
function PenC([int]$r,[int]$gg,[int]$b,[single]$w=1){ New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb($r,$gg,$b), $w) }

$fTitle = New-Object System.Drawing.Font("Microsoft YaHei", 15, [System.Drawing.FontStyle]::Bold)
$fSub   = New-Object System.Drawing.Font("Microsoft YaHei", 9)
$fRef   = New-Object System.Drawing.Font("Consolas", 7.5, [System.Drawing.FontStyle]::Bold)
$fZone  = New-Object System.Drawing.Font("Microsoft YaHei", 10.5, [System.Drawing.FontStyle]::Bold)
$fLeg   = New-Object System.Drawing.Font("Microsoft YaHei", 8.5)
$fAxis  = New-Object System.Drawing.Font("Consolas", 7)
$fDim   = New-Object System.Drawing.Font("Consolas", 9, [System.Drawing.FontStyle]::Bold)

$zoneColor = @{
  "电源" = @(255,167,38)
  "主控" = @(30,136,229)
  "驱动" = @(229,57,53)
  "接口" = @(142,36,170)
  "指示" = @(251,192,45)
  "采样" = @(0,137,123)
}

# ---------- 标题 ----------
$g.DrawString("蓝牙小车主板 · PCB 排版蓝图 v1", $fTitle, (Brush 20 20 20), [single]($marginL-14), [single]12)
$g.DrawString("板框 ${BoardW}×${BoardH} mm ｜ 2 层 ｜ 元件全在顶层 ｜ 4×M3 安装孔 ｜ 坐标原点 = 左下角（EDA 里 X/Y 同此）", $fSub, (Brush 105 105 105), [single]($marginL-14), [single]42)

# ---------- 板框 ----------
$p0 = P 0 0; $p1 = P $BoardW $BoardH
$boardRect = New-Object System.Drawing.RectangleF($p0.X, $p1.Y, [single]($BoardW*$Scale), [single]($BoardH*$Scale))
$g.FillRectangle((Brush 233 245 234), $boardRect)
$g.DrawRectangle((PenC 30 100 45 2.5), $boardRect.X, $boardRect.Y, $boardRect.Width, $boardRect.Height)

# ---------- 10mm 网格 ----------
$gp = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(60,180,200,180), 0.6)
for($x=10; $x -lt $BoardW; $x+=10){
  $a = P $x 0; $b = P $x $BoardH
  $g.DrawLine($gp, $a.X, $a.Y, $b.X, $b.Y)
  $t = $g.MeasureString("$x", $fAxis)
  $g.DrawString("$x", $fAxis, (Brush 150 160 150), [single]($a.X - $t.Width/2), [single]($p1.Y + 5))
}
for($y=10; $y -lt $BoardH; $y+=10){
  $a = P 0 $y; $b = P $BoardW $y
  $g.DrawLine($gp, $a.X, $a.Y, $b.X, $b.Y)
  $t = $g.MeasureString("$y", $fAxis)
  $g.DrawString("$y", $fAxis, (Brush 150 160 150), [single]($p0.X - $t.Width - 6), [single]($a.Y - $t.Height/2))
}

# ---------- 板边尺寸标注 ----------
$penDim = PenC 90 90 90 1.1
$yDim = [single]($marginT + $BoardH*$Scale + 30)
$g.DrawLine($penDim, $p0.X, $yDim, $p1.X, $yDim)
$g.DrawLine($penDim, $p0.X, [single]($yDim-5), $p0.X, [single]($yDim+5))
$g.DrawLine($penDim, $p1.X, [single]($yDim-5), $p1.X, [single]($yDim+5))
$dt = $g.MeasureString("${BoardW} mm", $fDim)
$g.FillRectangle((Brush 255 255 255), [single](($p0.X+$p1.X)/2 - $dt.Width/2), [single]($yDim-$dt.Height/2), $dt.Width, $dt.Height)
$g.DrawString("${BoardW} mm", $fDim, (Brush 70 70 70), [single](($p0.X+$p1.X)/2 - $dt.Width/2), [single]($yDim-$dt.Height/2))

$xDim = [single]($marginL - 46)
$g.DrawLine($penDim, $xDim, $p1.Y, $xDim, $p0.Y)
$g.DrawLine($penDim, [single]($xDim-5), $p1.Y, [single]($xDim+5), $p1.Y)
$g.DrawLine($penDim, [single]($xDim-5), $p0.Y, [single]($xDim+5), $p0.Y)
$dt2 = $g.MeasureString("${BoardH} mm", $fDim)
$g.TranslateTransform([single]($xDim - 12), [single](($p0.Y+$p1.Y)/2))
$g.RotateTransform(-90)
$g.DrawString("${BoardH} mm", $fDim, (Brush 70 70 70), [single](-$dt2.Width/2), [single](-$dt2.Height/2))
$g.ResetTransform()

# ---------- 元件（按区着色） ----------
$penComp = PenC 55 55 55 1.1
$penIC   = PenC 15 15 15 1.8
foreach($r in $rows){
  $x=[double]$r.x_mm; $y=[double]$r.y_mm; $w=[double]$r.w_mm; $h=[double]$r.h_mm
  $rot=[double]$r.rot
  if($rot -eq 90){ $tmp=$w; $w=$h; $h=$tmp }
  $c = P $x $y
  $rect = New-Object System.Drawing.RectangleF([single]($c.X-$w*$Scale/2), [single]($c.Y-$h*$Scale/2), [single]($w*$Scale), [single]($h*$Scale))
  $zc = $zoneColor[$r.zone]
  if(-not $zc){ $zc = @(150,150,150) }
  $g.FillRectangle((Brush $zc[0] $zc[1] $zc[2] 55), $rect)
  if($r.ref -match '^(U|MP|Y1|BZ1)'){
    $g.DrawRectangle($penIC, $rect.X, $rect.Y, $rect.Width, $rect.Height)
  } else {
    $g.DrawRectangle($penComp, $rect.X, $rect.Y, $rect.Width, $rect.Height)
  }

  if($r.ref -match '^(U|MP|Y1|SW1|BZ1)'){
    $tl = $g.MeasureString($r.ref, $fRef)
    $g.DrawString($r.ref, $fRef, (Brush 0 0 0), [single]($c.X-$tl.Width/2), [single]($c.Y-$tl.Height/2))
    if($r.ref -match '^(U|MP)'){
      $pc = P ($x - $w/2 + 1.1) ($y - $h/2 + 1.1)
      $g.FillEllipse((Brush 20 20 20), [single]($pc.X-2.5), [single]($pc.Y-2.5), 5, 5)
    }
  } else {
    $lx2 = [Math]::Max($rect.X, [single]($marginL))
    $g.DrawString($r.ref, $fRef, (Brush 25 25 25), $lx2, [single]($rect.Y-12))
  }
  if($rot -eq 90){ $g.DrawString("R90", $fAxis, (Brush 110 110 110), [single]($rect.Right+2), [single]($rect.Y+1)) }
}

# ---------- 安装孔 ----------
foreach($hp in @(@(6,6),@(94,6),@(6,74),@(94,74))){
  $c = P $hp[0] $hp[1]
  $g.FillEllipse((Brush 250 250 250), [single]($c.X-1.6*$Scale), [single]($c.Y-1.6*$Scale), [single](3.2*$Scale), [single](3.2*$Scale))
  $g.DrawEllipse((PenC 110 110 110 1.2), [single]($c.X-1.6*$Scale), [single]($c.Y-1.6*$Scale), [single](3.2*$Scale), [single](3.2*$Scale))
  $g.DrawEllipse((PenC 210 120 0 1.1), [single]($c.X-3*$Scale), [single]($c.Y-3*$Scale), [single](6*$Scale), [single](6*$Scale))
}

# ---------- 图例 ----------
$lx = [single]($marginL + $BoardW*$Scale + $marginR)
$ly = [single]($marginT - 8)
$g.DrawString("功能分区", $fZone, (Brush 30 30 30), $lx, $ly)
$ly += 28
foreach($z in @("电源","主控","驱动","接口","指示","采样")){
  $c = $zoneColor[$z]
  $g.FillRectangle((Brush $c[0] $c[1] $c[2] 90), $lx, $ly, 20, 15)
  $g.DrawRectangle((PenC 90 90 90 0.9), $lx, $ly, 20, 15)
  $cnt = ($rows | Where-Object { $_.zone -eq $z }).Count
  $g.DrawString("$z  ($cnt)", $fLeg, (Brush 40 40 40), [single]($lx+28), [single]($ly+1))
  $ly += 24
}
$ly += 10
$g.DrawString("● = PIN1 / 1脚", $fLeg, (Brush 40 40 40), $lx, $ly); $ly += 20
$g.DrawString("R90 = 旋转 90°", $fLeg, (Brush 40 40 40), $lx, $ly); $ly += 20
$g.DrawString("○ = M3 安装孔 + 禁布区", $fLeg, (Brush 40 40 40), $lx, $ly); $ly += 26
$ly += 4
$g.DrawString("数据准绳: tools\pcb_layout.csv", $fAxis, (Brush 130 130 130), $lx, $ly); $ly += 15
$g.DrawString("绘图: tools\draw_pcb_layout.ps1", $fAxis, (Brush 130 130 130), $lx, $ly); $ly += 15
$g.DrawString("共 $($rows.Count) 个元件", $fAxis, (Brush 130 130 130), $lx, $ly)

$dir = Split-Path $Out -Parent
if(-not (Test-Path $dir)){ New-Item -ItemType Directory -Force $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"OK -> $Out  ($([math]::Round((Get-Item $Out).Length/1KB)) KB, 元件 $($rows.Count) 个)"
