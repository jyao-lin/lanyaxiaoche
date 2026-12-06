# make_aia.ps1 —— 生成 MIT App Inventor 工程文件（.aia）
# 用法：
#   Invoke-Expression (Get-Content .\tools\make_aia.ps1 -Raw -Encoding UTF8)
#   New-BlueCarAia -Out "software\app\car_rc.aia"
#
# 生成的 App：连接/断开 + 选设备 + 前进/后退/左转/右转/停止（发单字符 F/B/L/R/S）
# 协议：固件已支持不带换行的单字符指令

function New-BlueCarAia {
  param([string]$Out = "software\app\car_rc.aia")

  $ErrorActionPreference = 'Stop'
  Add-Type -AssemblyName System.IO.Compression | Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem | Out-Null

  $pkg  = "appinventor.ai_solo"
  $proj = "BlueCar"
  $main = "$pkg.$proj.Screen1"

  $outPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
  $outDir = Split-Path $outPath -Parent
  if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Force -Path $outDir | Out-Null }

  # ---------- 1. Screen1.scm（设计器组件树）----------
  function Comp($name, $type, $uuid, $props, $children) {
    $o = '{"$Name":"' + $name + '","$Type":"' + $type + '","$Version":"1","Uuid":"' + $uuid + '"'
    if ($props) { $o += ',' + $props }
    if ($children) { $o += ',"$Components":[' + ($children -join ',') + ']' }
    return $o + '}'
  }

  $btnF = Comp "BtnF" "Button" "-201" '"Text":"↑ 前进","Width":"-2","Height":"90"' $null
  $btnB = Comp "BtnB" "Button" "-202" '"Text":"↓ 后退","Width":"-2","Height":"90"' $null
  $row1 = Comp "Row1" "HorizontalArrangement" "-210" '"Width":"-1"' @($btnF, $btnB)

  $btnL = Comp "BtnL" "Button" "-203" '"Text":"← 左转","Width":"-2","Height":"90"' $null
  $btnR = Comp "BtnR" "Button" "-204" '"Text":"→ 右转","Width":"-2","Height":"90"' $null
  $row2 = Comp "Row2" "HorizontalArrangement" "-211" '"Width":"-1"' @($btnL, $btnR)

  $btnConnect = Comp "BtnConnect" "Button" "-101" '"Text":"连接","Width":"-1","Height":"70"' $null
  $pickDevice = Comp "PickDevice" "ListPicker" "-102" '"Text":"选设备","Width":"-1","Height":"70"' $null
  $lblState   = Comp "LblState"   "Label"      "-103" '"Text":"状态 待机","Width":"-1","FontSize":"18"' $null
  $btnStop    = Comp "BtnStop"    "Button"     "-205" '"Text":"■ 停止","Width":"-1","Height":"120","BackgroundColor":"&HFFFF0000"' $null

  $root = Comp "Root" "VerticalArrangement" "-100" '"Width":"-1","Height":"-1"' @($btnConnect, $pickDevice, $lblState, $row1, $row2, $btnStop)

  $bt   = Comp "BT"   "BluetoothClient" "-301" $null $null
  $note = Comp "Note" "Notifier"        "-302" $null $null

  $formProps = '"$Name":"Screen1","$Type":"Form","$Version":"1","Uuid":"0","Title":"蓝牙小车","AppName":"' + $proj + '","AlignHorizontal":"3"'
  $scmJson = '{"authURL":["ai2.appinventor.mit.edu"],"YaVersion":"208","Source":"Form","Properties":{' +
             $formProps + ',"$Components":[' + $root + ',' + $bt + ',' + $note + ']}}'
  $scm = "#|`n`$JSON`n" + $scmJson + "`n|#`n"

  # ---------- 2. Screen1.bky（积木）----------
  $bid = 0
  function Id { $script:bid++; return "B$($script:bid)" }

  function Txt($s) {
    return '<block type="text" id="' + (Id) + '"><field name="TEXT">' + $s + '</field></block>'
  }
  function Method($ctype, $inst, $method, $arg) {
    $x = '<block type="component_method" id="' + (Id) + '">' +
         '<mutation component_type="' + $ctype + '" method_name="' + $method + '" is_generic="false" instance_name="' + $inst + '"></mutation>' +
         '<field name="COMPONENT_SELECTOR">' + $inst + '</field>'
    if ($arg -ne $null) { $x += '<value name="ARG0">' + $arg + '</value>' }
    return $x + '</block>'
  }
  function SetProp($ctype, $inst, $prop, $valueBlock) {
    return '<block type="component_set_get" id="' + (Id) + '">' +
           '<mutation component_type="' + $ctype + '" is_generic="false" instance_name="' + $inst + '" set_or_get="set" property_name="' + $prop + '"></mutation>' +
           '<field name="COMPONENT_SELECTOR">' + $inst + '</field>' +
           '<value name="VALUE">' + $valueBlock + '</value></block>'
  }
  function GetProp($ctype, $inst, $prop) {
    return '<block type="component_set_get" id="' + (Id) + '">' +
           '<mutation component_type="' + $ctype + '" is_generic="false" instance_name="' + $inst + '" set_or_get="get" property_name="' + $prop + '"></mutation>' +
           '<field name="COMPONENT_SELECTOR">' + $inst + '</field></block>'
  }
  function Event($ctype, $inst, $evt, $doBlocks) {
    return '<block type="component_event" id="' + (Id) + '" x="0" y="0">' +
           '<mutation component_type="' + $ctype + '" is_generic="false" instance_name="' + $inst + '" event_name="' + $evt + '"></mutation>' +
           '<field name="COMPONENT_SELECTOR">' + $inst + '</field>' +
           '<statement name="DO">' + ($doBlocks -join '') + '</statement></block>'
  }

  $blocks = @()

  # 连接按钮：已连接则断开，否则打开设备列表
  $blocks += Event "Button" "BtnConnect" "Click" @(
    '<block type="controls_if" id="' + (Id) + '">' +
    '<value name="IF0">' + (GetProp "BluetoothClient" "BT" "IsConnected") + '</value>' +
    '<statement name="DO">' +
      (Method "BluetoothClient" "BT" "Disconnect" $null) +
      (SetProp "Label" "LblState" "Text" (Txt "状态 待机")) +
    '</statement>' +
    '<statement name="ELSE">' + (Method "ListPicker" "PickDevice" "Open" $null) + '</statement>' +
    '</block>'
  )

  # 选中设备：设名字 -> 连接 -> 更新状态
  $blocks += Event "ListPicker" "PickDevice" "AfterPicking" @(
    (SetProp "BluetoothClient" "BT" "DeviceName" (GetProp "ListPicker" "PickDevice" "Selection")) +
    '<block type="controls_if" id="' + (Id) + '">' +
    '<value name="IF0">' + (Method "BluetoothClient" "BT" "Connect" $null) + '</value>' +
    '<statement name="DO">' + (SetProp "Label" "LblState" "Text" (Txt "已连接")) + '</statement>' +
    '<statement name="ELSE">' + (Method "Notifier" "Note" "ShowAlert" (Txt "连接失败：检查配对与蓝牙开关")) + '</statement>' +
    '</block>'
  )

  # 五个方向按钮
  foreach ($p in @(@('BtnF','F'), @('BtnB','B'), @('BtnL','L'), @('BtnR','R'), @('BtnStop','S'))) {
    $btn = $p[0]; $ch = $p[1]
    $blocks += Event "Button" $btn "Click" @(
      '<block type="controls_if" id="' + (Id) + '">' +
      '<value name="IF0">' + (GetProp "BluetoothClient" "BT" "IsConnected") + '</value>' +
      '<statement name="DO">' + (Method "BluetoothClient" "BT" "SendText" (Txt $ch)) + '</statement>' +
      '</block>'
    )
  }

  $bky = '<xml xmlns="http://www.w3.org/1999/xhtml">' + ($blocks -join '') + '</xml>'

  # ---------- 3. project.properties ----------
  $t = Get-Date -Format 'yyyyMMddHHmmss'
  $props = @(
    '#'
    "#Thu Jan 01 00:00:00 UTC 2026"
    "aname=$proj"
    "aprojectname=$proj"
    'assets=../assets'
    'build=../build'
    'defaultfilescope=App'
    "main=$main"
    'sizing=Responsive'
    'source=../src'
    'theme=Classic'
    'versioncode=1'
    'versionname=1.0'
  ) -join "`n"

  # ---------- 4. 打包 ----------
  if (Test-Path $outPath) { Remove-Item $outPath -Force }
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $zip = [System.IO.Compression.ZipFile]::Open($outPath, 'Create')
  try {
    $entries = [ordered]@{
      'youngandroidproject/project.properties' = $props
      "src/$($pkg.Replace('.','/'))/$proj/Screen1.scm" = $scm
      "src/$($pkg.Replace('.','/'))/$proj/Screen1.bky" = $bky
    }
    foreach ($k in $entries.Keys) {
      $e = $zip.CreateEntry($k, [System.IO.Compression.CompressionLevel]::Optimal)
      $s = $e.Open(); $bytes = $utf8.GetBytes($entries[$k])
      $s.Write($bytes, 0, $bytes.Length); $s.Dispose()
    }
  }
  finally { $zip.Dispose() }

  Write-Host ("AIA 已生成: {0}  ({1} KB, {2} 个事件块)" -f $outPath, [math]::Round((Get-Item $outPath).Length/1KB,1), $blocks.Count)
}
