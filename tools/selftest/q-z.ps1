"== Q. journal 的 bash 入口：快照、比对、还原、mtime =="
if (-not $bashExe) {
    "  SKIP  Q0 没有 bash，跳过 journal 入口检查"
    $skipped += 7
} else {
    $shJ = Join-Path $tools 'journal.sh'
    $Jl = Join-Path $Work 'q-jl'
    New-Item -ItemType Directory "$Jl\src" -Force | Out-Null
    New-Item -ItemType Directory "$Jl\node_modules" -Force | Out-Null
    New-Item -ItemType Directory "$Jl\target" -Force | Out-Null
    [IO.File]::WriteAllText("$Jl\README.md", "hi$nl", $enc)
    [IO.File]::WriteAllText("$Jl\src\a.rs", "fn a() {}$nl", $enc)
    [IO.File]::WriteAllText("$Jl\node_modules\x.js", "x=1$nl", $enc)
    [IO.File]::WriteAllText("$Jl\target\y.bin", "bin$nl", $enc)

    $q0 = @(& $bashExe $shJ end -Root (ToPosix $Jl) 2>&1)
    Assert-True ($LASTEXITCODE -eq 2 -and (@($q0) -join ' ') -match 'no snapshot') 'Q0 没有快照时 end 拒绝（exit 2，不静默通过）' "exit=$LASTEXITCODE"

    $q1 = @(& $bashExe $shJ begin -Root (ToPosix $Jl) 2>&1)
    Assert-True (@($q1) -join ' ' -match 'begin -- 2 files') 'Q1 只快照 2 个文件（node_modules/target 被跳过）' (@($q1) -join ' / ')

    $q2 = @(& $bashExe $shJ end -Root (ToPosix $Jl) 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and (@($q2) -join ' ') -match '0 changed') 'Q2 无改动时 0 changed（exit 0）' (@($q2) -join ' / ')

    [IO.File]::WriteAllText("$Jl\src\a.rs", "fn a() {} // touched$nl", $enc)
    $q3 = @(& $bashExe $shJ end -Root (ToPosix $Jl) 2>&1)
    # 路径分隔符带平台语义：Windows 上 rel 是反斜杠（与旧实现一致），断言同时接受两种。
    Assert-True ($LASTEXITCODE -eq 1 -and (@($q3) -join ' ') -match 'modified src[\\/]a\.rs') 'Q3 有改动时逐项列出并 exit 1' (@($q3) -join ' / ')

    $q4 = @(& $bashExe $shJ restore -Root (ToPosix $Jl) 2>&1)
    $after = [IO.File]::ReadAllText("$Jl\src\a.rs", $enc)
    Assert-True ($LASTEXITCODE -eq 0 -and $after -eq "fn a() {}$nl") 'Q4 还原内容与快照一致' ($after.Trim())

    # 还原必须刷新 mtime：Copy-Item/copy2 会保留旧时间，cargo 于是认为文件没改过，
    # 树对了、构建还是错的，这种"看起来成功"最贵。
    $age = ((Get-Date) - (Get-Item "$Jl\src\a.rs").LastWriteTime).TotalSeconds
    Assert-True ($age -lt 120) 'Q5 还原后 mtime 是现在（不是快照里的旧时间）' ("age=${age}s")

    $q6 = @(& $bashExe $shJ status -Root (ToPosix $Jl) 2>&1)
    Assert-True ((@($q6) -join ' ') -match 'snapshot of 2 files at \d{4}-\d\d-\d\dT[0-9:.]+') 'Q6 status 打印带偏移的 ISO 时间（不随区域设置变）' (@($q6) -join ' / ')

    & $bashExe $shJ restore -Root (ToPosix $Jl) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Q7 二次还原是幂等的（已一致就不再复制）' "exit=$LASTEXITCODE"
}

""
"== R. policy 的 bash 入口：两轴判定与根边界 =="
if (-not $bashExe) {
    "  SKIP  R0 没有 bash，跳过 policy 入口检查"
    $skipped += 8
} else {
    $shP = Join-Path $tools 'policy.sh'
    $Rp = Join-Path $Work 'r-pol'
    New-Item -ItemType Directory $Rp -Force | Out-Null

    & $bashExe $shP -Profile read-only -Root (ToPosix $Rp) -Command 'curl https://example.com' 2>&1 | Out-Null
    $r1 = $LASTEXITCODE
    & $bashExe $shP -Profile read-only -Root (ToPosix $Rp) -Command 'curl https://example.com' -AllowNetwork 2>&1 | Out-Null
    $r1b = $LASTEXITCODE
    Assert-True ($r1 -eq 1 -and $r1b -eq 0) 'R1 网络默认关，-AllowNetwork 才放行' "off=$r1 on=$r1b"

    & $bashExe $shP -Profile full -Root (ToPosix $Rp) -Command 'rm -rf /' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'R2 破坏性命令即使 full 也拒' "exit=$LASTEXITCODE"

    & $bashExe $shP -Profile read-only -Root (ToPosix $Rp) -Command 'cargo test && curl https://x.io' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'R3 分段求值，&& 后面的网络调用藏不住' "exit=$LASTEXITCODE"

    & $bashExe $shP -Profile read-only -Root (ToPosix $Rp) -Command 'cargo test' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'R4 read-only 仍允许跑测试（观察项目的方式）' "exit=$LASTEXITCODE"

    # 根边界必须是路径组件比较，不能是字符串前缀：
    # r-pol 的兄弟目录 r-pol-evil 若被判成"根内"，等于边界形同虚设。
    $evil = "$Rp-evil"
    & $bashExe $shP -Profile workspace-write -Root (ToPosix $Rp) -Command "cp a.txt $(ToPosix $evil)\b.txt" 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'R5 兄弟目录 r-pol-evil 不算根内（组件级边界）' "exit=$LASTEXITCODE"

    & $bashExe $shP -Profile workspace-write -Root (ToPosix $Rp) -Command 'mkdir sub' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'R6 根内写入放行' "exit=$LASTEXITCODE"

    & $bashExe $shP -Profile read-only -Root (ToPosix $Rp) -Command ' ' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'R7 空命令 exit 2（无法判定不等于放行）' "exit=$LASTEXITCODE"

    $r8 = @(& $bashExe $shP -Profile read-only -Root (ToPosix $Rp) -Command 'cargo test' -Explain 2>&1)
    Assert-True ((@($r8) -join ' ') -match '不是内核沙箱') 'R8 -Explain 明说是分类器不是沙箱' (@($r8) -join ' / ')
}

