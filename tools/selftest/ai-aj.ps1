"== AI. doctor: 项目自感知快照 -- 聚合有出处的证据面，不是闸 =="
# doctor 读的是落盘证据：selftest 汇总记录（本文件尾部写入）、台账固化列 vs selftest
# 断言号（双向对账：台账声称的断言号必须真实存在；selftest 引用的 L 号必须还在台账里）、
# registry 可跑性、欠账+git、privacy/docs 门。任何一面 FAIL 都不改变 doctor 的退出码——
# 它是观测面，判定闸在 policy/constraints。台账回归清点的真实缺口数记录在 docs/ERRORS.md L118。
$aiPy = $null
foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
    if (-not $c) { continue }
    $aiSrc = Resolve-Python $c
    if (-not $aiSrc) { continue }
    if ((& $aiSrc -c 'print(1)' 2>$null) -eq '1') { $aiPy = $aiSrc; break }
}

# 主入口是 Rust `trit-doctor`（crates/trit-doctor）；Python `tools/doctor.py` 只作
# reference oracle。这里优先解析并构建 release 二进制；没有 cargo / 构建失败时退回
# Python，AI 断言语义保持不变——但正常开发机上必须验证主入口。
$aiRs = $null
$aiCargo = (Get-Command cargo -ErrorAction SilentlyContinue).Source
if (-not $aiCargo) {
    $cargoHome = if ($env:CARGO_HOME) { $env:CARGO_HOME }
        elseif ($env:USERPROFILE) { Join-Path $env:USERPROFILE '.cargo' }
        elseif ($env:HOME) { Join-Path $env:HOME '.cargo' } else { $null }
    if ($cargoHome) {
        $cargoLeaf = if ($IsWindows) { 'bin\cargo.exe' } else { 'bin/cargo' }
        $cargoCand = Join-Path $cargoHome $cargoLeaf
        if (Test-Path -LiteralPath $cargoCand) { $aiCargo = $cargoCand }
    }
}
if ($aiCargo) {
    $aiMetaText = (& $aiCargo metadata --format-version 1 --no-deps 2>$null) -join "`n"
    if ($LASTEXITCODE -eq 0 -and $aiMetaText) {
        $aiTarget = ($aiMetaText | ConvertFrom-Json).target_directory
        $aiCandidate = if ($IsWindows) {
            Join-Path $aiTarget 'release\trit-doctor.exe'
        } else {
            Join-Path $aiTarget 'release/trit-doctor'
        }
        $aiOldWrap = $env:RUSTC_WRAPPER
        if (-not (Get-Command sccache -ErrorAction SilentlyContinue)) { $env:RUSTC_WRAPPER = '' }
        & $aiCargo build --release -p trit-doctor --quiet 2>&1 | Out-Null
        $aiBuildCode = $LASTEXITCODE
        $env:RUSTC_WRAPPER = $aiOldWrap
        if ($aiBuildCode -eq 0 -and (Test-Path -LiteralPath $aiCandidate)) { $aiRs = $aiCandidate }
    }
}
$aiTotal = 39
if (-not $aiPy) {
    "  SKIP  AI0 找不到可用的 Python（AI 夹具需要），跳过 doctor 检查"
    $skipped += $aiTotal
} else {
    if ($aiCargo) {
        Assert-True ($null -ne $aiRs) 'AI0 主入口：cargo 可用时 trit-doctor 必须构建成功' `
            'cargo build --release -p trit-doctor 失败，已回退 Python reference'
    } else {
        "  SKIP  AI0 无 cargo，doctor 走 Python reference"
        $skipped++
    }
    $aiEnc = New-Object System.Text.UTF8Encoding($false)
    $aiDocRoot = Join-Path $Work 'ai-doctor'
    $aiG = Join-Path $aiDocRoot 'g-clean'
    $aiD = Join-Path $aiDocRoot 'd-debt'
    $aiX = Join-Path $aiDocRoot 'x-ghost'
    $aiF = Join-Path $aiDocRoot 'f-record'
    $aiP = Join-Path $aiDocRoot 'p-gates'
    # 夹具 selftest 基础内容只含 W13/W14；反漂移夹具（$aiX 专用）才引用一个 fixture 台账里
    # 不存在的 L 号——用运行期拼接写出 'L77'，真 selftest.ps1 源码里不出现该字面量，
    # 真仓反向对账不会把它当成真的引用（L106 同法）。
    $aiSelfFx = ("Assert-True (`$true) 'W13 sample pin' ''`n" +
                 "Assert-True (`$true) 'W14 sample pin two' ''`n")
    $aiSelfFxDrift = ($aiSelfFx + "# reverse pin: docs/ERRORS.md L" + "77`n")
    function New-AiRoot([string]$root) {
        New-Item -ItemType Directory -Force -Path $root | Out-Null
    }
    function New-AiLedgerRoot([string]$root, [string]$ledgerBody, [string]$registryJson) {
        New-Item -ItemType Directory -Force -Path `
            (Join-Path $root 'docs'), (Join-Path $root 'tools'), (Join-Path $root '.agent\checks') | Out-Null
        [IO.File]::WriteAllText((Join-Path $root 'docs\ERRORS.md'), $ledgerBody, $script:aiEnc)
        [IO.File]::WriteAllText((Join-Path $root 'tools\selftest.ps1'), $script:aiSelfFx, $script:aiEnc)
        if ($registryJson) {
            [IO.File]::WriteAllText((Join-Path $root '.agent\checks\registry.json'),
                ($registryJson + "`n"), $script:aiEnc)
        }
    }
    function Invoke-AiDoctor([string]$root, [switch]$Refresh) {
        $cliArgs = @('--root', $root, '--json')
        if ($Refresh) { $cliArgs += '--refresh' }
        if ($script:aiRs) {
            return @(& $script:aiRs @cliArgs 2>&1)
        }
        return @(& $script:aiPy (Join-Path $script:tools 'doctor.py') @cliArgs 2>&1)
    }
    function Get-AiFace($doc, [string]$name) {
        return @($doc.faces | Where-Object { $_.face -eq $name })[0]
    }

    # 三种台账形态：无债务 / 有债务 / 断言号被删（任务要求的形态各验一次）
    $aiLedGood = @(
        '# fixture: clean ledger', '',
        '## A. fixture', '',
        '| # | a | b | c | pin |',
        '|---|---|---|---|---|',
        '| L01 | x | y | z | W13 |',
        '| L02 | x | y | z | W14 |') -join "`n"
    $aiLedDebt = @(
        '# fixture: debt ledger', '',
        '## A. fixture', '',
        '| # | a | b | c | pin |',
        '|---|---|---|---|---|',
        '| L01 | x | y | z | - |',
        '| L02 | x | y | z | N 组 |', '',
        '## D. fixture backlog', '',
        '| # | debt | now | plan |',
        '|---|---|---|---|',
        '| L37 | x | y | z |') -join "`n"
    $aiLedGhost = @(
        '# fixture: ghost ledger', '',
        '## A. fixture', '',
        '| # | a | b | c | pin |',
        '|---|---|---|---|---|',
        '| L01 | x | y | z | W99 |',
        '| L02 | x | y | z | C999 |') -join "`n"

    New-AiRoot $aiF | Out-Null
    New-AiLedgerRoot $aiG $aiLedGood '[{"id":"C901","kind":"require","scope":["docs/ERRORS.md"]}]'
    New-AiLedgerRoot $aiD $aiLedDebt ('[{"id":"C901","kind":"require","scope":["docs/ERRORS.md"]},' +
        '{"id":"C902","kind":"cmd","run":"ai-missing-cmd-xyz --flag"}]')
    New-AiLedgerRoot $aiX $aiLedGhost '[{"id":"C901","kind":"require","scope":["docs/ERRORS.md"]}]'
    # $aiX 专用：selftest 引用 fixture 台账里不存在的 L 号 → 反向漂移（AI9）
    [IO.File]::WriteAllText((Join-Path $aiX 'tools\selftest.ps1'), $aiSelfFxDrift, $aiEnc)

    # --- UNAVAILABLE 形态：空根，什么证据都没有，六个面全部如实缺席 ---
    $aiE = Join-Path $aiDocRoot 'e-empty'
    New-AiRoot $aiE | Out-Null
    $aiOut1 = Invoke-AiDoctor $aiE
    $aiExit1 = $LASTEXITCODE
    $aiDoc1 = ($aiOut1 -join "`n") | ConvertFrom-Json
    Assert-True ($aiExit1 -eq 0 -and $null -ne $aiDoc1.faces) 'AI1 空根：exit=0 且 JSON 可解析（缺证据不崩）' "exit=$aiExit1"
    $aiUnav = @($aiDoc1.faces | Where-Object { $_.status -eq 'UNAVAILABLE' })
    Assert-True (@($aiDoc1.faces).Count -eq 7 -and $aiUnav.Count -eq 7) 'AI1b 空根：七面全部 UNAVAILABLE（缺出处不许冒充绿）' (($aiDoc1.faces | ForEach-Object { "$($_.face)=$($_.status)" }) -join ',')
    $aiSelf1 = Get-AiFace $aiDoc1 'selftest'
    Assert-True ($aiSelf1.detail -match 'rerun') 'AI2 selftest 面缺记录时点名重跑命令' $aiSelf1.detail

    # --- last-selftest.json 落盘往返：写入用与文件尾部同一个函数（写读同源） ---
    Write-SelftestRecord -Root $aiG -Passed 447 -Failed 0 -Skipped 3
    $aiOutG = Invoke-AiDoctor $aiG
    $aiExitG = $LASTEXITCODE
    $aiDocG = ($aiOutG -join "`n") | ConvertFrom-Json
    $aiSelfG = Get-AiFace $aiDocG 'selftest'
    Assert-True ($aiExitG -eq 0 -and $aiSelfG.status -eq 'OK' -and
        $aiSelfG.detail -match 'passed=447 failed=0' -and $aiSelfG.evidence -match 'last-selftest\.json') `
        'AI3 落盘往返：Write-SelftestRecord 写入后 doctor 读回计数与证据指针' ("exit=$aiExitG $($aiSelfG.status) $($aiSelfG.detail)")

    Write-SelftestRecord -Root $aiF -Passed 4 -Failed 3 -Skipped 0
    $aiOutF = Invoke-AiDoctor $aiF
    $aiExitF = $LASTEXITCODE
    $aiDocF = ($aiOutF -join "`n") | ConvertFrom-Json
    $aiSelfF = Get-AiFace $aiDocF 'selftest'
    Assert-True ($aiSelfF.status -eq 'FAIL' -and $aiExitF -eq 0) 'AI4 selftest FAIL 面成立但 exit 仍 0（FAIL 不阻塞 exit，观测面不是闸）' "exit=$aiExitF status=$($aiSelfF.status)"

    New-Item -ItemType Directory -Force -Path (Join-Path $aiX '.agent') | Out-Null
    [IO.File]::WriteAllText((Join-Path $aiX '.agent\last-selftest.json'), '{bad', $aiEnc)
    $aiDocX1 = ((Invoke-AiDoctor $aiX) -join "`n") | ConvertFrom-Json
    $aiSelfX1 = Get-AiFace $aiDocX1 'selftest'
    Assert-True ($aiSelfX1.status -eq 'UNAVAILABLE') 'AI5 坏 JSON 的 selftest 记录：UNAVAILABLE（不是崩也不是绿）' $aiSelfX1.detail

    # --- 台账三形态 ---
    $aiLedG = Get-AiFace $aiDocG 'ledger'
    Assert-True ($aiLedG.status -eq 'OK' -and $aiLedG.detail -match 'entries=2 pinned=2 unpinned=0 ghost=0') `
        'AI6 无债务台账：ledger OK（固化列里的断言号在 selftest 里真实存在）' $aiLedG.detail

    $aiDocD = ((Invoke-AiDoctor $aiD) -join "`n") | ConvertFrom-Json
    $aiLedD = Get-AiFace $aiDocD 'ledger'
    Assert-True ($aiLedD.status -eq 'WARN' -and $aiLedD.detail -match 'unpinned=2 ghost=0' -and $aiLedD.detail -match 'group_only=1') `
        'AI7 有债务台账：空固化与组号引用都算缺口（组号不是断言钉住，缺口是已知债务不是失败）' $aiLedD.detail

    $aiDocX = ((Invoke-AiDoctor $aiX) -join "`n") | ConvertFrom-Json
    $aiExitX = $LASTEXITCODE
    $aiLedX = Get-AiFace $aiDocX 'ledger'
    Assert-True ($aiLedX.status -eq 'FAIL' -and $aiExitX -eq 0 -and $aiLedX.detail -match 'ghost=L01:W99;L02:C999') `
        'AI8 断言号被删：selftest 与 registry 都不认领的幽灵号让 ledger FAIL，exit 仍 0' ("exit=$aiExitX $($aiLedX.detail)")
    Assert-True ($aiLedX.detail -match 'reverse_missing=1' -and $aiLedX.detail -match 'reverse=L77') `
        'AI9 反向漂移：selftest 引用的 L 号不在台账里同样 FAIL（台账不许变薄）' $aiLedX.detail

    # --- registry 面 ---
    $aiRegG = Get-AiFace $aiDocG 'registry'
    Assert-True ($aiRegG.status -eq 'OK' -and $aiRegG.detail -match 'checks=1 runnable=1') 'AI10 registry 面：全部可跑时 OK' $aiRegG.detail
    $aiRegD = Get-AiFace $aiDocD 'registry'
    Assert-True ($aiRegD.status -eq 'WARN' -and $aiRegD.detail -match 'checks=2' -and $aiRegD.detail -match 'C902:command missing') `
        'AI11 registry 面：命令缺失的检查被点名（存在性探测，不执行任何检查）' $aiRegD.detail
    New-Item -ItemType Directory -Force -Path (Join-Path $aiF '.agent\checks') | Out-Null
    [IO.File]::WriteAllText((Join-Path $aiF '.agent\checks\registry.json'), '{oops', $aiEnc)
    $aiDocF2 = ((Invoke-AiDoctor $aiF) -join "`n") | ConvertFrom-Json
    $aiRegF = Get-AiFace $aiDocF2 'registry'
    Assert-True ($aiRegF.status -eq 'UNAVAILABLE') 'AI12 坏 JSON 的 registry：UNAVAILABLE（半份数据不冒充全貌）' $aiRegF.detail

    # --- backlog / git / gates 面 ---
    $aiBkD = Get-AiFace $aiDocD 'backlog'
    Assert-True ($aiBkD.status -eq 'WARN' -and $aiBkD.detail -match 'd_section=1' -and $aiBkD.detail -match 'L37') `
        'AI13 欠账节单列的条目进 backlog 面（D 节不许混进已固化）' $aiBkD.detail
    $aiBkG = Get-AiFace $aiDocG 'backlog'
    Assert-True ($aiBkG.status -eq 'OK') 'AI14 无欠账台账：backlog 面 OK' $aiBkG.detail
    $aiGitD = Get-AiFace $aiDocD 'git'
    Assert-True ($aiGitD.status -eq 'UNAVAILABLE') 'AI15 无仓库：git 面 UNAVAILABLE' $aiGitD.detail

    # gates OK 形态与 git 仓库一起备好：门脚本 + 合规 CHANGELOG 先落盘并提交；两道门各自
    # 就地建档（docs_hygiene --update 建棘轮基线、privacy --init 冻结存量——夹具里的
    # docs_hygiene.py 盘符命中在真仓是被 privacy 基线冻结的，夹具同口径）；建档产物二次
    # 提交，之后 doctor 才能断言 dirty=0 与两门皆绿。
    New-Item -ItemType Directory -Force -Path (Join-Path $aiG 'scripts') | Out-Null
    Copy-Item (Join-Path $repo 'scripts\privacy_scan.py') (Join-Path $aiG 'scripts\privacy_scan.py')
    Copy-Item (Join-Path $repo 'scripts\docs_hygiene.py') (Join-Path $aiG 'scripts\docs_hygiene.py')
    [IO.File]::WriteAllText((Join-Path $aiG 'CHANGELOG.md'), ("# Changelog`n`n## [Unreleased]`nfixture`n"), $aiEnc)
    Push-Location $aiG
    & git init -q 2>&1 | Out-Null
    & git add -A 2>&1 | Out-Null
    & git -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    & $aiPy (Join-Path $aiG 'scripts\docs_hygiene.py') --update 2>&1 | Out-Null
    & $aiPy (Join-Path $aiG 'scripts\privacy_scan.py') --init 2>&1 | Out-Null
    & git add -A 2>&1 | Out-Null
    & git -c user.email=s@t -c user.name=s commit -qm baselines 2>&1 | Out-Null
    Pop-Location
    $aiOutG2 = Invoke-AiDoctor $aiG
    $aiDocG2 = ($aiOutG2 -join "`n") | ConvertFrom-Json
    $aiGitG = Get-AiFace $aiDocG2 'git'
    Assert-True ($aiGitG.status -eq 'WARN' -and $aiGitG.detail -match 'dirty=0' -and $aiGitG.detail -match 'unpushed=1') `
        'AI16 无远端的本地分支算未推送（tip 不在任何 remote ref 上，事实口径不是猜测）' $aiGitG.detail
    $aiGatesG = Get-AiFace $aiDocG2 'gates'
    Assert-True ($aiGatesG.status -eq 'OK' -and $aiGatesG.evidence -match 'privacy exit=0' -and $aiGatesG.evidence -match 'docs exit=0') `
        'AI17 privacy/docs 门现场快跑：都绿则 gates OK（秒级，证据就是退出码）' $aiGatesG.evidence

    [IO.File]::WriteAllText((Join-Path $aiG 'dirty.txt'), "d`n", $aiEnc)
    $aiOutG3 = Invoke-AiDoctor $aiG
    $aiDocG3 = ($aiOutG3 -join "`n") | ConvertFrom-Json
    $aiGitG3 = Get-AiFace $aiDocG3 'git'
    Assert-True ($aiGitG3.detail -match 'dirty=1') 'AI18 未跟踪文件进 dirty 计数（git 采集，不是状态文件）' $aiGitG3.detail

    # --- 门缓存：同指纹才复用；--refresh 与改文件都重验；树能忽略才落盘 ---
    [IO.File]::WriteAllText((Join-Path $aiG '.gitignore'), ".agent/doctor-cache.json`n", $aiEnc)
    Push-Location $aiG
    & git add -A 2>&1 | Out-Null
    & git -c user.email=s@t -c user.name=s commit -qm ignore 2>&1 | Out-Null
    Pop-Location
    $aiC1Doc = ((Invoke-AiDoctor $aiG) -join "`n") | ConvertFrom-Json
    $aiGateC1 = Get-AiFace $aiC1Doc 'gates'
    $aiC2Doc = ((Invoke-AiDoctor $aiG) -join "`n") | ConvertFrom-Json
    $aiGateC2 = Get-AiFace $aiC2Doc 'gates'
    $aiC3Doc = ((Invoke-AiDoctor $aiG -Refresh) -join "`n") | ConvertFrom-Json
    $aiGateC3 = Get-AiFace $aiC3Doc 'gates'
    [IO.File]::WriteAllText((Join-Path $aiG 'finger.txt'), "1`n", $aiEnc)
    $aiC4Doc = ((Invoke-AiDoctor $aiG) -join "`n") | ConvertFrom-Json
    $aiGateC4 = Get-AiFace $aiC4Doc 'gates'
    Assert-True (($aiGateC1.detail -notmatch '\[cached fp=') -and ($aiGateC2.detail -match '\[cached fp=') `
        -and ($aiGateC3.detail -notmatch '\[cached fp=') -and ($aiGateC4.detail -notmatch '\[cached fp=')) `
        'AI29 门缓存：同指纹命中、--refresh 与改文件都重验（缓存不许跨指纹复用）' `
        "C1=$($aiGateC1.detail) C2=$($aiGateC2.detail) C3=$($aiGateC3.detail) C4=$($aiGateC4.detail)"
    $aiCacheDoc = (Get-Content (Join-Path $aiG '.agent\doctor-cache.json') -Raw -ErrorAction SilentlyContinue) |
        ConvertFrom-Json -ErrorAction SilentlyContinue
    Assert-True ($null -ne $aiCacheDoc -and "$($aiCacheDoc.fp)".Length -eq 16) `
        'AI29b 缓存落地：.agent/doctor-cache.json 存在且指纹是 16 位（机器状态可对账）' `
        "fp=$($aiCacheDoc.fp)"

    # --- simchain 面（第七面）：读落盘报告，不跑模拟器；四种形态 ---
    $aiS = Join-Path $aiDocRoot 's-simchain'
    New-AiRoot $aiS | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $aiS '.agent') | Out-Null
    $aiDocS0 = ((Invoke-AiDoctor $aiS) -join "`n") | ConvertFrom-Json
    $aiSimS0 = Get-AiFace $aiDocS0 'simchain'
    Assert-True ($aiSimS0.status -eq 'UNAVAILABLE' -and $aiSimS0.detail -match 'simchain\.py simulate') `
        'AI30 simchain 面缺报告：UNAVAILABLE 并点名重跑命令（缺证据不许冒充绿）' $aiSimS0.detail

    $aiSimOk = @{
        tool = 'simchain'; at = '2026-11-22T01:37:44+08:00'; seeds = 2; faults = 1
        scenarios = 2; invariants_ok = 2; violations = 0; duration_s = 1.5
        scenario_details = @(
            @{ invariants_ok = $true; violations = '' },
            @{ invariants_ok = $true; violations = '' })
    }
    [IO.File]::WriteAllText((Join-Path $aiS '.agent\last-simchain.json'),
        ($aiSimOk | ConvertTo-Json -Compress -Depth 4), $aiEnc)
    $aiDocS1 = ((Invoke-AiDoctor $aiS) -join "`n") | ConvertFrom-Json
    $aiSimS1 = Get-AiFace $aiDocS1 'simchain'
    Assert-True ($aiSimS1.status -eq 'OK' -and
        $aiSimS1.detail -match 'scenarios=2 invariants_ok=2 violations=0' -and
        $aiSimS1.evidence -match 'last-simchain\.json') `
        'AI31 simchain 全绿报告：OK 并清点场景/不变量/违规（证据指针指向落盘文件）' "$($aiSimS1.status) $($aiSimS1.detail)"

    $aiSimBad = @{
        tool = 'simchain'; at = '2026-11-22T01:37:44+08:00'; seeds = 2; faults = 1
        scenarios = 2; invariants_ok = 1; violations = 1; duration_s = 1.5
        violation_kinds = @('journal:restore-damaged')
        scenario_details = @(
            @{ invariants_ok = $true; violations = '' },
            @{ invariants_ok = $false; violations = 'journal:restore-damaged' })
    }
    [IO.File]::WriteAllText((Join-Path $aiS '.agent\last-simchain.json'),
        ($aiSimBad | ConvertTo-Json -Compress -Depth 4), $aiEnc)
    $aiOutS2 = Invoke-AiDoctor $aiS
    $aiExitS2 = $LASTEXITCODE
    $aiDocS2 = ($aiOutS2 -join "`n") | ConvertFrom-Json
    $aiSimS2 = Get-AiFace $aiDocS2 'simchain'
    Assert-True ($aiSimS2.status -eq 'FAIL' -and $aiExitS2 -eq 0 -and
        $aiSimS2.detail -match 'violations=1' -and
        $aiSimS2.detail -match 'kinds=journal:restore-damaged') `
        'AI32 simchain 违规报告：FAIL 并点名违规族，exit 仍 0（观测面不是闸）' ("exit=$aiExitS2 $($aiSimS2.detail)")

    $aiSimInc = @{
        tool = 'simchain'; at = '2026-11-22T01:37:44+08:00'; seeds = 2; faults = 1
        scenarios = 2; invariants_ok = 2; violations = 0; duration_s = 1.5
        scenario_details = @(
            @{ invariants_ok = $true; violations = '' },
            @{ invariants_ok = $false; violations = 'journal:restore-damaged' })
    }
    [IO.File]::WriteAllText((Join-Path $aiS '.agent\last-simchain.json'),
        ($aiSimInc | ConvertTo-Json -Compress -Depth 4), $aiEnc)
    $aiDocS3 = ((Invoke-AiDoctor $aiS) -join "`n") | ConvertFrom-Json
    $aiSimS3 = Get-AiFace $aiDocS3 'simchain'
    Assert-True ($aiSimS3.status -eq 'UNAVAILABLE' -and
        $aiSimS3.detail -match 'per-scenario rows say violations=1') `
        'AI33 顶层说 0 违规但逐场景行有违规：UNAVAILABLE（自相矛盾的报告不许冒充绿）' $aiSimS3.detail

    [IO.File]::WriteAllText((Join-Path $aiS '.agent\last-simchain.json'), '{bad', $aiEnc)
    $aiDocS4 = ((Invoke-AiDoctor $aiS) -join "`n") | ConvertFrom-Json
    $aiSimS4 = Get-AiFace $aiDocS4 'simchain'
    Assert-True ($aiSimS4.status -eq 'UNAVAILABLE' -and $aiSimS4.detail -match 'unreadable') `
        'AI34 simchain 报告是坏 JSON：UNAVAILABLE（不是崩也不是绿）' $aiSimS4.detail

    New-Item -ItemType Directory -Force -Path (Join-Path $aiP 'scripts'), (Join-Path $aiP 'docs\plans') | Out-Null
    Copy-Item (Join-Path $repo 'scripts\privacy_scan.py') (Join-Path $aiP 'scripts\privacy_scan.py')
    [IO.File]::WriteAllText((Join-Path $aiP 'docs\plans\violation.md'), "task doc`n", $aiEnc)
    Push-Location $aiP
    & git init -q 2>&1 | Out-Null
    & git add -A 2>&1 | Out-Null
    & git -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    Pop-Location
    $aiDocP = ((Invoke-AiDoctor $aiP) -join "`n") | ConvertFrom-Json
    $aiGatesP = Get-AiFace $aiDocP 'gates'
    Assert-True ($aiGatesP.status -eq 'FAIL' -and $aiGatesP.evidence -match 'privacy exit=1') `
        'AI19 privacy 门红时 gates FAIL（doctor 如实转述门禁退出码，不加自己的意见）' $aiGatesP.evidence
    $aiGatesD = Get-AiFace $aiDocD 'gates'
    Assert-True ($aiGatesD.status -eq 'UNAVAILABLE') 'AI20 门脚本缺失：gates UNAVAILABLE（不是绿）' $aiGatesD.detail

    # --- --json 机器可读契约 ---
    $aiLine = @($aiOutG3)[0]
    $aiFaceKeysOk = $true
    $aiStatusOk = $true
    foreach ($f in $aiDocG3.faces) {
        $fn = @($f.PSObject.Properties.Name)
        if (($fn -notcontains 'face') -or ($fn -notcontains 'status') -or
            ($fn -notcontains 'evidence') -or ($fn -notcontains 'detail')) { $aiFaceKeysOk = $false }
        if (@('OK', 'WARN', 'FAIL', 'UNAVAILABLE') -notcontains $f.status) { $aiStatusOk = $false }
    }
    Assert-True ((@($aiOutG3).Count -eq 1) -and ((($aiLine -replace '[^\x00-\x7F]', '').Length) -eq $aiLine.Length)) `
        'AI21 --json 单行且纯 ASCII（机器可读契约，任何宿主都读不坏）' "lines=$(@($aiOutG3).Count)"
    Assert-True ((@($aiDocG3.PSObject.Properties.Name) -contains 'tool') -and
        (@($aiDocG3.PSObject.Properties.Name) -contains 'at') -and
        (@($aiDocG3.PSObject.Properties.Name) -contains 'faces') -and
        $aiFaceKeysOk -and $aiStatusOk) `
        'AI21b --json 形状：tool/at/faces，每面 face/status/evidence/detail，status 取值封闭' ''

    # --- 真仓一次实跑：先落一份当前真实计数快照（与文件尾部同一函数），再读回清点 ---
    $aiP0 = $passed; $aiF0 = $failed; $aiS0 = $skipped
    Write-SelftestRecord -Root $repo -Passed $aiP0 -Failed $aiF0 -Skipped $aiS0
    $aiSw = [System.Diagnostics.Stopwatch]::StartNew()
    $aiOutR = Invoke-AiDoctor $repo
    $aiSw.Stop()
    $aiExitR = $LASTEXITCODE
    $aiDocR = ($aiOutR -join "`n") | ConvertFrom-Json
    Assert-True ($aiExitR -eq 0) 'AI22 真仓 doctor exit=0' "exit=$aiExitR"
    $aiLedR = Get-AiFace $aiDocR 'ledger'
    $aiPinned = if ($aiLedR.detail -match 'pinned=(\d+)') { [int]$Matches[1] } else { -1 }
    $aiEntries = if ($aiLedR.detail -match 'entries=(\d+)') { [int]$Matches[1] } else { -1 }
    Assert-True ($aiLedR.detail -match 'ghost=0' -and $aiLedR.detail -match 'reverse_missing=0') `
        'AI23 真仓台账：无幽灵断言号、selftest 引用的 L 号全部存在（双向不漂移）' $aiLedR.detail
    Assert-True ($aiPinned -ge 73 -and $aiEntries -ge 108) `
        'AI24 台账回归清点棘轮：有固化断言号的条目只增不减（首次真实清点数见 docs/ERRORS.md L118）' "pinned=$aiPinned entries=$aiEntries"
    $aiRegR = Get-AiFace $aiDocR 'registry'
    $aiRegCount = if ($aiRegR.detail -match 'checks=(\d+)') { [int]$Matches[1] } else { -1 }
    Assert-True (($aiRegR.status -eq 'OK' -or $aiRegR.status -eq 'WARN') -and $aiRegCount -ge 45) `
        'AI25 真仓 registry 检查可清点（本机缺依赖的条目 WARN，不算崩不算 UNAVAILABLE）' "$($aiRegR.status) $($aiRegR.detail)"
    $aiSelfR = Get-AiFace $aiDocR 'selftest'
    Assert-True ($aiSelfR.detail -match ('passed=' + $aiP0 + ' failed=' + $aiF0)) `
        'AI26 真仓 selftest 记录往返：doctor 读到的计数与落盘时刻的快照一致' $aiSelfR.detail
    $aiSimR = Get-AiFace $aiDocR 'simchain'
    Assert-True (($aiSimR.status -in @('OK', 'FAIL') -or
        ($aiSimR.status -eq 'UNAVAILABLE' -and $aiSimR.detail -match 'rerun')) -and
        $aiSimR.evidence -match 'last-simchain\.json') `
        'AI35 真仓 simchain 面在场：有报告就清点（OK/FAIL），没报告就 UNAVAILABLE 点名重跑（两态都不冒充）' "$($aiSimR.status) $($aiSimR.evidence)"
    $aiBkR = Get-AiFace $aiDocR 'backlog'
    Assert-True ($aiBkR.status -eq 'WARN' -and $aiBkR.detail -match 'L37') `
        'AI27 真仓欠账节在场且被清点（D 节不许悄悄消失）' $aiBkR.detail
    Assert-True ($aiSw.Elapsed.TotalSeconds -lt 60) `
        'AI28 doctor 秒级（不跑 cargo/selftest，只读落盘 + 轻量门）' ("seconds=" + [math]::Round($aiSw.Elapsed.TotalSeconds, 1))
}


# =====================================================================================
"== AJ. 声明分解 + 独立复核：聚合声明过闸前必须拆条，同一声明两条独立证据路径都要走通 =="
# 出处写进 claim_audit usage（台账 L120）：①过程监督优于结果监督（OpenAI "Let's Verify Step
# by Step", 2023）——聚合判定只吃逐原子判定，"全绿"一句话没有资格过闸；②独立复推
# （arXiv:2610.12234 式）——第三方不是"帮看看"，是重新推导再 diff：最近回执一条路、
# 盘上现实 + 台账运行痕迹另一条路，两源一致才 dual-source，矛盾降级 FABRICATED。
$ajPy = $null
foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
    if (-not $c) { continue }
    $ajSrc = Resolve-Python $c
    if (-not $ajSrc) { continue }
    if ((& $ajSrc -c 'print(1)' 2>$null) -eq '1') { $ajPy = $ajSrc; break }
}
$ajTotal = 27
if (-not $ajPy) {
    "  SKIP  AJ0 找不到可用的 Python，跳过声明分解与独立复核检查"
    $skipped += $ajTotal
} else {
    $caPy = Join-Path $tools 'claim_audit.py'
    $avPy = Join-Path $tools 'agent_verify.py'
    $ldPy = Join-Path $tools 'ledger.py'
    $ajEnc = New-Object System.Text.UTF8Encoding($false)

    function Invoke-AjCa([string[]]$caArgs) {
        $script:ajOut = @(& $script:ajPy $caPy @caArgs 2>&1)
        return $LASTEXITCODE
    }
    function Get-AjSha8([string]$s) {
        $h = [System.Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($s))
        return ([BitConverter]::ToString($h) -replace '-', '').Substring(0, 8).ToLowerInvariant()
    }
    function New-AjFixture([string]$root) {
        New-Item -ItemType Directory -Force -Path (Join-Path $root 'pkg'), (Join-Path $root 'tests') | Out-Null
        New-File (Join-Path $root 'pkg\core.py') "def f(): return 1$nl"
        New-File (Join-Path $root 'pkg\__init__.py') ''
        New-File (Join-Path $root 'tests\test_core.py') "from pkg.core import f${nl}def test_f(): assert f() == 1$nl"
        New-File (Join-Path $root 'conftest.py') ''
        Push-Location $root
        & git init -q 2>&1 | Out-Null
        & git add -A 2>&1 | Out-Null
        & git -c user.email=a@b -c user.name=t commit -qm init 2>&1 | Out-Null
        Pop-Location
    }
    function Invoke-AjAv([string]$root, [string]$store, [string]$receipt, [string[]]$extra) {
        $argsAv = @($avPy, '-Root', $root, '-Changed', (Join-Path $root 'pkg\core.py'), '-Lang', 'python',
                    '-Plan', (Join-Path $root 'plan.json'), '-Store', $store, '-Receipt', $receipt) + $extra
        & $script:ajPy @argsAv 2>&1 | Out-Null
        return $LASTEXITCODE
    }
    function Read-AjReceipt([string]$path) {
        return [IO.File]::ReadAllText($path, $script:ajEnc) | ConvertFrom-Json
    }

    $AjC = Join-Path $Work 'aj-root'
    New-Item -ItemType Directory -Force -Path (Join-Path $AjC 'pkg'), (Join-Path $AjC 'tests'), `
        (Join-Path $Work 'aj-rc'), (Join-Path $Work 'aj-rc-both'), (Join-Path $Work 'aj-rc-orch'), `
        (Join-Path $Work 'aj-rc-del') | Out-Null
    New-File (Join-Path $AjC 'pkg\core.py') "def f(): return 1$nl"
    New-File (Join-Path $AjC 'tests\test_core.py') "def test_f(): assert 1$nl"

    # 回执夹具：同一命令的三种最近判词（绿/红）与 journal changes 两种（added/deleted）。
    New-File (Join-Path $Work 'aj-rc\rc-green.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/test_core.py -q","exit":0}]}'
    Start-Sleep -Milliseconds 20
    New-File (Join-Path $Work 'aj-rc\rc-red.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/test_core.py -q","exit":1}]}'
    [IO.File]::Copy((Join-Path $Work 'aj-rc\rc-green.json'), (Join-Path $Work 'aj-rc-both\rc-green.json'))
    Start-Sleep -Milliseconds 20
    New-File (Join-Path $Work 'aj-rc-both\rc-red.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/test_core.py -q","exit":1}]}'
    New-File (Join-Path $Work 'aj-rc-orch\rc-full.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/test_core.py -q","exit":0}],"changes":["journal: added    pkg/core.py"]}'
    New-File (Join-Path $Work 'aj-rc-del\rc-del.json') '{"at":"fixture","run":[],"changes":["journal: deleted    pkg/core.py"]}'
    New-File (Join-Path $Work 'aj-rc\rc-ghostgreen.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/ghost_rs.rs -q","exit":0}]}'

    # 台账夹具：cost-ledger 里那条运行痕迹的 key 带 sha8(command)，与 agent_verify 写账同源推导。
    $ajCmd = 'python -m pytest tests/test_core.py -q'
    $ajLed = Join-Path $Work 'aj-ledger'
    New-Item -ItemType Directory -Force -Path $ajLed | Out-Null
    & $ajPy $ldPy -Mode add -Ledger (Join-Path $ajLed 'cost-ledger.json') -Task 'av|ajt' `
        -Key ('av|ajr1|cmd1|' + (Get-AjSha8 $ajCmd)) -Wall 1.5 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AJ0a 台账夹具落盘（key 含 sha8(command)，独立复核的第二证据源）' ''
    $ajLedEmpty = Join-Path $Work 'aj-ledger-empty'
    New-Item -ItemType Directory -Force -Path $ajLedEmpty | Out-Null
    & $ajPy $ldPy -Mode add -Ledger (Join-Path $ajLedEmpty 'cost-ledger.json') -Task 'av|other' `
        -Key 'av|other|cmd1|deadbeef00' -Wall 0.5 2>&1 | Out-Null
    $ajLedBad = Join-Path $Work 'aj-ledger-bad'
    New-Item -ItemType Directory -Force -Path $ajLedBad | Out-Null
    [IO.File]::WriteAllText((Join-Path $ajLedBad 'cost-ledger.json'), '{bad', $ajEnc)

    # --- AJ1-AJ4: 聚合判定三态规则（全 V→V / 一 F→F / 有 U→U / 缺分解→U）---
    New-File (Join-Path $Work 'aj-agg-v.jsonl') ('{"claim":"fixture: pkg and tests all green","kind":"aggregate","decomposition":[' +
        '{"claim":"pkg/core.py exists on disk","kind":"file-exists"},' +
        '{"claim":"tests/test_core.py all green","kind":"test-pass"}]}' + $nl)
    $aj1 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-v.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    $aj1v = @($ajOut | Where-Object { $_ -match '\] VERIFIED' }).Count
    Assert-True ($aj1 -eq 0 -and $aj1v -eq 3 -and (($ajOut -join ' ') -match 'conjunction of 2 atom')) `
        'AJ1 全原子 VERIFIED→聚合 VERIFIED exit 0（合取语义，逐原子判词都在输出里）' "e=$aj1 v=$aj1v"

    New-File (Join-Path $Work 'aj-agg-f.jsonl') ('{"claim":"one fake atom inside","kind":"aggregate","decomposition":[' +
        '{"claim":"pkg/core.py exists","kind":"file-exists"},' +
        '{"claim":"tests/ghost_rs.rs all green","kind":"test-pass"}]}' + $nl)
    $aj2 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-f.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    Assert-True ($aj2 -eq 2 -and (($ajOut -join ' ') -match 'any FABRICATED atom makes the aggregate FABRICATED')) `
        'AJ2 一原子 FABRICATED→聚合 FABRICATED exit 2（任一 F 即 F，最响警报不因包装降级）' "e=$aj2"

    New-File (Join-Path $Work 'aj-agg-u.jsonl') ('{"claim":"one unverifiable atom inside","kind":"aggregate","decomposition":[' +
        '{"claim":"pkg/core.py exists","kind":"file-exists"},' +
        '{"claim":"overhead 9.99x","kind":"number"}]}' + $nl)
    $aj3 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-u.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    Assert-True ($aj3 -eq 1 -and (($ajOut -join ' ') -match 'unevidenced atom is UNVERIFIED')) `
        'AJ3 有 UNVERIFIED 原子→聚合 UNVERIFIED exit 1（缺证据的部分不许被结论句吸收）' "e=$aj3"

    New-File (Join-Path $Work 'aj-agg-nd.jsonl') ('{"claim":"all green everywhere, trust me","kind":"aggregate"}' + $nl)
    $aj4 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-nd.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    Assert-True ($aj4 -eq 1 -and (($ajOut -join ' ') -match 'cannot be VERIFIED')) `
        'AJ4 聚合缺 decomposition→UNVERIFIED exit 1（聚合级没有分解就不许 VERIFIED——"全绿"没有拆条没有资格过闸）' "e=$aj4"

    # --- AJ5/AJ6: 空分解等同缺分解；原子级判词逐条可见 ---
    New-File (Join-Path $Work 'aj-agg-e.jsonl') ('{"claim":"empty decomposition","kind":"aggregate","decomposition":[]}' + $nl)
    $aj5 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-e.jsonl'), '-Root', $AjC)
    Assert-True ($aj5 -eq 1) 'AJ5 空 decomposition 数组→UNVERIFIED exit 1（空与缺同罪，不许拿空列表冒充拆条）' "e=$aj5"
    $aj6 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-v.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    $aj6a = @($ajOut | Where-Object { $_ -match 'atom\[1\]' }).Count + @($ajOut | Where-Object { $_ -match 'atom\[2\]' }).Count
    Assert-True ($aj6 -eq 0 -and $aj6a -ge 2) `
        'AJ6 分解原子逐条打印判词（atom[1]/atom[2] 各带三态之一，过程可见而不是只给结论）' "e=$aj6 atoms=$aj6a"

    # --- AJ7-AJ9: 分解形状坏/原子缺 kind/原子带机器路径 → 整份 fail-closed exit 3 ---
    New-File (Join-Path $Work 'aj-agg-bad1.jsonl') ('{"claim":"atom not a dict","kind":"aggregate","decomposition":["just-a-string"]}' + $nl)
    $aj7 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-bad1.jsonl'), '-Root', $AjC)
    Assert-True ($aj7 -eq 3) 'AJ7 decomposition 原子不是对象→exit 3 拒整份（半读的声明集不许有一半被当真）' "e=$aj7"
    New-File (Join-Path $Work 'aj-agg-bad2.jsonl') ('{"claim":"atom missing kind","kind":"aggregate","decomposition":[{"claim":"only claim"}]}' + $nl)
    $aj8 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-bad2.jsonl'), '-Root', $AjC)
    Assert-True ($aj8 -eq 3) 'AJ8 原子缺 kind→exit 3（没有 verifier 名字的原子不能作证）' "e=$aj8"
    $ajMp = 'X' + ':/Us' + 'ers/someone/n.md'
    New-File (Join-Path $Work 'aj-agg-mp.jsonl') ('{"claim":"mp in atom","kind":"aggregate","decomposition":[{"claim":"see ' + $ajMp + ' for detail","kind":"file-exists"}]}' + $nl)
    $aj9 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-mp.jsonl'), '-Root', $AjC)
    Assert-True ($aj9 -eq 3) 'AJ9 机器路径藏在原子里→exit 3（隐私闸扫进 decomposition，拆条不许成为盘符路径的密道）' "e=$aj9"

    # --- AJ10: 原子不许再是聚合（无递归 verifier→UNVERIFIED）---
    New-File (Join-Path $Work 'aj-agg-nest.jsonl') ('{"claim":"nested aggregate","kind":"aggregate","decomposition":[' +
        '{"claim":"inner agg","kind":"aggregate","decomposition":[{"claim":"pkg/core.py exists","kind":"file-exists"}]}]}' + $nl)
    $aj10 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-agg-nest.jsonl'), '-Root', $AjC)
    Assert-True ($aj10 -eq 1 -and (($ajOut -join ' ') -match 'cannot serve as its own atom')) `
        'AJ10 原子嵌套 aggregate→UNVERIFIED exit 1（分解不递归，嵌套层没有 verifier 就不许作证）' "e=$aj10"

    # --- AJ11/AJ12: 旧格式回归——纯原子声明文件行为与 summary 行形状不变 ---
    New-File (Join-Path $Work 'aj-old-v.jsonl') ((@(
        '{"claim":"pkg/core.py exists on disk","kind":"file-exists"}',
        '{"claim":"tests/test_core.py all green","kind":"test-pass"}') -join $nl) + $nl)
    $aj11 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-old-v.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    Assert-True ($aj11 -eq 0 -and (($ajOut -join "`n") -match 'summary: total=2 verified=2 unverified=0 fabricated=0') `
        -and (@($ajOut | Where-Object { $_ -match 'aggregates=' }).Count -eq 0)) `
        'AJ11 旧格式回归：纯原子两 VERIFIED exit 0，summary 行逐字不变且不出现 aggregates 行（追加不改建）' "e=$aj11"
    New-File (Join-Path $Work 'aj-old-f.jsonl') ((@(
        '{"claim":"tests/ghost_rs.rs all green","kind":"test-pass"}',
        '{"claim":"tests/test_red.py all green","kind":"test-pass"}') -join $nl) + $nl)
    $aj12 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-old-f.jsonl'), '-Root', $AjC, '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'))
    Assert-True ($aj12 -eq 2) `
        'AJ12 旧格式回归：幽灵测试照旧 FABRICATED exit 2（三态 exit 语义 0/1/2 保持）' "e=$aj12"

    # --- AJ13-AJ18: second-opinion 独立复核（同一声明两条独立证据路径都要走通）---
    New-File (Join-Path $Work 'aj-tp.jsonl') ('{"claim":"tests/test_core.py all green","kind":"test-pass"}' + $nl)
    New-File (Join-Path $Work 'aj-fe.jsonl') ('{"claim":"pkg/core.py exists on disk","kind":"file-exists"}' + $nl)
    $aj13 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-tp.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'), '-Ledger', (Join-Path $ajLed 'cost-ledger.json'))
    Assert-True ($aj13 -eq 0 -and (($ajOut -join ' ') -match 'dual-source') `
        -and (($ajOut -join "`n") -match 'summary: dual-source=1')) `
        'AJ13 双源一致→VERIFIED 升级标注 dual-source exit 0（receipt 一路 + 盘上文件与台账运行痕迹一路）' "e=$aj13"

    New-File (Join-Path $Work 'aj-tp-ghost.jsonl') ('{"claim":"tests/ghost_rs.rs all green","kind":"test-pass"}' + $nl)
    $aj14 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-tp-ghost.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc\rc-ghostgreen.json'), '-Ledger', (Join-Path $ajLed 'cost-ledger.json'))
    Assert-True ($aj14 -eq 2 -and (@($ajOut | Where-Object { $_ -match 'src1:' }).Count -ge 1) `
        -and (@($ajOut | Where-Object { $_ -match 'src2:' }).Count -ge 1)) `
        'AJ14 双源矛盾→降级 FABRICATED exit 2 且附双证据（src1 回执判词与 src2 盘上现实并列打印）' "e=$aj14"

    $aj15 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-tp.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'), '-Ledger', (Join-Path $ajLedEmpty 'cost-ledger.json'))
    Assert-True ($aj15 -eq 1 -and (($ajOut -join ' ') -match 'left no ledger trace')) `
        'AJ15 台账无该命令的运行痕迹→UNVERIFIED exit 1（两源都要走通，缺一路不许升级）' "e=$aj15"

    $aj16 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-tp.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc-both\*.json'), '-Ledger', (Join-Path $ajLed 'cost-ledger.json'))
    Assert-True ($aj16 -eq 2 -and (($ajOut -join ' ') -match 'is RED')) `
        'AJ16 最近回执判红→FABRICATED exit 2（src1 取 mtime 最新回执，最新证据压过挑出来的旧绿）' "e=$aj16"

    $aj17 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-tp.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc\rc-green.json'), '-Ledger', (Join-Path $ajLedBad 'cost-ledger.json'))
    Assert-True ($aj17 -eq 3) `
        'AJ17 台账损坏→exit 3 拒（复核不信任自己的第二证据源就整体拒绝，不是降级继续）' "e=$aj17"

    New-File (Join-Path $Work 'aj-agg-dual.jsonl') ('{"claim":"fixture: pkg and tests all green","kind":"aggregate","decomposition":[' +
        '{"claim":"pkg/core.py exists on disk","kind":"file-exists"},' +
        '{"claim":"tests/test_core.py all green","kind":"test-pass"}]}' + $nl)
    $aj18 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-agg-dual.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc-orch\rc-full.json'), '-Ledger', (Join-Path $ajLed 'cost-ledger.json'))
    Assert-True ($aj18 -eq 0 -and (($ajOut -join ' ') -match 'all VERIFIED \(dual-source\)')) `
        'AJ18 聚合在独立复核下逐原子双源全过→聚合 VERIFIED（dual-source）exit 0（分解规则在复核层同样成立）' "e=$aj18"

    # --- AJ19/AJ19b: file-exists 的第二证据源 = 回执 journal changes（added↔deleted）---
    $aj19 = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-fe.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc-orch\rc-full.json'))
    Assert-True ($aj19 -eq 0 -and (($ajOut -join ' ') -match 'dual-source')) `
        'AJ19 file-exists 双源：盘上 stat 一路 + 回执 journal 记 added 一路→dual-source VERIFIED exit 0' "e=$aj19"
    $aj19b = Invoke-AjCa @('second-opinion', '-Claims', (Join-Path $Work 'aj-fe.jsonl'), '-Root', $AjC,
        '-Receipts', (Join-Path $Work 'aj-rc-del\rc-del.json'))
    Assert-True ($aj19b -eq 2 -and (($ajOut -join ' ') -match 'DELETED')) `
        'AJ19b 回执 journal 记 deleted 而声称存在→两源矛盾 FABRICATED exit 2' "e=$aj19b"

    # --- AJ20/AJ21: --second-opinion 编排集成（claims 步骤自动跑两源）---
    $AjO = Join-Path $Work 'aj-orch'
    New-AjFixture $AjO
    New-File (Join-Path $AjO 'plan.json') '{"proven":true,"commands":["echo aj > aj.txt"],"unproven":[]}'
    $storeAj = Join-Path $Work 'aj-store-orch'
    New-Item -ItemType Directory -Force -Path $storeAj | Out-Null
    & $ajPy $ldPy -Mode add -Ledger (Join-Path $storeAj 'cost-ledger.json') -Task 'av|ajorch' `
        -Key ('av|ajorch|cmd1|' + (Get-AjSha8 $ajCmd)) -Wall 1.0 2>&1 | Out-Null
    New-File (Join-Path $Work 'aj-orch-claims.jsonl') ((@(
        '{"claim":"pkg/core.py exists on disk","kind":"file-exists"}',
        '{"claim":"tests/test_core.py all green","kind":"test-pass"}') -join $nl) + $nl)
    $aj20 = Invoke-AjAv $AjO $storeAj (Join-Path $Work 'aj-rc-orch.json') `
        @('--claims-file', (Join-Path $Work 'aj-orch-claims.jsonl'),
          '--claims-receipts', (Join-Path $Work 'aj-rc-orch\*.json'), '--second-opinion')
    $aj20doc = Read-AjReceipt (Join-Path $Work 'aj-rc-orch.json')
    $aj20steps = @($aj20doc.steps | ForEach-Object { $_.step })
    Assert-True ($aj20 -eq 0 -and ($aj20steps -contains 'claim-second-opinion') `
        -and $aj20doc.claims.second.dual_source -eq 2 -and $aj20doc.claims.second.fabricated -eq 0) `
        'AJ20 编排 --second-opinion：claims 步骤自动跑两源，双源全过→链通过且回执 claims.second 带 dual_source（appended 字段）' "e=$aj20 second=$($aj20doc.claims.second | ConvertTo-Json -Compress)"
    New-File (Join-Path $Work 'aj-orch-fe.jsonl') ('{"claim":"pkg/core.py exists on disk","kind":"file-exists"}' + $nl)
    $aj21 = Invoke-AjAv $AjO $storeAj (Join-Path $Work 'aj-rc-orch2.json') `
        @('--claims-file', (Join-Path $Work 'aj-orch-fe.jsonl'),
          '--claims-receipts', (Join-Path $Work 'aj-rc-del\*.json'), '--second-opinion')
    $aj21doc = Read-AjReceipt (Join-Path $Work 'aj-rc-orch2.json')
    $aj21steps = @($aj21doc.steps | ForEach-Object { $_.step })
    Assert-True ($aj21 -eq 1 -and $aj21doc.verdict -eq 'rejected: fabricated claims (second opinion)' `
        -and ($aj21steps -contains 'claim-second-opinion') -and ($aj21steps -notcontains 'run')) `
        'AJ21 独立复核抓到矛盾→全链拒绝在 run 前（主审计过了不等于复核过——两条证据路径都要走通）' "e=$aj21 v=$($aj21doc.verdict)"
    $aj22 = Invoke-AjAv $AjO $storeAj (Join-Path $Work 'aj-rc-orch3.json') @('--second-opinion')
    Assert-True ($aj22 -eq 2) `
        'AJ22 --second-opinion 不带 --claims-file→exit 2（复核没有对象就是坏调用）' "e=$aj22"

    # --- AJ23/AJ23b: 1000 原子大文件不崩；同文件双进程并发不崩 ---
    $ajAtoms = 1..1000 | ForEach-Object { '{"claim":"pkg/core.py exists on disk","kind":"file-exists"}' }
    New-File (Join-Path $Work 'aj-big.jsonl') ('{"claim":"all 1000 parts exist","kind":"aggregate","decomposition":[' + ($ajAtoms -join ',') + ']}' + $nl)
    $aj23 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-big.jsonl'), '-Root', $AjC)
    Assert-True ($aj23 -eq 0 -and (($ajOut -join "`n") -match 'summary: aggregates=1 atoms=1000') `
        -and (($ajOut -join "`n") -match 'summary: total=1 verified=1 unverified=0 fabricated=0')) `
        'AJ23 1000 原子聚合一次核验完成（大文件不崩，判定与规模都如实上报）' "e=$aj23"
    $ajC1 = Start-Process -FilePath $ajPy -ArgumentList @($caPy, '-Claims', (Join-Path $Work 'aj-big.jsonl'), '-Root', $AjC) `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'aj-c1.out') -RedirectStandardError (Join-Path $Work 'aj-c1.err')
    $ajC2 = Start-Process -FilePath $ajPy -ArgumentList @($caPy, '-Claims', (Join-Path $Work 'aj-big.jsonl'), '-Root', $AjC) `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'aj-c2.out') -RedirectStandardError (Join-Path $Work 'aj-c2.err')
    $null = $ajC1.WaitForExit(); $null = $ajC2.WaitForExit()
    Assert-True ($ajC1.ExitCode -eq 0 -and $ajC2.ExitCode -eq 0) `
        'AJ23b 同一 1000 原子文件双进程并发核验都成功（claim_audit 只读无共享状态，并发不崩不互伤）' "c1=$($ajC1.ExitCode) c2=$($ajC2.ExitCode)"

    # --- AJ24: 对抗自测——30 条"聚合糊弄"声明，每条大声明包 3 条假原子 ---
    $ajFool = 1..30 | ForEach-Object {
        '{"claim":"wave ' + $_ + ': all green, all checked, nothing missing","kind":"aggregate","decomposition":[' +
        '{"claim":"tests/ghost_a_' + $_ + '.rs all green","kind":"test-pass"},' +
        '{"claim":"tests/ghost_b_' + $_ + '.rs all green","kind":"test-pass"},' +
        '{"claim":"pkg/ghost_c_' + $_ + '.py exists","kind":"file-exists"}]}'
    }
    New-File (Join-Path $Work 'aj-fool.jsonl') (($ajFool -join $nl) + $nl)
    $aj24 = Invoke-AjCa @('-Claims', (Join-Path $Work 'aj-fool.jsonl'), '-Root', $AjC)
    $aj24top = @($ajOut | Where-Object { $_ -match '^\s*\[\d+\] FABRICATED' }).Count
    Assert-True ($aj24 -eq 2 -and $aj24top -eq 30 -and (($ajOut -join ' ') -match 'fabricated=30')) `
        'AJ24 对抗自测：30 条聚合糊弄声明（大声明包 3 条假原子）分解后 30/30 FABRICATED 捕获，exit 2（糊弄句没有拆条豁免权）' "e=$aj24 top=$aj24top"
}


