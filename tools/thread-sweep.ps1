# =============================================================================
#  thread-sweep.ps1 —— trit-ops `bench --stream` 线程数扫描（可复跑）
#  用途：把 1,2,4,8,10,12,14,16,18,20 线程各跑一遍，出「线程 × 内核 × 倍数」一张表
#  说明：每个线程数都是一个独立进程；同一进程内用 --rounds 轮转（bench 自己会把
#        7 个内核在每轮里各测一遍），中位数摊平位置偏差。绝对 GMAC/s 受机器负载
#        影响很大（本机观察 ±30%），所以表里同时给出「相对 f32」——同一轮里算出来的
#        比值比绝对值稳。
#
#  用法：
#    pwsh -File thread-sweep.ps1 -Bench D:\cargo-target\trit-r6\release\bench.exe
#    pwsh -File thread-sweep.ps1 -Bench <path> -Threads 1,2,4,8,16 -Rounds 5
# =============================================================================
param(
    [Parameter(Mandatory)] [string]$Bench,
    [string]$Threads = '1,2,4,8,10,12,14,16,18,20',
    [int]$Rounds = 3,
    [int]$Iters = 3,
    [string]$OutDir = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Bench)) { throw "找不到 bench 二进制：$Bench（先 cargo build --release -p trit-ops --features bench-tools --bin bench）" }

function Get-Load {
    # 跨平台：Windows 用 CIM，Linux 用 /proc/loadavg 折算成百分比；取不到返回 -1
    try {
        if ($IsWindows) {
            return (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
        }
        if (Test-Path '/proc/loadavg') {
            $l = (Get-Content '/proc/loadavg') -split '\s+'
            $cores = [Environment]::ProcessorCount
            return [math]::Round([double]$l[0] / $cores * 100)
        }
    } catch { }
    return -1
}

function Parse-Bench([string]$text) {
    $res = @{}
    foreach ($line in ($text -split "`r?`n")) {
        if ($line -notmatch '^\S.*\d+\.\d+\s+\d+\.\d+\s+\d+\.\d+\s+\d+\.\d+x') { continue }
        $f = $line -split '\s{2,}'
        if ($f.Count -lt 5) { continue }
        $name = $f[0].Trim()
        # 有些行名后面跟着单位列（f32 后面是 "(4 B)"），所以 gmac / rel 的列号要按是否多一列来定
        $off = if ($f[1] -like '(*') { 1 } else { 0 }
        $gmac = [double]$f[2 + $off]      # ns/gemv 之后那列
        $rel = [double](($f[4 + $off] -replace 'x$', ''))
        $res[$name] = [pscustomobject]@{ gmac = $gmac; rel = $rel }
    }
    $res
}
function Get-BenchCell($map, [string]$prefix) {
    foreach ($k in $map.Keys) { if ($k -like "$prefix*") { return $map[$k] } }
    return [pscustomobject]@{ gmac = $null; rel = $null }
}

$rows = [System.Collections.Generic.List[object]]::new()
$rawDir = Join-Path $OutDir 'sweep-raw'
if (-not (Test-Path $rawDir)) { $null = New-Item -ItemType Directory -Path $rawDir }

foreach ($t in ($Threads -split ',')) {
    $n = [int]$t.Trim()
    $loadBefore = Get-Load
    $out = & $Bench --stream --threads $n --rounds $Rounds --iters $Iters 2>&1 | Out-String
    $loadAfter = Get-Load
    Set-Content -LiteralPath (Join-Path $rawDir ("t{0}.txt" -f $n)) -Value $out -Encoding utf8
    $p = Parse-Bench $out
    $cF32 = Get-BenchCell $p 'f32'
    $cF16 = Get-BenchCell $p 'f16'
    $cQ4 = Get-BenchCell $p 'Q4_0'
    $cMask = Get-BenchCell $p 'trit 双导轨掩码'
    $cTryte = Get-BenchCell $p 'trit tryte 查表'
    $cAuto = Get-BenchCell $p 'trit 自动选核'
    $row = [pscustomobject]@{
        threads = $n; load_before = $loadBefore; load_after = $loadAfter
        f32 = $cF32.gmac; f16 = $cF16.gmac; q4 = $cQ4.gmac
        mask = $cMask.gmac; tryte = $cTryte.gmac; auto = $cAuto.gmac
        mask_x = $cMask.rel; tryte_x = $cTryte.rel; auto_x = $cAuto.rel
    }
    $rows.Add($row)
    "  threads={0,-3} load {1}%->{2}%  f32={3,6:N2}  mask={4,6:N1} ({5:N1}x)  tryte={6,6:N1} ({7:N1}x)  auto={8,6:N1} ({9:N1}x)" -f `
        $n, $loadBefore, $loadAfter, $row.f32, $row.mask, $row.mask_x, $row.tryte, $row.tryte_x, $row.auto, $row.auto_x
}

$csv = Join-Path $OutDir 'thread-sweep.csv'
$rows | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding utf8

# ---- Markdown 表 ----
$md = [Text.StringBuilder]::new()
$sb = $md
$host_cores = [Environment]::ProcessorCount
[void]$md.AppendLine('| 线程 | f32 GMAC/s | 掩码 GMAC/s | 掩码 ×f32 | tryte GMAC/s | tryte ×f32 | 自动选核 GMAC/s | 自动 ×f32 | 负载 |')
[void]$md.AppendLine('|---:|---:|---:|---:|---:|---:|---:|---:|---:|')
foreach ($r in $rows) {
    [void]$md.AppendLine(('| {0} | {1:N2} | {2:N1} | **{3:N1}x** | {4:N1} | {5:N1}x | {6:N1} | {7:N1}x | {8}%/{9}% |' -f `
            $r.threads, $r.f32, $r.mask, $r.mask_x, $r.tryte, $r.tryte_x, $r.auto, $r.auto_x, $r.load_before, $r.load_after))
}
$best = $rows | Sort-Object -Property mask -Descending | Select-Object -First 1
[void]$md.AppendLine('')
[void]$md.AppendLine(('本机逻辑核 = {0}；上表为 131072×1024 流式（内存墙）、每格 {1} 轮 × {2} 次中位数；峰值出现在 {3} 线程（掩码 {4:N1} GMAC/s，{5:N1}× f32）。' -f `
        $host_cores, $Rounds, $Iters, $best.threads, $best.mask, $best.mask_x))
[void]$md.AppendLine('')
[void]$md.AppendLine('> 绝对 GMAC/s 受负载影响明显（本机实测 ±30%），跨机器/跨时段请只比「×f32」列；倍数与核数、缓存、内存带宽都有关，不是代码常数。')

$mdPath = Join-Path $OutDir 'thread-sweep.md'
[IO.File]::WriteAllText($mdPath, $md.ToString(), [Text.UTF8Encoding]::new($false))

"csv -> $csv"
"md  -> $mdPath"
$md.ToString()