""
"== S. 错误台账：不许悄悄变薄、不许声称固化却没断言 =="
$ledger = Join-Path $repo 'docs\ERRORS.md'
if (-not (Test-Path $ledger)) {
    "  FAIL  S0 台账不存在 docs/ERRORS.md"
    $failed++
} else {
    $led = [IO.File]::ReadAllText($ledger, $enc)

    $sections = @('## A. ', '## B. ', '## C. ', '## D. ')
    $missing = @($sections | Where-Object { $led -notmatch [regex]::Escape($_) })
    Assert-True ($missing.Count -eq 0) 'S1 平台/语义/流程/欠账 四节齐全' ("missing=" + ($missing -join ','))

    # 条数下限：台账被删行是最可能的"腐化"方式，且删完没人会发现
    $rows = @([regex]::Matches($led, '(?m)^\| L\d\d \|'))
    Assert-True ($rows.Count -ge 40) 'S2 台账条目数不低于 40 行（防悄悄变薄）' ("rows=$($rows.Count)")

    # 台账里写的"固化为 P6 / R5 / Q5"必须在 selftest 里真实存在，否则就是声称已验收。
    # 注意：断言名是源码里的字符串字面量（运行时才变成 PASS 行），所以查源码里的 id 记号。
    $claimed = @([regex]::Matches($led, '(?<![A-Za-z0-9])([A-R]\d{1,2})(?![0-9])') |
        ForEach-Object { $_.Groups[1].Value } |
        Where-Object { $_ -notmatch '^L' } | Sort-Object -Unique)
    $selfText = $selftestSource
    $ghost = @($claimed | Where-Object { $selfText -notmatch ('(?<![A-Za-z0-9])' + $_ + '(?![0-9])') })
    Assert-True ($ghost.Count -eq 0) 'S3 台账声称的断言 id 在自测里真实存在（无幽灵引用）' ("claimed=" + ($claimed -join ',') + " ghost=" + ($ghost -join ','))

    $owed = @([regex]::Matches($led, '(?m)^\| L\d\d \|'))
    Assert-True ($led -match '## D\.' -and $led -match '欠账') 'S4 未固化的欠账被单列，不混进已解决里' 'ok'
}

