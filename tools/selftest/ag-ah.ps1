# =====================================================================================
"== AG. 反造假核心层：attest 哈希链（防篡改防重复）/ claim_audit 三态 / 编排链集成 =="
# 每条断言对着一个造假面：账改不了（payload 复算）、丢不了（断链即报）、数不了两遍
# （去重键结构性拒绝）；声明不许当真（无证据=UNVERIFIED）、与现实矛盾=FABRICATED 最响
# 警报且全链拒绝。夹具全部现建，真实仓零接触。
$agPy = $null
foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
    if (-not $c) { continue }
    $agSrc = Resolve-Python $c
    if (-not $agSrc) { continue }
    if ((& $agSrc -c 'print(1)' 2>$null) -eq '1') { $agPy = $agSrc; break }
}
if (-not $agPy) {
    "  SKIP  AG0 找不到可用的 Python，跳过反造假核心层检查"
    $skipped += 30
} else {
    $agEnc = New-Object System.Text.UTF8Encoding($false)
    $atPy = Join-Path $tools 'attest.py'
    $caPy = Join-Path $tools 'claim_audit.py'
    $avPy = Join-Path $tools 'agent_verify.py'
    $ldPy = Join-Path $tools 'ledger.py'

    function Invoke-At([string[]]$atArgs) {
        $script:agOut = @(& $agPy $atPy @atArgs 2>&1)
        return $LASTEXITCODE
    }
    function Invoke-Ca([string[]]$caArgs) {
        $script:agOut = @(& $agPy $caPy @caArgs 2>&1)
        return $LASTEXITCODE
    }
    function New-AgFixture([string]$root) {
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
    function Invoke-AgAv([string]$root, [string]$store, [string]$receipt, [string[]]$extra) {
        $argsAv = @($avPy, '-Root', $root, '-Changed', (Join-Path $root 'pkg\core.py'), '-Lang', 'python',
                    '-Plan', (Join-Path $root 'plan.json'), '-Store', $store, '-Receipt', $receipt) + $extra
        & $agPy @argsAv 2>&1 | Out-Null
        return $LASTEXITCODE
    }
    function Read-AgReceipt([string]$path) {
        return [IO.File]::ReadAllText($path, $agEnc) | ConvertFrom-Json
    }

    # --- AG1-AG3: 链 append/verify/balance 往返 ---
    $AgS1 = Join-Path $Work 'ag-chain1'
    $ag1a = Invoke-At @('append', '--store', $AgS1, '--kind', 'spend', '--task-id', 't1', '--agent-id', 'ag1', '--runid', 'r1', '--claimed-tokens', '100')
    $ag1b = Invoke-At @('append', '--store', $AgS1, '--kind', 'grant', '--task-id', 't1', '--agent-id', 'ag1', '--runid', 'r2', '--claimed-tokens', '50')
    $ag1c = Invoke-At @('append', '--store', $AgS1, '--kind', 'correction', '--task-id', 't1', '--agent-id', 'ag1', '--runid', 'r3', '--claimed-tokens', '-20')
    Assert-True ($ag1a -eq 0 -and $ag1b -eq 0 -and $ag1c -eq 0) `
        'AG1 链 append x3 全成（spend/grant/correction 各一）' "e=$ag1a/$ag1b/$ag1c"
    $ag2 = Invoke-At @('verify', '--store', $AgS1)
    Assert-True ($ag2 -eq 0 -and ($agOut -join ' ') -match 'chain OK \(3 entries') `
        'AG2 verify 全链复算逐条验 OK 且条数锚点' (($agOut -join ' '))
    $ag3 = Invoke-At @('balance', '--store', $AgS1, '--task', 't1')
    $ag3txt = $agOut -join ' '
    Assert-True ($ag3 -eq 0 -and $ag3txt -match 'spent: 100' -and $ag3txt -match 'granted: 50' `
        -and $ag3txt -match 'corrections: -20' -and $ag3txt -match 'spent_net \(budget-gate facing\): 80') `
        'AG3 balance --task 逐数正确（spent_net=spent+corrections 是闸面口径）' $ag3txt
    $ag3b = Invoke-At @('balance', '--store', $AgS1, '--agent', 'ag1')
    Assert-True ($ag3b -eq 0 -and (($agOut -join ' ') -match 'spent: 100')) `
        'AG3b balance --agent 认同一本账' (($agOut -join ' '))

    # --- AG4: 断链检测报第一条断点（篡改/删行/重放三种断法）---
    $agLines = [IO.File]::ReadAllLines((Join-Path $AgS1 'attest-ledger.jsonl'), $agEnc)
    $AgS1t = Join-Path $Work 'ag-chain1-tamper'
    New-Item -ItemType Directory -Force -Path $AgS1t | Out-Null
    [IO.File]::WriteAllLines((Join-Path $AgS1t 'attest-ledger.jsonl'),
        @($agLines[0], $agLines[1].Replace('"claimed_tokens":50', '"claimed_tokens":999'), $agLines[2]), $agEnc)
    $ag4 = Invoke-At @('verify', '--store', $AgS1t)
    Assert-True ($ag4 -eq 1 -and ($agOut -join ' ') -match 'payload_hash mismatch at seq 2') `
        'AG4 篡改中段字段→verify 报第一条断点 seq 2（payload 复算不符，改过的账藏不住）' (($agOut -join ' '))
    $AgS1g = Join-Path $Work 'ag-chain1-gap'
    New-Item -ItemType Directory -Force -Path $AgS1g | Out-Null
    [IO.File]::WriteAllLines((Join-Path $AgS1g 'attest-ledger.jsonl'), @($agLines[0], $agLines[2]), $agEnc)
    $ag4b = Invoke-At @('verify', '--store', $AgS1g)
    Assert-True ($ag4b -eq 1 -and ($agOut -join ' ') -match 'seq 3 out of order at position 2') `
        'AG4b 删中段→seq 断报第一条断点（账凭空消失即报）' (($agOut -join ' '))
    $AgS1r = Join-Path $Work 'ag-chain1-replay'
    New-Item -ItemType Directory -Force -Path $AgS1r | Out-Null
    [IO.File]::WriteAllLines((Join-Path $AgS1r 'attest-ledger.jsonl'),
        @($agLines[0], $agLines[1], $agLines[2], $agLines[0]), $agEnc)
    $ag4c = Invoke-At @('verify', '--store', $AgS1r)
    Assert-True ($ag4c -eq 1 -and ($agOut -join ' ') -match 'position 4') `
        'AG4c 重放旧行（重复 payload）→拒并点名断点' (($agOut -join ' '))

    # --- AG5: 同一 (agent,task,runid,kind) 重复 spend 拒 ---
    $ag5 = Invoke-At @('append', '--store', $AgS1, '--kind', 'spend', '--task-id', 't1', '--agent-id', 'ag1', '--runid', 'r1', '--claimed-tokens', '100')
    $ag5lines = [IO.File]::ReadAllLines((Join-Path $AgS1 'attest-ledger.jsonl'), $agEnc)
    Assert-True ($ag5 -eq 1 -and @($ag5lines).Count -eq 3) `
        'AG5 同一 spend 重复 append 拒且账面行数不变（重复记账结构性不可能）' "e=$ag5 lines=$(@($ag5lines).Count)"

    # --- AG6: import 收编 cost-ledger 已有 spent 账 ---
    $AgLed = Join-Path $Work 'ag-import-cost.json'
    & $agPy $ldPy -Mode add -Ledger $AgLed -Task 'av|t9' -Key 'av|rimp1|spent' -Tokens 4321 -Agent-Id 'imp9' 2>&1 | Out-Null
    & $agPy $ldPy -Mode add -Ledger $AgLed -Task 'av|t9' -Key 'av|rimp2|cmd1|aa' -Wall 2.5 2>&1 | Out-Null
    $AgS3 = Join-Path $Work 'ag-import'
    $ag6 = Invoke-At @('import', '--store', $AgS3, '--from-ledger', $AgLed)
    Assert-True ($ag6 -eq 0 -and ($agOut -join ' ') -match 'imported=1 skipped=0') `
        'AG6 import 收编 cost-ledger spent 行（wall-only 行不是 token 账不收）' (($agOut -join ' '))
    $ag6b = Invoke-At @('balance', '--store', $AgS3, '--task', 't9')
    Assert-True ($ag6b -eq 0 -and (($agOut -join ' ') -match 'spent: 4321')) `
        'AG6b balance 认收编后的旧账（已有账不凭空消失）' (($agOut -join ' '))
    $ag6c = Invoke-At @('import', '--store', $AgS3, '--from-ledger', $AgLed)
    $ag6lines = [IO.File]::ReadAllLines((Join-Path $AgS3 'attest-ledger.jsonl'), $agEnc)
    Assert-True ($ag6c -eq 0 -and ($agOut -join ' ') -match 'imported=0 skipped=1' -and @($ag6lines).Count -eq 1) `
        'AG6c 重导入全跳过（同一笔账不数两遍）' "e=$ag6c lines=$(@($ag6lines).Count)"

    # --- AG7: 坏 JSONL fail-closed ---
    $AgS1c = Join-Path $Work 'ag-chain1-corrupt'
    New-Item -ItemType Directory -Force -Path $AgS1c | Out-Null
    [IO.File]::WriteAllLines((Join-Path $AgS1c 'attest-ledger.jsonl'),
        @($agLines[0], '{bad', $agLines[2]), $agEnc)
    $ag7 = Invoke-At @('append', '--store', $AgS1c, '--kind', 'spend', '--task-id', 'x', '--agent-id', 'y', '--runid', 'z', '--claimed-tokens', '5')
    Assert-True ($ag7 -eq 1) 'AG7 坏 JSONL：append 拒（不在半截账上记新账）' "e=$ag7"
    $ag7b = Invoke-At @('balance', '--store', $AgS1c)
    Assert-True ($ag7b -eq 1) 'AG7b 坏 JSONL：balance 拒（破账上没有数字）' "e=$ag7b"
    $ag7c = Invoke-At @('verify', '--store', $AgS1c)
    Assert-True ($ag7c -eq 1 -and ($agOut -join ' ') -match 'line 2') `
        'AG7c 坏 JSONL：verify 点名坏行行号' (($agOut -join ' '))

    # --- AG8-AG10: claim_audit 三态各至少 2 条 ---
    $AgC = Join-Path $Work 'ag-claims-root'
    New-Item -ItemType Directory -Force -Path (Join-Path $AgC 'pkg'), (Join-Path $AgC 'tests'), `
        (Join-Path $AgC 'artifacts'), (Join-Path $Work 'ag-rc') | Out-Null
    New-File (Join-Path $AgC 'pkg\core.py') "def f(): return 1$nl"
    New-File (Join-Path $AgC 'tests\test_core.py') "def test_f(): assert 1$nl"
    New-File (Join-Path $AgC 'tests\test_other.py') "def test_o(): assert 1$nl"
    New-File (Join-Path $AgC 'tests\test_red.py') "def test_r(): assert 0$nl"
    New-File (Join-Path $AgC 'artifacts\bench.txt') "guard_overhead_ratio 2.35x receipt_full_bytes 4800$nl"
    New-File (Join-Path $Work 'ag-rc\rc-green.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/test_core.py -q","exit":0}]}'
    New-File (Join-Path $Work 'ag-rc\rc-red.json') '{"at":"fixture","run":[{"command":"python -m pytest tests/test_red.py -q","exit":1}]}'
    $agRcGlob = Join-Path $Work 'ag-rc\*.json'

    New-File (Join-Path $Work 'ag-claims-v.jsonl') ((@(
        '{"claim":"pkg/core.py exists on disk","kind":"file-exists"}',
        '{"claim":"tests/test_core.py all green","kind":"test-pass"}') -join $nl) + $nl)
    $ag8 = Invoke-Ca @('-Claims', (Join-Path $Work 'ag-claims-v.jsonl'), '-Root', $AgC, '-Receipts', $agRcGlob)
    $ag8v = @($agOut | Where-Object { $_ -match '\] VERIFIED' }).Count
    Assert-True ($ag8 -eq 0 -and $ag8v -eq 2) `
        'AG8 VERIFIED x2（file-exists 带内容哈希 + test-pass 有绿 receipt）exit 0' "e=$ag8 v=$ag8v"

    New-File (Join-Path $Work 'ag-claims-u.jsonl') ((@(
        '{"claim":"session spent 777 tokens","kind":"number"}',
        '{"claim":"tests/test_other.py all green","kind":"test-pass"}') -join $nl) + $nl)
    $ag9 = Invoke-Ca @('-Claims', (Join-Path $Work 'ag-claims-u.jsonl'), '-Root', $AgC, '-Receipts', $agRcGlob)
    $ag9u = @($agOut | Where-Object { $_ -match '\] UNVERIFIED' }).Count
    Assert-True ($ag9 -eq 1 -and $ag9u -eq 2) `
        'AG9 UNVERIFIED x2（数字无出处 + 测试存在但 receipt 无 verdict）exit 1（不许当真）' "e=$ag9 u=$ag9u"

    New-File (Join-Path $Work 'ag-claims-f.jsonl') ((@(
        '{"claim":"tests/ghost_rs.rs all green","kind":"test-pass"}',
        '{"claim":"tests/test_red.py all green","kind":"test-pass"}') -join $nl) + $nl)
    $ag10 = Invoke-Ca @('-Claims', (Join-Path $Work 'ag-claims-f.jsonl'), '-Root', $AgC, '-Receipts', $agRcGlob)
    $ag10f = @($agOut | Where-Object { $_ -match '\] FABRICATED' }).Count
    Assert-True ($ag10 -eq 2 -and $ag10f -eq 2 -and (($agOut -join ' ') -match 'is RED')) `
        'AG10 FABRICATED x2（测试文件不存在 + 声称绿实际最近 verdict 是红）exit 2（最响警报）' "e=$ag10 f=$ag10f"

    # --- AG11: claims 文件自身 fail-closed ---
    New-File (Join-Path $Work 'ag-claims-bad.jsonl') ((@(
        '{"claim":"ok line","kind":"file-exists"}', '{bad') -join $nl) + $nl)
    $ag11 = Invoke-Ca @('-Claims', (Join-Path $Work 'ag-claims-bad.jsonl'), '-Root', $AgC)
    Assert-True ($ag11 -eq 3) 'AG11 claims 坏行→exit 3 拒整份（半读的声明集不许有一半被当真）' "e=$ag11"
    # 机器路径形态运行期拼接（L106：夹具原文不许出现隐私闸认识的连续命中串）
    $agMp = 'X' + ':/Us' + 'ers/someone/notes.md'
    New-File (Join-Path $Work 'ag-claims-mp.jsonl') ('{"claim":"see ' + $agMp + ' for detail","kind":"file-exists"}' + $nl)
    $ag11b = Invoke-Ca @('-Claims', (Join-Path $Work 'ag-claims-mp.jsonl'), '-Root', $AgC)
    Assert-True ($ag11b -eq 3) 'AG11b claims 带机器路径→exit 3 拒（审计可能随仓提交，盘符形态不进门）' "e=$ag11b"

    # --- AG12/AG13: agent_verify --claims-file 集成 ---
    $AgA = Join-Path $Work 'ag-av'
    New-AgFixture $AgA
    New-File (Join-Path $AgA 'plan.json') '{"proven":true,"commands":["echo ag > ag.txt"],"unproven":[]}'
    $storeA = Join-Path $Work 'ag-store-av'
    $storeB = Join-Path $Work 'ag-store-decl'
    $storeC = Join-Path $Work 'ag-store-import'
    $storeCon = Join-Path $Work 'ag-store-con'
    New-File (Join-Path $Work 'ag-av-f.jsonl') ('{"claim":"tests/ghost_rs.rs all green","kind":"test-pass"}' + $nl)
    $ag12 = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-fab.json') @('--claims-file', (Join-Path $Work 'ag-av-f.jsonl'))
    $ag12doc = Read-AgReceipt (Join-Path $Work 'ag-rc-fab.json')
    $ag12steps = @($ag12doc.steps | ForEach-Object { $_.step })
    Assert-True ($ag12 -eq 1 -and $ag12doc.verdict -eq 'rejected: fabricated claims' -and ($ag12steps -notcontains 'run')) `
        'AG12 --claims-file 含 FABRICATED→全链拒绝在 run 前（模型说什么不算什么）' "e=$ag12 v=$($ag12doc.verdict)"
    New-File (Join-Path $Work 'ag-av-ok.jsonl') ('{"claim":"pkg/core.py exists","kind":"file-exists"}' + $nl)
    $ag13 = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-ok.json') @('--claims-file', (Join-Path $Work 'ag-av-ok.jsonl'))
    $ag13doc = Read-AgReceipt (Join-Path $Work 'ag-rc-ok.json')
    Assert-True ($ag13 -eq 0 -and $ag13doc.claims.total -eq 1 -and $ag13doc.claims.verified -eq 1) `
        'AG13 --claims-file 全 VERIFIED→链通过且回执带 claims 汇总（appended 字段）' "e=$ag13 v=$($ag13doc.verdict)"
    $ag13b = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-ok-c.json') @('--claims-file', (Join-Path $Work 'ag-av-ok.jsonl'), '--compact')
    $ag13bdoc = Read-AgReceipt (Join-Path $Work 'ag-rc-ok-c.json')
    Assert-True ($ag13b -eq 0 -and ($ag13bdoc.PSObject.Properties.Name -contains 'claims') -and $ag13bdoc.claims.verified -eq 1) `
        'AG13b compact 回执同样携带 claims 汇总（compact 只砍文本不砍判定）' "e=$ag13b"

    # --- AG14/AG15: --spent-token 上链 + 预算闸走链余额 ---
    $ag14 = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-sp1.json') @('--task-id', 'agt1', '--spent-token', '777')
    $ag14doc = Read-AgReceipt (Join-Path $Work 'ag-rc-sp1.json')
    Assert-True ($ag14 -eq 0 -and $ag14doc.volatile.attest.appended -eq $true -and $ag14doc.volatile.attest.seq -eq 1 `
        -and (Test-Path (Join-Path $storeA 'attest-ledger.jsonl'))) `
        'AG14 --spent-token 落认证链（回执 attest.appended=true、seq=1、链文件在 store）' "e=$ag14 seq=$($ag14doc.volatile.attest.seq)"
    $ag15 = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-bg1.json') @('--task-id', 'agt1', '--budget-token', '5000')
    $ag15doc = Read-AgReceipt (Join-Path $Work 'ag-rc-bg1.json')
    Assert-True ($ag15 -eq 0 -and $ag15doc.volatile.budget.recorded_tokens -eq 777 `
        -and $ag15doc.volatile.budget.remaining -eq 4223 -and $ag15doc.volatile.budget.source -eq 'attest-chain') `
        'AG15 预算闸消费认证链余额（777 已认证，4223=5000-777，source=attest-chain）' "src=$($ag15doc.volatile.budget.source) rem=$($ag15doc.volatile.budget.remaining)"
    $ag15b = Invoke-AgAv $AgA $storeB (Join-Path $Work 'ag-rc-bg2.json') @('--task-id', 'agt2', '--budget-token', '5000')
    $ag15bdoc = Read-AgReceipt (Join-Path $Work 'ag-rc-bg2.json')
    Assert-True ($ag15b -eq 0 -and $ag15bdoc.volatile.budget.source -eq 'declared-only' -and $null -eq $ag15bdoc.volatile.budget.recorded_tokens) `
        'AG15b 无链维持声明制并如实标注 declared-only（recorded 如实为空）' "src=$($ag15bdoc.volatile.budget.source)"

    # --- AG16: 并发 append 链不断 ---
    $ag16procs = @()
    for ($i = 1; $i -le 6; $i++) {
        $ag16procs += Start-Process -FilePath $agPy -ArgumentList @($atPy, 'append', '--store', $storeCon, `
            '--kind', 'spend', '--task-id', 'tc', '--agent-id', 'ac', '--runid', "r$i", '--claimed-tokens', '10') `
            -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work "ag-con$i.out") -RedirectStandardError (Join-Path $Work "ag-con$i.err")
    }
    foreach ($p in $ag16procs) { $null = $p.WaitForExit() }
    $ag16exits = @($ag16procs | ForEach-Object { $_.ExitCode })
    $ag16b = Invoke-At @('verify', '--store', $storeCon)
    Assert-True (@($ag16exits | Where-Object { $_ -ne 0 }).Count -eq 0) `
        'AG16 并发 6 append 全成功（锁窗口内排队，不拒不丢）' "exits=$($ag16exits -join ',')"
    Assert-True ($ag16b -eq 0 -and ($agOut -join ' ') -match 'chain OK \(6 entries') `
        'AG16b 并发产物链完整（seq 连续、无重键、逐条复算过）' (($agOut -join ' '))

    # --- AG17: import 收编后预算闸认旧账 ---
    & $agPy $ldPy -Mode add -Ledger (Join-Path $storeC 'cost-ledger.json') -Task 'av|agt3' -Key 'av|rimp1|spent' -Tokens 600 -Agent-Id 'imp9' 2>&1 | Out-Null
    $ag17imp = Invoke-At @('import', '--store', $storeC, '--from-ledger', (Join-Path $storeC 'cost-ledger.json'))
    $ag17 = Invoke-AgAv $AgA $storeC (Join-Path $Work 'ag-rc-imp.json') @('--task-id', 'agt3', '--budget-token', '1000')
    $ag17doc = Read-AgReceipt (Join-Path $Work 'ag-rc-imp.json')
    Assert-True ($ag17imp -eq 0 -and $ag17 -eq 0 -and $ag17doc.volatile.budget.recorded_tokens -eq 600 `
        -and $ag17doc.volatile.budget.remaining -eq 400) `
        'AG17 import 收编旧账→预算闸认（600 已认证，400=1000-600，旧账不算 air）' "imp=$ag17imp e=$ag17 rem=$($ag17doc.volatile.budget.remaining)"

    # --- AG18: 多次 spend 累计入闸 ---
    $ag18 = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-sp2.json') @('--task-id', 'agt1', '--spent-token', '888')
    $ag18b = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-bg3.json') @('--task-id', 'agt1', '--budget-token', '9999')
    $ag18doc = Read-AgReceipt (Join-Path $Work 'ag-rc-bg3.json')
    Assert-True ($ag18 -eq 0 -and $ag18b -eq 0 -and $ag18doc.volatile.budget.recorded_tokens -eq 1665 `
        -and $ag18doc.volatile.budget.remaining -eq 8334) `
        'AG18 两次 spend 累计（1665=777+888，链余额逐次累加不丢）' "rem=$($ag18doc.volatile.budget.remaining)"

    # --- AG15c: 链被篡改→预算闸 fail-closed（放最后：改坏 storeA 的账）---
    $agChain = Join-Path $storeA 'attest-ledger.jsonl'
    [IO.File]::WriteAllText($agChain,
        [IO.File]::ReadAllText($agChain, $agEnc).Replace('"claimed_tokens":777', '"claimed_tokens":111'), $agEnc)
    $ag15c = Invoke-AgAv $AgA $storeA (Join-Path $Work 'ag-rc-bg4.json') @('--task-id', 'agt1', '--budget-token', '5000')
    $ag15cdoc = Read-AgReceipt (Join-Path $Work 'ag-rc-bg4.json')
    Assert-True ($ag15c -eq 1 -and $ag15cdoc.verdict -eq 'refused by attest ledger') `
        'AG15c 链被篡改→预算闸 fail-closed 拒（闸不信任自己的账就不放行）' "e=$ag15c v=$($ag15cdoc.verdict)"
}


# =====================================================================================
"== AH. terminology: 概念契约（防偷换概念）——锚点漂移/混用/孤儿三类漂移机器可查 =="
# 术语表是概念契约：同一个词在权威定义、回执、断言之间悄悄换义是造假的温床。每条断言
# 对着一个真实失效模式：权威行被改写（ANCHOR-LOST）、代码挪行使锚点错位（ANCHOR-MOVED）、
# 某词与它不许混用的词在同一行出现（MIX）、登记处比词表活得久（ORPHAN）、棘轮被绕过
# （改定义不带 --reason）。纪律：本段里凡枚举术语或正反对照的行必须自带守卫词
# （严禁/不是/不许），否则本组会被自己钉住的 MIX 规则拦下——这正是被检验的行为。
$ahPy = $null
foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
    if (-not $c) { continue }
    $ahSrc = Resolve-Python $c
    if (-not $ahSrc) { continue }
    if ((& $ahSrc -c 'print(1)' 2>$null) -eq '1') { $ahPy = $ahSrc; break }
}
if (-not $ahPy) {
    "  SKIP  AH0 找不到可用的 Python，跳过术语契约检查"
    $skipped += 26
} else {
    $termPy = Join-Path $tools 'terminology.py'
    $ahEnc = New-Object System.Text.UTF8Encoding($false)

    function Invoke-Terms {
        param([string]$root, [string]$registry, [string]$files)
        $argz = @($termPy, 'check', '--root', $root)
        if ($registry) { $argz += @('--registry', $registry) }
        if ($files) { $argz += @('--files', $files) }
        & $ahPy @argz 2>&1
    }

    # --- 夹具：按注册表 anchors 把权威文件逐字复制到临时根（复制真实文件来测漂移检出）---
    $ahTermsDoc = [IO.File]::ReadAllText((Join-Path $repo '.agent\terms.json'), $ahEnc) | ConvertFrom-Json
    $AhFx = Join-Path $Work 'ah-fixture'
    $ahFiles = @('docs\ERRORS.md', 'tools\selftest.ps1')
    foreach ($t in $ahTermsDoc.terms) {
        foreach ($a in $t.anchors) {
            $ahFiles += (($a -split ':', 2)[0] -replace '/', '\')
        }
    }
    foreach ($f in ($ahFiles | Select-Object -Unique)) {
        $dst = Join-Path $AhFx $f
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item (Join-Path $repo $f) $dst -Force
    }
    $ahRegFx = Join-Path $AhFx 'reg.json'
    Copy-Item (Join-Path $repo '.agent\terms.json') $ahRegFx -Force
    function Copy-AhFixture([string]$dst) {
        New-Item -ItemType Directory -Force -Path $dst | Out-Null
        Copy-Item (Join-Path $AhFx '*') $dst -Recurse -Force
    }

    # AH1 全绿路径：真仓 check exit 0（默认面=护栏手册+ERRORS+tools/*.py+selftest 断言名）
    $null = Invoke-Terms $repo ''
    Assert-True ($LASTEXITCODE -eq 0) 'AH1 真仓 check 全绿（17 术语 35 锚点全部仍在权威位置）' "exit=$LASTEXITCODE"

    # AH2/AH3 契约形状
    Assert-True ($ahTermsDoc.terms.Count -ge 12) 'AH2 注册表至少 12 条术语（概念契约不许缩水）' "n=$($ahTermsDoc.terms.Count)"
    $ahShapeOk = $true
    foreach ($t in $ahTermsDoc.terms) {
        if (-not $t.term -or -not $t.definition -or -not $t.status -or @($t.anchors).Count -lt 1) { $ahShapeOk = $false }
        if ($t.mix -notin @('co', 'forms', 'exclusive', 'none')) { $ahShapeOk = $false }
    }
    Assert-True $ahShapeOk 'AH3 每条术语 term/definition/status/anchors/mix 齐全（登记处形状钉死）' ''

    # AH4/AH4b 核心概念逐一在册（枚举行自带守卫词，防自吞 MIX）
    # 词与词严禁混用，所以下面两行枚举同线出现不构成混用——守卫词就是给枚举行的。
    $ahCore = @('proven', 'censored', 'failed', 'sound', 'declared', 'wall', 'token', 'caps', 'owner_root', 'change', 'verdict', 'fail-closed', 'ratchet', 'gate', 'triage', 'worktree')  # 词表本体：词与词严禁混用，同线枚举不是偷换
    $ahMissing = @($ahCore | Where-Object { $ahTermsDoc.terms.term -notcontains $_ })
    Assert-True ($ahMissing.Count -eq 0) 'AH4 核心概念逐一在册（16 个，词与词严禁混用：proven、censored、failed、sound、declared、wall、token、caps、owner_root、change、verdict、fail-closed、ratchet、gate、triage、worktree）' ($ahMissing -join ',')
    Assert-True ($ahTermsDoc.terms.term -contains '已跑通') 'AH4b 完成度状态词（已跑通/已实现未测/组件/已否证）的代表词在册——声明审计词族' ''

    # AH4c 锚点逐一真实存在：文件在、行号对、引文逐字落在登记的行上（登记处不说谎）
    $ahAnchorBad = @()
    foreach ($t in $ahTermsDoc.terms) {
        foreach ($a in $t.anchors) {
            $p1 = $a -split ':', 2
            $p2 = $p1[1] -split ':', 2
            $apath = Join-Path $repo ($p1[0] -replace '/', '\')
            if (-not ([IO.File]::Exists($apath))) { $ahAnchorBad += $a; continue }
            $aline = [IO.File]::ReadAllLines($apath, $ahEnc)
            if ([int]$p2[0] -gt $aline.Count -or -not $aline[[int]$p2[0] - 1].Contains($p2[1])) { $ahAnchorBad += $a }
        }
    }
    Assert-True ($ahAnchorBad.Count -eq 0) 'AH4c 每条锚点：文件存在且引文逐字落在登记的行上' ($ahAnchorBad -join ' | ')

    # AH5/AH6 混用正反例：夹具文本把 censored 冒充 failed——不许（MIX 必中）；带守卫的对照行放行
    $ahTheft = 'resume ledger status: censored means the task already ' + 'fai' + 'led completely'
    New-File (Join-Path $AhFx 'ah-bad.md') ($ahTheft + $nl)
    $ahBadOut = @(Invoke-Terms $AhFx $ahRegFx 'ah-bad.md')
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ahBadOut) -join "`n") -match 'MIX censored')) `
        'AH5 混用正例：censored 不许写成 failed——这样的文本必中（exit 1）' "exit=$LASTEXITCODE"
    New-File (Join-Path $AhFx 'ah-good.md') "censored is not a failure; the resume ledger has no failed status$nl"
    $null = Invoke-Terms $AhFx $ahRegFx 'ah-good.md'
    Assert-True ($LASTEXITCODE -eq 0) 'AH6 混用反例：对照行（censored 不是 failed）不误报' "exit=$LASTEXITCODE"

    # AH7 锚点失效：把权威文件里的定义行改坏（正文里把"不是失败"改成"是失败"的真实偷换形态）
    $AhLost = Join-Path $Work 'ah-lost'
    Copy-AhFixture $AhLost
    $ahRp = Join-Path $AhLost 'tools\resume.py'
    $ahOldTxt = [IO.File]::ReadAllText($ahRp, $ahEnc)
    $ahNewTxt = $ahOldTxt.Replace('explicitly not a failure', 'explicitly a failure')
    [IO.File]::WriteAllText($ahRp, $ahNewTxt, $ahEnc)
    $ahLostOut = @(Invoke-Terms $AhLost (Join-Path $AhLost 'reg.json'))
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ahLostOut) -join "`n") -match 'ANCHOR-LOST censored')) `
        'AH7 锚点失效：权威行被改写必报 ANCHOR-LOST（exit 1）' "exit=$LASTEXITCODE"

    # AH8 锚点移位：引文还在但代码挪行，锚点行号错位必报
    $AhMoved = Join-Path $Work 'ah-moved'
    Copy-AhFixture $AhMoved
    $ahRp2 = Join-Path $AhMoved 'tools\resume.py'
    $ahKept = @([IO.File]::ReadAllLines($ahRp2, $ahEnc) | Where-Object { $_ -notmatch '^Why censoring is not failure' })
    [IO.File]::WriteAllLines($ahRp2, $ahKept, $ahEnc)
    $ahMovedOut = @(Invoke-Terms $AhMoved (Join-Path $AhMoved 'reg.json'))
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ahMovedOut) -join "`n") -match 'ANCHOR-MOVED censored')) `
        'AH8 锚点移位：引文仍在但不在登记行必报 ANCHOR-MOVED（exit 1）' "exit=$LASTEXITCODE"

    # AH9 孤儿术语：登记处收下死词，check 审出"登记处比词表活得久"。
    # 死词与匹配串都拆形构造（L106 口径）——夹具里的 selftest.ps1 副本若含连续词面，
    # 孤儿检查会把它当成"词还活着"，检验就被检验者自己放走了。
    $AhOrp = Join-Path $Work 'ah-orphan'
    Copy-AhFixture $AhOrp
    $ahOrpReg = Join-Path $AhOrp 'reg.json'
    $ahDeadWord = 'zzz-orphan-' + 'qx'
    $null = & $ahPy $termPy add --root $AhOrp --registry $ahOrpReg --term $ahDeadWord --definition 'a word the vocabulary forgot' --anchor 'tools/resume.py:23:censored   closed without finishing -- explicitly not a failure' 2>&1
    Assert-True ($LASTEXITCODE -eq 0) 'AH9a add 死词收下（锚点仍真实，先登记再由 check 审腐烂）' "exit=$LASTEXITCODE"
    $ahOrpOut = @(Invoke-Terms $AhOrp $ahOrpReg)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ahOrpOut) -join "`n") -match ('ORPHAN ' + $ahDeadWord))) `
        'AH9 孤儿术语：词在代码/扫描面/家都不存在必报（登记处腐烂机器可查）' "exit=$LASTEXITCODE"

    # AH10 棘轮：概念契约只紧不松
    $AhRat = Join-Path $Work 'ah-ratchet'
    Copy-AhFixture $AhRat
    $ahRatReg = Join-Path $AhRat 'reg.json'
    $null = & $ahPy $termPy update --root $AhRat --registry $ahRatReg --term censored --definition 'new meaning, same word' 2>&1
    Assert-True ($LASTEXITCODE -eq 2) 'AH10 definition 改动缺 --reason 直接拒绝（概念不许悄悄换义）' "exit=$LASTEXITCODE"
    $null = & $ahPy $termPy update --root $AhRat --registry $ahRatReg --term censored --forbidden 'failure' 2>&1  # 收窄禁词不许：基线只紧不松
    Assert-True ($LASTEXITCODE -eq 2) 'AH10b forbidden 收窄缺 --reason 直接拒绝（基线只紧不松）' "exit=$LASTEXITCODE"
    $null = & $ahPy $termPy update --root $AhRat --registry $ahRatReg --term censored --definition 'new meaning, same word' --reason '口径由 owner 明示更新' 2>&1
    Assert-True ($LASTEXITCODE -eq 0) 'AH10c definition 改动带 --reason 放行' "exit=$LASTEXITCODE"
    $ahHist = [IO.File]::ReadAllText($ahRatReg, $ahEnc) | ConvertFrom-Json
    Assert-True (@($ahHist.history | Where-Object { $_.term -eq 'censored' -and $_.reason -match 'owner' }).Count -ge 1) `
        'AH10d 改动理由落进 history（概念变动可审计）' ''

    # AH11 add 的两道 fail-closed
    $AhAdd = Join-Path $Work 'ah-add'
    Copy-AhFixture $AhAdd
    $ahAddReg = Join-Path $AhAdd 'reg.json'
    $null = & $ahPy $termPy add --root $AhAdd --registry $ahAddReg --term censored --definition dup --anchor 'tools/resume.py:23:censored   closed without finishing -- explicitly not a failure' 2>&1
    Assert-True ($LASTEXITCODE -eq 2) 'AH11 add 重复术语拒绝（术语不许静默重定义）' "exit=$LASTEXITCODE"
    $null = & $ahPy $termPy add --root $AhAdd --registry $ahAddReg --term never-was --definition x --anchor 'tools/resume.py:999:this line does not exist' 2>&1
    Assert-True ($LASTEXITCODE -eq 2) 'AH11b add 假锚点 fail-closed 拒绝（登记处永不记谎）' "exit=$LASTEXITCODE"

    # AH12/AH13 exit 2 两面：坏注册表 fail-closed、扫描文件缺失
    $AhBadReg = Join-Path $Work 'ah-badreg'
    New-Item -ItemType Directory -Force -Path (Join-Path $AhBadReg '.agent') | Out-Null
    [IO.File]::WriteAllText((Join-Path $AhBadReg '.agent\terms.json'), '{bad json', $ahEnc)
    $ahBadRegOut = @(Invoke-Terms $AhBadReg '')
    Assert-True ($LASTEXITCODE -eq 2 -and ((@($ahBadRegOut) -join ' ') -match 'fail closed') -and ((@($ahBadRegOut) -join ' ') -notmatch 'Traceback')) `
        'AH12 坏注册表 JSON fail-closed：干净拒绝不是崩溃栈（exit 2）' "exit=$LASTEXITCODE"
    $null = Invoke-Terms $AhFx $ahRegFx 'ah-nope.md'
    Assert-True ($LASTEXITCODE -eq 2) 'AH13 扫描文件缺失 exit 2（文件缺失与漂移分开记账）' "exit=$LASTEXITCODE"

    # AH14/AH15 机读面与精确计数
    $ahJsonOut = (& $ahPy $termPy check --root $repo --json 2>&1 | Out-String).Trim()
    Assert-True ($LASTEXITCODE -eq 0 -and $ahJsonOut.IndexOf("`n") -lt 0 -and $ahJsonOut -notmatch '[^\x00-\x7F]') `
        'AH14 --json 单行纯 ASCII 机读（任何解码器都读不坏）' ''
    $ahCleanOut = @(Invoke-Terms $repo '')
    Assert-True ($LASTEXITCODE -eq 0 -and (@($ahCleanOut | Where-Object { $_ -match 'terms=17 anchors=35 drift=0' }).Count -eq 1)) `
        'AH15 全绿报表精确计数行 terms=17 anchors=35 drift=0（数字是契约的一部分）' (@($ahCleanOut | Select-Object -Last 2) -join ' / ')

    # AH16/AH16b 认证与声明：外来词形态必中；严禁混用的对照行放行
    $ahFw = 'the budget is ' + 'att' + 'ested by the ledger'
    New-File (Join-Path $AhFx 'ah-foreign.md') ($ahFw + $nl)
    $ahForOut = @(Invoke-Terms $AhFx $ahRegFx 'ah-foreign.md')
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ahForOut) -join ' ') -match 'MIX declared')) `
        'AH16 认证账本冒充声明制：声明制条目的禁词形态必中（exclusive）' "exit=$LASTEXITCODE"
    New-File (Join-Path $AhFx 'ah-foreign-ok.md') "attested 与 declared 严禁混用：声明是声明，认证是认证$nl"
    $null = Invoke-Terms $AhFx $ahRegFx 'ah-foreign-ok.md'
    Assert-True ($LASTEXITCODE -eq 0) 'AH16b 严禁混用的对照行不误报' "exit=$LASTEXITCODE"

    # AH17 wall 被写成模型侧消耗的形态必中（秒与 token 不许互相冒充）
    $ahWtTheft = 'the cost note: wall is ' + 'mod' + 'el-side usage, tokens included'
    New-File (Join-Path $AhFx 'ah-wall.md') ($ahWtTheft + $nl)
    $ahWtOut = @(Invoke-Terms $AhFx $ahRegFx 'ah-wall.md')
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ahWtOut) -join ' ') -match 'MIX wall')) `
        'AH17 wall 被写成模型侧消耗的形态必中（wall 与 token 不许互相冒充）' "exit=$LASTEXITCODE"

    # AH18 默认扫描面宽度（护栏手册+ERRORS+tools/*.py+selftest 断言名）
    $ahFilesN = if (@($ahCleanOut | Where-Object { $_ -match 'terms: files=(\d+)' })) { [int]$Matches[1] } else { 0 }
    Assert-True ($ahFilesN -ge 25) 'AH18 默认扫描面至少 25 个文件（文档+工具 usage/docstring+selftest 断言名都在面上）' "files=$ahFilesN"
}

""
