# md2docx.ps1 —— 把 Markdown 转成 Word (.docx)
# 依赖：本机已安装 Microsoft Word（用 Word 引擎转换，表格/中文/字号都稳）
#
# 用法（在会话里执行，绕开脚本执行策略限制）：
#   Invoke-Expression (Get-Content .\tools\md2docx.ps1 -Raw)
#   Convert-MdToDocx "09_原理图审阅报告.md" "09_原理图审阅报告.docx"

function Convert-MdToDocx {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][string]$In,
    [string]$Out
  )

  $ErrorActionPreference = 'Stop'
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

  function Inline([string]$s) {
    $t = Esc $s
    $t = [regex]::Replace($t, '`([^`]+)`', '<code>$1</code>')
    $t = [regex]::Replace($t, '\*\*([^*]+)\*\*', '<strong>$1</strong>')
    $t = $t -replace '\[ \]', '&#9744;'
    $t = $t -replace '\[x\]', '&#9745;'
    return $t
  }

  $lines = Get-Content $inPath -Encoding UTF8
  $body = New-Object System.Text.StringBuilder
  $i = 0

  while ($i -lt $lines.Count) {
    $l = $lines[$i]

    if ($l -match '^\s*```') {
      $i++
      $buf = @()
      while ($i -lt $lines.Count -and $lines[$i] -notmatch '^\s*```') { $buf += (Esc $lines[$i]); $i++ }
      $i++
      [void]$body.AppendLine('<pre><code>' + ($buf -join "`r`n") + '</code></pre>')
      continue
    }

    if ($l -match '^\s*\|' -and ($i + 1) -lt $lines.Count -and $lines[$i + 1] -match '^\s*\|[\s:\-\|]+\|?\s*$') {
      $rows = @()
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*\|') { $rows += $lines[$i]; $i++ }
      $hdr = ($rows[0].Trim().Trim('|') -split '\|') | ForEach-Object { $_.Trim() }
      [void]$body.AppendLine('<table><tr>')
      foreach ($h in $hdr) { [void]$body.AppendLine('<th>' + (Inline $h) + '</th>') }
      [void]$body.AppendLine('</tr>')
      for ($r = 2; $r -lt $rows.Count; $r++) {
        $cells = ($rows[$r].Trim().Trim('|') -split '\|')
        [void]$body.AppendLine('<tr>')
        foreach ($c in $cells) { [void]$body.AppendLine('<td>' + (Inline ($c.Trim())) + '</td>') }
        [void]$body.AppendLine('</tr>')
      }
      [void]$body.AppendLine('</table>')
      continue
    }

    if ($l -match '^(#{1,6})\s+(.*)$') {
      $lv = $matches[1].Length
      [void]$body.AppendLine("<h$lv>" + (Inline $matches[2]) + "</h$lv>")
      $i++; continue
    }

    if ($l -match '^\s*---+\s*$') { [void]$body.AppendLine('<hr/>'); $i++; continue }

    if ($l -match '^\s*>\s?(.*)$') {
      $buf = @()
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*>\s?(.*)$') { $buf += $matches[1]; $i++ }
      [void]$body.AppendLine('<blockquote>' + (Inline ($buf -join ' ')) + '</blockquote>')
      continue
    }

    if ($l -match '^\s*[-*]\s+(.*)$') {
      [void]$body.AppendLine('<ul>')
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*[-*]\s+(.*)$') {
        [void]$body.AppendLine('<li>' + (Inline $matches[1]) + '</li>'); $i++
      }
      [void]$body.AppendLine('</ul>')
      continue
    }

    if ($l -match '^\s*\d+\.\s+(.*)$') {
      [void]$body.AppendLine('<ol>')
      while ($i -lt $lines.Count -and $lines[$i] -match '^\s*\d+\.\s+(.*)$') {
        [void]$body.AppendLine('<li>' + (Inline $matches[1]) + '</li>'); $i++
      }
      [void]$body.AppendLine('</ol>')
      continue
    }

    if ($l -match '^\s*$') { $i++; continue }

    [void]$body.AppendLine('<p>' + (Inline $l) + '</p>')
    $i++
  }

  $css = @'
<style>
body { font-family:"微软雅黑","Microsoft YaHei",sans-serif; font-size:10.5pt; line-height:1.6; }
h1 { font-size:18pt; color:#1F3864; border-bottom:2px solid #1F3864; padding-bottom:4px; }
h2 { font-size:14pt; color:#1F3864; margin-top:18px; border-bottom:1px solid #C9D5E8; }
h3 { font-size:12pt; color:#2E5496; margin-top:14px; }
h4 { font-size:11pt; color:#2E5496; }
table { border-collapse:collapse; width:100%; margin:8px 0; font-size:9.5pt; }
th { background:#DCE6F2; border:1px solid #8FAACB; padding:5px; text-align:left; }
td { border:1px solid #B4C6E0; padding:5px; vertical-align:top; }
code { font-family:Consolas,"Courier New",monospace; background:#F2F2F2; font-size:9pt; }
pre { background:#F7F7F7; border:1px solid #DDD; padding:8px; font-size:9pt; }
blockquote { border-left:4px solid #8FAACB; background:#F4F7FC; padding:6px 10px; margin:8px 0; }
li { margin:3px 0; }
strong { color:#C00000; }
hr { border:0; border-top:1px solid #CCC; margin:12px 0; }
</style>
'@

  $html = '<html><head><meta charset="utf-8"/>' + $css + '</head><body>' + $body.ToString() + '</body></html>'

  $tmpHtml = [System.IO.Path]::ChangeExtension($inPath, '.tmp.html')
  [System.IO.File]::WriteAllText($tmpHtml, $html, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "HTML 已生成: $tmpHtml"

  $word = $null
  try {
    $word = New-Object -ComObject Word.Application
    $word.Visible = $false
    $word.DisplayAlerts = 0
    $doc = $word.Documents.Open($tmpHtml, $false, $false)
    if (Test-Path $outPath) { Remove-Item $outPath -Force }
    $doc.SaveAs2($outPath, 16)
    $doc.Close(0)
    Write-Host "已生成: $outPath"
  }
  finally {
    if ($word) { $word.Quit(); [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) }
    if (Test-Path $tmpHtml) { Remove-Item $tmpHtml -Force }
  }
}
