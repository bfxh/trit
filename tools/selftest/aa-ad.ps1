"== AA. signal: 分诊 / 惩罚信号 / 记忆 brief / 研究导出（规则分诊，不是模型判断）=="
if (-not $bashExe) {
    "  SKIP  AA0 没有 bash，跳过 signal 检查"
    $skipped += 35
} else {
    $shSig = Join-Path $tools 'signal.sh'
    $As = Join-Path $Work 'a-signal'
    New-Item -ItemType Directory $As -Force | Out-Null
    $asroot = ToPosix $As

    # 分诊：task / emotion / mixed，单行 ASCII JSON，毫秒级（不调任何 API）
    $c1 = @(& $bashExe $shSig classify --text 'fix the failing test in src/core.py and rerun cargo test' --root $asroot 2>&1)
    $c1doc = (@($c1)[0] | ConvertFrom-Json)
    Assert-True ($LASTEXITCODE -eq 0 -and $c1doc.kind -eq 'task' -and $c1doc.emotion_score -eq 0) `
        'AA1 纯任务文本判 task、score=0' "exit=$LASTEXITCODE out=$((@($c1) -join ' '))"
    Assert-True ((@($c1doc.signals) -contains 'imperative') -and (@($c1doc.signals) -contains 'tooling')) `
        'AA2 命中的规则名进 signals' (@($c1doc.signals) -join ',')
    Assert-True ((@($c1doc.task_hints) -contains 'fix') -and (@($c1doc.task_hints) -contains 'src/core.py') `
        -and (@($c1doc.task_hints) -contains 'cargo')) 'AA3 祈使动词/文件名/工具名进 task_hints' (@($c1doc.task_hints) -join ',')

    $c2 = @(& $bashExe $shSig classify --text 'this is hopeless, always fails, I want to give up' --root $asroot 2>&1)
    $c2doc = (@($c2)[0] | ConvertFrom-Json)
    Assert-True ($LASTEXITCODE -eq 0 -and $c2doc.kind -eq 'emotion' -and $c2doc.emotion_score -eq 2) `
        'AA4 绝望措辞判 emotion、score 按权重累计' "score=$($c2doc.emotion_score) kind=$($c2doc.kind)"

    $c3 = @(& $bashExe $shSig classify --text 'frustrated -- fix src/core.py now' --root $asroot 2>&1)
    $c3doc = (@($c3)[0] | ConvertFrom-Json)
    Assert-True ($c3doc.kind -eq 'mixed' -and $c3doc.emotion_score -ge 1) `
        'AA5 情绪与任务并存判 mixed' "kind=$($c3doc.kind) score=$($c3doc.emotion_score)"

    $c4 = @(& $bashExe $shSig classify --text '很好的需求，让我 very frustrated，重做' --root $asroot 2>&1)
    Assert-True ((@($c4) -join ' ') -match '"emotion_score": 1' `
        -and (@($c4) | Where-Object { $_ -match '[^\x00-\x7F]' }).Count -eq 0) `
        'AA6 中文输入也输出单行纯 ASCII JSON（ensure_ascii）' (@($c4) -join ' ')

    # 规则表被 --rules 整体覆盖（不是合并）：覆盖后默认规则不再命中
    $aRules = Join-Path $Work 'a-rules.json'
    [IO.File]::WriteAllText($aRules, '{"emotion":{"joy":{"weight":3,"any":["great"]}},"task":{"imperative":{"any":["ship"]}}}', $enc)
    $c5 = @(& $bashExe $shSig classify --text 'great hopeless ship it' --rules (ToPosix $aRules) --root $asroot 2>&1)
    $c5doc = (@($c5)[0] | ConvertFrom-Json)
    Assert-True ($c5doc.emotion_score -eq 3 -and $c5doc.kind -eq 'mixed') `
        'AA7 规则覆盖生效（自定义 weight=3 累计到 score）' "score=$($c5doc.emotion_score) kind=$($c5doc.kind)"
    Assert-True (@($c5doc.signals) -notcontains 'despair') `
        'AA8 --rules 是整体替换不是合并（默认 despair 不再命中）' (@($c5doc.signals) -join ',')

    & $bashExe $shSig classify --text 'x' --rules '{"emotion": {}}' --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AA9 缺 task 键的规则表被拒（fail-closed）' "exit=$LASTEXITCODE"
    & $bashExe $shSig classify --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AA9b 无输入源（--text/--file 都缺）被拒' "exit=$LASTEXITCODE"

    # 分诊入账：classify 自动进台账（含 text，供 --with-text 导出）。
    # ts 一律在原始行上断言：ConvertFrom-Json 会把 ISO 串转成 [DateTime]（L03 同族），
    # 解析对象上的 -match 走本机区域格式，永远对不上。
    $asStore = Join-Path $As '.agent\signals.jsonl'
    $asLines = @([IO.File]::ReadAllLines($asStore, $enc) | Where-Object { $_.Trim() })
    $asDocs = @($asLines | ForEach-Object { $_ | ConvertFrom-Json })
    $asTask = @($asDocs | Where-Object { $_.kind -eq 'task' })[0]
    Assert-True ($asDocs.Count -eq 5 -and $asTask.text_len -gt 0 -and $asTask.text -ne '' `
        -and (@($asLines | Where-Object { $_ -match '"ts": "\d{4}-\d\d-\d\dT' }).Count -eq $asDocs.Count)) `
        'AA10 classify 自动入账（ts/text_len/text 齐全）' "rows=$($asDocs.Count)"

    # 惩罚入账与复读
    & $bashExe $shSig penalty --score 2 --reason 'argued with user intent' --now '2026-11-21T10:00:00' --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AA12 penalty 入账 exit=0' "exit=$LASTEXITCODE"
    & $bashExe $shSig penalty --score 4 --reason x --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AA12b score 越界（4）被拒' "exit=$LASTEXITCODE"
    & $bashExe $shSig penalty --score 0 --reason x --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AA12c score=0 被拒（不带信号的惩罚不是惩罚）' "exit=$LASTEXITCODE"
    & $bashExe $shSig penalty --score 2 --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AA12d 缺 --reason 被拒（一个数不是信号）' "exit=$LASTEXITCODE"

    & $bashExe $shSig penalty --score 3 --reason '骂了评审' --now '2026-11-21T11:00:00' --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AA13 中文 reason 的 penalty 入账 exit=0' "exit=$LASTEXITCODE"
    $asRaw = [IO.File]::ReadAllText($asStore, $enc)
    Assert-True ((($asRaw -replace '[^\x00-\x7F]', '').Length) -eq $asRaw.Length) `
        'AA11 台账文件纯 ASCII（中文以 \uXXXX 落盘，任何宿主都读不坏）' ''
    $asLines2 = @([IO.File]::ReadAllLines($asStore, $enc) | Where-Object { $_.Trim() })
    $asDocs2 = @($asLines2 | ForEach-Object { $_ | ConvertFrom-Json })
    $pen = @($asDocs2 | Where-Object { $_.kind -eq 'penalty' })
    $penRaw = @($asLines2 | Where-Object { $_ -match '"kind": "penalty"' })
    Assert-True ($pen.Count -eq 2 -and $pen[0].score -eq 2 -and $pen[0].reason -eq 'argued with user intent' `
        -and $penRaw[0] -match [regex]::Escape('"ts": "2026-11-21T10:00:00')) `
        'AA13b penalty 记录字段完整（ts/kind=penalty/score/reason）' "pen=$($pen.Count)"

    # brief：无事件=neutral；窗口内按峰值定标签、带计数；窗口外不说话
    $Ab = Join-Path $Work 'a-brief'
    New-Item -ItemType Directory $Ab -Force | Out-Null
    $abroot = ToPosix $Ab
    $b1 = @(& $bashExe $shSig brief --root $abroot 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and (@($b1) -join '') -eq 'mood: neutral') `
        'AA14 无事件（连台账都没有）时 brief=mood: neutral，不是报错' (@($b1) -join ' ')
    & $bashExe $shSig penalty --score 1 --reason 'a' --now '2026-11-21T10:00:00' --root $abroot 2>&1 | Out-Null
    & $bashExe $shSig penalty --score 2 --reason 'b' --now '2026-11-21T10:30:00' --root $abroot 2>&1 | Out-Null
    & $bashExe $shSig penalty --score 1 --reason 'c' --now '2026-11-21T11:00:00' --root $abroot 2>&1 | Out-Null
    $b2 = @(& $bashExe $shSig brief --now '2026-11-21T11:30:00' --root $abroot 2>&1)
    Assert-True ((@($b2) -join '') -match [regex]::Escape('mood: frustrated(score=2, 3 events in last day) -- reflect harder, do not argue user intent')) `
        'AA15 窗口内三条惩罚的汇总形态：峰值定标签、括号里带计数与窗口' (@($b2) -join ' ')
    Assert-True ((@($b2).Count -eq 1) -and (@($b2) | Where-Object { $_ -match '[^\x00-\x7F]' }).Count -eq 0) `
        'AA15b brief 单行纯 ASCII（em-dash 之类的非 ASCII 一律不出现）' ''
    $b3 = @(& $bashExe $shSig brief --now '2026-11-23T11:31:00' --root $abroot 2>&1)
    Assert-True ((@($b3) -join '') -eq 'mood: neutral') `
        'AA16 窗口外（>24h）的事件不再说话' (@($b3) -join ' ')

    # export：默认脱敏的研究语料；--with-text 显式带原文
    $aExp = Join-Path $Work 'a-export.jsonl'
    & $bashExe $shSig export --jsonl (ToPosix $aExp) --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AA17 export exit=0' "exit=$LASTEXITCODE"
    $expLines = @([IO.File]::ReadAllLines($aExp, $enc) | Where-Object { $_.Trim() })
    $expDocs = @($expLines | ForEach-Object { $_ | ConvertFrom-Json })
    $penRows = @($expDocs | Where-Object { $_.kind -eq 'penalty' })
    $clsRows = @($expDocs | Where-Object { $_.kind -ne 'penalty' })
    Assert-True ($expDocs.Count -eq 7 -and $penRows.Count -eq 2 -and $clsRows.Count -eq 5) `
        'AA17b 语料行数=台账事件数（classify 与 penalty 都在）' "rows=$($expDocs.Count) pen=$($penRows.Count) cls=$($clsRows.Count)"
    Assert-True ((@($expDocs | Where-Object { $_.PSObject.Properties.Name -contains 'text' }).Count -eq 0) `
        -and (@($expDocs | Where-Object { $_.PSObject.Properties.Name -contains 'task_hints' }).Count -eq 0)) `
        'AA18 默认导出脱敏：无 text、无 task_hints（抽出的原文片段也是原文）' ''
    Assert-True ($penRows[0].penalty -eq 2 -and $penRows[0].emotion_score -eq 2 `
        -and $penRows[0].text_len -gt 0 -and @($penRows[0].signals).Count -eq 0) `
        'AA19 penalty 行：penalty=emotion_score=score，reason 只留 text_len' ''
    $expJoined = (@($expLines) -join "`n")
    Assert-True ((($expJoined -replace '[^\x00-\x7F]', '').Length) -eq $expJoined.Length) `
        'AA19b 语料文件纯 ASCII' ''

    $aExp2 = Join-Path $Work 'a-export-wt.jsonl'
    & $bashExe $shSig export --jsonl (ToPosix $aExp2) --with-text --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AA20a --with-text export exit=0' "exit=$LASTEXITCODE"
    $wtDocs = @(([IO.File]::ReadAllLines($aExp2, $enc) | Where-Object { $_.Trim() }) | ForEach-Object { $_ | ConvertFrom-Json })
    $wtCls = (@($wtDocs | Where-Object { $_.kind -eq 'task' })[0]).text
    $wtPen = (@($wtDocs | Where-Object { $_.kind -eq 'penalty' })[0]).text
    Assert-True ($wtCls -eq 'fix the failing test in src/core.py and rerun cargo test' `
        -and $wtPen -eq 'argued with user intent') `
        'AA20 --with-text 显式带原文（classify 的 text 与 penalty 的 reason）' ''
    & $bashExe $shSig export --jsonl (ToPosix (Join-Path $As 'inside.jsonl')) --with-text --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AA21 with-text 语料写进 owner root 被拒（防误提交，fail-closed）' "exit=$LASTEXITCODE"
    & $bashExe $shSig export --jsonl (ToPosix $aExp) --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AA21b 覆盖已存在的语料被拒' "exit=$LASTEXITCODE"
    $Ac = Join-Path $Work 'a-empty'
    New-Item -ItemType Directory $Ac -Force | Out-Null
    & $bashExe $shSig export --jsonl (ToPosix (Join-Path $Work 'a-none.jsonl')) --root (ToPosix $Ac) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AA21c 无台账时 export 拒绝（不产出空语料冒充数据）' "exit=$LASTEXITCODE"

    # 台账损坏必须 fail-closed：绝不带着坏账继续出货
    [IO.File]::AppendAllText($asStore, "garbage`n", $enc)
    & $bashExe $shSig brief --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AA22 台账坏行让 brief 拒绝（不跳过坏行继续）' "exit=$LASTEXITCODE"
    & $bashExe $shSig export --jsonl (ToPosix (Join-Path $Work 'a-exp3.jsonl')) --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AA22b 台账坏行让 export 拒绝' "exit=$LASTEXITCODE"
    & $bashExe $shSig penalty --score 1 --reason x --root $asroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AA22c 台账坏行让 penalty 拒绝（坏账不许再追加）' "exit=$LASTEXITCODE"
}

