# gh_push.ps1 —— 用 GitHub API 提交（替代 git push）
#
# 用法：
#   Invoke-Expression (Get-Content .\tools\gh_push.ps1 -Raw -Encoding UTF8)
#   Sync-GitHub -Repo "jyao-lin/lanyaxiaoche" -Message "feat: xxx"
#   Sync-GitHub -Repo "jyao-lin/lanyaxiaoche" -Message "..." -DryRun    # 只看会改什么
#
# 凭据：自动从 Windows 凭据管理器取（git credential fill），用完即删临时文件，不打印

function Sync-GitHub {
    param(
        [Parameter(Mandatory = $true)][string]$Repo,
        [Parameter(Mandatory = $true)][string]$Message,
        [string]$RepoDir = "C:\Users\26332\Desktop\蓝牙小车\repo",
        [string]$Branch = "main",
        [string]$ToolsDir = ".\tools",
        [string[]]$Files,
        [switch]$DryRun
    )

    $ErrorActionPreference = 'Stop'

    # 找 python。
    # ⚠️ 坑：Windows 自带一个 App 执行别名 %LOCALAPPDATA%\Microsoft\WindowsApps\python.exe，
    #    它在 PATH 上、Test-Path 也为真，但运行起来只会弹 Microsoft Store 并返回退出码 9009。
    #    所以不能只看"找不找得到"，必须真的试跑一次，谁能跑通用谁。
    $cands = New-Object System.Collections.ArrayList
    [void]$cands.Add("C:\Users\26332\.platformio\penv\Scripts\python.exe")
    $miseRoot = "C:\Users\26332\AppData\Roaming\CherryStudio\Toolchain\mise\installs\python"
    if (Test-Path $miseRoot) {
        Get-ChildItem $miseRoot -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending |
            ForEach-Object { [void]$cands.Add((Join-Path $_.FullName "python.exe")) }
    }
    $g = Get-Command python -ErrorAction SilentlyContinue
    if ($g -and $g.Source -notlike "*WindowsApps*") { [void]$cands.Add($g.Source) }

    $py = $null
    foreach ($cand in $cands) {
        if (-not (Test-Path $cand)) { continue }
        $ok = $false
        try {
            & $cand -c "pass" *> $null
            $ok = ($LASTEXITCODE -eq 0)
        } catch {
            $ok = $false
        }
        if ($ok) { $py = $cand; break }
        Write-Host "  (跳过不可用的 python: $cand)"
    }
    if (-not $py) { throw "找不到可用的 python（系统里只有 Microsoft Store 的假 python，请先装一个真 Python）" }
    Write-Host "python: $py"

    $git = "C:\yao\Cherry Studio\resources\app.asar.unpacked\resources\binaries\win32-x64\git\cmd\git.exe"
    if (-not (Test-Path $git)) { $git = (Get-Command git -ErrorAction SilentlyContinue).Source }
    if (-not (Test-Path $git)) { throw "找不到 git（取凭据用）" }

    $tmp = Join-Path $env:TEMP ("ghcred_" + [guid]::NewGuid().ToString("N") + ".txt")
    $in = "$tmp.in"
    try {
        "protocol=https`nhost=github.com`n" | Out-File $in -Encoding ascii
        $env:GIT_TERMINAL_PROMPT = "0"
        $p = Start-Process -FilePath $git -ArgumentList 'credential','fill' `
            -RedirectStandardInput $in -RedirectStandardOutput $tmp -NoNewWindow -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "取凭据失败（GCM 里没有 github.com 的凭据）" }

        $token = $null
        foreach ($line in Get-Content $tmp -Encoding UTF8) {
            if ($line.StartsWith("password=")) { $token = $line.Substring(9).Trim() }
        }
        if (-not $token) { throw "凭据里没有 password 字段" }
        $env:GH_TOKEN = $token

        $script = (Resolve-Path (Join-Path $ToolsDir "gh_push.py")).Path
        $argsList = @($script, $Repo, $Branch, $Message, "--repo-dir", $RepoDir)
        if ($DryRun) { $argsList += "--dry-run" }

        $outFile = "$tmp.out"
        $errFile = "$tmp.err"
        $proc = Start-Process -FilePath $py -ArgumentList $argsList -NoNewWindow -Wait -PassThru `
            -RedirectStandardOutput $outFile -RedirectStandardError $errFile
        Get-Content $outFile -Encoding UTF8 -ErrorAction SilentlyContinue
        $err = Get-Content $errFile -Encoding UTF8 -ErrorAction SilentlyContinue
        if ($err) { Write-Host $err }
        Remove-Item $outFile, $errFile -Force -ErrorAction SilentlyContinue
        if ($proc.ExitCode -ne 0) { throw "同步失败（退出码 $($proc.ExitCode)）" }
    }
    finally {
        Remove-Item $tmp, $in -Force -ErrorAction SilentlyContinue
        Remove-Item Env:\GH_TOKEN -ErrorAction SilentlyContinue
    }
}
