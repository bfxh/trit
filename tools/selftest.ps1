#requires -Version 6.0
# 这是一个版本闸，不是一个偏好。Windows PowerShell 5.1 会把 UTF-8 当 ANSI 解码，
# 读和写都坏；它的 ConvertTo-Json 也没有转义选项。让它在入口处报错，比让它安静地
# 产出坏数据便宜得多。bash 入口是默认路径：tools/*.sh
# selftest: prove the safety tooling actually fails when it should.
#
#   pwsh tools/selftest.ps1
#
# Every case here exists because a tool can be "green" for the wrong reason. A guard that
# never fires is indistinguishable from a guard that is always right -- unless you break
# something on purpose and watch it fire. The fixtures are built from scratch in a temp
# directory so the real repo is never touched.

param([string]$Work = (Join-Path $env:TEMP ('costselftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))))

$ErrorActionPreference = 'Stop'
# 控制台编码闸：中文 Windows 的 OEM 页是 936(GBK)，管道里的中文断言靠运气——
# 子进程按 locale 写、PowerShell 按 [Console]::OutputEncoding 读，两边不一致就 mojibake 伪红。
# 双侧钉死 UTF-8：本进程的读和写，加上 Python 子进程的写（PYTHONUTF8/PYTHONIOENCODING）。
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'
# 夹具里的被测命令会 import 被测包，Python 默认在源码旁写 __pycache__；journal 的跳过规则只看
# 顶层目录（tools/journal.py::walk_files），嵌套 pycache 就被算成未声明变更——AL36 一类断言于是
# 跟着本机是否写字节码变红绿。钉死它，夹具与本机 site 设置无关。
$env:PYTHONDONTWRITEBYTECODE = '1'
$repo = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$tools = Join-Path $repo 'tools'
New-Item -ItemType Directory -Force -Path $Work | Out-Null

$passed = 0
$failed = 0

function Assert-True([bool]$cond, [string]$name, [string]$detail) {
    if ($cond) { "  PASS  $name"; $script:passed++ }
    else { "  FAIL  $name  ($detail)"; $script:failed++ }
}

# `python`/`python3` can be PowerShell aliases on Windows. Get-Command().Source is
# empty for an alias, which used to fall through to the `py` launcher (a different
# interpreter that may not have openpyxl). Resolve the alias definition to the real
# executable so every block uses the same interpreter.
function Resolve-Python([string]$name) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if (-not $cmd) { return $null }
    if ($cmd.CommandType -eq 'Alias' -and $cmd.Definition) {
        $def = $cmd.Definition
        if ($def -match '^\s*"([^"]+)"') { return $matches[1] }
        return $def
    }
    return $cmd.Source
}

function New-File([string]$path, [string]$content) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) | Out-Null
    [IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
}

# 跑完落盘：汇总行 + UTC 时间戳写进 .agent/last-selftest.json（gitignore，不进公开树）。
# doctor 的 selftest 面只读这份记录（doctor 不自己跑 selftest）；AI 组用同一函数做
# 落盘往返，保证写与读同源。汇总串刻意不含 work 目录——本机路径不留痕（L93/L107 同族纪律）。
function Write-SelftestRecord([string]$Root, [int]$Passed, [int]$Failed, [int]$Skipped) {
    $dir = Join-Path $Root '.agent'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $rec = [ordered]@{
        tool = 'selftest'; at = $at; passed = $Passed; failed = $Failed; skipped = $Skipped
        summary = ('selftest: passed={0} failed={1} skipped={2}' -f $Passed, $Failed, $Skipped)
    }
    $line = $rec | ConvertTo-Json -Compress
    [IO.File]::WriteAllText((Join-Path $dir 'last-selftest.json'), ($line + "`n"),
        (New-Object System.Text.UTF8Encoding($false)))
}


# 自测按段落拆到 tools/selftest/ 下；dot-source 保持同一作用域，$passed/$failed/$skipped 与夹具变量继续共享。
$selftestRelParts = @('selftest/a-p.ps1', 'selftest/q-z.ps1', 'selftest/aa-ad.ps1', 'selftest/ae-af.ps1', 'selftest/ag-ah.ps1', 'selftest/ai-aj.ps1', 'selftest/ak.ps1', 'selftest/al.ps1', 'selftest/st-sv.ps1')
$selftestSource = (Get-Content -LiteralPath $PSCommandPath -Raw) + "`n" + (($selftestRelParts | ForEach-Object { Get-Content -LiteralPath (Join-Path $PSScriptRoot $_) -Raw }) -join "`n")
foreach ($selftestRelPart in $selftestRelParts) { . (Join-Path $PSScriptRoot $selftestRelPart) }

"selftest: passed=$passed failed=$failed skipped=$skipped  (work dir: $Work)"
Write-SelftestRecord -Root $repo -Passed $passed -Failed $failed -Skipped $skipped
if ($failed -gt 0) { exit 1 }
exit 0
