# md2docx-openxml.ps1 —— Markdown → .docx（纯 Open XML，不依赖 Word/Office）
#
# 用法：
#   Invoke-Expression (Get-Content .\tools\md2docx-openxml.ps1 -Raw)
#   Convert-MdToDocxXml -In "09_原理图审阅报告.md" -Out "09_原理图审阅报告.docx"
#
# 支持：# 标题、表格、无序/有序列表、代码块、引用、分隔线、**粗体**、`行内代码`、- [ ] 勾选框

function Convert-MdToDocxXml {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][string]$In,
    [string]$Out
  )

  $ErrorActionPreference = 'Stop'
  Add-Type -AssemblyName System.IO.Compression | Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem | Out-Null

  $inPath = (Resolve-Path $In).Path
  if (-not $Out) { $Out = [System.IO.Path]::ChangeExtension($inPath, '.docx') }
  $outPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))

  function Esc([string]$s) {
    if ($null -eq $s) { return '' }
    $t = $s -replace '&', '&amp;'
    $t = $t -replace '<', '&lt;'
    $t = $t -replace '>', '&gt;'
    return $t
  }

  # 行内格式 → 多个 run
  function Runs([string]$s) {
    $parts = [regex]::Split($s, '(`[^`]+`|\*\*[^*]+\*\*)')
    $xml = ''
    foreach ($p in $parts) {
      if ($p -eq '') { continue }
      if ($p -match '^`(.+)`$') {
        $xml += '<w:r><w:rPr><w:rFonts w:ascii="Consolas" w:hAnsi="Consolas"/><w:color w:val="A31515"/><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve">' + (Esc $matches[1]) + '</w:t></w:r>'
      }
      elseif ($p -match '^\*\*(.+)\*\*$') {
        $xml += '<w:r><w:rPr><w:b/><w:color w:val="C00000"/></w:rPr><w:t xml:space="preserve">' + (Esc $matches[1]) + '</w:t></w:r>'
      }
      else {
        $xml += '<w:r><w:t xml:space="preserve">' + (Esc $p) + '</w:t></w:r>'
      }
    }
    return $xml
  }

  function Para([string]$runsXml, [string]$pPr) {
    return '<w:p><w:pPr>' + $pPr + '</w:pPr>' + $runsXml + '</w:p>'
  }

  function HeadingXml([int]$lv, [string]$text) {
    $sizes = @{ 1 = 36; 2 = 28; 3 = 24; 4 = 22; 5 = 21; 6 = 21 }
    $sz = $sizes[$lv]
    $color = if ($lv -le 2) { '1F3864' } else { '2E5496' }
    $spacing = '<w:spacing w:before="240" w:after="120"/>'
    $border = if ($lv -le 2) { '<w:pBdr><w:bottom w:val="single" w:sz="8" w:space="2" w:color="C9D5E8"/></w:pBdr>' } else { '' }
    $pPr = '<w:keepNext/>' + $spacing + $border + '<w:outlineLvl w:val="' + ($lv - 1) + '"/>'
    $runs = '<w:r><w:rPr><w:b/><w:sz w:val="' + $sz + '"/><w:color w:val="' + $color + '"/></w:rPr><w:t xml:space="preserve">' + (Esc $text) + '</w:t></w:r>'
    return Para $runs $pPr
  }

  $lines = Get-Content $inPath -Encoding UTF8
  $sb = New-Object System.Text.StringBuilder
  $i = 0

  while ($i -lt $lines.Count) {
    $l = $lines[$i]

    # 代码块
    if ($l -match '^\s*```') {
      $i++
      $code = @()
      while ($i -lt $lines.Count -and $lines[$i] -notmatch '^\s*```') { $code += $lines[$i]; $i++ }
      $i++
      $pPr = '<w:shd w:val="clear" w:color="auto" w:fill="F7F7F7"/><w:pBdr><w:top w:val="single" w:sz="4" w:space="2" w:color="DDDDDD"/><w:left w:val="single" w:sz="4" w:space="2" w:color="DDDDDD"/><w:bottom w:val="single" w:sz="4" w:space="2" w:color="DDDDDD"/><w:right w:val="single" w:sz="4" w:space="2" w:color="DDDDDD"/></w:pBdr><w:spacing w:before="60" w:after="60"/>'
      foreach ($cl in $code) {
        $runs = '<w:r><w:rPr><w:rFonts w:ascii="Consolas" w:hAnsi="Consolas"/><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve">' + (Esc $cl) + '</w:t></w:r>'
        [void]$sb.AppendLine((Para $runs $pPr))
      }
      continue
    }

    # 表格
    if ($l -match '^\s*\|' -and ($i + 1) -lt $lines.Count -and $lines[$i + 1] -match '^\s*\|[\s:\-\|]+\|?\s*$') {
      $rows = @()
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*\|') { $rows += $lines[$i]; $i++ }

      $bd = '<w:tblBorders><w:top w:val="single" w:sz="4" w:color="8FAACB"/><w:left w:val="single" w:sz="4" w:color="8FAACB"/><w:bottom w:val="single" w:sz="4" w:color="8FAACB"/><w:right w:val="single" w:sz="4" w:color="8FAACB"/><w:insideH w:val="single" w:sz="4" w:color="B4C6E0"/><w:insideV w:val="single" w:sz="4" w:color="B4C6E0"/></w:tblBorders>'
      [void]$sb.AppendLine('<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/>' + $bd + '<w:tblCellMar><w:left w:w="80" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tblCellMar></w:tblPr>')

      $hdr = ($rows[0].Trim().Trim('|') -split '\|') | ForEach-Object { $_.Trim() }
      [void]$sb.AppendLine('<w:tr><w:trPr><w:tblHeader/></w:trPr>')
      foreach ($h in $hdr) {
        $runs = '<w:r><w:rPr><w:b/><w:sz w:val="18"/></w:rPr><w:t xml:space="preserve">' + (Esc $h) + '</w:t></w:r>'
        [void]$sb.AppendLine('<w:tc><w:tcPr><w:shd w:val="clear" w:color="auto" w:fill="DCE6F2"/></w:tcPr>' + (Para $runs '<w:spacing w:before="40" w:after="40"/>') + '</w:tc>')
      }
      [void]$sb.AppendLine('</w:tr>')

      for ($r = 2; $r -lt $rows.Count; $r++) {
        $cells = ($rows[$r].Trim().Trim('|') -split '\|')
        [void]$sb.AppendLine('<w:tr>')
        foreach ($c in $cells) {
          [void]$sb.AppendLine('<w:tc>' + (Para (Runs $c.Trim()) '<w:spacing w:before="40" w:after="40"/>') + '</w:tc>')
        }
        [void]$sb.AppendLine('</w:tr>')
      }
      [void]$sb.AppendLine('</w:tbl>')
      [void]$sb.AppendLine((Para '' '<w:spacing w:before="0" w:after="0"/>'))
      continue
    }

    # 标题
    if ($l -match '^(#{1,6})\s+(.*)$') {
      [void]$sb.AppendLine((HeadingXml $matches[1].Length $matches[2]))
      $i++; continue
    }

    # 分隔线
    if ($l -match '^\s*---+\s*$') {
      [void]$sb.AppendLine((Para '' '<w:pBdr><w:bottom w:val="single" w:sz="6" w:space="1" w:color="CCCCCC"/></w:pBdr><w:spacing w:before="120" w:after="120"/>'))
      $i++; continue
    }

    # 引用
    if ($l -match '^\s*>\s?(.*)$') {
      $buf = @()
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*>\s?(.*)$') { $buf += $matches[1]; $i++ }
      $pPr = '<w:shd w:val="clear" w:color="auto" w:fill="F4F7FC"/><w:pBdr><w:left w:val="single" w:sz="18" w:space="6" w:color="8FAACB"/></w:pBdr><w:spacing w:before="80" w:after="80"/><w:ind w:left="200"/>'
      [void]$sb.AppendLine((Para (Runs ($buf -join ' ')) $pPr))
      continue
    }

    # 无序列表 / 任务列表
    if ($l -match '^\s*[-*]\s+(.*)$') {
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*[-*]\s+(.*)$') {
        $txt = $matches[1]
        $mark = '• '
        if ($txt -match '^\[ \]\s*(.*)$') { $mark = [char]0x2610 + ' '; $txt = $matches[1] }
        elseif ($txt -match '^\[x\]\s*(.*)$') { $mark = [char]0x2611 + ' '; $txt = $matches[1] }
        $runs = '<w:r><w:t xml:space="preserve">' + (Esc $mark) + '</w:t></w:r>' + (Runs $txt)
        [void]$sb.AppendLine((Para $runs '<w:ind w:left="420" w:hanging="200"/><w:spacing w:before="30" w:after="30"/>'))
        $i++
      }
      continue
    }

    # 有序列表
    if ($l -match '^\s*\d+\.\s+(.*)$') {
      $n = 1
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*\d+\.\s+(.*)$') {
        $runs = '<w:r><w:t xml:space="preserve">' + $n + '. </w:t></w:r>' + (Runs $matches[1])
        [void]$sb.AppendLine((Para $runs '<w:ind w:left="420" w:hanging="200"/><w:spacing w:before="30" w:after="30"/>'))
        $n++; $i++
      }
      continue
    }

    if ($l -match '^\s*$') { $i++; continue }

    [void]$sb.AppendLine((Para (Runs $l) '<w:spacing w:before="40" w:after="40"/>'))
    $i++
  }

  $bodyXml = $sb.ToString()

  $docXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" ' +
  'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><w:body>' +
  $bodyXml +
  '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="851" w:footer="992" w:gutter="0"/></w:sectPr>' +
  '</w:body></w:document>'

  $stylesXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">' +
  '<w:docDefaults><w:rPrDefault><w:rPr>' +
  '<w:rFonts w:ascii="微软雅黑" w:eastAsia="微软雅黑" w:hAnsi="微软雅黑"/>' +
  '<w:sz w:val="21"/><w:szCs w:val="21"/></w:rPr></w:rPrDefault>' +
  '<w:pPrDefault><w:pPr><w:spacing w:line="300" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>' +
  '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>' +
  '</w:styles>'

  $ctXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' +
  '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>' +
  '<Default Extension="xml" ContentType="application/xml"/>' +
  '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>' +
  '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>' +
  '</Types>'

  $relsXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
  '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>' +
  '</Relationships>'

  $docRelsXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
  '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>' +
  '</Relationships>'

  if (Test-Path $outPath) { Remove-Item $outPath -Force }
  $zip = [System.IO.Compression.ZipFile]::Open($outPath, 'Create')
  try {
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $entries = [ordered]@{
      '[Content_Types].xml'         = $ctXml
      '_rels/.rels'                 = $relsXml
      'word/document.xml'           = $docXml
      'word/styles.xml'             = $stylesXml
      'word/_rels/document.xml.rels' = $docRelsXml
    }
    foreach ($k in $entries.Keys) {
      $e = $zip.CreateEntry($k, [System.IO.Compression.CompressionLevel]::Optimal)
      $s = $e.Open()
      $bytes = $utf8.GetBytes($entries[$k])
      $s.Write($bytes, 0, $bytes.Length)
      $s.Dispose()
    }
  }
  finally { $zip.Dispose() }

  $size = [math]::Round((Get-Item $outPath).Length / 1KB, 1)
  Write-Host "OK -> $outPath  ($size KB)"
}