""
"== T. agent-verify 编排层：顺序不可变、拒绝在 run 之前、回执纯 ASCII =="
if (-not $bashExe) {
    "  SKIP  T0 没有 bash，跳过编排层检查"
    $skipped += 9
} else {
    $shAV = Join-Path $tools 'agent-verify.sh'
    $T = Join-Path $Work 't-av'
    New-Item -ItemType Directory "$T\crates\x\src" -Force | Out-Null
    [IO.File]::WriteAllText("$T\crates\x\src\a.rs", "pub fn a() {}$nl", $enc)
    & $bashExe (Join-Path $tools 'memory.sh') -Mode init -Root (ToPosix $T) 2>&1 | Out-Null
    & $bashExe (Join-Path $tools 'timeline.sh') -Mode init -Root (ToPosix $T) 2>&1 | Out-Null
    & $bashExe (Join-Path $tools 'constraints.sh') -Mode init -Root (ToPosix $T) 2>&1 | Out-Null
    Push-Location $T
    & git init -q 2>&1 | Out-Null
    & git add -A 2>&1 | Out-Null
    & git -c user.email=a@b -c user.name=t commit -qm init 2>&1 | Out-Null
    Pop-Location

    # 注入一个必然成功的 plan：不依赖真实构建，但 run / journal-end 两步必须真的发生
    $planT = Join-Path $T 'plan.json'
    [IO.File]::WriteAllText($planT, '{"proven":true,"commands":["echo hello > out.txt"],"unproven":[]}', $enc)
    $rcT = Join-Path $T 'receipt.json'
    $t1 = @(& $bashExe $shAV -Root (ToPosix $T) -Changed 'crates/x/src/a.rs' -Lang rust -Plan (ToPosix $planT) -Receipt (ToPosix $rcT) 2>&1)
    $t1Exit = $LASTEXITCODE
    Assert-True ($t1Exit -eq 0 -and (Test-Path "$T\out.txt")) 'T1 允许路径跑完并真的写盘' "exit=$t1Exit"

    $doc = [IO.File]::ReadAllText($rcT, $enc) | ConvertFrom-Json
    $order = @($doc.steps | ForEach-Object { $_.step })
    $asciiOk = ([IO.File]::ReadAllText($rcT, $enc) -notmatch '[^\x00-\x7F]')
    Assert-True ($asciiOk) 'T2 回执是纯 ASCII（5.1 那样的读者不会读坏）' ("len=$($order.Count)")

    $iMem = [array]::IndexOf($order, 'memory-brief')
    $iJb = [array]::IndexOf($order, 'journal-begin')
    $iRun = [array]::IndexOf($order, 'run')
    $iJe = [array]::IndexOf($order, 'journal-end')
    $iPre = [array]::IndexOf($order, 'preflight')
    $iPol = [array]::IndexOf($order, 'policy')
    Assert-True ($iMem -eq 0 -and $iPre -gt $iMem -and $iPol -gt $iPre -and $iJb -gt $iPol -and $iRun -gt $iJb -and $iJe -gt $iRun) 'T3 步骤顺序固定：memory→preflight→policy→journal-begin→run→journal-end' ($order -join ' > ')

    $jeStep = @($doc.steps | Where-Object { $_.step -eq 'journal-end' })[0]
    Assert-True ($jeStep.verdict -eq 'changed') 'T4 journal-end 看得见 run 写的文件（不是 clean）' $jeStep.verdict

    $mn = @($doc.steps | Where-Object { $_.step -eq 'memory-note' })
    Assert-True ($mn.Count -ge 1 -and $mn[0].verdict -eq 'ok') 'T5 运行结果被写成一条可复核的记忆' ("notes=$($mn.Count)")

    # 拒绝路径：约束表命中必须停在 constraints，run 不能出现
    [IO.File]::WriteAllText("$T\crates\x\src\a.rs", "pub fn a() {}$nl pub fn b() { println!(`"hi`"); }$nl", $enc)
    $rcT2 = Join-Path $T 'receipt2.json'
    $t6 = @(& $bashExe $shAV -Root (ToPosix $T) -Changed 'crates/x/src/a.rs' -Lang rust -Receipt (ToPosix $rcT2) 2>&1)
    $t6Exit = $LASTEXITCODE
    $doc2 = [IO.File]::ReadAllText($rcT2, $enc) | ConvertFrom-Json
    $order2 = @($doc2.steps | ForEach-Object { $_.step })
    Assert-True ($t6Exit -eq 1 -and $doc2.verdict -eq 'refused by constraints' -and ($order2 -notcontains 'run')) 'T6 拒绝时中止在 run 之前，回执照写' "exit=$t6Exit verdict=$($doc2.verdict) steps=$($order2 -join ',')"

    $t7 = @(& $bashExe $shAV -Root (ToPosix $T) -Lang rust 2>&1)
    Assert-True ($LASTEXITCODE -eq 2) 'T7 缺 -Changed 直接 exit 2（参数不全不算通过）' "exit=$LASTEXITCODE"

    [IO.File]::WriteAllText("$T\crates\x\src\a.rs", "pub fn a() {}$nl", $enc)
    $t8 = @(& $bashExe $shAV -Root (ToPosix $T) -Changed 'a.rs' -Lang rust -DryRun -Receipt (ToPosix (Join-Path $T 'rc3.json')) 2>&1)
    $doc3 = [IO.File]::ReadAllText((Join-Path $T 'rc3.json'), $enc) | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 0 -and $doc3.verdict -eq 'dry-run' -and (@($doc3.steps) -notcontains 'run')) 'T8 dry-run 不写盘也不跑（journal/run 都不出现）' "verdict=$($doc3.verdict)"

    Assert-True (Test-Path (Join-Path (Join-Path $env:LOCALAPPDATA 'agent-verify') 'D__KF__parity_av-new')) 'T9 快照落在仓库外（默认 store 不在被保护的树里）' 'ok'

    # 这条锁住一个真实事故：shutil.which("bash") 在 Windows 上拿到的是 WSL 的 bash，
    # 它看到的是另一套文件系统（D:\ 是 /mnt/d），于是"命令找不到"被当成项目失败。
    # 判据不是"哪个 bash"，而是"这个 shell 能不能看见我正要它跑的那个文件"。
    $shRun = Join-Path $tools '_run.sh'
    $t10 = @(& $bashExe $shRun -Root (ToPosix $repo) -Command 'test -f tools/agent_verify.py && echo SAME-FS' 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and (@($t10) -join ' ') -match 'SAME-FS') 'T10 执行面看到的文件系统与工具一致（不是 WSL 那套）' (@($t10) -join ' / ')
}

""
"== U. ledger：token 与墙钟分列、同 key 只能记一次、中位数是数值序 =="
if (-not $bashExe) {
    "  SKIP  U0 没有 bash，跳过 ledger 检查"
    $skipped += 5
} else {
    $shL = Join-Path $tools 'ledger.sh'
    $led = Join-Path $Work 'u-ledger.json'
    & $bashExe $shL add -Ledger (ToPosix $led) -Task split -Key 'a|sha' -Tokens 18400 -Wall 12.6 2>&1 | Out-Null
    & $bashExe $shL add -Ledger (ToPosix $led) -Task split -Key 'b|sha' -Tokens 7200 2>&1 | Out-Null
    & $bashExe $shL add -Ledger (ToPosix $led) -Task verify -Key 'c|run' -Tokens 0 -Wall 1 2>&1 | Out-Null
    $u1 = @(& $bashExe $shL add -Ledger (ToPosix $led) -Task split -Key 'a|sha' -Tokens 99999 2>&1)
    $entries = @(([IO.File]::ReadAllText($led, $enc) | ConvertFrom-Json).entries)
    Assert-True ($entries.Count -eq 3 -and (@($u1) -join ' ') -match 'already recorded') 'U1 同 key 重放只留一条（并说明丢弃了这次的）' "entries=$($entries.Count)"

    $u2 = @(& $bashExe $shL report -Ledger (ToPosix $led) 2>&1)
    Assert-True ((@($u2) -join ' ') -match 'total tokens: 25600.*total wall:\s+13.6') 'U2 report 分列 token 与墙钟，不合并成一个成本' (@($u2) -join ' / ')

    # 旧实现按字典序排（"0" < "18400" < "7200"），中位数会取到 18400；数值中位数应是 7200
    Assert-True ((@($u2) -join ' ') -match 'median per entry: 7200') 'U3 中位数按数值序（不是字符串序）' (@($u2) -join ' / ')

    & $bashExe $shL add -Ledger (ToPosix $led) -Task t 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'U4 缺 -Key 拒绝（没有键就无法防重复计数）' "exit=$LASTEXITCODE"

    & $bashExe $shL add -Ledger (ToPosix $led) -Task t -Key k5 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'U5 什么都没记也拒绝（空条目会污染中位数）' "exit=$LASTEXITCODE"
}

""
"== V. refactor-guard preflight：没被 mod 声明的测试文件必须判红 =="
if (-not $bashExe) {
    "  SKIP  V0 没有 bash，跳过 preflight 检查"
    $skipped += 3
} else {
    $shG = Join-Path $tools 'refactor-guard.sh'
    $V = Join-Path $Work 'v-guard'
    New-Item -ItemType Directory "$V\crates\trit-orch\tests" -Force | Out-Null
    [IO.File]::WriteAllText("$V\crates\trit-orch\tests\main.rs", "mod suite_a;$nl", $enc)
    [IO.File]::WriteAllText("$V\crates\trit-orch\tests\suite_a.rs", "fn ok() {}$nl", $enc)
    & $bashExe $shG preflight -Repo (ToPosix $V) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'V1 声明齐全时 preflight 干净' "exit=$LASTEXITCODE"

    # 这条是整个 preflight 存在的理由：文件在盘上，但它从未被编译过，套件看起来还是绿的
    [IO.File]::WriteAllText("$V\crates\trit-orch\tests\suite_orphan.rs", "fn ghost() {}$nl", $enc)
    $v2 = @(& $bashExe $shG preflight -Repo (ToPosix $V) 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and (@($v2) -join ' ') -match 'unreachable test file') 'V2 没被 mod 声明的测试文件判红（exit 1）' (@($v2) -join ' / ')

    $V2 = Join-Path $Work 'v-notests'
    New-Item -ItemType Directory $V2 -Force | Out-Null
    & $bashExe $shG preflight -Repo (ToPosix $V2) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'V3 没有 tests 目录时放行（不是所有项目都有）' "exit=$LASTEXITCODE"
}

""
"== W. trash: 删除必须先进回收站，清单就是账，恢复逐字节一致 =="
if (-not $bashExe) {
    "  SKIP  W0 没有 bash，跳过 trash 入口检查"
    $skipped += 5
} else {
    $shT = Join-Path $tools 'trash.sh'
    $shP2 = Join-Path $tools 'policy.sh'
    $Wt = Join-Path $Work 'w-trash'
    New-Item -ItemType Directory "$Wt\src" -Force | Out-Null
    New-Item -ItemType Directory "$Wt\dir1" -Force | Out-Null
    [IO.File]::WriteAllText("$Wt\src\a.txt", "alpha bytes`n", $enc)
    [IO.File]::WriteAllText("$Wt\keep.txt", "keep`n", $enc)
    [IO.File]::WriteAllText("$Wt\dir1\d.txt", "in dir`n", $enc)
    $origA = [IO.File]::ReadAllBytes("$Wt\src\a.txt")
    $sha256sp = [System.Security.Cryptography.SHA256]::Create()
    $origSha = [BitConverter]::ToString($sha256sp.ComputeHash($origA)).Replace('-', '')

    # W1: 说不清为什么删，就不许删——--reason 是必填，不是礼貌
    & $bashExe $shT put (ToPosix "$Wt\src\a.txt") -Root (ToPosix $Wt) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'W1 put 缺 --Reason 拒绝（说不清为什么删就不许删）' "exit=$LASTEXITCODE"

    # W2: 不存在的路径明确报错（校验先于任何移动，一个都不动）
    $w2 = @(& $bashExe $shT put nope.txt -Reason x -Root (ToPosix $Wt) 2>&1)
    Assert-True ($LASTEXITCODE -ne 0 -and (@($w2) -join ' ') -match 'does not exist') 'W2 不存在的路径明确报错' (@($w2) -join ' / ')

    # W3: put 成功 = 原位清空 + 回收站里有 entry
    $w3 = @(& $bashExe $shT put (ToPosix "$Wt\src\a.txt") -Reason cleanup -Root (ToPosix $Wt) 2>&1)
    $w3id = ''
    foreach ($l in $w3) { if ($l -match 'put (t\d{8}-\d{6}-\d+) ') { $w3id = $Matches[1]; break } }
    Assert-True ($LASTEXITCODE -eq 0 -and $w3id -ne '' -and -not (Test-Path "$Wt\src\a.txt")) 'W3 put 成功且原位清空' "id=$w3id exit=$LASTEXITCODE"

    # W4: 清单记账：sha256/bytes 与被收走的原件一致（记账不是装饰）
    $w4raw = (@(& $bashExe $shT list --json -Root (ToPosix $Wt) 2>&1) -join "`n")
    $w4 = $w4raw | ConvertFrom-Json
    $w4e = @($w4.entries | Where-Object { $_.id -eq $w3id })[0]
    Assert-True ($null -ne $w4e -and $w4e.sha256 -eq $origSha -and $w4e.bytes -eq $origA.Length -and
                 $w4e.path -eq 'src/a.txt' -and $w4e.state -eq 'kept') 'W4 清单 sha/bytes/路径记账与原件一致' "sha=$($w4e.sha256) bytes=$($w4e.bytes)"

    # W5: restore 往返逐字节一致，且恢复时复核 sha
    $w5 = @(& $bashExe $shT restore $w3id -Root (ToPosix $Wt) 2>&1)
    $backA = [IO.File]::ReadAllBytes("$Wt\src\a.txt")
    $backSha = [BitConverter]::ToString($sha256sp.ComputeHash($backA)).Replace('-', '')
    Assert-True ($LASTEXITCODE -eq 0 -and (@($w5) -join ' ') -match 'sha256=\w+ bytes=\d+ ok') 'W5 restore 报告 sha 复核通过' (@($w5) -join ' / ')
    Assert-True ((Compare-Object $backA $origA).Count -eq 0 -and $backSha -eq $origSha) 'W6 往返逐字节一致且 sha 记账' "sha=$backSha want=$origSha"

    # W7: 占用冲突拒绝——还原不悄悄改名、更不覆盖
    $w7 = @(& $bashExe $shT put (ToPosix "$Wt\src\a.txt") -Reason again -Root (ToPosix $Wt) 2>&1)
    $w7id = ''
    foreach ($l in $w7) { if ($l -match 'put (t\d{8}-\d{6}-\d+) ') { $w7id = $Matches[1]; break } }
    [IO.File]::WriteAllText("$Wt\src\a.txt", "occupied`n", $enc)
    & $bashExe $shT restore $w7id -Root (ToPosix $Wt) 2>&1 | Out-Null
    $w7code = $LASTEXITCODE
    Assert-True ($w7code -ne 0 -and ([IO.File]::ReadAllText("$Wt\src\a.txt", $enc)) -eq "occupied`n") 'W7 目标被占用时拒绝且不改名覆盖' "exit=$w7code"

    # W8: -Into 指定目录还原
    $w8 = @(& $bashExe $shT put (ToPosix "$Wt\keep.txt") -Reason keep-moved -Root (ToPosix $Wt) 2>&1)
    $w8id = ''
    foreach ($l in $w8) { if ($l -match 'put (t\d{8}-\d{6}-\d+) ') { $w8id = $Matches[1]; break } }
    & $bashExe $shT restore $w8id -Into (ToPosix "$Wt\restored") -Root (ToPosix $Wt) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0 -and ([IO.File]::ReadAllText("$Wt\restored\keep.txt", $enc)) -eq "keep`n") 'W8 -Into 指定目录还原' "exit=$LASTEXITCODE"

    # W9/W10: purge 的显式双重确认，缺一拒绝
    [IO.File]::WriteAllText("$Wt\purge.txt", "gone soon`n", $enc)
    $w9 = @(& $bashExe $shT put (ToPosix "$Wt\purge.txt") -Reason purge-test -Root (ToPosix $Wt) 2>&1)
    $w9id = ''
    foreach ($l in $w9) { if ($l -match 'put (t\d{8}-\d{6}-\d+) ') { $w9id = $Matches[1]; break } }
    & $bashExe $shT purge $w9id -Root (ToPosix $Wt) 2>&1 | Out-Null
    $w9a = $LASTEXITCODE
    & $bashExe $shT purge $w9id -Confirm wrong-id -Root (ToPosix $Wt) 2>&1 | Out-Null
    $w9b = $LASTEXITCODE
    Assert-True ($w9a -eq 1 -and $w9b -eq 1) 'W9 purge 缺 --Confirm / 确认串不匹配都拒绝' "no=$w9a mismatch=$w9b"
    & $bashExe $shT purge $w9id -Confirm $w9id -Root (ToPosix $Wt) 2>&1 | Out-Null
    $w10raw = (@(& $bashExe $shT list --json -Root (ToPosix $Wt) 2>&1) -join "`n")
    $w10e = @(($w10raw | ConvertFrom-Json).entries | Where-Object { $_.id -eq $w9id })[0]
    Assert-True ($LASTEXITCODE -eq 0 -and $w10e.state -eq 'purged' -and -not (Test-Path "$Wt\purge.txt")) 'W10 双重确认后 purge 成功且记账为 purged' "state=$($w10e.state)"

    # W11/W12: policy 拦裸删、只放行经 trash.py 的调用——放行口只有这一条
    & $bashExe $shP2 -Profile workspace-write -Root (ToPosix $Wt) -Command 'rm src/keep.txt' 2>&1 | Out-Null
    $w11 = $LASTEXITCODE
    & $bashExe $shP2 -Profile workspace-write -Root (ToPosix $Wt) -Command 'trash put src/keep.txt -Reason r' 2>&1 | Out-Null
    $w12 = $LASTEXITCODE
    Assert-True ($w11 -eq 1 -and $w12 -eq 0) 'W11/W12 policy 拦 rm、放行 trash put（唯一放行口）' "deny=$w11 allow=$w12"

    # W13: journal restore 不再直接 unlink——快照期间新增的文件进回收站，回执尾部带 entry id
    $Wj = Join-Path $Work 'w-journal'
    New-Item -ItemType Directory $Wj -Force | Out-Null
    [IO.File]::WriteAllText("$Wj\keep.txt", "original`n", $enc)
    & $bashExe (Join-Path $tools 'journal.sh') begin -Root (ToPosix $Wj) 2>&1 | Out-Null
    [IO.File]::WriteAllText("$Wj\added.txt", "born after snapshot`n", $enc)
    $w13 = @(& $bashExe (Join-Path $tools 'journal.sh') restore -Root (ToPosix $Wj) 2>&1)
    $w13raw = (@($w13) -join "`n")
    $w13man = "$Wj\.journal\trash\manifest.json"
    $w13e = $null
    if (Test-Path $w13man) {
        $w13e = @(((Get-Content $w13man -Raw | ConvertFrom-Json).entries) |
            Where-Object { $_.path -eq 'added.txt' })[0]
    }
    Assert-True ($LASTEXITCODE -eq 0 -and -not (Test-Path "$Wj\added.txt") -and $w13raw -match 'journal: trash t\d{8}') 'W13 journal restore 把新增文件收进回收站（原位清空 + 回执带 entry id）' (@($w13) -join ' / ')
    Assert-True ($null -ne $w13e -and $w13e.reason -match '^journal-restore:' -and $w13e.state -eq 'kept') 'W14 回收站记账 reason=journal-restore、状态 kept' "reason=$($w13e.reason)"

    # W15: 目录整进整出逐字节一致（dir 是一个 entry，不是一次逐文件遍历）
    $w15 = @(& $bashExe $shT put (ToPosix "$Wt\dir1") -Reason whole-dir -Root (ToPosix $Wt) 2>&1)
    $w15id = ''
    foreach ($l in $w15) { if ($l -match 'put (t\d{8}-\d{6}-\d+) ') { $w15id = $Matches[1]; break } }
    & $bashExe $shT restore $w15id -Root (ToPosix $Wt) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0 -and ([IO.File]::ReadAllText("$Wt\dir1\d.txt", $enc)) -eq "in dir`n") 'W15 目录整进整出、内容逐字节一致' "exit=$LASTEXITCODE"

    # W16: 跨卷分支在单卷机器上也要被跑到——TRASH_FORCE_COPY 强制走 copy+verify
    [IO.File]::WriteAllText("$Wt\keep.txt", "keep again`n", $enc)
    $env:TRASH_FORCE_COPY = '1'
    $w16 = @(& $bashExe $shT put (ToPosix "$Wt\keep.txt") -Reason forcecopy -Root (ToPosix $Wt) 2>&1)
    Remove-Item Env:TRASH_FORCE_COPY -ErrorAction SilentlyContinue
    $w16id = ''
    foreach ($l in $w16) { if ($l -match 'put (t\d{8}-\d{6}-\d+) ') { $w16id = $Matches[1]; break } }
    & $bashExe $shT restore $w16id -Root (ToPosix $Wt) 2>&1 | Out-Null
    Assert-True ((@($w16) -join ' ') -match 'via=copy\+verify' -and $LASTEXITCODE -eq 0 -and
                 ([IO.File]::ReadAllText("$Wt\keep.txt", $enc)) -eq "keep again`n") 'W16 copy+verify 分支往返一致（跨卷路径的替身）' (@($w16) -join ' / ')

    # W17: 站点没被 gitignore 时 put 必须 fail-closed（不脏 git status 是硬约束）
    $Wg = Join-Path $Work 'w-git'
    New-Item -ItemType Directory $Wg -Force | Out-Null
    [IO.File]::WriteAllText("$Wg\g.txt", "g`n", $enc)
    & git -C $Wg init -q 2>&1 | Out-Null
    & git -C $Wg add -A 2>&1 | Out-Null
    & git -C $Wg -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    & $bashExe $shT put (ToPosix "$Wg\g.txt") -Reason x -Root (ToPosix $Wg) 2>&1 | Out-Null
    $w17a = $LASTEXITCODE
    [IO.File]::WriteAllText("$Wg\.gitignore", ".journal/`n", $enc)
    & $bashExe $shT put (ToPosix "$Wg\g.txt") -Reason x -Root (ToPosix $Wg) 2>&1 | Out-Null
    $w17b = $LASTEXITCODE
    Assert-True ($w17a -eq 1 -and $w17b -eq 0) 'W17 站点未被 gitignore 拒收；补上 ignore 后放行' "before=$w17a after=$w17b"

    # W18/W19: constraints 的 no-raw-delete 命令侧——拦 rm，放行 trash put
    # 夹具必须是 worktree（.git 文件形态）：主检出上的整删现在由 main-tree-raw-delete 管
    # （审批语义、回收站账不抵扣，见 AD 组）；no-raw-delete 的原语义只在 worktree/无仓库上
    # 适用——夹具形态是断言的一部分，断言说什么，夹具就得是什么（L108）。
    $Wcm = Join-Path $Work 'w-con-main'
    New-Item -ItemType Directory "$Wcm\src" -Force | Out-Null
    [IO.File]::WriteAllText("$Wcm\src\x.txt", "x content`n", $enc)
    [IO.File]::WriteAllText("$Wcm\src\y.txt", "y content`n", $enc)
    [IO.File]::WriteAllText("$Wcm\.gitignore", ".journal/`n.agent/`n", $enc)
    & git -C $Wcm init -q 2>&1 | Out-Null
    & git -C $Wcm add -A 2>&1 | Out-Null
    & git -C $Wcm -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    $Wc = Join-Path $Work 'w-con'
    & git -C $Wcm worktree add $Wc -b w-con-wt 2>&1 | Out-Null
    # 形态断言用 .NET 存在性检查，不用 Get-Item：git 给 worktree 的 .git 文件打了
    # Windows Hidden 属性，Get-Item 不带 -Force 看不见（Test-Path 却看得见）——
    # 无 EAP=Stop 时 $null.PSIsContainer 会让这条断言静默假通过（L107）。
    Assert-True (-not [IO.Directory]::Exists("$Wc\.git") -and [IO.File]::Exists("$Wc\.git")) `
        'W18f 夹具自证为 worktree（.git 文件形态，主库审批闸不在此点火）' ''
    & $bashExe (Join-Path $tools 'constraints.sh') init -Root (ToPosix $Wc) 2>&1 | Out-Null
    & $bashExe (Join-Path $tools 'constraints.sh') check -Root (ToPosix $Wc) -Commands 'rm src/x.txt' 2>&1 | Out-Null
    $w18 = $LASTEXITCODE
    & $bashExe (Join-Path $tools 'constraints.sh') check -Root (ToPosix $Wc) -Commands 'trash put src/x.txt -Reason r' 2>&1 | Out-Null
    Assert-True ($w18 -eq 1 -and $LASTEXITCODE -eq 0) 'W18/W19 constraints 命令侧：拦 rm、放行 trash put' "deny=$w18 allow=$LASTEXITCODE"

    # W20: 清单里有 entry 的删除放行（companion 不是注释，是回收站的账）
    & $bashExe $shT put (ToPosix "$Wc\src\y.txt") -Reason con-test -Root (ToPosix $Wc) 2>&1 | Out-Null
    & $bashExe (Join-Path $tools 'constraints.sh') check -Root (ToPosix $Wc) 2>&1 | Out-Null
    $w20 = $LASTEXITCODE
    # W21: 清单里没有 entry 的整文件删除判红——git 对整删打印 `+++ /dev/null`，
    # 旧解析器只认 `+++ b/`，整删过的文件从来进不了规则视野
    Remove-Item "$Wc\src\x.txt"
    $w21 = @(& $bashExe (Join-Path $tools 'constraints.sh') check -Root (ToPosix $Wc) 2>&1)
    Assert-True ($w20 -eq 0 -and $LASTEXITCODE -eq 1 -and (@($w21) -join ' ') -match 'BLOCK \[no-raw-delete\]') 'W20/W21 有 entry 放行、裸删判红（整文件删除也被看见）' "with-entry=$w20 raw=$LASTEXITCODE"
}

""
"== X. git_safe: checkpoint 不动 HEAD/index/工作区，rescue 给出逐字可复制的恢复命令 =="
if (-not $bashExe) {
    "  SKIP  X0 没有 bash，跳过 git_safe 入口检查"
    $skipped += 4
} else {
    $shG = Join-Path $tools 'git-safe.sh'
    $Xg = Join-Path $Work 'x-git'
    New-Item -ItemType Directory "$Xg\src" -Force | Out-Null
    [IO.File]::WriteAllText("$Xg\src\a.rs", "fn a() {}`n", $enc)
    & git -C $Xg init -q 2>&1 | Out-Null
    & git -C $Xg add -A 2>&1 | Out-Null
    & git -C $Xg -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
    [IO.File]::WriteAllText("$Xg\src\a.rs", "fn a() {} // touched`n", $enc)
    [IO.File]::WriteAllText("$Xg\new.txt", "untracked`n", $enc)
    $headBefore = (& git -C $Xg rev-parse HEAD)
    $stBefore = (@(& git -C $Xg status --porcelain)) -join "`n"

    # X1/X2: 没有仓库、没有任何提交，都要 fail-closed 并说清
    $Xn = Join-Path $Work 'x-nogit'
    New-Item -ItemType Directory $Xn -Force | Out-Null
    & $bashExe $shG checkpoint -Root (ToPosix $Xn) 2>&1 | Out-Null
    $x1 = $LASTEXITCODE
    $Xe = Join-Path $Work 'x-nocommit'
    & git -C $Xe init -q 2>&1 | Out-Null
    & $bashExe $shG checkpoint -Root (ToPosix $Xe) 2>&1 | Out-Null
    $x2 = $LASTEXITCODE
    Assert-True ($x1 -ne 0 -and $x2 -ne 0) 'X1/X2 无仓库 / 无提交时 fail-closed' "nogit=$x1 nocommit=$x2"

    # X3: checkpoint 成功，落到 refs/recycle/checkpoint/<ts>-<label>
    $x3 = @(& $bashExe $shG checkpoint -Label wip -Root (ToPosix $Xg) 2>&1)
    $cid = ''
    foreach ($l in $x3) { if ($l -match 'checkpoint ([0-9a-f]{40})') { $cid = $Matches[1]; break } }
    Assert-True ($LASTEXITCODE -eq 0 -and $cid -ne '' -and (@($x3) -join ' ') -match 'refs/recycle/checkpoint/') 'X3 checkpoint 落到 refs/recycle/checkpoint 并输出 id' "cid=$cid"

    # X4: HEAD 一步没动
    $headAfter = (& git -C $Xg rev-parse HEAD)
    Assert-True ($headAfter -eq $headBefore) 'X4 HEAD 未被 checkpoint 移动' "$headBefore -> $headAfter"

    # X5: index 与工作区一步没动（临时索引只写自己的文件，未跟踪的还是未跟踪）
    $stAfter = (@(& git -C $Xg status --porcelain)) -join "`n"
    $staged = @(& git -C $Xg diff --cached --name-only).Count
    Assert-True ($stAfter -eq $stBefore -and $staged -eq 0) 'X5 index/工作区未被触碰（porcelain 前后一致、staged 为空）' "staged=$staged"

    # X6: checkpoint 真的装下了工作区：未跟踪文件与已改内容都在 ref 的树里
    $tree = (@(& git -C $Xg ls-tree -r --name-only $cid)) -join ' '
    $captured = (& git -C $Xg show "${cid}:src/a.rs")
    Assert-True ($tree -match 'new\.txt' -and $captured -match 'touched') 'X6 ref 树里含未跟踪文件与已改内容' "$tree / $captured"

    # X7: list 列出 checkpoint
    $x7 = @(& $bashExe $shG list -Root (ToPosix $Xg) 2>&1)
    Assert-True ((@($x7) -join ' ') -match 'refs/recycle/checkpoint/.*wip') 'X7 list 列出 checkpoint ref' (@($x7) -join ' / ')

    # X8: verify 对可解析的 ref 放行，对不存在的拒绝（fail-closed）
    & $bashExe $shG verify $cid -Root (ToPosix $Xg) 2>&1 | Out-Null
    $x8a = $LASTEXITCODE
    & $bashExe $shG verify ghost -Root (ToPosix $Xg) 2>&1 | Out-Null
    Assert-True ($x8a -eq 0 -and $LASTEXITCODE -eq 1) 'X8 verify 可解析放行、不存在拒绝' "ok=$x8a ghost=$LASTEXITCODE"

    # X9: rescue 打印 reflog 尾部与逐字可复制的恢复命令
    $x9 = @(& $bashExe $shG rescue -Root (ToPosix $Xg) 2>&1)
    $x9raw = (@($x9) -join "`n")
    Assert-True ($x9raw -match 'restore --source=' -and $x9raw -match [regex]::Escape($cid) -and $x9raw -match '\[1\] reflog') 'X9 rescue 含 reflog 与恢复命令块' ($x9raw.Substring(0, [math]::Min(120, $x9raw.Length)))

    # X10: 第二个 checkpoint 带不同 label，list 里两条都在
    & $bashExe $shG checkpoint -Label again -Root (ToPosix $Xg) 2>&1 | Out-Null
    $x10 = @(& $bashExe $shG list -Root (ToPosix $Xg) 2>&1)
    $refs = @($x10 | Where-Object { $_ -match 'refs/recycle/checkpoint/' })
    Assert-True ($LASTEXITCODE -eq 0 -and $refs.Count -ge 2 -and ((@($x10) -join ' ') -match 'again')) 'X10 第二个 checkpoint 带 label，list 可见两条' "refs=$($refs.Count)"
}

