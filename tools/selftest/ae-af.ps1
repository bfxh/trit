"== AE. cognition/collect: 独立训练层收集器（语料契约见 cognition/SCHEMA.md）=="
# 独立层的硬约束在这里钉住：stdlib 直跑（不经 tools/ 任何入口）、corpus 永远无原文
# （没有 --with-text 后门）、knowledge 是可入库的公开快照（幂等 + 用户路径隐私闸）、
# 全部 store 缺失时骨架可收集。夹具全在临时目录；AE17 故意用默认输出写进仓库的
# cognition/corpus/，验证 gitignore 后 git status 无感，跑完即清理。
$aePy = $null
foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
    if (-not $c) { continue }
    $aeSrc = Resolve-Python $c
    if (-not $aeSrc) { continue }
    if ((& $aeSrc -c 'print(1)' 2>$null) -eq '1') { $aePy = $aeSrc; break }
}
if (-not $aePy) {
    "  SKIP  AE0 找不到可用的 Python，跳过 cognition 收集器检查"
    $skipped += 32
} else {
    $col = Join-Path $repo 'cognition\collect.py'
    $aenl = [char]10
    $Ae = Join-Path $Work 'ae-cognition'
    New-Item -ItemType Directory $Ae -Force | Out-Null

    # AE1-AE3: 全部 store 缺失 = 骨架可收集（没有数据不是错误），且不写空文件冒充数据
    $Ae0 = Join-Path $Ae 'empty-root'
    New-Item -ItemType Directory $Ae0 -Force | Out-Null
    $AeOut0 = Join-Path $Ae 'out-empty'
    $ae1 = @(& $aePy $col --root $Ae0 --out $AeOut0 2>&1)
    Assert-True ($LASTEXITCODE -eq 0) 'AE1 全部 store 缺失时骨架可收集 exit=0' "exit=$LASTEXITCODE"
    Assert-True ((@($ae1) -join ' ') -match 'collect: corpus=0 events knowledge=0 pitfalls \(skipped: signals absent, watch absent, pitfalls absent\)') `
        'AE2 摘要点名三家缺席（跳过是明说的，不是静默）' (@($ae1) -join ' ')
    Assert-True (-not (Test-Path (Join-Path $AeOut0 'corpus\events.jsonl')) -and -not (Test-Path (Join-Path $AeOut0 'knowledge'))) `
        'AE3 缺席的源不写 0 行文件冒充数据' ''

    # AE4-AE9: corpus 投影 = signal export 形状 + watch 行加 event/verdict/agent_id/turn；无原文
    $AeB = Join-Path $Ae 'owner-root'
    New-Item -ItemType Directory (Join-Path $AeB '.agent') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $AeB '.agent\signals.jsonl'), (@(
            '{"ts": "2026-11-21T09:00:00+08:00", "kind": "task", "emotion_score": 0, "signals": ["imperative"], "task_hints": ["fix"], "text_len": 20, "text": "fix the thing please"}',
            '{"ts": "2026-11-21T09:05:00+08:00", "kind": "penalty", "score": 2, "reason": "argued with user intent"}'
        ) -join $aenl) + $aenl, $enc)
    [IO.File]::WriteAllText((Join-Path $AeB '.agent\watch.jsonl'), (@(
            '{"ts": "2026-11-21T09:10:00+08:00", "event": "cmd", "agent_id": "sub-1", "turn": 1, "verdict": "ok", "note": "first"}',
            '{"ts": "2026-11-21T09:11:00+08:00", "event": "test", "agent_id": "", "turn": null, "verdict": "fail", "note": ""}'
        ) -join $aenl) + $aenl, $enc)
    $AeOutB = Join-Path $Ae 'out-owner'
    $ae4 = @(& $aePy $col --root $AeB --out $AeOutB 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($ae4) -join ' ') -match 'collect: corpus=4 events knowledge=0 pitfalls \(skipped: pitfalls absent\)')) `
        'AE4 signals+watch 合并出 4 行、pitfalls 缺席被点名' (@($ae4) -join ' ')
    $aeCorpus = Join-Path $AeOutB 'corpus\events.jsonl'
    $aeDocs = @(([IO.File]::ReadAllLines($aeCorpus, $enc) | Where-Object { $_.Trim() }) | ForEach-Object { $_ | ConvertFrom-Json })
    Assert-True ($aeDocs.Count -eq 4) 'AE5 corpus 行数=4（signals 2 + watch 2，账本序）' "rows=$($aeDocs.Count)"
    $aeKeys = @($aeDocs | ForEach-Object { (@($_.PSObject.Properties.Name | Sort-Object) -join ',') })
    Assert-True ($aeKeys[0] -eq 'emotion_score,kind,penalty,signals,text_len,ts') 'AE6 signals 行字段与 SCHEMA 完全一致（export 投影六字段）' $aeKeys[0]
    Assert-True ($aeKeys[1] -eq $aeKeys[0]) 'AE6b penalty 行同形（同一份投影契约）' $aeKeys[1]
    Assert-True ($aeDocs[1].penalty -eq 2 -and $aeDocs[1].emotion_score -eq 2 -and $aeDocs[1].text_len -eq 23) `
        'AE6c penalty 行把 score 双写进 penalty/emotion_score，reason 只留长度' ''
    Assert-True ($aeDocs[0].text_len -eq 20) 'AE6d classify 行 text_len 原样来自台账（collect 不重算）' ''
    Assert-True ($aeKeys[2] -eq 'agent_id,emotion_score,event,kind,penalty,signals,text_len,ts,turn,verdict') `
        'AE7 watch 行在六字段之外加 event/verdict/agent_id/turn' $aeKeys[2]
    Assert-True ($aeDocs[2].kind -eq 'watch' -and $aeDocs[2].agent_id -eq 'sub-1' -and $aeDocs[2].turn -eq 1 -and $aeDocs[2].verdict -eq 'ok') `
        'AE7b watch 行字段值逐项正确' ''
    Assert-True ($null -eq $aeDocs[3].turn -and $aeDocs[3].verdict -eq 'fail') 'AE7c 无轮位 watch 行 turn=null 照写（不是丢字段）' ''
    $aeRaw = [IO.File]::ReadAllText($aeCorpus, $enc)
    Assert-True ($aeRaw -notmatch '"text"|"task_hints"|"reason"|"note"' `
        -and $aeRaw -notmatch 'fix the thing|argued with user intent|first') `
        'AE8 corpus 无原文（无 text/task_hints/reason/note 键，也无原文片段）' ''
    Assert-True ((($aeRaw -replace '[^\x00-\x7F]', '').Length) -eq $aeRaw.Length) 'AE8b corpus 纯 ASCII（任何宿主都读不坏）' ''
    Assert-True (-not (Test-Path (Join-Path $AeOutB 'knowledge\pitfalls.jsonl'))) 'AE9 pitfalls 缺席时 knowledge 不写（快照不冒充数据）' ''

    # AE10-AE11: knowledge 快照（公开知识、入库）与幂等
    $AeC = Join-Path $Ae 'pit-root'
    New-Item -ItemType Directory (Join-Path $AeC '.agent') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $AeC '.agent\pitfalls.jsonl'), (@(
            '{"id": "pfix-001", "cat": "git", "trigger": "staged-only file lost", "consequence": "work gone", "prevention": "stash first", "source": "docs/ERRORS.md L15", "ts": "2026-11-21T00:00:00+08:00"}',
            '{"id": "pfix-002", "cat": "api", "trigger": "win32 常量凭记忆写", "consequence": "错误指错层", "prevention": "全零 buffer 扫描", "source": "", "ts": "2026-11-21T00:00:00+08:00"}'
        ) -join $aenl) + $aenl, $enc)
    $AeOutC = Join-Path $Ae 'out-pit'
    & $aePy $col --root $AeC --out $AeOutC 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AE10 knowledge 快照落盘 exit=0' "exit=$LASTEXITCODE"
    $aeK = Join-Path $AeOutC 'knowledge\pitfalls.jsonl'
    $aeKDocs = @(([IO.File]::ReadAllLines($aeK, $enc) | Where-Object { $_.Trim() }) | ForEach-Object { $_ | ConvertFrom-Json })
    Assert-True ($aeKDocs.Count -eq 2 -and $aeKDocs[0].id -eq 'pfix-001' -and $aeKDocs[1].cat -eq 'api') 'AE10b 快照逐行保真（id/cat 原样）' ''
    Assert-True (([IO.File]::ReadAllText($aeK, $enc)) -match '凭记忆写') 'AE10c 非 ASCII 内容按 UTF-8 原样保留（不转义不丢字）' ''
    $aeKBefore = [IO.File]::ReadAllBytes($aeK)
    & $aePy $col --root $AeC --out $AeOutC 2>&1 | Out-Null
    $aeKAfter = [IO.File]::ReadAllBytes($aeK)
    Assert-True ($LASTEXITCODE -eq 0 -and (Compare-Object $aeKBefore $aeKAfter).Count -eq 0) `
        'AE11 重跑幂等：覆盖写且字节一致' "exit=$LASTEXITCODE"

    # AE12/AE13: 坏行 fail-closed 拒收并指出行号（半读的语料教一半的真相）
    $AeD = Join-Path $Ae 'bad-sig'
    New-Item -ItemType Directory (Join-Path $AeD '.agent') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $AeD '.agent\signals.jsonl'), (@(
            '{"ts": "2026-11-21T09:00:00+08:00", "kind": "task", "emotion_score": 0, "signals": [], "task_hints": [], "text_len": 1, "text": "x"}',
            'not json at all'
        ) -join $aenl) + $aenl, $enc)
    $ae12 = @(& $aePy $col --root $AeD --out (Join-Path $Ae 'out-bad') 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ae12) -join ' ') -match 'signals line 2')) `
        'AE12 signals 坏行拒收且带行号' (@($ae12) -join ' ')
    $AeE = Join-Path $Ae 'bad-watch'
    New-Item -ItemType Directory (Join-Path $AeE '.agent') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $AeE '.agent\watch.jsonl'), (@(
            '{"ts": "2026-11-21T09:00:00+08:00", "event": "cmd", "agent_id": "a", "turn": "1", "verdict": "ok", "note": ""}'
        ) -join $aenl) + $aenl, $enc)
    $ae13 = @(& $aePy $col --root $AeE --out (Join-Path $Ae 'out-bad2') 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ae13) -join ' ') -match 'watch line 1')) `
        'AE13 watch 形状漂移拒收且带行号（turn 必须是 null 或整数）' (@($ae13) -join ' ')

    # AE14/AE15: knowledge 是入库面——用户路径与坏条目都在快照门口拦。
    # 夹具输入运行期拼接（privacy_scan 不打红本文件）；反斜杠按 JSON 编码双写——
    # 磁盘上的真实泄漏行永远是合法 JSON，单反斜杠会让 json.loads 先死、断言以错误的
    # 理由变绿（见 L110）。
    $AeF = Join-Path $Ae 'pit-leak'
    New-Item -ItemType Directory (Join-Path $AeF '.agent') -Force | Out-Null
    $upFake = ('C:' + '\' + 'Users' + '\' + 'somebody' + '\' + 'notes.txt')
    $upFakeJson = $upFake.Replace('\', '\\')
    [IO.File]::WriteAllText((Join-Path $AeF '.agent\pitfalls.jsonl'), (@(
            '{"id": "pok-001", "cat": "git", "trigger": "t", "consequence": "c", "prevention": "p", "source": "s", "ts": "2026-11-21T00:00:00+08:00"}',
            ('{"id": "pleak-001", "cat": "git", "trigger": "see notes at ' + $upFakeJson + '", "consequence": "c", "prevention": "p", "source": "s", "ts": "2026-11-21T00:00:00+08:00"}')
        ) -join $aenl) + $aenl, $enc)
    $ae14 = @(& $aePy $col --root $AeF --out (Join-Path $Ae 'out-leak') 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ae14) -join ' ') -match 'pitfalls line 2') -and ((@($ae14) -join ' ') -match 'user path')) `
        'AE14 用户路径进公开知识被拦（拒收带行号，且理由是隐私而不是坏 JSON）' (@($ae14) -join ' ')
    Assert-True (-not (Test-Path (Join-Path $Ae 'out-leak\knowledge\pitfalls.jsonl'))) 'AE14b 拒收时不落快照（fail-closed，先于任何写盘）' ''
    [IO.File]::WriteAllText((Join-Path $AeF '.agent\pitfalls.jsonl'), (@(
            '{"id": "pok-001", "cat": "git", "trigger": "t", "consequence": "c", "prevention": "p", "source": "s", "ts": "2026-11-21T00:00:00+08:00"}',
            '{"id": "", "cat": "git"}'
        ) -join $aenl) + $aenl, $enc)
    $ae15 = @(& $aePy $col --root $AeF --out (Join-Path $Ae 'out-mal') 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ae15) -join ' ') -match 'pitfalls line 2')) `
        'AE15 坏条目（缺 trigger 等）拒收带行号' (@($ae15) -join ' ')

    # AE16: 没有 --with-text 后门（原文要用户自己手动交付，工具不代劳）
    & $aePy $col --root $AeB --out (Join-Path $Ae 'out-wt') --with-text 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AE16 --with-text 不是本工具的旗标（exit 2，原文不走工具）' "exit=$LASTEXITCODE"

    # AE17: corpus 落点被 gitignore——默认输出写进仓库 cognition/corpus/，git status 无感
    $stBefore = @(& git -C $repo status --porcelain -- cognition/)
    & $aePy $col --root $AeB 2>&1 | Out-Null
    $ae17code = $LASTEXITCODE
    $stAfter = @(& git -C $repo status --porcelain -- cognition/)
    Assert-True ($ae17code -eq 0 -and (Test-Path (Join-Path $repo 'cognition\corpus\events.jsonl'))) `
        'AE17 默认输出落在 cognition/corpus/（跟文件夹走，无硬编码路径）' "exit=$ae17code"
    & git -C $repo check-ignore -q cognition/corpus/events.jsonl 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AE17b corpus 被 gitignore 命中（克隆不带私有语料）' "check-ignore=$LASTEXITCODE"
    Assert-True ((@($stBefore) -join "`n") -eq (@($stAfter) -join "`n")) `
        'AE17c collect 产出后 git status（限 cognition/）零变化（语料不进 status）' ''
    Remove-Item (Join-Path $repo 'cognition\corpus') -Recurse -Force -ErrorAction SilentlyContinue

    # AE18: 调用面 fail-closed
    & $aePy $col 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AE18 缺 --root exit=2' "exit=$LASTEXITCODE"
    & $aePy $col --root (Join-Path $Ae 'no-such-root') 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AE18b --root 不是存在的目录 exit=2（不猜 cwd）' "exit=$LASTEXITCODE"
    & $aePy $col --root $AeB --wat x 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AE18c 未知旗标拒绝' "exit=$LASTEXITCODE"

    # AE19: corpus 也是快照语义——重跑覆盖、行数一致
    & $aePy $col --root $AeB --out $AeOutB 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0 -and @(([IO.File]::ReadAllLines((Join-Path $AeOutB 'corpus\events.jsonl'), $enc) | Where-Object { $_.Trim() })).Count -eq 4) `
        'AE19 corpus 重跑覆盖且行数一致' "exit=$LASTEXITCODE"
}