"== AB. declutter: 密度报表、LANDMINE 豁免、导出不动源码树、clean 先进回收站、预算棘轮 =="
# declutter 的剥注释器是三态扫描（代码/字符串/注释），这里每条"字符串里的注释形态"用例
# 都是给它钉的：错一次就是吃掉用户代码或静默留垃圾。LANDMINE 用例钉豁免通道。
if (-not $bashExe) {
    "  SKIP  AB0 没有 bash，跳过 declutter 检查"
    $skipped += 20
} else {
    $shDec = Join-Path $tools 'declutter.sh'
    $abnl = [char]10
    $Ab = Join-Path $Work 'ab-declutter'
    New-Item -ItemType Directory "$Ab\src" -Force | Out-Null
    [IO.File]::WriteAllText("$Ab\src\a.py", (@(
        '#!/usr/bin/env python3',
        '# a normal comment',
        'VALUE = 1  # trailing comment',
        'TEXT = "string with # hash and // slashes"',
        '# LANDMINE: 三态切错字符串整个系统就瘫 -- 保留',
        'MORE = 2') -join $abnl) + $abnl, $enc)
    [IO.File]::WriteAllText("$Ab\src\a.rs", (@(
        '// rust line comment',
        '/* block /* nested */ still */',
        'pub fn f() -> i32 { 1 } // trailing',
        'pub const S: &str = "not // a comment";') -join $abnl) + $abnl, $enc)
    [IO.File]::WriteAllText("$Ab\src\a.js", (@(
        '// js comment',
        'const s = "also // not";',
        '/* block */') -join $abnl) + $abnl, $enc)
    [IO.File]::WriteAllText("$Ab\src\c.js", 'let t = `x${ /* } brace */ y }`;' + $abnl, $enc)
    [IO.File]::WriteAllText("$Ab\src\b.json", (@(
        '{',
        '  // jsonc comment',
        '  "a": 1',
        '}') -join $abnl) + $abnl, $enc)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $shaPyBefore = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes("$Ab\src\a.py"))).Replace('-', '')
    $shaJsBefore = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes("$Ab\src\a.js"))).Replace('-', '')

    $abAudit = @(& $bashExe $shDec audit --json -Root (ToPosix $Ab) 2>&1)
    $abDoc = (@($abAudit) -join "`n") | ConvertFrom-Json
    $abPy = @($abDoc.files | Where-Object { $_.path -eq 'src/a.py' })[0]
    Assert-True ($null -ne $abPy -and $abPy.comments -eq 4 -and $abPy.code -eq 3) `
        'AB1 audit 密度正确（a.py comments=4 code=3，纯注释行不计代码）' "comments=$($abPy.comments) code=$($abPy.code)"
    Assert-True ($abDoc.files[0].path -eq 'src/a.js' -and $abDoc.files[-1].path -eq 'src/b.json') `
        'AB2 按密度降序排序（密者在前）' ((@($abDoc.files | ForEach-Object { $_.path }) -join ','))
    Assert-True ($abDoc.totals.files -eq 5 -and $abDoc.totals.comments -eq 11 -and $abDoc.totals.code -eq 10) `
        'AB3 库级汇总（files/comments/code）' "files=$($abDoc.totals.files) comments=$($abDoc.totals.comments) code=$($abDoc.totals.code)"
    $abLm = @($abDoc.landmines)[0]
    Assert-True ($null -ne $abLm -and $abLm.path -eq 'src/a.py' -and $abLm.line -eq 5 -and $abLm.text -match 'LANDMINE') `
        'AB4 LANDMINE 单列（路径/行号/文本），不带标记的一律视为可清理' "path=$($abLm.path) line=$($abLm.line)"

    $AbOut = Join-Path $Work 'ab-export-out'
    & $bashExe $shDec export --strip --out (ToPosix $AbOut) -Root (ToPosix $Ab) 2>&1 | Out-Null
    $abExp = $LASTEXITCODE
    Assert-True ($abExp -eq 0 -and (Test-Path "$AbOut\src\a.py")) 'AB5 export --strip exit=0 且产物落盘' "exit=$abExp"
    $abOutPy = [IO.File]::ReadAllText("$AbOut\src\a.py", $enc)
    Assert-True (($abOutPy -notmatch '# a normal comment') -and ($abOutPy -match 'VALUE = 1') `
        -and ($abOutPy -notmatch 'trailing comment')) 'AB6 普通注释被剥、代码行原样保留' ($abOutPy.Trim())
    Assert-True (((@($abOutPy -split $abnl))[0] -eq '#!/usr/bin/env python3') -and ($abOutPy -match 'LANDMINE')) `
        'AB7 LANDMINE 注释与 shebang 原样保留' (($abOutPy -split $abnl) -join ' | ')
    Assert-True (($abOutPy -match [regex]::Escape('TEXT = "string with # hash and // slashes"')) `
        -and (([IO.File]::ReadAllText("$AbOut\src\a.js", $enc)) -match [regex]::Escape('const s = "also // not";')) `
        -and (([IO.File]::ReadAllText("$AbOut\src\b.json", $enc)) -match '"a": 1') `
        -and (([IO.File]::ReadAllText("$AbOut\src\b.json", $enc)) -notmatch 'jsonc comment')) `
        'AB8 字符串里的注释形态不被误剥（py/js/json），jsonc 注释照剥' ''
    $abOutRs = [IO.File]::ReadAllText("$AbOut\src\a.rs", $enc)
    Assert-True (($abOutRs -notmatch [regex]::Escape('still */')) `
        -and ($abOutRs -match [regex]::Escape('pub fn f() -> i32 { 1 }'))) `
        'AB9 rust 嵌套块注释整段剥净（残片即错）' (($abOutRs -split $abnl) -join ' | ')
    $abOutCjs = [IO.File]::ReadAllText("$AbOut\src\c.js", $enc)
    Assert-True ($abOutCjs -match [regex]::Escape('let t = `x${  y }`;')) `
        'AB10 模板插值里的注释被剥且插值结构完好（内含 } 的注释不提前闭合）' ($abOutCjs.Trim())
    $shaPyAfter = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes("$Ab\src\a.py"))).Replace('-', '')
    $shaJsAfter = [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes("$Ab\src\a.js"))).Replace('-', '')
    Assert-True ($shaPyAfter -eq $shaPyBefore -and $shaJsAfter -eq $shaJsBefore) `
        'AB10b export 不碰源码树（sha 前后一致）' ''
    & $bashExe $shDec export --strip --out (ToPosix "$Ab\inside") -Root (ToPosix $Ab) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1 -and -not (Test-Path "$Ab\inside")) `
        'AB11 --out 落在 --root 内拒绝（导出永不写进源码树边界）' "exit=$LASTEXITCODE"

    $AbC = Join-Path $Work 'ab-clean'
    New-Item -ItemType Directory "$AbC\src" -Force | Out-Null
    $origPy = (@('#!/usr/bin/env python3', '# keep me', '# LANDMINE: 地雷保留', 'X = 1  # trail') -join $abnl) + $abnl
    [IO.File]::WriteAllText("$AbC\src\c.py", $origPy, $enc)
    & $bashExe $shDec clean -Root (ToPosix $AbC) 2>&1 | Out-Null
    $abNoGate = $LASTEXITCODE
    Assert-True ($abNoGate -eq 1 -and ([IO.File]::ReadAllText("$AbC\src\c.py", $enc)) -eq $origPy) `
        'AB12 clean 缺 --in-place 直接拒绝且文件未动（破坏档默认关）' "exit=$abNoGate"
    & $bashExe $shDec clean --in-place -Root (ToPosix $AbC) 2>&1 | Out-Null
    $abClean = $LASTEXITCODE
    $cleanedPy = [IO.File]::ReadAllText("$AbC\src\c.py", $enc)
    $abMan = Join-Path $AbC '.journal\trash\manifest.json'
    $abEntry = $null
    if (Test-Path $abMan) {
        $abEntry = @(((Get-Content $abMan -Raw | ConvertFrom-Json).entries) |
            Where-Object { $_.path -eq 'src/c.py' })[0]
    }
    Assert-True ($abClean -eq 0 -and $cleanedPy -notmatch '# keep me' -and $cleanedPy -match 'LANDMINE' `
        -and $cleanedPy -match '#!/usr/bin/env python3' `
        -and $null -ne $abEntry -and $abEntry.reason -eq 'declutter-clean' -and $abEntry.state -eq 'kept') `
        'AB13 in-place 逐文件先 trash.put（reason=declutter-clean）再剥注释写回' "exit=$abClean reason=$($abEntry.reason)"
    Move-Item "$AbC\src\c.py" "$AbC\cleaned-aside.py"
    & $bashExe (Join-Path $tools 'trash.sh') restore $abEntry.id -Root (ToPosix $AbC) 2>&1 | Out-Null
    $abRest = $LASTEXITCODE
    $abBack = [IO.File]::ReadAllText("$AbC\src\c.py", $enc)
    Assert-True ($abRest -eq 0 -and $abBack -eq $origPy) `
        'AB14 已进回收站的原件可 restore 且逐字节一致' "exit=$abRest same=$($abBack -eq $origPy)"

    $AbB = Join-Path $Work 'ab-budget'
    New-Item -ItemType Directory "$AbB\src" -Force | Out-Null
    $abBasePy = (@('# base one', '# base two', 'V = 1') -join $abnl) + $abnl
    [IO.File]::WriteAllText("$AbB\src\m.py", $abBasePy, $enc)
    [IO.File]::WriteAllText("$AbB\src\m2.py", (@('# only', 'W = 2') -join $abnl) + $abnl, $enc)
    & $bashExe $shDec budget init -Root (ToPosix $AbB) 2>&1 | Out-Null
    $abInit = $LASTEXITCODE
    $bud = [IO.File]::ReadAllText("$AbB\.agent\comment-budget.json", $enc) | ConvertFrom-Json
    Assert-True ($abInit -eq 0 -and $bud.files.'src/m.py' -eq 2 -and $bud.files.'src/m2.py' -eq 1) `
        'AB15 budget init 建基线（每文件注释行数，.agent/comment-budget.json）' "exit=$abInit m=$($bud.files.'src/m.py')"
    & $bashExe $shDec budget check -Root (ToPosix $AbB) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AB15b 基线未变时 check 绿' "exit=$LASTEXITCODE"
    [IO.File]::AppendAllText("$AbB\src\m.py", '# extra line' + $abnl, $enc)
    & $bashExe $shDec budget check -Root (ToPosix $AbB) 2>&1 | Out-Null
    $abChk = $LASTEXITCODE
    & $bashExe $shDec budget init -Root (ToPosix $AbB) 2>&1 | Out-Null
    $abInit2 = $LASTEXITCODE
    $bud2 = [IO.File]::ReadAllText("$AbB\.agent\comment-budget.json", $enc) | ConvertFrom-Json
    Assert-True ($abChk -eq 1 -and $abInit2 -eq 1 -and $bud2.files.'src/m.py' -eq 2) `
        'AB16 只紧不松：新增注释 check 红、init 拒绝抬高、台账未动' "check=$abChk init=$abInit2 cap=$($bud2.files.'src/m.py')"
    [IO.File]::WriteAllText("$AbB\src\m.py", $abBasePy, $enc)
    Remove-Item "$AbB\src\m2.py"
    & $bashExe $shDec budget init -Root (ToPosix $AbB) 2>&1 | Out-Null
    $abInit3 = $LASTEXITCODE
    $bud3 = [IO.File]::ReadAllText("$AbB\.agent\comment-budget.json", $enc) | ConvertFrom-Json
    $abKeys = @($bud3.files.PSObject.Properties.Name) -join ','
    & $bashExe $shDec budget check -Root (ToPosix $AbB) 2>&1 | Out-Null
    Assert-True ($abInit3 -eq 0 -and $abKeys -eq 'src/m.py' -and $LASTEXITCODE -eq 0) `
        'AB17 收紧：孤儿随 init 移除，收紧后 check 绿' "init=$abInit3 keys=$abKeys check=$LASTEXITCODE"
    [IO.File]::WriteAllText("$AbB\.agent\comment-budget.json", '{oops', $enc)
    $abBad = @(& $bashExe $shDec budget check -Root (ToPosix $AbB) 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($abBad) -join ' ') -match 'unreadable')) `
        'AB18 坏 JSON fail-closed（不通过、明说读不了）' "exit=$LASTEXITCODE"

    $abPs = @(& pwsh -NoProfile -File (Join-Path $tools 'declutter.ps1') audit --json -Root $Ab 2>&1)
    $abPsDoc = (@($abPs) -join "`n") | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 0 -and $abPsDoc.totals.files -eq 5) `
        'AB19 PS 转发器与 bash 入口互通（同一份 JSON）' "exit=$LASTEXITCODE files=$($abPsDoc.totals.files)"
}

""
"== AC. watch: 事件账本、衰减分析（行为证据推断）、整盘健康、污染面 =="
# watch 的四个面都在这里：record 自由标签 + 隐私闸；report 分桶失败率与疲劳 WARN
# （触发与不触发两侧、分母只吃认识的标签）；health 四个报警面各带后果说明；
# pollution 三种污染模式只列不拦。夹具全部走临时目录，git 夹具就地 init。
$acTotal = 44
if (-not $bashExe) {
    "  SKIP  AC0 没有 bash，跳过 watch 检查"
    $skipped += $acTotal
} else {
    $shW = Join-Path $tools 'watch.sh'
    $acnl = [char]10

    $AcR = Join-Path $Work 'ac-watch'
    New-Item -ItemType Directory $AcR -Force | Out-Null
    $acroot = ToPosix $AcR
    $acFile = Join-Path $AcR '.agent\watch.jsonl'

    & $bashExe $shW record cmd -AgentId sub-1 -Turn 1 -Ok -Note 'first command' -Root $acroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AC1 record exit=0' "exit=$LASTEXITCODE"
    $ac1 = Get-Content $acFile -Raw | ConvertFrom-Json
    Assert-True ($ac1.event -eq 'cmd' -and $ac1.agent_id -eq 'sub-1' -and $ac1.turn -eq 1 `
        -and $ac1.verdict -eq 'ok' -and $ac1.note -eq 'first command' -and $ac1.ts) `
        'AC1b 一行六字段 {ts,event,agent_id,turn,verdict,note} 齐全' ''
    $acRaw = [IO.File]::ReadAllText($acFile, $enc)
    Assert-True ((($acRaw -replace '[^\x00-\x7F]', '').Length) -eq $acRaw.Length) `
        'AC1c 事件文件纯 ASCII（要随仓提交，任何宿主都不读坏）' ''

    & $bashExe $shW record model-thought -Note 'free label' -Root $acroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AC2 自由标签照收（事件类型不设白名单）' "exit=$LASTEXITCODE"
    $ac2 = (Get-Content $acFile | Select-Object -Last 1) | ConvertFrom-Json
    Assert-True ($ac2.event -eq 'model-thought' -and $ac2.verdict -eq '') 'AC2b 无 verdict 的记号事件 verdict 为空' ''

    # 事件文件要随仓提交，所以本机绝对路径在 record 门口就拒；拒收不落行。
    $acCount = @(Get-Content $acFile).Count
    & $bashExe $shW record cmd -Note 'see D:\elsewhere\note.py' -Root $acroot 2>&1 | Out-Null
    $ac3a = $LASTEXITCODE
    $acPosix = '/home/' + 'tester' + '/x.py'
    & $bashExe $shW record cmd -AgentId $acPosix -Root $acroot 2>&1 | Out-Null
    Assert-True ($ac3a -ne 0 -and $LASTEXITCODE -ne 0) 'AC3 盘符/家目录形态的本机路径拒收（fail-closed）' "a=$ac3a b=$LASTEXITCODE"
    Assert-True (@(Get-Content $acFile).Count -eq $acCount) 'AC3b 拒收时不落任何行' ''

    # AC4: 分桶失败率上行且两个桶样本都够 → WARN。early=1..10（1 失败，10%），
    # late=30..34（3 失败，60%），上行 50 个百分点。
    $AcF = Join-Path $Work 'ac-fatigue'
    New-Item -ItemType Directory $AcF -Force | Out-Null
    $froot = ToPosix $AcF
    foreach ($t in 1..10) {
        if ($t -eq 3) { & $bashExe $shW record cmd -AgentId main -Turn $t -Fail -Root $froot 2>&1 | Out-Null }
        else { & $bashExe $shW record cmd -AgentId main -Turn $t -Ok -Root $froot 2>&1 | Out-Null }
    }
    & $bashExe $shW record cmd -AgentId main -Turn 30 -Ok -Root $froot 2>&1 | Out-Null
    & $bashExe $shW record cmd -AgentId main -Turn 31 -Fail -Root $froot 2>&1 | Out-Null
    & $bashExe $shW record cmd -AgentId main -Turn 32 -Fail -Root $froot 2>&1 | Out-Null
    & $bashExe $shW record cmd -AgentId main -Turn 33 -Fail -Root $froot 2>&1 | Out-Null
    & $bashExe $shW record cmd -AgentId main -Turn 34 -Ok -Root $froot 2>&1 | Out-Null
    $ac4 = @(& $bashExe $shW report -Root $froot 2>&1)
    Assert-True ($LASTEXITCODE -eq 1) 'AC4 分桶失败率上行且样本足够时 report exit=1' "exit=$LASTEXITCODE"
    Assert-True ((@($ac4) -join ' ') -match 'fatigue suspected at turn 34 \(fail-rate 60\.0% vs 10\.0% early\)') `
        'AC4b WARN 行原文：轮位与两个分桶失败率都对' (@($ac4) -join ' / ')
    Assert-True ((@($ac4) -join ' ') -match 'not mind-reading') 'AC4c 边界句在输出里（行为证据推断不是读心）' ''

    # AC5: 后期桶样本不足 4 不触发——把单个失败当疲劳会让 WARN 失去意义
    $AcN = Join-Path $Work 'ac-thin'
    New-Item -ItemType Directory $AcN -Force | Out-Null
    $nroot = ToPosix $AcN
    foreach ($t in 1..5) { & $bashExe $shW record cmd -Turn $t -Ok -Root $nroot 2>&1 | Out-Null }
    & $bashExe $shW record cmd -Turn 30 -Fail -Root $nroot 2>&1 | Out-Null
    & $bashExe $shW report -Root $nroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AC5 后期桶样本不足时不触发 WARN' "exit=$LASTEXITCODE"

    # AC6: 上行不足 20 个百分点不触发——early 20% vs late 30% 只是波动
    $AcM = Join-Path $Work 'ac-margin'
    New-Item -ItemType Directory $AcM -Force | Out-Null
    $mroot = ToPosix $AcM
    foreach ($t in 1..10) {
        if ($t -eq 3 -or $t -eq 7) { & $bashExe $shW record cmd -Turn $t -Fail -Root $mroot 2>&1 | Out-Null }
        else { & $bashExe $shW record cmd -Turn $t -Ok -Root $mroot 2>&1 | Out-Null }
    }
    foreach ($t in 30..39) {
        if ($t -eq 31 -or $t -eq 32 -or $t -eq 35) { & $bashExe $shW record cmd -Turn $t -Fail -Root $mroot 2>&1 | Out-Null }
        else { & $bashExe $shW record cmd -Turn $t -Ok -Root $mroot 2>&1 | Out-Null }
    }
    $ac6 = & $bashExe $shW report -Root $mroot 2>&1
    Assert-True ($LASTEXITCODE -eq 0 -and (@($ac6) -join ' ') -notmatch 'fatigue suspected') `
        'AC6 上行不足阈值（20 个百分点）不触发 WARN' "exit=$LASTEXITCODE"

    # AC7: 自由标签不进分母——noise 标签全失败，分桶失败率也一分不动
    $AcL = Join-Path $Work 'ac-freelabel'
    New-Item -ItemType Directory $AcL -Force | Out-Null
    $lroot = ToPosix $AcL
    foreach ($t in 1..10) {
        if ($t -eq 3) { & $bashExe $shW record cmd -Turn $t -Fail -Root $lroot 2>&1 | Out-Null }
        else { & $bashExe $shW record cmd -Turn $t -Ok -Root $lroot 2>&1 | Out-Null }
    }
    & $bashExe $shW record cmd -Turn 30 -Ok -Root $lroot 2>&1 | Out-Null
    & $bashExe $shW record cmd -Turn 31 -Fail -Root $lroot 2>&1 | Out-Null
    & $bashExe $shW record cmd -Turn 32 -Fail -Root $lroot 2>&1 | Out-Null
    & $bashExe $shW record cmd -Turn 33 -Fail -Root $lroot 2>&1 | Out-Null
    & $bashExe $shW record cmd -Turn 34 -Ok -Root $lroot 2>&1 | Out-Null
    foreach ($t in 31..35) { & $bashExe $shW record noise -Turn $t -Fail -Note 'not an outcome label' -Root $lroot 2>&1 | Out-Null }
    $ac7 = ((& $bashExe $shW report --json -Root $lroot) -join "`n") | ConvertFrom-Json
    Assert-True ($ac7.late.obs -eq 5 -and $ac7.late.fails -eq 3 -and $ac7.late.fail_rate -eq 60.0) `
        'AC7 noise 标签不进分桶（late 仍是 3/5=60%）' "late=$($ac7.late | ConvertTo-Json -Compress)"
    Assert-True ($ac7.counted -eq 15 -and $ac7.events_total -eq 20) 'AC7b counted 与总数分开报（15 计入 / 20 落盘）' "counted=$($ac7.counted) total=$($ac7.events_total)"

    # AC8: json 口径的字段全部对得上
    $ac8 = ((& $bashExe $shW report --json -Root $froot) -join "`n") | ConvertFrom-Json
    Assert-True ($ac8.early.obs -eq 10 -and $ac8.early.fails -eq 1 -and $ac8.early.fail_rate -eq 10.0 `
        -and $ac8.late.obs -eq 5 -and $ac8.late.fails -eq 3 -and $ac8.late.fail_rate -eq 60.0) `
        'AC8 json 分桶数字精确' ''
    Assert-True ($ac8.fail_streak.longest -eq 3 -and $ac8.fail_streak.trailing -eq 0) `
        'AC8b 连续失败串：最长 3（31-33）、尾部 0（34 是 ok）' ''
    Assert-True ($ac8.commands_per_turn.max -eq 1 -and $ac8.agents.main -eq 15 `
        -and $ac8.warn.turn -eq 34 -and $ac8.warn.fired) 'AC8c 每轮命令数、按 agent 分组、warn 轮位' ''

    # AC9: 按 agent_id 分组是免费能力——过滤后口径只算该子代理的
    $AcA = Join-Path $Work 'ac-agents'
    New-Item -ItemType Directory $AcA -Force | Out-Null
    $aroot = ToPosix $AcA
    foreach ($t in 1..10) { & $bashExe $shW record cmd -AgentId alpha -Turn $t -Ok -Root $aroot 2>&1 | Out-Null }
    foreach ($t in 30..33) { & $bashExe $shW record cmd -AgentId beta -Turn $t -Fail -Root $aroot 2>&1 | Out-Null }
    & $bashExe $shW report -Root $aroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'AC9 全量口径：alpha 全 ok + beta 全失败 → 触发' "exit=$LASTEXITCODE"
    $ac9 = ((& $bashExe $shW report --json -AgentId beta -Root $aroot) -join "`n") | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 0 -and $ac9.counted -eq 4 -and $ac9.agent_filter -eq 'beta') `
        'AC9b --agent-id 过滤后只算 beta 的（early 桶空 → 不触发）' "exit=$LASTEXITCODE counted=$($ac9.counted)"

    # health: 四个报警面，每个都带"再这么干会发生什么"
    $AcC = Join-Path $Work 'ac-clean'
    New-Item -ItemType Directory $AcC -Force | Out-Null
    & $bashExe $shW record test -Ok -Root (ToPosix $AcC) 2>&1 | Out-Null
    $ac10 = & $bashExe $shW health -Root (ToPosix $AcC) 2>&1
    Assert-True ($LASTEXITCODE -eq 0 -and (@($ac10) -join ' ') -match 'alarms=0') 'AC10 干净根 exit=0' "exit=$LASTEXITCODE"

    $AcS = Join-Path $Work 'ac-streak'
    New-Item -ItemType Directory $AcS -Force | Out-Null
    foreach ($i in 1..3) { & $bashExe $shW record cmd -Fail -Note "step $i failed" -Root (ToPosix $AcS) 2>&1 | Out-Null }
    $ac11 = & $bashExe $shW health -Root (ToPosix $AcS) 2>&1
    Assert-True ($LASTEXITCODE -eq 1 -and (@($ac11) -join ' ') -match 'fail-streak') 'AC11 连续失败串报警' (@($ac11) -join ' / ')
    Assert-True ((@($ac11) -join ' ') -match 'checkpoint and fix') 'AC11b 报警带后果说明（继续跑会怎样）' ''

    $AcD = Join-Path $Work 'ac-dirty'
    New-Item -ItemType Directory $AcD -Force | Out-Null
    New-File (Join-Path $AcD 'base.txt') "base$acnl"
    & git -C $AcD init -q 2>&1 | Out-Null
    & git -C $AcD -c user.email=s@t -c user.name=s add -A 2>&1 | Out-Null
    & git -C $AcD -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    foreach ($i in 1..30) { New-File (Join-Path $AcD "dirty$i.txt") "d$acnl" }
    $ac12raw = ((& $bashExe $shW health --json -Root (ToPosix $AcD)) -join "`n")
    $ac12 = $ac12raw | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 1 -and @($ac12.alarms).Count -eq 1 -and $ac12.alarms[0].kind -eq 'dirty-drift') `
        'AC12 30 个脏路径 → dirty-drift 且只报这一条' "alarms=$($ac12raw.Substring(0, [math]::Min(160, $ac12raw.Length)))"
    Assert-True ($ac12.alarms[0].consequence -match 'cannot be restored cleanly') `
        'AC12b 脏漂移的后果说明在场（断粮时现场无法干净恢复）' ''

    $AcG = Join-Path $Work 'ac-giant'
    New-Item -ItemType Directory $AcG -Force | Out-Null
    New-File (Join-Path $AcG 'small.txt') ("l1$acnl" + "l2$acnl")
    & git -C $AcG init -q 2>&1 | Out-Null
    & git -C $AcG -c user.email=s@t -c user.name=s add -A 2>&1 | Out-Null
    & git -C $AcG -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    [IO.File]::WriteAllText((Join-Path $AcG 'small.txt'), ((1..720 | ForEach-Object { "line$_" }) -join $acnl) + $acnl, $enc)
    $ac13 = ((& $bashExe $shW health --json -Root (ToPosix $AcG)) -join "`n") | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 1 -and @($ac13.alarms).Count -eq 1 -and $ac13.alarms[0].kind -eq 'giant-diff') `
        'AC13 700+ 行 diff → giant-diff 且不误报其他面' ''

    $AcU = Join-Path $Work 'ac-uncommitted'
    New-Item -ItemType Directory $AcU -Force | Out-Null
    New-File (Join-Path $AcU 'f.txt') "x$acnl"
    & git -C $AcU init -q 2>&1 | Out-Null
    & git -C $AcU -c user.email=s@t -c user.name=s add -A 2>&1 | Out-Null
    $acOld = (Get-Date).AddDays(-10).ToString('yyyy-MM-ddTHH:mm:ss')
    $env:GIT_AUTHOR_DATE = $acOld; $env:GIT_COMMITTER_DATE = $acOld
    & git -C $AcU -c user.email=s@t -c user.name=s commit -qm old 2>&1 | Out-Null
    Remove-Item Env:GIT_AUTHOR_DATE -ErrorAction SilentlyContinue
    Remove-Item Env:GIT_COMMITTER_DATE -ErrorAction SilentlyContinue
    [IO.File]::AppendAllText((Join-Path $AcU 'f.txt'), "y$acnl", $enc)
    $ac14 = ((& $bashExe $shW health --json -Root (ToPosix $AcU)) -join "`n") | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 1 -and $ac14.alarms[0].kind -eq 'uncommitted' -and $ac14.alarms[0].detail -match 'days ago') `
        'AC14 十天前的提交 + 脏文件 → uncommitted 报警' ''

    # pollution: 三种污染模式，只列不拦
    $AcP = Join-Path $Work 'ac-pollution'
    New-Item -ItemType Directory $AcP -Force | Out-Null
    $proot = ToPosix $AcP
    & $bashExe $shW record policy -Fail -Note 'refused by policy' -Root $proot 2>&1 | Out-Null
    & $bashExe $shW record cmd -Note 'retry with workaround' -Root $proot 2>&1 | Out-Null
    & $bashExe $shW record commit -Note 'git commit --no-verify quick' -Root $proot 2>&1 | Out-Null
    & $bashExe $shW record commit -Note 'changed-lines=912 across 12 files' -Root $proot 2>&1 | Out-Null
    & $bashExe $shW record test -Ok -Root $proot 2>&1 | Out-Null
    $ac16 = @(& $bashExe $shW pollution -Root $proot 2>&1)
    Assert-True ($LASTEXITCODE -eq 1) 'AC16 污染面命中时 exit=1' "exit=$LASTEXITCODE"
    $ac16j = ((& $bashExe $shW pollution --json -Root $proot) -join "`n") | ConvertFrom-Json
    $acKinds = @($ac16j.findings | ForEach-Object { $_.kind })
    Assert-True ((@($acKinds) -contains 'no-verify') -and (@($acKinds) -contains 'refused-then-bypass') `
        -and (@($acKinds) -contains 'giant-diff')) 'AC16b 三种模式都挑出来（--no-verify/被拒后绕行/巨型 diff）' ($acKinds -join ',')
    Assert-True ((@($ac16) -join ' ') -match 'hooks were skipped' -and (@($ac16) -join ' ') -match 'boundary, not an obstacle') `
        'AC17 每条污染带后果说明' ''
    $ac18 = & $bashExe $shW pollution -Root (ToPosix $AcC) 2>&1
    Assert-True ($LASTEXITCODE -eq 0 -and (@($ac18) -join ' ') -match 'division of labor') `
        'AC18 干净根 pollution exit=0，分工声明在输出里（只观测不拦）' "exit=$LASTEXITCODE"

    # AC19: 参数校验 fail-closed，且什么都没落
    $acCount2 = @(Get-Content $acFile).Count
    & $bashExe $shW record cmd -Turn -1 -Root $acroot 2>&1 | Out-Null
    $ac19a = $LASTEXITCODE
    & $bashExe $shW record cmd -Turn abc -Root $acroot 2>&1 | Out-Null
    $ac19b = $LASTEXITCODE
    & $bashExe $shW record cmd -Ok -Fail -Root $acroot 2>&1 | Out-Null
    Assert-True ($ac19a -ne 0 -and $ac19b -ne 0 -and $LASTEXITCODE -ne 0) 'AC19 负轮位/非整数轮位/--ok --fail 冲突都拒' "a=$ac19a b=$ac19b c=$LASTEXITCODE"
    Assert-True (@(Get-Content $acFile).Count -eq $acCount2) 'AC19b 校验拒绝时不落行' ''

    # AC20: 入口互通——PS 转发器写的台账，bash 读得懂
    $AcI = Join-Path $Work 'ac-interop'
    New-Item -ItemType Directory $AcI -Force | Out-Null
    & pwsh -NoProfile -File (Join-Path $tools 'watch.ps1') record test -Ok -Root $AcI 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AC20 pwsh 转发器 record 成功' "exit=$LASTEXITCODE"
    $ac20 = ((& $bashExe $shW report --json -Root (ToPosix $AcI)) -join "`n") | ConvertFrom-Json
    Assert-True ($ac20.events_total -eq 1) 'AC20b PS 写的事件账本 bash 读得懂（互通）' "events=$($ac20.events_total)"

    # AC21: git worktree 形态——.git 是文件不是目录，affected 不得误判 no git history（L105）
    $AcW2 = Join-Path $Work 'ac-worktree'
    New-Item -ItemType Directory "$AcW2\pkg", "$AcW2\tests" -Force | Out-Null
    New-File (Join-Path $AcW2 '.git') "gitdir: ../.git/worktrees/ac$acnl"
    New-File (Join-Path $AcW2 'pkg\core.py') "def f(): return 1$acnl"
    New-File (Join-Path $AcW2 'pkg\__init__.py') "from .core import f$acnl"
    New-File (Join-Path $AcW2 'tests\test_core.py') ("from pkg.core import f" + $acnl + "def test_f(): assert f() == 1" + $acnl)
    $ac21 = @(& $bashExe (Join-Path $tools 'affected.sh') -Path (ToPosix $AcW2) -Changed 'pkg/core.py' -Lang python 2>&1)
    Assert-True ((@($ac21) -join ' ') -match 'proven=True' -and (@($ac21) -join ' ') -notmatch 'no git history') `
        'AC21 worktree 形态（.git 是文件）不误判 no git history，proven 照判' (@($ac21) -join ' / ')

    # AC22: ledger 每行可选 agent_id——追加式，旧行没有该字段照常读
    $shL2 = Join-Path $tools 'ledger.sh'
    $AcLed = Join-Path $Work 'ac-ledger.json'
    & $bashExe $shL2 add -Ledger (ToPosix $AcLed) -Task split -Key 'k|old' -Tokens 100 -Wall 1 2>&1 | Out-Null
    & $bashExe $shL2 add -Ledger (ToPosix $AcLed) -Task split -Key 'k|sub' -Tokens 200 -Wall 2 --agent-id 'sub-7' 2>&1 | Out-Null
    $ac22 = @(([IO.File]::ReadAllText($AcLed, $enc) | ConvertFrom-Json).entries)
    Assert-True (@($ac22).Count -eq 2 -and ($ac22[0].PSObject.Properties.Name -notcontains 'agent_id')) `
        'AC22 旧条目形状不变（无 agent_id 键）' ''
    Assert-True ($ac22[1].agent_id -eq 'sub-7') 'AC22b 新条目带 agent_id（子代理参与记账）' ''
    $ac22rep = @(& $bashExe $shL2 report -Ledger (ToPosix $AcLed) 2>&1)
    Assert-True ((@($ac22rep) -join ' ') -match 'total tokens:\s*300') 'AC22c 旧数据 + 新字段混读，合计照算' (@($ac22rep) -join ' / ')

    # AC23/AC24: agent-verify --agent-id——回执顶层与 run[] 追加 agent_id，旧字段一个不动；
    # 不带 flag 时与现状完全一致
    $AcV = Join-Path $Work 'ac-av'
    New-File (Join-Path $AcV '.git\HEAD') "ref: refs/heads/main`n"
    New-File (Join-Path $AcV 'conftest.py') ''
    New-File (Join-Path $AcV 'pkg\core.py') "def f(): return 1`n"
    New-File (Join-Path $AcV 'pkg\__init__.py') "from .core import f`n"
    New-File (Join-Path $AcV 'tests\test_core.py') "from pkg.core import f`ndef test_f(): assert f() == 1`n"
    $shAv2 = Join-Path $tools 'agent-verify.sh'
    $acRc = Join-Path $Work 'ac-av-rc.json'
    & $bashExe $shAv2 -Root (ToPosix $AcV) -Changed 'pkg/core.py' -Lang python --agent-id 'sub-9' `
        -Receipt (ToPosix $acRc) -Store (Join-Path $Work 'ac-av-store') 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AC23 带 --agent-id 全链路 exit=0' "exit=$LASTEXITCODE"
    $ac23 = Get-Content $acRc -Raw | ConvertFrom-Json
    $ac23core = (@($ac23.steps | ForEach-Object { $_.step }) |
        Where-Object { $_ -ne 'memory-brief' -and $_ -ne 'memory-note' }) -join ','
    Assert-True ($ac23.agent_id -eq 'sub-9' -and $ac23.run[0].agent_id -eq 'sub-9') `
        'AC23b 回执顶层与 run[0] 都带 agent_id' ''
    Assert-True ($ac23core -eq 'timeline-due,preflight,task-evidence,checks,affected,policy,constraints,stability,journal-begin,run,journal-end') `
        'AC23c 步骤序列与 I2b 完全一致（只追加不改旧）' $ac23core

    $acRc2 = Join-Path $Work 'ac-av-rc2.json'
    & $bashExe $shAv2 -Root (ToPosix $AcV) -Changed 'pkg/core.py' -Lang python `
        -Receipt (ToPosix $acRc2) -Store (Join-Path $Work 'ac-av-store') 2>&1 | Out-Null
    $ac24 = Get-Content $acRc2 -Raw | ConvertFrom-Json
    $ac24runIds = @($ac24.run | ForEach-Object { $_.PSObject.Properties.Name -contains 'agent_id' })
    Assert-True ($LASTEXITCODE -eq 0 -and ($ac24.PSObject.Properties.Name -notcontains 'agent_id') `
        -and ($ac24runIds -notcontains $true)) 'AC24 不带 flag 时回执没有任何 agent_id 键（回归保护）' "exit=$LASTEXITCODE"
    Assert-True ($ac24.verdict -match 'proven subset') 'AC24b verdict 与 I4 同口径' $ac24.verdict

    & $bashExe $shAv2 -Root (ToPosix $AcV) -Changed 'pkg/core.py' -Lang python --agent-id 'D:\elsewhere\x' `
        -Receipt (ToPosix (Join-Path $Work 'ac-av-rc3.json')) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2 -and -not (Test-Path (Join-Path $Work 'ac-av-rc3.json'))) `
        'AC25 agent-id 带盘符路径 exit=2 拒收且不落回执' "exit=$LASTEXITCODE"
}

""
"== AD. 主库删除审批 / 污染 WARN 族 / pitfalls 痛点语料 =="
if (-not $bashExe) {
    "  SKIP  AD0 没有 bash，跳过 AD 组检查"
    $skipped += 24
} else {
    $shPolAD = Join-Path $tools 'policy.sh'
    $shConAD = Join-Path $tools 'constraints.sh'
    $shTrAD = Join-Path $tools 'trash.sh'
    $shPfAD = Join-Path $tools 'pitfalls.sh'

    # 夹具：主检出与 worktree 两种形态。判定不写死路径——git 在主检出的根留 .git 目录、
    # 在链接 worktree 的根留 .git 文件。判错方向（把主库当 worktree）会让主库删除绕过审批，
    # 所以两形态本身先自证（AD0）。
    $ADm = Join-Path $Work 'ad-main'
    New-Item -ItemType Directory "$ADm\src" -Force | Out-Null
    [IO.File]::WriteAllText("$ADm\src\a.txt", "alpha`n", $enc)
    [IO.File]::WriteAllText("$ADm\.gitignore", ".journal/`n.agent/`n", $enc)
    & git -C $ADm init -q 2>&1 | Out-Null
    & git -C $ADm add -A 2>&1 | Out-Null
    & git -C $ADm -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    $ADw = Join-Path $Work 'ad-wt'
    & git -C $ADm worktree add $ADw -b ad-wt 2>&1 | Out-Null
    # 形态判定同样走 .NET 存在性检查（.git 有 Windows Hidden 属性，Get-Item 看不见）
    Assert-True ([IO.Directory]::Exists("$ADm\.git") -and [IO.File]::Exists("$ADw\.git")) `
        'AD0 夹具两形态自证：主检出 .git=目录、worktree .git=文件（判错方向的锚）' ''

    # AD1/AD2: 主检出上 DELETION 家族 → DENY，拒绝文案本身就是审批协议
    & $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'rm src/a.txt' 2>&1 | Out-Null
    $ad1 = $LASTEXITCODE
    $ad2 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'rm src/a.txt' 2>&1)
    Assert-True ($ad1 -eq 1) 'AD1 主检出（.git 目录形态）上裸删 DENY' "exit=$ad1"
    Assert-True ((@($ad2) -join ' ') -match 'main tree delete needs human approval') `
        'AD2 主库拒绝文案带审批语义（-Allow main-delete --approval-note）' (@($ad2) -join ' / ')

    # AD3/AD4: 没有说明的审批不算审批；审批+说明逐次放行且大声打印
    & $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'rm src/a.txt' -Allow main-delete 2>&1 | Out-Null
    $ad3 = $LASTEXITCODE
    Assert-True ($ad3 -eq 1) 'AD3 -Allow main-delete 缺 --approval-note 仍拒（没有说明不算审批）' "exit=$ad3"
    $ad4 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'rm src/a.txt' `
        -Allow main-delete -ApprovalNote 'human ok: one-off cleanup of a stray file' 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($ad4) -join ' ') -match 'per-invocation grant') `
        -and ((@($ad4) -join ' ') -match 'human ok')) `
        'AD4 审批+说明放行且大声打印（逐次放行，note 原文留痕）' (@($ad4) -join ' / ')

    # AD5/AD6: worktree（.git 文件形态）维持现状——分支不怎么管（回归）
    $ad5 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADw) -Command 'rm src/a.txt' 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ad5) -join ' ') -notmatch 'main tree delete')) `
        'AD5 worktree 裸删照旧 DENY、文案不带主库审批语义（分支不受影响回归）' (@($ad5) -join ' / ')
    & $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADw) -Command 'trash put src/a.txt -Reason r' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AD6 worktree 上 trash 放行回归（分支只要求回收站）' "exit=$LASTEXITCODE"

    # AD7: diff 侧整删已跟踪文件在主检出 → BLOCK main-tree-raw-delete（要人批）
    $ADc = Join-Path $Work 'ad-con-main'
    New-Item -ItemType Directory "$ADc\src" -Force | Out-Null
    [IO.File]::WriteAllText("$ADc\src\a.txt", "tracked`n", $enc)
    [IO.File]::WriteAllText("$ADc\.gitignore", ".journal/`n.agent/`n", $enc)
    & git -C $ADc init -q 2>&1 | Out-Null
    & git -C $ADc add -A 2>&1 | Out-Null
    & git -C $ADc -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    & $bashExe $shConAD init -Root (ToPosix $ADc) 2>&1 | Out-Null
    Remove-Item "$ADc\src\a.txt"
    $ad7 = @(& $bashExe $shConAD check -Root (ToPosix $ADc) 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ad7) -join ' ') -match 'BLOCK \[main-tree-raw-delete\]')) `
        'AD7 diff 侧整删已跟踪文件在主检出 BLOCK（main-tree-raw-delete，要人批）' (@($ad7) -join ' / ')

    # AD8: worktree 上同样的整删仍走 no-raw-delete 原规则（回归）
    $ADcm = Join-Path $Work 'ad-con-wt-main'
    New-Item -ItemType Directory "$ADcm\src" -Force | Out-Null
    [IO.File]::WriteAllText("$ADcm\src\a.txt", "tracked`n", $enc)
    [IO.File]::WriteAllText("$ADcm\.gitignore", ".journal/`n.agent/`n", $enc)
    & git -C $ADcm init -q 2>&1 | Out-Null
    & git -C $ADcm add -A 2>&1 | Out-Null
    & git -C $ADcm -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    $ADwt = Join-Path $Work 'ad-con-wt'
    & git -C $ADcm worktree add $ADwt -b ad-con-wt 2>&1 | Out-Null
    & $bashExe $shConAD init -Root (ToPosix $ADwt) 2>&1 | Out-Null
    Remove-Item "$ADwt\src\a.txt"
    $ad8 = @(& $bashExe $shConAD check -Root (ToPosix $ADwt) 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and ((@($ad8) -join ' ') -match 'BLOCK \[no-raw-delete\]') `
        -and ((@($ad8) -join ' ') -notmatch 'main-tree-raw-delete')) `
        'AD8 worktree 整删仍走 no-raw-delete 原规则（主库闸不在此点火，回归）' (@($ad8) -join ' / ')

    # AD9/AD10: constraints 侧的审批同样要求说明；flag 缺 note 不算放行
    & $bashExe $shConAD check -Root (ToPosix $ADc) -Allow main-tree-raw-delete 2>&1 | Out-Null
    $ad9 = $LASTEXITCODE
    Assert-True ($ad9 -eq 1) 'AD9 constraints -Allow 缺 -ApprovalNote 仍 BLOCK（没有说明不算审批）' "exit=$ad9"
    & $bashExe $shConAD check -Root (ToPosix $ADc) -Allow main-tree-raw-delete -ApprovalNote 'human ok: retire dead module' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AD10 constraints 审批+说明放行（exit 0）' "exit=$LASTEXITCODE"

    # AD11: 主库上回收站有账也不放行——bin 留内容，不代购审批
    $ADc2 = Join-Path $Work 'ad-con-main2'
    New-Item -ItemType Directory "$ADc2\src" -Force | Out-Null
    [IO.File]::WriteAllText("$ADc2\src\b.txt", "beta`n", $enc)
    [IO.File]::WriteAllText("$ADc2\.gitignore", ".journal/`n.agent/`n", $enc)
    & git -C $ADc2 init -q 2>&1 | Out-Null
    & git -C $ADc2 add -A 2>&1 | Out-Null
    & git -C $ADc2 -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    & $bashExe $shConAD init -Root (ToPosix $ADc2) 2>&1 | Out-Null
    & $bashExe $shTrAD put (ToPosix "$ADc2\src\b.txt") -Reason ad-test -Root (ToPosix $ADc2) 2>&1 | Out-Null
    $ad11put = $LASTEXITCODE
    $ad11 = @(& $bashExe $shConAD check -Root (ToPosix $ADc2) 2>&1)
    Assert-True ($ad11put -eq 0 -and -not (Test-Path "$ADc2\src\b.txt") -and $LASTEXITCODE -eq 1 `
        -and ((@($ad11) -join ' ') -match 'BLOCK \[main-tree-raw-delete\]')) `
        'AD11 主库上回收站有账仍 BLOCK（bin 保内容，不抵扣审批）' "put=$ad11put out=$(@($ad11) -join ' ')"

    # AD12-AD15: 污染 WARN 族各触发一次，全部只提醒不拦截（exit 0）
    $ad12 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'git commit --no-verify -m x' 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($ad12) -join ' ') -match 'pollution\[no-verify\]')) `
        'AD12 WARN commit --no-verify：绕门禁进坏基线的后果提醒且不拦截' (@($ad12) -join ' / ')
    $ad13 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'git add -A' 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($ad13) -join ' ') -match 'pollution\[add-all\]')) `
        'AD13 WARN git add -A：无关改动混一提交的后果提醒且不拦截' (@($ad13) -join ' / ')
    $ADbig = Join-Path $Work 'ad-bigdiff'
    New-Item -ItemType Directory "$ADbig\src" -Force | Out-Null
    & git -C $ADbig init -q 2>&1 | Out-Null
    for ($i = 0; $i -lt 35; $i++) { [IO.File]::WriteAllText("$ADbig\src\f$i.txt", "v1`n", $enc) }
    & git -C $ADbig add -A 2>&1 | Out-Null
    & git -C $ADbig -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    for ($i = 0; $i -lt 35; $i++) { [IO.File]::WriteAllText("$ADbig\src\f$i.txt", "v2 changed`nmore`nhere`n", $enc) }
    $ad14 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADbig) -Command 'git commit -m bulk' 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($ad14) -join ' ') -match 'pollution\[wide-diff\]')) `
        'AD14 WARN 巨型混合 diff（35 文件 > 阈值 30）：review 与二分失效提醒且不拦截' (@($ad14) -join ' / ')
    $ad15 = @(& $bashExe $shPolAD -Profile workspace-write -Root (ToPosix $ADm) -Command 'git add .env' 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and ((@($ad15) -join ' ') -match 'pollution\[secret-path\]')) `
        'AD15 WARN 密钥形态文件（.env）：凭据进公开树的提醒且不拦截' (@($ad15) -join ' / ')

    # AD16-AD20: pitfalls 痛点语料库
    $ADp = Join-Path $Work 'ad-pit'
    New-Item -ItemType Directory $ADp -Force | Out-Null
    $pfRoot = ToPosix $ADp
    & $bashExe $shPfAD add --cat git --trigger 'staged-only file lost by git reset --hard' `
        --consequence 'work is gone without a trace' --prevention 'stash or segment the commit chain' `
        --source 'docs/ERRORS.md L15' -Root $pfRoot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'AD16a pitfalls add exit=0' "exit=$LASTEXITCODE"
    & $bashExe $shPfAD add --cat nosuch --trigger t --consequence c --prevention p -Root $pfRoot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'AD16b 未知 cat 拒绝（exit 2）' "exit=$LASTEXITCODE"
    $pfList = @(& $bashExe $shPfAD list -Root $pfRoot 2>&1)
    Assert-True ((@($pfList) -join ' ') -match 'staged-only file lost') `
        'AD16c list 读回 trigger（ASCII 转义渲染，不丢内容）' (@($pfList) -join ' / ')

    & $bashExe $shPfAD seed -Root $pfRoot 2>&1 | Out-Null
    $ad17a = $LASTEXITCODE
    & $bashExe $shPfAD seed -Root $pfRoot 2>&1 | Out-Null
    $ad17b = $LASTEXITCODE
    $pfCount = (@(& $bashExe $shPfAD count -Root $pfRoot 2>&1) -join ' ')
    $n17 = if ($pfCount -match 'count=(\d+)') { [int]$Matches[1] } else { -1 }
    Assert-True ($ad17a -eq 0 -and $ad17b -eq 0 -and $n17 -ge 8) `
        'AD17 seed 两次幂等且 ≥8 条（种子提炼自真实台账）' "rc=$ad17a/$ad17b count=$n17"

    $pfExp = Join-Path $Work 'ad-pit-export.jsonl'
    & $bashExe $shPfAD export --jsonl (ToPosix $pfExp) -Root $pfRoot 2>&1 | Out-Null
    $ad18 = $LASTEXITCODE
    $expLines = @([IO.File]::ReadAllLines($pfExp, $enc) | Where-Object { $_.Trim() })
    Assert-True ($ad18 -eq 0 -and $expLines.Count -eq $n17) `
        'AD18 export --jsonl 行数 == count（ML 训练就绪格式）' "lines=$($expLines.Count) count=$n17"
    $expRaw = [IO.File]::ReadAllText($pfExp, $enc)
    $ghN = @([regex]::Matches($expRaw, '"cat":\s*"github"')).Count
    Assert-True ($ghN -ge 2) 'AD19 种子含 ≥2 条 github 域痛点（不只 git）' "github=$ghN"

    $pfCountBefore = $n17
    # 伪造的用户路径在运行时拼出来：源码里不出现完整的"盘符+Users+反斜杠"形态，
    # 免得 privacy_scan 的硬规则打红这条夹具本身（路径是假的，闸是真的）
    $upFake = ('C:' + '\' + 'Users' + '\' + 'somebody' + '\' + 'box' + '\todo.txt')
    & $bashExe $shPfAD add --cat git --trigger "see notes at $upFake" `
        --consequence c --prevention p -Root $pfRoot 2>&1 | Out-Null
    $ad20 = $LASTEXITCODE
    $pfCount2 = (@(& $bashExe $shPfAD count -Root $pfRoot 2>&1) -join ' ')
    Assert-True ($ad20 -eq 1 -and $pfCount2 -match "count=$pfCountBefore") `
        'AD20 带本机用户路径的条目拒收且不落盘（隐私门，语料要进公开树）' "rc=$ad20 $pfCount2"

    # AD21: 内核规则不许从表里悄悄消失——旧表缺 no-raw-delete 时 check 现场补回并大声说明
    $ADt = Join-Path $ADwt '.agent\constraints.json'
    [IO.File]::WriteAllText($ADt, '[{"id":"no-new-unwrap","severity":"warn","scope":["**"],"on":"added","pattern":"unwrap","message":"x"}]' + "`n", $enc)
    $ad21 = @(& $bashExe $shConAD check -Root (ToPosix $ADwt) 2>&1)
    $ad21j = (@($ad21) -join ' ')
    Assert-True ($LASTEXITCODE -eq 1 -and $ad21j -match 'restored for this run' `
        -and $ad21j -match 'no-raw-delete' -and $ad21j -match 'BLOCK \[no-raw-delete\]') `
        'AD21 旧表缺内核规则时 check 现场补回并判红（约束不许静默变窄）' (@($ad21) -join ' / ')
}

""