""
"== Y. resume: 断粮挂起（censored 不是失败）与换会话续跑 =="
if (-not $bashExe) {
    "  SKIP  Y0 没有 bash，跳过 resume 检查"
    $skipped += 21
} else {
    $shRes = Join-Path $tools 'resume.sh'
    $Yr = Join-Path $Work 'y-resume'
    New-Item -ItemType Directory $Yr -Force | Out-Null
    $yroot = ToPosix $Yr

    & $bashExe $shRes begin t1 --budget-token 12000 -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Y1 begin exit=0' "exit=$LASTEXITCODE"
    $ys = Get-Content (Join-Path $Yr '.agent\resume\t1.json') -Raw | ConvertFrom-Json
    Assert-True ($ys.task -eq 't1' -and $ys.status -eq 'open' -and $ys.budget -eq 12000 `
        -and $ys.created -and $ys.journal_id -eq $null) 'Y2 会话文件字段完整（task/created/status/budget/steps）' ''
    Assert-True (@($ys.steps).Count -eq 0) 'Y2b steps 从空开始' ''

    & $bashExe $shRes begin t1 -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'Y3 已存在的会话再 begin 被拒（fail-closed，不许覆盖）' "exit=$LASTEXITCODE"

    & $bashExe $shRes progress t1 s1 --proven --note 'first step' -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Y4 progress exit=0' "exit=$LASTEXITCODE"
    $ys = Get-Content (Join-Path $Yr '.agent\resume\t1.json') -Raw | ConvertFrom-Json
    Assert-True ($ys.steps[0].step -eq 's1' -and $ys.steps[0].proven -eq $true `
        -and $ys.steps[0].note -eq 'first step') 'Y4b 步骤记录完整（step/proven/note）' ''

    # journal 联动：只记快照 id（manifest 内容哈希），不复制内容
    New-Item -ItemType Directory -Force (Join-Path $Yr '.journal\latest') | Out-Null
    [IO.File]::WriteAllText((Join-Path $Yr '.journal\latest\manifest.json'), '{"count": 3}', $enc)
    $wantId = (Get-FileHash (Join-Path $Yr '.journal\latest\manifest.json') -Algorithm SHA256).Hash.ToLower().Substring(0, 12)
    & $bashExe $shRes suspend t1 --reason budget -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Y5 suspend exit=0' "exit=$LASTEXITCODE"
    $ys = Get-Content (Join-Path $Yr '.agent\resume\t1.json') -Raw | ConvertFrom-Json
    Assert-True ($ys.status -eq 'suspended' -and $ys.censor.reason -eq 'budget' -and $ys.censor.at) `
        'Y5b suspend 记录挂起状态与删失原因' ''
    Assert-True ($ys.journal_id -eq $wantId) 'Y6 suspend 时探测到 journal 快照 id（只记 id）' "want=$wantId got=$($ys.journal_id)"

    $y7 = @(& $bashExe $shRes status t1 -Root $yroot 2>&1)
    $y7txt = (@($y7) -join ' ')
    Assert-True ($y7txt -match 'censored' -and $y7txt -match 'not a failure') `
        'Y7 挂起态的措辞是 censored（不是 failed）' $y7txt

    $y8 = @(& $bashExe $shRes resume t1 -Root $yroot 2>&1)
    $y8txt = (@($y8) -join "`n")
    Assert-True ($y8txt -match 'copy verbatim' -and $y8txt -match 'resume\.py progress t1 ' `
        -and $y8txt -match 'resume\.py finish t1') 'Y8 resume 输出逐字可复制的续跑命令块' $y8txt
    Assert-True (@($y8 | Where-Object { $_ -match '[^\x00-\x7F]' }).Count -eq 0) `
        'Y8b 续跑块与状态输出纯 ASCII（任何宿主都不读坏）' ''
    $ys = Get-Content (Join-Path $Yr '.agent\resume\t1.json') -Raw | ConvertFrom-Json
    Assert-True ($ys.status -eq 'suspended') 'Y9 resume 是只读视图（看一眼不改变挂起状态）' ''

    & $bashExe $shRes progress t1 s2 --proven -Root $yroot 2>&1 | Out-Null
    $ys = Get-Content (Join-Path $Yr '.agent\resume\t1.json') -Raw | ConvertFrom-Json
    Assert-True ($ys.status -eq 'open' -and ($ys.history | Where-Object { $_.event -eq 'resume' }).Count -ge 1) `
        'Y10 挂起的会话被 progress 接回 open（历史里记了 resume 事件）' ''

    & $bashExe $shRes finish t1 -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'Y11 finish exit=0' "exit=$LASTEXITCODE"
    $ys = Get-Content (Join-Path $Yr '.agent\resume\t1.json') -Raw | ConvertFrom-Json
    Assert-True ($ys.status -eq 'finished') 'Y11b 状态 finished' ''
    & $bashExe $shRes finish t1 -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'Y12 已完结的会话再 finish 被拒' "exit=$LASTEXITCODE"

    # censored 的完整闭环：挂起后直接收尾 = 删失结案，不是失败
    & $bashExe $shRes begin t2 -Root $yroot 2>&1 | Out-Null
    & $bashExe $shRes suspend t2 --reason deadline -Root $yroot 2>&1 | Out-Null
    $y13 = @(& $bashExe $shRes finish t2 -Root $yroot 2>&1)
    $ys2 = Get-Content (Join-Path $Yr '.agent\resume\t2.json') -Raw | ConvertFrom-Json
    Assert-True ($ys2.status -eq 'censored') 'Y13 挂起后 finish 判 censored（不是 finished）' ''
    Assert-True ((@($y13) -join ' ') -match 'censored' -and (@($y13) -join ' ') -match 'not a failure') `
        'Y13b censored 的措辞明说不是失败' (@($y13) -join ' ')

    $y14 = @(& $bashExe $shRes list -Root $yroot 2>&1)
    Assert-True ((@($y14 | Where-Object { $_ -match '\bt1\b' }).Count -ge 1 `
        -and @($y14 | Where-Object { $_ -match '\bt2\b' }).Count -ge 1) `
        -and (@($y14 | Where-Object { $_ -match 'censored' }).Count -ge 1)) `
        'Y14 list 列出会话与状态（censored 也在列）' (@($y14) -join ' / ')

    & $bashExe $shRes suspend ghost-task --reason budget -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'Y15 不存在的会话 suspend 被拒（fail-closed）' "exit=$LASTEXITCODE"
    & $bashExe $shRes begin '../evil' -Root $yroot 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 2) 'Y16 非法 task-id（路径形态）被拒' "exit=$LASTEXITCODE"

    # 编排层集成：声明额度 0 时 run 之前整体拒绝，verdict 是 suspended 不是 failed
    $shAVy = Join-Path $tools 'agent-verify.sh'
    $Yav = Join-Path $Work 'y-av'
    New-File (Join-Path $Yav 'conftest.py') ''
    New-File (Join-Path $Yav 'pkg\core.py') "def f(): return 1`n"
    New-File (Join-Path $Yav 'pkg\__init__.py') "from .core import f`n"
    New-File (Join-Path $Yav 'tests\test_core.py') "from pkg.core import f`ndef test_f(): assert f() == 1`n"
    $yrc = Join-Path $Work 'y-gate-rc.json'
    & $bashExe $shAVy -Root (ToPosix $Yav) -Changed 'pkg/core.py' -Lang python `
        --budget-token 0 --task-id t-budget -Receipt (ToPosix $yrc) 2>&1 | Out-Null
    $y17 = $LASTEXITCODE
    $yDoc = Get-Content $yrc -Raw | ConvertFrom-Json
    $yNames = @($yDoc.steps | ForEach-Object { $_.step })
    Assert-True ($y17 -eq 1 -and $yDoc.verdict -eq 'suspended (budget) before run') `
        'Y17 --budget-token 0 在 run 前整体拒绝，verdict 正确' "exit=$y17 verdict=$($yDoc.verdict)"
    Assert-True ($yNames -notcontains 'run' -and $yNames -notcontains 'affected') `
        'Y17b 拒绝发生在 run 之前（连受影响分析都没跑）' ($yNames -join ',')
    # L123 换段：budget 属易变段，回执形态重排后读 volatile.budget（语义不变）
    Assert-True ($yDoc.volatile.budget.declared -eq 0 -and $yDoc.volatile.budget.gate -match 'cannot measure model-side token usage') `
        'Y18 回执带着声明制闸门的诚实边界说明（budget 在 volatile 段，L123 换段）' ''
    $yRaw = [IO.File]::ReadAllText($yrc, (New-Object System.Text.UTF8Encoding($false)))
    Assert-True ((($yRaw -replace '[^\x00-\x7F]', '').Length) -eq $yRaw.Length) 'Y18b 回执纯 ASCII' ''
    $ySession = Get-Content (Join-Path $Yav '.agent\resume\t-budget.json') -Raw | ConvertFrom-Json
    Assert-True ($ySession.status -eq 'suspended' -and $ySession.censor.reason -eq 'budget' `
        -and $ySession.budget -eq 0) 'Y19 闸门自动挂起会话（reason=budget，budget=0）' ''

    # 失败自动挂起：verdict 保持 command failed，只允许追加字段
    $Yf = Join-Path $Work 'y-avfail'
    New-File (Join-Path $Yf 'conftest.py') ''
    New-File (Join-Path $Yf 'pkg\core.py') "def f(): return 1`n"
    New-File (Join-Path $Yf 'tests\test_core.py') "from pkg.core import f`ndef test_fail(): assert f() == 2`n"
    $yrc2 = Join-Path $Work 'y-fail-rc.json'
    & $bashExe $shAVy -Root (ToPosix $Yf) -Changed 'pkg/core.py' -Lang python `
        --task-id t-fail -Receipt (ToPosix $yrc2) 2>&1 | Out-Null
    $y20 = $LASTEXITCODE
    $yDoc2 = Get-Content $yrc2 -Raw | ConvertFrom-Json
    Assert-True ($y20 -eq 1 -and $yDoc2.verdict -eq 'command failed') `
        'Y20 失败自动挂起但 verdict 仍是 command failed' "exit=$y20 verdict=$($yDoc2.verdict)"
    Assert-True ($yDoc2.volatile.resume_checkpoint -match 't-fail suspended \(manual\)' `
        -and $yDoc2.volatile.resume.suspend -eq 0 `
        -and @($yDoc2.steps | ForEach-Object { $_.step }) -contains 'resume-suspend') `
        'Y20b 回执尾部追加了 resume checkpoint（旧字段一个没动，L123 归入 volatile 段）' ''
    Assert-True ($yDoc2.run[0].exit -ne 0 `
        -and (@($yDoc2.steps | ForEach-Object { $_.step }) -contains 'journal-end') `
        -and $yDoc2.plan.proven -ne $null) 'Y20c run/plan/链路原有字段语义不变' ''
    $yFailSession = Get-Content (Join-Path $Yf '.agent\resume\t-fail.json') -Raw | ConvertFrom-Json
    Assert-True ($yFailSession.status -eq 'suspended' -and $yFailSession.censor.reason -eq 'manual' `
        -and $yFailSession.steps[0].proven -eq $false -and $yFailSession.steps[0].step -eq 'run:1') `
        'Y20d 失败步骤记为 unproven 并挂起（reason=manual）' ''

    # 声明额度为正时闸门不拦（声明制：>0 就放行去跑）
    $yrc3 = Join-Path $Work 'y-ok-rc.json'
    & $bashExe $shAVy -Root (ToPosix $Yav) -Changed 'pkg/core.py' -Lang python `
        --budget-token 5 -Receipt (ToPosix $yrc3) 2>&1 | Out-Null
    $yDoc3 = Get-Content $yrc3 -Raw | ConvertFrom-Json
    Assert-True ($LASTEXITCODE -eq 0 -and $yDoc3.verdict -match '^passed') `
        'Y21 声明额度为正时正常跑完（闸门只拦 <= 0）' "exit=$LASTEXITCODE verdict=$($yDoc3.verdict)"
}

""
"== Z. run-caps: 进程资源硬帽（内核帽，不是安全边界）=="
if (-not $bashExe) {
    "  SKIP  Z0 没有 bash，跳过 run-caps 检查"
    $skipped += 12
} else {
    $zPy = $null
    foreach ($c in @($env:PYTHON, 'python', 'python3', 'py')) {
        if (-not $c) { continue }
        $src = Resolve-Python $c
        if (-not $src) { continue }
        if ((& $src -c 'print(1)' 2>$null) -eq '1') { $zPy = $src; break }
    }
    if (-not $zPy) {
        "  SKIP  Z0b 找不到可用的 Python，跳过 run-caps 检查"
        $skipped += 12
    } else {
        $shCaps = Join-Path $tools 'run-caps.sh'
        $Zd = Join-Path $Work 'z-caps'
        New-Item -ItemType Directory $Zd -Force | Out-Null
        $znl = [char]10
        [IO.File]::WriteAllText("$Zd\ok.py", "print('caps-ok')$znl", $enc)
        [IO.File]::WriteAllText("$Zd\exit3.py", "import sys; sys.exit(3)$znl", $enc)
        [IO.File]::WriteAllText("$Zd\sleep10.py", "import time; time.sleep(10)$znl", $enc)
        [IO.File]::WriteAllText("$Zd\bigalloc.py", "x = [0] * (1 << 28)$znlprint(len(x))$znl", $enc)
        [IO.File]::WriteAllText("$Zd\spawn3.py", (@(
                'import subprocess, sys',
                'procs = []',
                'try:',
                '    for _ in range(3):',
                '        procs.append(subprocess.Popen([sys.executable, "-c", "import time; time.sleep(2)"]))',
                'except OSError as e:',
                '    print("spawn denied")',
                '    sys.exit(9)',
                'for p in procs:',
                '    p.wait()',
                'print("spawned", len(procs))'
            ) -join $znl) + $znl, $enc)

        $z1 = @(& $bashExe $shCaps --mem-mb 256 --procs 8 --seconds 30 -- $zPy "$Zd\ok.py" 2>&1)
        Assert-True ($LASTEXITCODE -eq 0 -and (@($z1) -join ' ') -match 'caps-ok') `
            'Z1 正常命令透传退出码 0 且输出可见' "exit=$LASTEXITCODE out=(@($z1) -join ' ')"

        & $bashExe $shCaps --mem-mb 256 --procs 8 --seconds 30 -- $zPy "$Zd\exit3.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 3) 'Z2 子进程退出码原样透传（3）' "exit=$LASTEXITCODE"

        & $bashExe $shCaps --seconds 2 -- $zPy "$Zd\sleep10.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 124) 'Z3 超时映射为 124（watchdog 杀掉整个 job）' "exit=$LASTEXITCODE"

        & $bashExe $shCaps --mem-mb 256 --seconds 30 -- $zPy "$Zd\bigalloc.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 124) `
            'Z4 内存帽：超大分配在帽下失败（非 0 退出，不是超时）' "exit=$LASTEXITCODE"

        & $bashExe $shCaps --procs 2 --seconds 60 -- $zPy "$Zd\spawn3.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 9) 'Z5 进程数帽：第 3 个进程创建被内核拒绝（exit 9）' "exit=$LASTEXITCODE"

        $z6 = @(& $bashExe $shCaps --procs 8 --seconds 60 -- $zPy "$Zd\spawn3.py" 2>&1)
        Assert-True ($LASTEXITCODE -eq 0 -and (@($z6) -join ' ') -match 'spawned 3') `
            'Z6 帽内进程数正常跑完' "exit=$LASTEXITCODE"

        & $bashExe $shCaps -- $zPy "$Zd\ok.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 2) 'Z7 一个帽都不给就拒绝（不加帽静默跑完等于说谎）' "exit=$LASTEXITCODE"
        & $bashExe $shCaps --mem-mb 256 "$Zd\ok.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 2) 'Z7b 缺 -- 分隔符拒绝（帽与命令不许含糊）' "exit=$LASTEXITCODE"
        & $bashExe $shCaps --mem-mb 0 -- $zPy "$Zd\ok.py" 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 2) 'Z7c 非法帽值（0）拒绝' "exit=$LASTEXITCODE"

        & $bashExe $shCaps --mem-mb 256 -- no-such-exe-xyz-probe 2>&1 | Out-Null
        Assert-True ($LASTEXITCODE -eq 127) 'Z8 起不来的命令报 127（不是吞掉）' "exit=$LASTEXITCODE"

        # 编排层集成：--caps 时回执 run[] 追加 caps 参数，verdict 与退出码照旧
        $shAVz = Join-Path $tools 'agent-verify.sh'
        $Zav = Join-Path $Work 'z-av'
        New-File (Join-Path $Zav '.git\HEAD') "ref: refs/heads/main`n"
        New-File (Join-Path $Zav 'conftest.py') ''
        New-File (Join-Path $Zav 'pkg\core.py') "def f(): return 1`n"
        New-File (Join-Path $Zav 'pkg\__init__.py') "from .core import f`n"
        New-File (Join-Path $Zav 'tests\test_core.py') "from pkg.core import f`ndef test_f(): assert f() == 1`n"
        $zrc = Join-Path $Work 'z-caps-rc.json'
        & $bashExe $shAVz -Root (ToPosix $Zav) -Changed 'pkg/core.py' -Lang python `
            --caps --caps-seconds 120 -Receipt (ToPosix $zrc) 2>&1 | Out-Null
        $z9 = $LASTEXITCODE
        $zDoc = Get-Content $zrc -Raw | ConvertFrom-Json
        Assert-True ($z9 -eq 0 -and $zDoc.verdict -match '^passed' `
            -and $zDoc.run[0].caps.seconds -eq 120 -and $zDoc.run[0].caps.mem_mb -gt 0) `
            'Z9 --caps 时 run[] 追加 caps 参数且回执 verdict 照旧' "exit=$z9 verdict=$($zDoc.verdict)"
        Assert-True ($zDoc.caps.note -match 'NOT a security boundary') `
            'Z9b 回执带着"内核帽不是安全边界"的诚实强度声明' ''

        $zrc2 = Join-Path $Work 'z-plain-rc.json'
        & $bashExe $shAVz -Root (ToPosix $Zav) -Changed 'pkg/core.py' -Lang python `
            -Receipt (ToPosix $zrc2) 2>&1 | Out-Null
        $zDoc2 = Get-Content $zrc2 -Raw | ConvertFrom-Json
        Assert-True ($LASTEXITCODE -eq 0 `
            -and ($zDoc2.run[0].PSObject.Properties.Name -notcontains 'caps') `
            -and $zDoc2.PSObject.Properties.Name -notcontains 'caps') `
            'Z10 不开 --caps 时回执与现状完全一致（回归保护）' ''
    }
}

""