# =====================================================================================
"== AF. 编排链稳定性：并发锁、崩溃恢复、畸形存储、超大计划、compact/并行一致性 =="
# 每条断言都对着一个真实失效模式：并发链竞争 journal-begin、被杀进程留下的脏状态、
# 半截存储被读成空账、500 条命令的计划、同一 run 两种回执/两种门序必须可比。
$afPy = $null
foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
    if (-not $c) { continue }
    $afSrc = Resolve-Python $c
    if (-not $afSrc) { continue }
    if ((& $afSrc -c 'print(1)' 2>$null) -eq '1') { $afPy = $afSrc; break }
}
if (-not $afPy) {
    "  SKIP  AF0 找不到可用的 Python，跳过编排链稳定性检查"
    $skipped += 46
} else {
    $afEnc = New-Object System.Text.UTF8Encoding($false)
    $avPy = Join-Path $tools 'agent_verify.py'
    $jrPy = Join-Path $tools 'journal.py'
    $ldPy = Join-Path $tools 'ledger.py'
    $rsPy = Join-Path $tools 'resume.py'
    $hoPy = Join-Path $tools 'handoff.py'
    $acPy = Join-Path $repo 'scripts\agent_claims.py'

    function New-AvFixture([string]$root) {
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
    function Invoke-Av([string]$root, [string]$store, [string]$receipt, [string[]]$extra,
                       [string]$lang = 'python', [string]$changed = 'pkg\core.py') {
        $plan = if (Test-Path (Join-Path $root 'plan.json')) { Join-Path $root 'plan.json' } else { '' }
        $argsAv = @($avPy, '-Root', $root, '-Changed', (Join-Path $root $changed), '-Lang', $lang)
        if ($plan) { $argsAv += @('-Plan', $plan) }
        $argsAv += @('-Store', $store, '-Receipt', $receipt) + $extra
        & $afPy @argsAv 2>&1
    }
    function Read-Receipt([string]$path) {
        return [IO.File]::ReadAllText($path, $afEnc) | ConvertFrom-Json
    }
    function New-AvCoordFixture([string]$root) {
        New-AvFixture $root
        New-File (Join-Path $root '.gitignore') ".journal/$nl.agent/handoff/$nl"
        New-File (Join-Path $root 'pkg\other.py') "def g(): return 2$nl"
        Push-Location $root
        & git add -A 2>&1 | Out-Null
        & git -c user.email=a@b -c user.name=t commit -qm ignore 2>&1 | Out-Null
        Pop-Location
        New-File (Join-Path $root 'plan.json') '{"proven":true,"commands":["echo coord"],"unproven":[]}'
    }

    # --- AF1: 同 root 并发两条链，第二条 fail-closed（行为钉死：不竞争 journal-begin）---
    $AfA = Join-Path $Work 'af-conc'
    New-AvFixture $AfA
    New-File (Join-Path $AfA 'plan.json') '{"proven":true,"commands":["sleep 6"],"unproven":[]}'
    $storeA = Join-Path $Work 'af-store-conc'
    $avArgs = @($avPy, '-Root', $AfA, '-Changed', (Join-Path $AfA 'pkg\core.py'), '-Lang', 'python',
                '-Plan', (Join-Path $AfA 'plan.json'), '-Store', $storeA)
    $p1 = Start-Process -FilePath $afPy -ArgumentList ($avArgs + @('-Receipt', (Join-Path $Work 'af-c1.json'))) `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'af-c1.out') -RedirectStandardError (Join-Path $Work 'af-c1.err')
    $p2 = Start-Process -FilePath $afPy -ArgumentList ($avArgs + @('-Receipt', (Join-Path $Work 'af-c2.json'))) `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'af-c2.out') -RedirectStandardError (Join-Path $Work 'af-c2.err')
    $null = $p1.WaitForExit(); $null = $p2.WaitForExit()
    Assert-True (($p1.ExitCode -eq 0 -and $p2.ExitCode -eq 1) -or ($p1.ExitCode -eq 1 -and $p2.ExitCode -eq 0)) `
        'AF1 同 root 并发两链：恰好一胜一拒（fail-closed，不竞争 journal-begin）' "e1=$($p1.ExitCode) e2=$($p2.ExitCode)"
    $afLoserOut = [IO.File]::ReadAllText((Join-Path $Work ("af-c{0}.out" -f ($(if ($p1.ExitCode -eq 1) { 1 } else { 2 })))), $afEnc)
    Assert-True ($afLoserOut -match 'chain\.lock' -and $afLoserOut -match 'journal\.py (status|restore)') `
        'AF1b 拒者点名 chain lock 脏状态与恢复命令' (($afLoserOut -split "`r?`n" | Select-Object -First 2) -join ' / ')

    # --- AF2/AF3: 崩溃恢复：杀进程 → 锁与快照留下 → 下次运行诊断 → 清锁后可还原 ---
    $AfB = Join-Path $Work 'af-crash'
    New-AvFixture $AfB
    New-File (Join-Path $AfB 'plan.json') '{"proven":true,"commands":["sleep 8"],"unproven":[]}'
    $storeB = Join-Path $Work 'af-store-crash'
    $pB = Start-Process -FilePath $afPy -ArgumentList @($avPy, '-Root', $AfB, '-Changed', (Join-Path $AfB 'pkg\core.py'), `
        '-Lang', 'python', '-Plan', (Join-Path $AfB 'plan.json'), '-Store', $storeB, '-Receipt', (Join-Path $Work 'af-crash.json')) `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'af-crash.out') -RedirectStandardError (Join-Path $Work 'af-crash.err')
    Start-Sleep -Seconds 4
    $afWasAlive = (-not $pB.HasExited)
    if (-not $pB.HasExited) { $pB.Kill() }
    $null = $pB.WaitForExit()
    Assert-True ($afWasAlive -and (Test-Path (Join-Path $AfB '.journal\chain.lock'))) `
        'AF2 run 中途杀进程：锁留下（故意成为脏状态标记）' "alive=$afWasAlive"
    Assert-True (Test-Path (Join-Path $storeB 'latest\manifest.json')) `
        'AF2b 崩溃后 journal 快照还在（可诊断可还原）' ''
    $afNextOut = @(Invoke-Av $AfB $storeB (Join-Path $Work 'af-crash2.json'))
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($afNextOut) -join ' ') -match 'chain\.lock')) `
        'AF2c 下次运行检测出脏状态并给清晰诊断（exit 1）' "exit=$LASTEXITCODE"
    Remove-Item (Join-Path $AfB '.journal\chain.lock') -Force
    & $afPy $jrPy -Mode restore -Root $AfB -Store $storeB 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AF3 清锁后快照可还原（崩溃不留死账）' "exit=$LASTEXITCODE"

    # --- AF4: journal manifest 畸形 → 全链 fail-closed，不静默不抛栈 ---
    $AfM = Join-Path $Work 'af-manifest'
    New-AvFixture $AfM
    New-File (Join-Path $AfM 'plan.json') '{"proven":true,"commands":["echo m > m.txt"],"unproven":[]}'
    $storeM = Join-Path $Work 'af-store-manifest'
    $null = Invoke-Av $AfM $storeM (Join-Path $Work 'af-m1.json')
    [IO.File]::WriteAllText((Join-Path $storeM 'latest\manifest.json'), '{corrupt json', $afEnc)
    & $afPy $jrPy -Mode end -Root $AfM -Store $storeM 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AF4 journal end 对坏 manifest exit=2（不是 traceback 不是 changed）' "exit=$LASTEXITCODE"
    & $afPy $jrPy -Mode status -Root $AfM -Store $storeM 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AF4b journal status 对坏 manifest exit=2' "exit=$LASTEXITCODE"
    $null = Invoke-Av $AfM $storeM (Join-Path $Work 'af-m2.json')
    $afM2 = Read-Receipt (Join-Path $Work 'af-m2.json')
    $afM2steps = @($afM2.steps | ForEach-Object { $_.step })
    Assert-True ($LASTEXITCODE -eq 1 -and $afM2.verdict -eq 'refused by journal' -and ($afM2steps -notcontains 'run')) `
        'AF4c 全链拒绝：journal-begin 判红就不许 run（没有证据链的 run 不发生）' "verdict=$($afM2.verdict)"

    # --- AF5: ledger 畸形 → 闸 fail-closed，不读成空账 ---
    $AfL = Join-Path $Work 'af-ledger'
    New-AvFixture $AfL
    New-File (Join-Path $AfL 'plan.json') '{"proven":true,"commands":["echo l > l.txt"],"unproven":[]}'
    $storeL = Join-Path $Work 'af-store-ledger'
    New-Item -ItemType Directory -Force -Path $storeL | Out-Null
    [IO.File]::WriteAllText((Join-Path $storeL 'cost-ledger.json'), '{bad', $afEnc)
    & $afPy $ldPy -Mode add -Ledger (Join-Path $storeL 'cost-ledger.json') -Task t -Key k -Wall 1 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AF5 ledger add 对坏账 exit=2（半截账不读成空账）' "exit=$LASTEXITCODE"
    $null = Invoke-Av $AfL $storeL (Join-Path $Work 'af-l1.json') @('--budget-token', '5000', '--task-id', 'afl')
    $afL1 = Read-Receipt (Join-Path $Work 'af-l1.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afL1.verdict -eq 'refused by budget ledger' `
        -and (@($afL1.steps | ForEach-Object { $_.step }) -notcontains 'run')) `
        'AF5b 预算闸遇坏账 fail-closed（不降级成弱闸不静默）' "verdict=$($afL1.verdict)"

    # --- AF6: resume 会话文件坏 → 直接拒绝 + 链上检查点失败被点名 ---
    $AfR = Join-Path $Work 'af-resume'
    New-AvFixture $AfR
    New-Item -ItemType Directory -Force -Path (Join-Path $AfR '.agent\resume') | Out-Null
    [IO.File]::WriteAllText((Join-Path $AfR '.agent\resume\badtask.json'), '{bad', $afEnc)
    & $afPy $rsPy status badtask -Root $AfR 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AF6 resume status 对坏会话 exit=2（干净拒绝不是 traceback）' "exit=$LASTEXITCODE"
    & $afPy $rsPy begin badtask -Root $AfR 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AF6b resume begin 拒绝覆盖坏会话（fail-closed）' "exit=$LASTEXITCODE"
    New-File (Join-Path $AfR 'plan.json') '{"proven":true,"commands":["false"],"unproven":[]}'
    $storeR = Join-Path $Work 'af-store-resume'
    $null = Invoke-Av $AfR $storeR (Join-Path $Work 'af-r1.json') @('--task-id', 'badtask')
    $afR1 = Read-Receipt (Join-Path $Work 'af-r1.json')
    $afR1steps = @($afR1.steps | ForEach-Object { "$($_.step)=$($_.verdict)" })
    Assert-True ($LASTEXITCODE -eq 1 -and $afR1.verdict -eq 'command failed' `
        -and ($afR1steps -contains 'resume-progress=failed') -and ($afR1steps -contains 'resume-suspend=failed')) `
        'AF6c 命令失败+坏会话：检查点失败被回执点名（不静默吞掉）' ($afR1steps -join ',')

    # --- AF7/AF8: 超大计划 500 条（并行门）：不崩、顺序保持、逐条过 policy ---
    $AfBig = Join-Path $Work 'af-big'
    New-AvFixture $AfBig
    $afBigCmds = 0..499 | ForEach-Object { "echo b$_ > b$_.txt" }
    [IO.File]::WriteAllText((Join-Path $AfBig 'plan.json'),
        (@{ proven = $true; commands = $afBigCmds; unproven = @() } | ConvertTo-Json -Compress), $afEnc)
    $storeBig = Join-Path $Work 'af-store-big'
    $null = Invoke-Av $AfBig $storeBig (Join-Path $Work 'af-big.json') @('--parallel-gates')
    $afBigDoc = Read-Receipt (Join-Path $Work 'af-big.json')
    $afRunCmds = @($afBigDoc.run | ForEach-Object { $_.command })
    $afPolCmds = @($afBigDoc.policy | ForEach-Object { $_.command })
    Assert-True ($LASTEXITCODE -eq 0 -and @($afRunCmds).Count -eq 500 `
        -and $afRunCmds[0] -eq 'echo b0 > b0.txt' -and $afRunCmds[250] -eq 'echo b250 > b250.txt' `
        -and $afRunCmds[499] -eq 'echo b499 > b499.txt') `
        'AF7 500 条计划不崩、run 逐条执行且顺序锚点保持' "exit=$LASTEXITCODE run=$(@($afRunCmds).Count)"
    $afAlignOk = $true
    for ($i = 0; $i -lt 500; $i++) { if ($afPolCmds[$i] -ne $afRunCmds[$i]) { $afAlignOk = $false; break } }
    Assert-True ($afAlignOk -and @($afPolCmds).Count -eq 500 `
        -and (@($afBigDoc.policy | Where-Object { $_.exit -ne 0 }).Count -eq 0)) `
        'AF8 policy 500 条逐条过且与 run 顺序逐位对齐（按链序记账不是完成序）' "pol=$(@($afPolCmds).Count)"

    # --- AF9-AF12: compact 与 full 回执字段一致性 + 单行 ASCII + stdout 零感知 ---
    $AfC = Join-Path $Work 'af-cmp'
    New-AvFixture $AfC
    New-File (Join-Path $AfC 'plan.json') '{"proven":true,"commands":["echo a > a.txt","echo b > b.txt","echo c > c.txt"],"unproven":[]}'
    $storeC = Join-Path $Work 'af-store-cmp'
    $rcF = Join-Path $Work 'af-rc-full.json'; $rcCp = Join-Path $Work 'af-rc-compact.json'
    $afOutFull = @(Invoke-Av $AfC $storeC $rcF)
    $afExitFull = $LASTEXITCODE
    Remove-Item (Join-Path $AfC 'a.txt'), (Join-Path $AfC 'b.txt'), (Join-Path $AfC 'c.txt') -Force
    $afOutCmp = @(Invoke-Av $AfC $storeC $rcCp @('--compact'))
    $afExitCmp = $LASTEXITCODE
    $afFullDoc = Read-Receipt $rcF
    $afCmpDoc = Read-Receipt $rcCp
    $afFullSteps = @($afFullDoc.steps | ForEach-Object { "$($_.step)|$($_.verdict)|$($_.exit)" })
    $afCmpSteps = @($afCmpDoc.steps | ForEach-Object { "$($_.step)|$($_.verdict)|$($_.exit)" })
    $afFullRun = @($afFullDoc.run | ForEach-Object { "$($_.command)|$($_.exit)" })
    $afCmpRun = @($afCmpDoc.run | ForEach-Object { "$($_.command)|$($_.exit)" })
    Assert-True ($afExitFull -eq 0 -and $afExitCmp -eq 0 `
        -and $afFullDoc.verdict -eq $afCmpDoc.verdict -and $afFullDoc.exit -eq $afCmpDoc.exit `
        -and $afFullDoc.plan.proven -eq $afCmpDoc.proven) `
        'AF9 同一 run 两种回执：verdict/exit/proven 逐项相等' "v=$($afCmpDoc.verdict)"
    Assert-True ((@($afFullSteps) -join ';') -eq (@($afCmpSteps) -join ';') `
        -and (@($afFullRun) -join ';') -eq (@($afCmpRun) -join ';')) `
        'AF10 步骤序列与 run 序列逐项相等（compact 只砍文本不砍判定）' ''
    # L123 断言迁移：前缀稳定序列化把易变字段（每命令墙钟）归入尾部 volatile 段
    # （volatile.run_seconds 与 run 数组按下标对齐），run 段只留稳定判定字段。
    # 语义等价：秒数一个不少，只是换了归属段——换段是 L123 交付 1 的明文许可范围。
    $afCmpRunKeys = (@($afCmpDoc.run[0].PSObject.Properties.Name | Sort-Object) -join ',')
    Assert-True ($afCmpRunKeys -eq 'command,exit') `
        'AF11 compact 的 run 段只留 command+exit（墙钟归尾部 volatile.run_seconds，L123 换段）' $afCmpRunKeys
    $afCmpRunSecs = @($afCmpDoc.volatile.run_seconds)
    Assert-True ($afCmpRunSecs.Count -eq @($afCmpDoc.run).Count `
        -and ($afCmpRunSecs | Where-Object { $_ -isnot [double] -and $_ -isnot [int] }).Count -eq 0) `
        'AF11b compact 的 volatile.run_seconds 与 run 段按下标对齐且全为数值（换段不减数据）' "$($afCmpRunSecs.Count)/$(@($afCmpDoc.run).Count)"
    $afCpRaw = [IO.File]::ReadAllText($rcCp, $afEnc)
    Assert-True ($afCpRaw.Trim().IndexOf("`n") -lt 0 -and $afCpRaw -notmatch '[^\x00-\x7F]') `
        'AF12 compact 单行且纯 ASCII（任何解码器都读不坏）' ''
    $afNormFull = (@($afOutFull) -join "`n") -replace '[0-9]+\.[0-9]+', 'N'
    $afNormCmp = (@($afOutCmp) -join "`n") -replace '[0-9]+\.[0-9]+', 'N'
    Assert-True ($afNormFull -eq $afNormCmp) `
        'AF13 compact 的 stdout 与 full 一致（规整计时后逐字符相等，默认路径零变化）' ''

    # --- AF13: compact 与 full 的体积比（有记忆留痕的代表性 run）---
    $AfC2 = Join-Path $Work 'af-cmp2'
    New-AvFixture $AfC2
    & $afPy (Join-Path $tools 'memory.py') -Mode init -Root $AfC2 2>&1 | Out-Null
    & $afPy (Join-Path $tools 'timeline.py') -Mode init -Root $AfC2 2>&1 | Out-Null
    $af20 = 0..29 | ForEach-Object { "echo e$_ > e$_.txt" }
    [IO.File]::WriteAllText((Join-Path $AfC2 'plan.json'),
        (@{ proven = $true; commands = $af20; unproven = @() } | ConvertTo-Json -Compress), $afEnc)
    $storeC2 = Join-Path $Work 'af-store-cmp2'
    $null = Invoke-Av $AfC2 $storeC2 (Join-Path $Work 'af-rc2-full.json')
    $null = Invoke-Av $AfC2 $storeC2 (Join-Path $Work 'af-rc2-compact.json') @('--compact')
    $fb = (Get-Item (Join-Path $Work 'af-rc2-full.json')).Length
    $cb = (Get-Item (Join-Path $Work 'af-rc2-compact.json')).Length
    Assert-True ($cb * 4 -lt $fb) 'AF14 compact 显著小于 full（≥4 倍；典型 run 实测由 bench 报数）' "full=$fb compact=$cb"

    # --- AF14b-AF14d: policy allow 去重、WARN 保留、模型视图、brief stdout ---
    # 500 条 allow 的 policy 回执不再重复通用两行文案；命令/exit 判定仍逐条保留。
    # echo 重定向会留下一条“write allowed inside workspace”的特殊说明，这是
    # 允许语义而不是通用 allow 模板，保留；只断言通用模板没被复制 500 次。
    $afPolGeneric = @($afBigDoc.policy | ForEach-Object { @($_.output) } `
        | Where-Object { $_ -match '^policy: OK\s+.*reads or executes$' -or $_ -match '^policy: allow \([A-Za-z0-9_-]+, network=(?:on|off)\)$' })
    Assert-True (@($afBigDoc.policy).Count -eq 500 -and $afPolGeneric.Count -eq 0) `
        'AF14b policy allow 通用文案不逐命令重复（500 条命令+exit 仍在）' "generic=$($afPolGeneric.Count)"

    # WARN 是 exit=0 的 advisory，不能被 allow 去重误删。
    $AfWarn = Join-Path $Work 'af-policy-warn'
    New-AvFixture $AfWarn
    New-File (Join-Path $AfWarn 'plan.json') '{"proven":true,"commands":["git add -A"],"unproven":[]}'
    $storeWarn = Join-Path $Work 'af-store-policy-warn'
    $null = Invoke-Av $AfWarn $storeWarn (Join-Path $Work 'af-policy-warn.json')
    $afWarnDoc = Read-Receipt (Join-Path $Work 'af-policy-warn.json')
    $afWarnLines = @($afWarnDoc.policy | ForEach-Object { @($_.output) } | Where-Object { $_ -match 'WARN' })
    Assert-True ($LASTEXITCODE -eq 0 -and $afWarnLines.Count -gt 0) `
        'AF14c policy allow 去重保留 WARN 行（advisory 不静默）' "warn_lines=$($afWarnLines.Count)"

    # 完整审计与模型视图分文件：model view 是 compact，full 仍带 policy。
    $AfModel = Join-Path $Work 'af-model-view'
    New-AvFixture $AfModel
    New-File (Join-Path $AfModel 'plan.json') '{"proven":true,"commands":["echo m1 > m1.txt","echo m2 > m2.txt"],"unproven":[]}'
    $storeModel = Join-Path $Work 'af-store-model-view'
    $rcAudit = Join-Path $Work 'af-model-audit.json'
    $rcModelView = Join-Path $Work 'af-model-view.json'
    $null = Invoke-Av $AfModel $storeModel $rcAudit @('--model-receipt', $rcModelView)
    $afAuditDoc = Read-Receipt $rcAudit
    $afModelDoc = Read-Receipt $rcModelView
    Assert-True ($LASTEXITCODE -eq 0 -and (Test-Path $rcModelView) `
        -and (Get-Item $rcModelView).Length -lt (Get-Item $rcAudit).Length `
        -and $afModelDoc.verdict -eq $afAuditDoc.verdict -and $null -eq $afModelDoc.policy) `
        'AF14d --model-receipt 写 compact 模型视图、完整审计仍保留 policy' "model=$((Get-Item $rcModelView).Length) full=$((Get-Item $rcAudit).Length)"

    # --brief 成功时只留汇总，失败命令才逐条；判定/回执不变。
    $AfBrief = Join-Path $Work 'af-brief'
    New-AvFixture $AfBrief
    New-File (Join-Path $AfBrief 'plan.json') '{"proven":true,"commands":["echo b1 > b1.txt","echo b2 > b2.txt"],"unproven":[]}'
    $storeBrief = Join-Path $Work 'af-store-brief'
    $afBriefOut = @(Invoke-Av $AfBrief $storeBrief (Join-Path $Work 'af-brief.json') @('--brief'))
    $afBriefText = (@($afBriefOut) -join "`n")
    Assert-True ($LASTEXITCODE -eq 0 -and $afBriefText -notmatch 'echo b1.*-> exit' `
        -and $afBriefText -match 'commands: 2 run, 0 failed') `
        'AF14e --brief 成功只打汇总，不逐条打印成功命令' $afBriefText

    # --- AF15-AF18: cost 记账往返与预算闸打通 ---
    $AfCost = Join-Path $Work 'af-cost'
    New-AvFixture $AfCost
    New-File (Join-Path $AfCost 'plan.json') '{"proven":true,"commands":["echo c1 > c1.txt","echo c2 > c2.txt"],"unproven":[]}'
    $storeCost = Join-Path $Work 'af-store-cost'
    $afCostOut = @(Invoke-Av $AfCost $storeCost (Join-Path $Work 'af-cost1.json') `
        @('--agent-id', 'sub-a', '--spent-token', '12345', '--task-id', 'cost1'))
    $afCost1 = Read-Receipt (Join-Path $Work 'af-cost1.json')
    Assert-True ($LASTEXITCODE -eq 0 -and $afCost1.volatile.cost.tokens -eq 12345 -and $afCost1.volatile.cost.recorded -eq $true) `
        'AF15 cost 记账：回执 cost 字段如实（tokens=声明值 recorded=true）' "tokens=$($afCost1.volatile.cost.tokens)"
    Assert-True ((@($afCostOut) -join "`n") -match 'cost: wall=') 'AF15b verdict 尾部有 cost: 行' ''
    $afLed1 = Read-Receipt (Join-Path $storeCost 'cost-ledger.json')
    $afCostEntries = @($afLed1.entries)
    Assert-True (@($afCostEntries).Count -eq 4 `
        -and (@($afCostEntries | Where-Object { $_.agent_id -ne 'sub-a' }).Count -eq 0)) `
        'AF16 台账 4 条（2 命令 + overhead + spent）且全部带 agent-id' "n=$(@($afCostEntries).Count)"
    Assert-True ((@($afCostEntries | Where-Object { $_.tokens -eq 12345 }).Count -eq 1)) `
        'AF16b tokens 只落在 spent entry（wall 不冒充 token）' ''
    # L123 换段共释：budget/attest/cost 属每次 run 会变的易变段，回执形态重排后统一读
    # volatile.*（本组 AF15/AF17/AF18 与 AG14/AG15/AG15b/AG17/AG18 的路径更新同此一条理由）。
    $null = Invoke-Av $AfCost $storeCost (Join-Path $Work 'af-cost2.json') @('--budget-token', '100000', '--task-id', 'cost1')
    $afCost2 = Read-Receipt (Join-Path $Work 'af-cost2.json')
    Assert-True ($LASTEXITCODE -eq 0 -and $afCost2.volatile.budget.recorded_tokens -eq 12345 `
        -and $afCost2.volatile.budget.remaining -eq 87655) `
        'AF17 剩余预算 = 声明 - 台账已记（87655 = 100000 - 12345）' "remaining=$($afCost2.volatile.budget.remaining)"
    $afLed2 = Read-Receipt (Join-Path $storeCost 'cost-ledger.json')
    Assert-True (@($afLed2.entries).Count -eq 7) `
        'AF17b 第二跑 wall 继续上账且键唯一不去重（4+3=7 条）' "n=$(@($afLed2.entries).Count)"
    $null = Invoke-Av $AfCost $storeCost (Join-Path $Work 'af-cost3.json') @('--budget-token', '100', '--task-id', 'cost1')
    $afCost3 = Read-Receipt (Join-Path $Work 'af-cost3.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afCost3.verdict -eq 'suspended (budget) before run' `
        -and (@($afCost3.steps | ForEach-Object { $_.step }) -notcontains 'run')) `
        'AF17c 剩余不足挂起在 run 前（censored 不是失败）' "verdict=$($afCost3.verdict)"
    $storePure = Join-Path $Work 'af-store-pure'
    $null = Invoke-Av $AfCost $storePure (Join-Path $Work 'af-cost4.json') @('--budget-token', '0', '--task-id', 'pure1')
    $afCost4 = Read-Receipt (Join-Path $Work 'af-cost4.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afCost4.verdict -eq 'suspended (budget) before run' `
        -and ($null -eq $afCost4.volatile.budget.recorded_tokens)) `
        'AF18 无台账记录维持纯声明制（recorded_tokens 如实为空）' "verdict=$($afCost4.verdict)"

    # --- AF19: 并行门与串行门 verdict 逐项相等 ---
    # 与 AF13 同理：清掉输出文件让两条 run 看到同一棵干净基树——journal-end 的
    # verdict 才可比（clean/changed 是树状态的函数，不是门序的函数）
    $rcPar = Join-Path $Work 'af-rc-parallel.json'
    Remove-Item (Join-Path $AfC 'a.txt'), (Join-Path $AfC 'b.txt'), (Join-Path $AfC 'c.txt') -Force
    $null = Invoke-Av $AfC $storeC $rcPar @('--parallel-gates')
    $afParDoc = Read-Receipt $rcPar
    $afParSteps = @($afParDoc.steps | ForEach-Object { "$($_.step)|$($_.verdict)|$($_.exit)" })
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($afParSteps) -join ';') -eq (@($afFullSteps) -join ';'))) `
        'AF19 并行门与串行门步骤 verdict 逐项相等（按链序记账，不是完成序）' ''

    # --- AF20: 两种拒绝在并行下语义与回执形状不变 ---
    $AfP = Join-Path $Work 'af-polref'
    New-AvFixture $AfP
    New-File (Join-Path $AfP 'plan.json') '{"proven":true,"commands":["echo p > p.txt"],"unproven":[]}'
    $storeP = Join-Path $Work 'af-store-polref'
    $null = Invoke-Av $AfP $storeP (Join-Path $Work 'af-p-s.json') @('-Profile', 'read-only')
    $afPs = Read-Receipt (Join-Path $Work 'af-p-s.json')
    $afPsSteps = @($afPs.steps | ForEach-Object { $_.step })
    $null = Invoke-Av $AfP $storeP (Join-Path $Work 'af-p-p.json') @('-Profile', 'read-only', '--parallel-gates')
    $afPp = Read-Receipt (Join-Path $Work 'af-p-p.json')
    $afPpSteps = @($afPp.steps | ForEach-Object { $_.step })
    Assert-True ($LASTEXITCODE -eq 1 -and $afPs.verdict -eq 'refused by policy' `
        -and $afPp.verdict -eq 'refused by policy' `
        -and ((@($afPsSteps) -join ',') -eq (@($afPpSteps) -join ','))) `
        'AF20 policy 拒绝：并行与串行 verdict/步骤形状一致（并行跑完的 constraints 不记账）' "v=$($afPp.verdict)"
    $AfCon = Join-Path $Work 'af-conref'
    New-Item -ItemType Directory -Force -Path (Join-Path $AfCon 'crates\x\src') | Out-Null
    [IO.File]::WriteAllText((Join-Path $AfCon 'crates\x\src\a.rs'), "pub fn a() {}$nl", $afEnc)
    & $afPy (Join-Path $tools 'constraints.py') -Mode init -Root $AfCon 2>&1 | Out-Null
    Push-Location $AfCon
    & git init -q 2>&1 | Out-Null
    & git add -A 2>&1 | Out-Null
    & git -c user.email=a@b -c user.name=t commit -qm init 2>&1 | Out-Null
    Pop-Location
    New-File (Join-Path $AfCon 'plan.json') '{"proven":true,"commands":["true"],"unproven":[]}'
    [IO.File]::WriteAllText((Join-Path $AfCon 'crates\x\src\a.rs'),
        "pub fn a() {}$nl pub fn b() { println!(`"hi`"); }$nl", $afEnc)
    $storeCon = Join-Path $Work 'af-store-conref'
    $null = Invoke-Av $AfCon $storeCon (Join-Path $Work 'af-con-s.json') @('-Lang', 'rust', '-Changed', 'crates\x\src\a.rs')
    $afConS = Read-Receipt (Join-Path $Work 'af-con-s.json')
    $null = Invoke-Av $AfCon $storeCon (Join-Path $Work 'af-con-p.json') @('-Lang', 'rust', '-Changed', 'crates\x\src\a.rs', '--parallel-gates')
    $afConP = Read-Receipt (Join-Path $Work 'af-con-p.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afConS.verdict -eq 'refused by constraints' `
        -and $afConP.verdict -eq 'refused by constraints' `
        -and (@($afConP.steps | ForEach-Object { $_.step }) -notcontains 'run')) `
        'AF20b constraints 拒绝：并行语义不变，run 不出现' "v=$($afConP.verdict)"

    # --- AF21: 并发不同 root 两链（compact + agent-id）互不干扰 ---
    $AfSA = Join-Path $Work 'af-sub-a'; New-AvFixture $AfSA
    $AfSB = Join-Path $Work 'af-sub-b'; New-AvFixture $AfSB
    New-File (Join-Path $AfSA 'plan.json') '{"proven":true,"commands":["echo sa > sa.txt"],"unproven":[]}'
    New-File (Join-Path $AfSB 'plan.json') '{"proven":true,"commands":["echo sb > sb.txt"],"unproven":[]}'
    $pA = Start-Process -FilePath $afPy -ArgumentList @($avPy, '-Root', $AfSA, '-Changed', (Join-Path $AfSA 'pkg\core.py'), `
        '-Lang', 'python', '-Plan', (Join-Path $AfSA 'plan.json'), '-Store', (Join-Path $Work 'af-store-sa'), `
        '-Receipt', (Join-Path $Work 'af-sa.json'), '--compact', '--agent-id', 'sub-a') `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'af-sa.out') -RedirectStandardError (Join-Path $Work 'af-sa.err')
    $pB = Start-Process -FilePath $afPy -ArgumentList @($avPy, '-Root', $AfSB, '-Changed', (Join-Path $AfSB 'pkg\core.py'), `
        '-Lang', 'python', '-Plan', (Join-Path $AfSB 'plan.json'), '-Store', (Join-Path $Work 'af-store-sb'), `
        '-Receipt', (Join-Path $Work 'af-sb.json'), '--compact', '--agent-id', 'sub-b') `
        -NoNewWindow -PassThru -RedirectStandardOutput (Join-Path $Work 'af-sb.out') -RedirectStandardError (Join-Path $Work 'af-sb.err')
    $null = $pA.WaitForExit(); $null = $pB.WaitForExit()
    Assert-True ($pA.ExitCode -eq 0 -and $pB.ExitCode -eq 0) `
        'AF21 并发不同 root 两链都成功（链锁不误伤独立 root）' "a=$($pA.ExitCode) b=$($pB.ExitCode)"
    $afSaDoc = Read-Receipt (Join-Path $Work 'af-sa.json')
    $afSbDoc = Read-Receipt (Join-Path $Work 'af-sb.json')
    Assert-True ($afSaDoc.agent_id -eq 'sub-a' -and $afSbDoc.agent_id -eq 'sub-b') `
        'AF21b 各自 compact 回执带各自 agent-id（互不干扰）' ''
    $afSaLed = Read-Receipt (Join-Path (Join-Path $Work 'af-store-sa') 'cost-ledger.json')
    Assert-True ((@($afSaLed.entries | Where-Object { $_.agent_id -ne 'sub-a' }).Count -eq 0) `
        -and @($afSaLed.entries).Count -eq 2) `
        'AF21c 各自台账行 agent-id 归属正确（1 命令 + overhead）' "n=$(@($afSaLed.entries).Count)" 

    # --- AF22: chain.lock 不进快照不进 diff（SKIP 集成员）---
    Assert-True ((@($afFullDoc.changes) | Where-Object { $_ -match 'chain\.lock' }).Count -eq 0 `
        -and (@($afFullDoc.changes) -match 'added\s+a\.txt').Count -gt 0) `
        'AF22 chain.lock 不进 changes（.journal 在 SKIP 集里），changes 仍看得见命令写的文件' `
        (@($afFullDoc.changes) -join ';')

    # --- AF23: 多智能体认领门：认领过才放行，未认领/被别人占都 fail-closed ---
    # 三态表与 scripts/agent_claims.py gate 同源；unknown 不是通行证（没登记 ≠ 没人）。
    $AfCoord = Join-Path $Work 'af-coord'
    New-AvCoordFixture $AfCoord
    $afCoordOut = Join-Path $Work 'af-coord-out'
    New-Item -ItemType Directory -Force -Path $afCoordOut | Out-Null
    $afLedger = Join-Path $afCoordOut 'CLAIMS.md'
    & $afPy $acPy claim --who qoder:af --repo bfxh/trit --paths pkg/core.py `
        --plan 'AF 认领门：只改 pkg/core.py' --no-impact --claims $afLedger 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0 -and (Test-Path $afLedger)) `
        'AF23a 认领账本可建（claim 写入共享表）' "exit=$LASTEXITCODE"
    $afStoreC = Join-Path $afCoordOut 'store'
    $null = Invoke-Av $AfCoord $afStoreC (Join-Path $afCoordOut 'coord-pass.json') `
        @('--claim-gate', '--claim-who', 'qoder:af', '--claims-ledger', $afLedger, '-DryRun')
    $afCoord1 = Read-Receipt (Join-Path $afCoordOut 'coord-pass.json')
    Assert-True ($LASTEXITCODE -eq 0 -and $afCoord1.verdict -eq 'dry-run' `
        -and $afCoord1.claim.verdict -eq 'true' `
        -and (@($afCoord1.steps | ForEach-Object { $_.step }) -contains 'claim-gate')) `
        'AF23 已认领路径放行：claim-gate=true 且步骤在回执里' "verdict=$($afCoord1.verdict) claim=$($afCoord1.claim.verdict)"
    $null = Invoke-Av $AfCoord $afStoreC (Join-Path $afCoordOut 'coord-unknown.json') `
        @('--claim-gate', '--claim-who', 'qoder:af', '--claims-ledger', $afLedger) -lang 'python' -changed 'pkg\other.py'
    $afCoord2 = Read-Receipt (Join-Path $afCoordOut 'coord-unknown.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afCoord2.verdict -eq 'refused by claim gate' `
        -and $afCoord2.claim.verdict -eq 'unknown' `
        -and (@($afCoord2.steps | ForEach-Object { $_.step }) -notcontains 'run') `
        -and (@($afCoord2.steps | ForEach-Object { $_.step }) -notcontains 'journal-begin')) `
        'AF23b 未认领路径：unknown 也拒绝（没登记不是默认许可），run/journal 都不发生' "verdict=$($afCoord2.verdict)"
    & $afPy $acPy claim --who zcode:rival --repo bfxh/trit --paths pkg/core.py `
        --no-impact --claims $afLedger 2>&1 | Out-Null
    $afRivalRc = $LASTEXITCODE
    $null = Invoke-Av $AfCoord $afStoreC (Join-Path $afCoordOut 'coord-false.json') `
        @('--claim-gate', '--claim-who', 'qoder:af', '--claims-ledger', $afLedger)
    $afCoord3 = Read-Receipt (Join-Path $afCoordOut 'coord-false.json')
    Assert-True ($afRivalRc -eq 1 -and $LASTEXITCODE -eq 1 `
        -and $afCoord3.verdict -eq 'refused by claim gate' -and $afCoord3.claim.verdict -eq 'false') `
        'AF23c 别人占着同一路径：false 拒绝（先到先得不是规则，先对齐再动手）' "claim=$($afCoord3.claim.verdict)"

    # --- AF24: 交接门：同一棵树才接，改过/坏包都拒绝 ---
    $AfH = Join-Path $Work 'af-handoff'
    New-AvCoordFixture $AfH
    $afHOut = Join-Path $Work 'af-handoff-out'
    New-Item -ItemType Directory -Force -Path $afHOut | Out-Null
    $afPacket = Join-Path $afHOut 'packet.json'
    & $afPy $hoPy create -Root $AfH --id h1 --from qoder:af --to zcode:next `
        --goal 'continue the task' --next-action 'run the plan' --out $afPacket 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0 -and (Test-Path $afPacket)) `
        'AF24a 交接包可建且带 base_commit/state_hash' "exit=$LASTEXITCODE"
    # 本机 resume 账本不是源码状态：写它不许把交接包判失效（state_hash 显式跳过 .agent/resume/）
    New-Item -ItemType Directory -Force -Path (Join-Path $AfH '.agent\resume') | Out-Null
    New-File (Join-Path $AfH '.agent\resume\prev.json') '{}'
    $afHStore = Join-Path $afHOut 'store'
    $null = Invoke-Av $AfH $afHStore (Join-Path $afHOut 'handoff-pass.json') @('--handoff', $afPacket, '-DryRun')
    $afH1 = Read-Receipt (Join-Path $afHOut 'handoff-pass.json')
    Assert-True ($LASTEXITCODE -eq 0 -and $afH1.verdict -eq 'dry-run' `
        -and $afH1.handoff.verdict -eq 'True' `
        -and (@($afH1.steps | ForEach-Object { $_.step }) -contains 'handoff')) `
        'AF24 交接包与树一致：handoff=True 且步骤在回执里' "verdict=$($afH1.verdict) gate=$($afH1.handoff.verdict)"
    [IO.File]::AppendAllText((Join-Path $AfH 'pkg\core.py'), "$nl# moved$nl", $afEnc)
    $null = Invoke-Av $AfH $afHStore (Join-Path $afHOut 'handoff-moved.json') @('--handoff', $afPacket)
    $afH2 = Read-Receipt (Join-Path $afHOut 'handoff-moved.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afH2.verdict -eq 'refused by handoff' `
        -and $afH2.handoff.verdict -eq 'Unknown' `
        -and (@($afH2.steps | ForEach-Object { $_.step }) -notcontains 'run')) `
        'AF24b 树被改过：state_hash 不一致判 Unknown 并拒绝（先对账，不许硬接）' "gate=$($afH2.handoff.verdict)"
    $afBadPacket = Join-Path $afHOut 'bad-packet.json'
    [IO.File]::WriteAllText($afBadPacket, '{bad', $afEnc)
    $null = Invoke-Av $AfH $afHStore (Join-Path $afHOut 'handoff-bad.json') @('--handoff', $afBadPacket)
    $afH3 = Read-Receipt (Join-Path $afHOut 'handoff-bad.json')
    Assert-True ($LASTEXITCODE -eq 1 -and $afH3.verdict -eq 'refused by handoff' `
        -and $afH3.handoff.verdict -eq 'False') `
        'AF24c 坏包判 False 并拒绝（结构不合法不是 Unknown）' "gate=$($afH3.handoff.verdict)"
}

