# =============================================================================="== A. affected: 没有 git 历史时必须回退全量 =="
$A = Join-Path $Work 'no-git'
New-File (Join-Path $A 'Cargo.toml') "`n[package]`nname = 'x'`n"
New-File (Join-Path $A 'src\lib.rs') "pub fn a() {}`n"
$outA = Join-Path $Work 'plan-a.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $A -Changed (Join-Path $A 'src\lib.rs') -Lang rust -Out $outA | Out-Null
$planA = Get-Content $outA -Raw | ConvertFrom-Json
Assert-True ($planA.proven -eq $false) 'A1 无 git 时 proven=false' "proven=$($planA.proven)"
Assert-True (@($planA.unproven) -match 'no git history').Count -gt 0 'A2 理由点名 git' ($planA.unproven -join ';')
Assert-True ($planA.commands[0] -match '--workspace') 'A3 回退到全量命令' $planA.commands[0]

# =====================================================================================
"== B. affected(python): 受影响测试被选中，动态导入测试强制纳入 =="
$B = Join-Path $Work 'py-basic'
New-File (Join-Path $B '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $B 'pkg\core.py') "def f(): return 1`n"
New-File (Join-Path $B 'pkg\__init__.py') "from .core import f`n"
New-File (Join-Path $B 'tests\test_core.py') "from pkg.core import f`ndef test_f(): assert f() == 1`n"
New-File (Join-Path $B 'tests\test_other.py') "def test_other(): assert True`n"
New-File (Join-Path $B 'tests\test_dynamic.py') "import importlib`ndef test_d(): assert importlib`n"
$outB = Join-Path $Work 'plan-b.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $B -Changed (Join-Path $B 'pkg\core.py') -Lang python -Out $outB | Out-Null
$planB = Get-Content $outB -Raw | ConvertFrom-Json
Assert-True ($planB.proven -eq $true) 'B1 有图且可达时 proven=true' ($planB.unproven -join ';')
$cmdB = $planB.commands[0]
Assert-True ($cmdB -match 'test_core\.py') 'B2 选中直接导入它的测试' $cmdB
Assert-True ($cmdB -match 'test_dynamic\.py') 'B3 动态导入测试被强制纳入（用纳入消除未知）' $cmdB
Assert-True ($cmdB -notmatch 'test_other\.py') 'B4 无关测试未被选中' $cmdB
Assert-True ($planB.PSObject.Properties.Name -notcontains 'targets') 'B5 python 计划不新增 targets 字段（字段只追加，不改旧形态）' (($planB.PSObject.Properties.Name) -join ',')

# =====================================================================================
"== B(续). affected(rust): 减集下沉到 cargo target 级（ERRORS L37 的欠账） =="
# 每个夹具是独立 cargo 工程（[workspace] 兜底）；cargo metadata 只解析清单，不编译源码，
# 所以夹具的 .rs 只需要真实到"能表达 mod 结构"。断言钉死 soundness 行为本身：
# 可达才选 target；cfg/path/macro/include/文件数上限 不可证就回退包级并留下 unproven 理由。
$nl = [char]10
$R1 = Join-Path $Work 'rs-targets'
New-File (Join-Path $R1 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $R1 'Cargo.toml') "[package]`nname = 'bx'`nversion = '0.1.0'`nedition = '2021'`n`n[workspace]`n"
New-File (Join-Path $R1 'src\lib.rs') ((@(
    'pub fn f() -> i32 { 1 }', '',
    '#[cfg(feature = "gpu")]',
    'mod gpu;', '',
    '#[cfg(test)]',
    'mod tests;') -join $nl) + $nl)
New-File (Join-Path $R1 'src\gpu.rs') "pub fn g() {}`n"
New-File (Join-Path $R1 'src\tests.rs') "#[test] fn t_lib() { assert_eq!(super::f(), 1); }`n"
New-File (Join-Path $R1 'src\bin\only.rs') "fn main() {}`n"
New-File (Join-Path $R1 'src\bin\other.rs') "fn main() {}`n"
New-File (Join-Path $R1 'tests\t.rs') "#[test] fn t_int() { assert_eq!(bx::f(), 1); }`n"

$outR1 = Join-Path $Work 'plan-r1.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R1 -Changed (Join-Path $R1 'src\bin\only.rs') -Lang rust -Out $outR1 | Out-Null
$planR1 = Get-Content $outR1 -Raw | ConvertFrom-Json
Assert-True ($planR1.proven -eq $true) 'B6 rust 单 bin 可达→proven 且只跑该 bin' ($planR1.unproven -join ';')
Assert-True ($planR1.commands[0] -match '--bin only' -and $planR1.commands[0] -notmatch '--lib|--bin other|--test') 'B7 单 bin 命令不含 lib/其他 bin/test 选择器' $planR1.commands[0]
Assert-True ($planR1.targets[0].mode -eq 'target-level' -and $planR1.targets[0].selected[0].kind -eq 'bin' -and $planR1.targets[0].selected[0].name -eq 'only' -and $planR1.targets[0].total -eq 4) 'B8 targets 数组形状：mode/selected/total' (($planR1.targets | ConvertTo-Json -Compress))

$outR2 = Join-Path $Work 'plan-r2.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R1 -Changed (Join-Path $R1 'src\lib.rs') -Lang rust -Out $outR2 | Out-Null
$planR2 = Get-Content $outR2 -Raw | ConvertFrom-Json
Assert-True ($planR2.proven -eq $true -and $planR2.commands[0] -eq 'cargo test -p bx --no-fail-fast') 'B9 lib 变更→包级写法不退化（tests 对 lib 是 extern，全包受影响）' "$($planR2.commands[0]) / $($planR2.unproven -join ';')"
Assert-True ($planR2.targets[0].mode -eq 'package-level' -and $planR2.targets[0].reason -match 'lib') 'B9b targets 数组写明包级原因' (($planR2.targets | ConvertTo-Json -Compress))

$outR3 = Join-Path $Work 'plan-r3.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R1 -Changed (Join-Path $R1 'src\tests.rs') -Lang rust -Out $outR3 | Out-Null
$planR3 = Get-Content $outR3 -Raw | ConvertFrom-Json
Assert-True ($planR3.proven -eq $true -and $planR3.commands[0] -match '--lib' -and $planR3.commands[0] -notmatch '--bin|--test') 'B10 cfg(test) 单测文件变更→只选 --lib（不进 rlib，集成测试不受影响）' "$($planR3.commands[0]) / $($planR3.unproven -join ';')"

$outR4 = Join-Path $Work 'plan-r4.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R1 -Changed (Join-Path $R1 'src\gpu.rs') -Lang rust -Out $outR4 | Out-Null
$planR4 = Get-Content $outR4 -Raw | ConvertFrom-Json
Assert-True ($planR4.proven -eq $true -and $planR4.commands[0] -eq 'cargo test -p bx --no-fail-fast') 'B11 cfg(feature) mod 文件按可达计（不冒进剔除，任何 feature 组合下都健全）' "$($planR4.commands[0]) / $($planR4.unproven -join ';')"

$R2 = Join-Path $Work 'rs-cfgmiss'
New-File (Join-Path $R2 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $R2 'Cargo.toml') "[package]`nname = 'cx'`nversion = '0.1.0'`nedition = '2021'`n`n[workspace]`n"
New-File (Join-Path $R2 'src\lib.rs') ((@('#[cfg(feature = "nope")]', 'mod ghost;', 'pub fn f() -> i32 { 1 }') -join $nl) + $nl)
New-File (Join-Path $R2 'src\bin\only.rs') "fn main() {}`n"
New-File (Join-Path $R2 'src\bin\other.rs') "fn main() {}`n"
$outR5 = Join-Path $Work 'plan-r5.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R2 -Changed (Join-Path $R2 'src\bin\only.rs') -Lang rust -Out $outR5 | Out-Null
$planR5 = Get-Content $outR5 -Raw | ConvertFrom-Json
Assert-True ($planR5.proven -eq $true -and $planR5.commands[0] -match '--bin only') 'B12 cfg 关闭时 mod 文件可不存在：不算走查失败' ($planR5.unproven -join ';')

$R3 = Join-Path $Work 'rs-pathmod'
New-File (Join-Path $R3 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $R3 'Cargo.toml') "[package]`nname = 'dx'`nversion = '0.1.0'`nedition = '2021'`n`n[workspace]`n"
New-File (Join-Path $R3 'src\lib.rs') "pub fn f() -> i32 { 1 }`n"
New-File (Join-Path $R3 'src\bin\big.rs') ((@('#[path = "big/asset.rs"]', 'mod asset;', 'fn main() { asset::run(); }') -join $nl) + $nl)
New-File (Join-Path $R3 'src\bin\big\asset.rs') "pub fn run() {}`n"
New-File (Join-Path $R3 'src\bin\other.rs') "fn main() {}`n"
New-File (Join-Path $R3 'tests\t.rs') "#[test] fn t_int() { assert_eq!(dx::f(), 1); }`n"
$outR6 = Join-Path $Work 'plan-r6.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R3 -Changed (Join-Path $R3 'src\bin\big\asset.rs') -Lang rust -Out $outR6 | Out-Null
$planR6 = Get-Content $outR6 -Raw | ConvertFrom-Json
Assert-True ($planR6.proven -eq $true -and $planR6.commands[0] -match '--bin big' -and $planR6.commands[0] -notmatch '--lib|--bin other|--test') 'B13 #[path] 字面量按静态路径解析→只选该 bin' "$($planR6.commands[0]) / $($planR6.unproven -join ';')"
$outR7 = Join-Path $Work 'plan-r7.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R3 -Changed (Join-Path $R3 'src\bin\big.rs') -Lang rust -Out $outR7 | Out-Null
$planR7 = Get-Content $outR7 -Raw | ConvertFrom-Json
Assert-True ($planR7.proven -eq $true -and $planR7.commands[0] -match '--bin big' -and $planR7.commands[0] -notmatch '--lib') 'B14 target root 自身变更直接判可达（无需走查）' ($planR7.unproven -join ';')

$R4 = Join-Path $Work 'rs-macro'
New-File (Join-Path $R4 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $R4 'Cargo.toml') "[package]`nname = 'mx'`nversion = '0.1.0'`nedition = '2021'`n`n[workspace]`n"
New-File (Join-Path $R4 'src\lib.rs') "macro_rules! m { () => { mod gen; } }`n"
New-File (Join-Path $R4 'src\bin\only.rs') "fn main() {}`n"
New-File (Join-Path $R4 'src\bin\other.rs') "fn main() {}`n"
$outR8 = Join-Path $Work 'plan-r8.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R4 -Changed (Join-Path $R4 'src\bin\only.rs') -Lang rust -Out $outR8 | Out-Null
$planR8 = Get-Content $outR8 -Raw | ConvertFrom-Json
Assert-True ($planR8.proven -eq $false -and $planR8.commands[0] -eq 'cargo test -p mx --no-fail-fast' -and (@($planR8.unproven) -match 'macro').Count -gt 0) 'B15 宏体声明 mod→回退包级 unproven（宏生成面不可证）' "$($planR8.commands[0]) / $($planR8.unproven -join ';')"

$R5 = Join-Path $Work 'rs-include'
New-File (Join-Path $R5 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $R5 'Cargo.toml') "[package]`nname = 'ix'`nversion = '0.1.0'`nedition = '2021'`n`n[workspace]`n"
New-File (Join-Path $R5 'src\lib.rs') "include!(`"extra.rs`");`n"
New-File (Join-Path $R5 'src\bin\only.rs') "fn main() {}`n"
New-File (Join-Path $R5 'src\bin\other.rs') "fn main() {}`n"
$outR9 = Join-Path $Work 'plan-r9.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R5 -Changed (Join-Path $R5 'src\bin\only.rs') -Lang rust -Out $outR9 | Out-Null
$planR9 = Get-Content $outR9 -Raw | ConvertFrom-Json
Assert-True ($planR9.proven -eq $false -and (@($planR9.unproven) -match 'include').Count -gt 0 -and $planR9.commands[0] -eq 'cargo test -p ix --no-fail-fast') 'B16 include!() 粘贴条目→回退包级 unproven' "$($planR9.commands[0]) / $($planR9.unproven -join ';')"
$outR10 = Join-Path $Work 'plan-r10.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R5 -Changed (Join-Path $R5 'src\lib.rs') -Lang rust -Out $outR10 | Out-Null
$planR10 = Get-Content $outR10 -Raw | ConvertFrom-Json
Assert-True ($planR10.proven -eq $true -and $planR10.commands[0] -eq 'cargo test -p ix --no-fail-fast') 'B17 root 自身变更无需走查→包级 proven（毒标记不误伤）' ($planR10.unproven -join ';')

$outR11 = Join-Path $Work 'plan-r11.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R1 -Changed (Join-Path $R1 'src\bin\only.rs') -Lang rust -MaxFiles 2 -Out $outR11 | Out-Null
$planR11 = Get-Content $outR11 -Raw | ConvertFrom-Json
Assert-True ($planR11.proven -eq $false -and (@($planR11.unproven) -match 'cap').Count -gt 0 -and $planR11.commands[0] -eq 'cargo test -p bx --no-fail-fast') 'B18 文件访问数超上限→fail-closed 回退包级并注明原因' "$($planR11.commands[0]) / $($planR11.unproven -join ';')"

$R6 = Join-Path $Work 'rs-deps'
New-File (Join-Path $R6 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $R6 'Cargo.toml') "[workspace]`nresolver = '2'`nmembers = ['a', 'b']`n"
New-File (Join-Path $R6 'a\Cargo.toml') "[package]`nname = 'ax'`nversion = '0.1.0'`nedition = '2021'`n"
New-File (Join-Path $R6 'a\src\lib.rs') "pub fn f() -> i32 { 1 }`n"
New-File (Join-Path $R6 'a\src\bin\only.rs') "fn main() {}`n"
New-File (Join-Path $R6 'b\Cargo.toml') "[package]`nname = 'bxx'`nversion = '0.1.0'`nedition = '2021'`n`n[dependencies]`nax = { path = '../a' }`n"
New-File (Join-Path $R6 'b\src\lib.rs') "pub fn g() -> i32 { ax::f() }`n"
$outR12 = Join-Path $Work 'plan-r12.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $R6 -Changed (Join-Path $R6 'a\src\bin\only.rs') -Lang rust -Out $outR12 | Out-Null
$planR12 = Get-Content $outR12 -Raw | ConvertFrom-Json
Assert-True ($planR12.proven -eq $true -and $planR12.commands[0] -match '--bin only' -and $planR12.commands.Count -eq 2 -and $planR12.commands[1] -eq 'cargo test -p bxx --no-fail-fast') 'B19 目标级命令与依赖包命令分列（-p 选择器不能跨包混用）' (($planR12.commands) -join ' | ')

# =====================================================================================
"== C. affected(python): 没人导入的改动判 unproven（不允许 跑 0 个算通过）=="
$C = Join-Path $Work 'py-orphan'
New-File (Join-Path $C '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $C 'pkg\lonely.py') "def g(): return 2`n"
New-File (Join-Path $C 'tests\test_core.py') "def test_x(): assert True`n"
$outC = Join-Path $Work 'plan-c.json'
& pwsh -NoProfile -File (Join-Path $tools 'affected.ps1') -Path $C -Changed (Join-Path $C 'pkg\lonely.py') -Lang python -Out $outC | Out-Null
$planC = Get-Content $outC -Raw | ConvertFrom-Json
Assert-True ($planC.proven -eq $false) 'C1 proven=false' "proven=$($planC.proven)"
Assert-True (@($planC.unproven) -match 'no test file reached').Count -gt 0 'C2 理由为"一个用例都跑不到"' ($planC.unproven -join ';')

# =====================================================================================
"== D. guard preflight: 少写一行 mod 必须判红 =="
$D = Join-Path $Work 'guard'
New-File (Join-Path $D 'crates\trit-orch\tests\kernel\main.rs') "mod a;`n"
New-File (Join-Path $D 'crates\trit-orch\tests\kernel\a.rs') "#[test] fn t_a() {}`n"
$guard = Join-Path $tools 'refactor-guard.ps1'
& pwsh -NoProfile -File $guard -Mode preflight -Repo $D | Out-Null; $codeGood = $LASTEXITCODE
Assert-True ($codeGood -eq 0) 'D1 全部可达时 exit=0' "exit=$codeGood"
New-File (Join-Path $D 'crates\trit-orch\tests\kernel\b.rs') "#[test] fn t_b() {}`n"
& pwsh -NoProfile -File $guard -Mode preflight -Repo $D | Out-Null; $codeBad = $LASTEXITCODE
Assert-True ($codeBad -eq 1) 'D2 有不可达测试文件时 exit=1（拒绝落盘）' "exit=$codeBad"
New-File (Join-Path $D 'crates\trit-orch\tests\kernel\main.rs') "mod a;`nmod b;`n"
& pwsh -NoProfile -File $guard -Mode preflight -Repo $D | Out-Null; $codeFix = $LASTEXITCODE
Assert-True ($codeFix -eq 0) 'D3 补上 mod 后恢复 exit=0' "exit=$codeFix"
New-File (Join-Path $D 'crates\trit-orch\tests\kernel\main.rs') "mod a;`nmod ghost;`n"
& pwsh -NoProfile -File $guard -Mode preflight -Repo $D | Out-Null; $codeGhost = $LASTEXITCODE
Assert-True ($codeGhost -eq 1) 'D4 声明了不存在的模块也判红' "exit=$codeGhost"

# =====================================================================================
"== E. costprobe 记账：同一个模型写两次不得翻倍 =="
$E = Join-Path $Work 'node-proj'
New-File (Join-Path $E 'package.json') "{`"name`":`"e`",`"type`":`"module`"}`n"
New-File (Join-Path $E 'lib\index.js') "export const x = 1;`n"
New-File (Join-Path $E 'test\a.test.js') "import { test } from 'node:test';`nimport assert from 'node:assert';`ntest('x', () => assert.equal(1,1));`n"
$model = Join-Path $Work 'model.json'
$probe = Join-Path $tools 'costprobe.ps1'
& pwsh -NoProfile -File $probe -Path $E -Model $model -IncrementalRuns 2 | Out-Null
$m1 = Get-Content $model -Raw | ConvertFrom-Json
$incr1 = $m1.components[0].incr_total_s
$rounds1 = @($m1.components[0].rounds).Count
& pwsh -NoProfile -File $probe -Path $E -Model $model -IncrementalRuns 2 | Out-Null
$m2 = Get-Content $model -Raw | ConvertFrom-Json
$incr2 = $m2.components[0].incr_total_s
$rounds2 = @($m2.components[0].rounds).Count
Assert-True ($rounds1 -eq 2) 'E1 第一轮写入 2 个 round' "rounds=$rounds1"
Assert-True ($rounds2 -eq 2) 'E2 重复写入后仍是 2 个 round（按 key 去重）' "rounds=$rounds2"
Assert-True ([math]::Abs($incr1 - $incr2) -lt 0.01) 'E3 派生出的总数不变（没有累加）' "incr1=$incr1 incr2=$incr2"

""
"== F. policy: 两轴权限（配置档 × 网络），拒绝必须真的拒绝 =="
$policy = Join-Path $tools 'policy.ps1'
$F = Join-Path $Work 'policy-root'
New-File (Join-Path $F 'src\a.rs') "fn a() {}`n"

function Invoke-Policy([string]$cmd, [string]$profile, [bool]$net) {
    $a = @('-NoProfile', '-File', $script:policy, '-Profile', $profile, '-Command', $cmd, '-Root', $script:F)
    if ($net) { $a += '-AllowNetwork' }
    & pwsh @a | Out-Null
    return $LASTEXITCODE
}

Assert-True ((Invoke-Policy 'Get-Content src\a.rs' 'read-only' $false) -eq 0) 'F1 read-only 允许读' ''
Assert-True ((Invoke-Policy 'Set-Content src\b.rs hi' 'read-only' $false) -eq 1) 'F2 read-only 拒绝写' ''
Assert-True ((Invoke-Policy 'curl https://example.com' 'read-only' $false) -eq 1) 'F3 网络默认关闭（read-only 里也拒）' ''
Assert-True ((Invoke-Policy 'curl https://example.com' 'workspace-write' $false) -eq 1) 'F4 workspace-write 也不能偷偷联网' ''
Assert-True ((Invoke-Policy 'curl https://example.com' 'workspace-write' $true) -eq 0) 'F5 -AllowNetwork 显式授权后才放行' ''
Assert-True ((Invoke-Policy 'cargo test' 'workspace-write' $false) -eq 0) 'F6 workspace-write 允许构建与跑测' ''
Assert-True ((Invoke-Policy 'Set-Content C:\Windows\x.txt hi' 'workspace-write' $false) -eq 1) 'F7 写工作区之外一律拒绝' ''
Assert-True ((Invoke-Policy 'Get-ChildItem; curl https://x' 'workspace-write' $false) -eq 1) 'F8 前置无害命令不能掩护后面的联网（分段求值）' ''
Assert-True ((Invoke-Policy 'git reset --hard' 'full' $false) -eq 1) 'F9 破坏性命令即使 full 档也拒' ''

""
"== G. journal: 快照能证明改了什么，也能还原 =="
$journal = Join-Path $tools 'journal.ps1'
$G = Join-Path $Work 'journal-root'
New-File (Join-Path $G 'keep.txt') "original`n"
New-File (Join-Path $G 'src\code.rs') "fn f() {}`n"

& pwsh -NoProfile -File $journal -Mode begin -Root $G | Out-Null; $gBegin = $LASTEXITCODE
& pwsh -NoProfile -File $journal -Mode end -Root $G | Out-Null; $gClean = $LASTEXITCODE
Assert-True (($gBegin -eq 0) -and ($gClean -eq 0)) 'G1 未改动时 end exit=0' "begin=$gBegin clean=$gClean"

[IO.File]::WriteAllText((Join-Path $G 'keep.txt'), "changed`n")
New-File (Join-Path $G 'added.txt') "new`n"
$gEnd = & pwsh -NoProfile -File $journal -Mode end -Root $G
$gCode = $LASTEXITCODE
Assert-True ($gCode -eq 1) 'G2 有改动时 end exit=1' "exit=$gCode"
Assert-True (@($gEnd) -match 'modified keep\.txt').Count -gt 0 'G3 能点名被改的文件' ($gEnd -join ';')
Assert-True (@($gEnd) -match 'added\s+added\.txt').Count -gt 0 'G4 能点名新增的文件' ($gEnd -join ';')

$gRestore = & pwsh -NoProfile -File $journal -Mode restore -Root $G
$gCode2 = $LASTEXITCODE
Assert-True ($gCode2 -eq 0) 'G5 restore exit=0' "exit=$gCode2"
Assert-True ((Get-Content (Join-Path $G 'keep.txt') -Raw).Trim() -eq 'original') 'G6 被改的文件内容已还原' (Get-Content (Join-Path $G 'keep.txt') -Raw)
Assert-True (-not (Test-Path (Join-Path $G 'added.txt'))) 'G7 restore 删掉了快照之后新增的文件' ''
& pwsh -NoProfile -File $journal -Mode end -Root $G | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'G8 还原后 end 回到 exit=0（还原是完整的）' ''

# G9-G10 钉的是同一道门的两侧：字节码不算变更（否则被测命令 import 一下就判未声明变更，
# 机器上开着/关着写字节码就两种颜色），但同一个目录里塞别的文件必须照旧算。
New-File (Join-Path $G 'src\__pycache__\core.cpython-312.pyc') "bytecode`n"
$gPyc = & pwsh -NoProfile -File $journal -Mode end -Root $G
$gPycCode = $LASTEXITCODE
Assert-True ($gPycCode -eq 0 -and (@($gPyc) -match '__pycache__').Count -eq 0) `
    'G9 嵌套 __pycache__ 里的 .pyc 不算未声明变更（run 只是 import 过）' "exit=$gPycCode $(@($gPyc) -join ';')"
New-File (Join-Path $G 'src\__pycache__\planted.txt') "hide me`n"
$gHide = & pwsh -NoProfile -File $journal -Mode end -Root $G
$gHideCode = $LASTEXITCODE
Assert-True ($gHideCode -eq 1 -and (@($gHide) -match 'added\s+.*planted\.txt').Count -gt 0) `
    'G10 __pycache__ 里的非字节码文件仍计入（藏不住改动）' "exit=$gHideCode $(@($gHide) -join ';')"

""
"== H. ledger: token 与墙钟分列，重复键不重复计数 =="
$ledger = Join-Path $tools 'ledger.ps1'
$L = Join-Path $Work 'ledger.json'
& pwsh -NoProfile -File $ledger -Mode add -Ledger $L -Task 'split' -Key 'k1' -Tokens 1000 -Wall 2 | Out-Null
& pwsh -NoProfile -File $ledger -Mode add -Ledger $L -Task 'split' -Key 'k1' -Tokens 1000 -Wall 2 | Out-Null
& pwsh -NoProfile -File $ledger -Mode add -Ledger $L -Task 'split' -Key 'k2' -Tokens 500 -Wall 3 | Out-Null
$rep = & pwsh -NoProfile -File $ledger -Mode report -Ledger $L
$ldoc = Get-Content $L -Raw | ConvertFrom-Json
Assert-True (@($ldoc.entries).Count -eq 2) 'H1 重复键只记一条' "entries=$(@($ldoc.entries).Count)"
Assert-True (@($rep) -match 'total tokens:\s*1500').Count -gt 0 'H2 token 合计正确（1000+500，不是 2500）' ($rep -join ';')
Assert-True (@($rep) -match 'total wall:\s*5s').Count -gt 0 'H3 墙钟独立合计' ($rep -join ';')

""
"== I. agent-verify: 单一入口把几步串起来，任一步拒绝就整体拒绝 =="
$av = Join-Path $tools 'agent-verify.ps1'

$I1 = Join-Path $Work 'av-ok'
New-File (Join-Path $I1 '.git\HEAD') "ref: refs/heads/main`n"
New-File (Join-Path $I1 'conftest.py') ''
New-File (Join-Path $I1 'pkg\core.py') "def f(): return 1`n"
New-File (Join-Path $I1 'pkg\__init__.py') "from .core import f`n"
New-File (Join-Path $I1 'tests\test_core.py') "from pkg.core import f`ndef test_f(): assert f() == 1`n"
$rc1 = Join-Path $Work 'rc1.json'
& pwsh -NoProfile -File $av -Root $I1 -Changed (Join-Path $I1 'pkg\core.py') -Lang python -Profile workspace-write -Receipt $rc1 -Store (Join-Path $Work 'store1') | Out-Null
$code1 = $LASTEXITCODE
$doc1 = Get-Content $rc1 -Raw | ConvertFrom-Json
$stepNames = @($doc1.steps | ForEach-Object { $_.step })
Assert-True ($code1 -eq 0) 'I1 全链路通过时 exit=0' "exit=$code1"
$core = ($stepNames | Where-Object { $_ -ne 'memory-brief' -and $_ -ne 'memory-note' }) -join ','
Assert-True ($stepNames[0] -eq 'memory-brief') 'I2 第一步永远是读记忆（新会话先知道项目历史）' ($stepNames -join ',')
# checks 步是无条件 add 的（没初始化也以 skipped 留痕），期望串必须包含它；
# 这条断言曾因漏掉 checks 而永远红——见 docs/ERRORS.md L98。
# task-evidence 同理：任务门没有「跳过」开关（docs/AGENT-TASK-GATE.md §5），无点名任务时链跑 --all。
Assert-True ($core -eq 'timeline-due,preflight,task-evidence,checks,affected,policy,constraints,stability,journal-begin,run,journal-end') 'I2b 核心步骤按顺序' $core
Assert-True ($doc1.plan.proven -eq $true) 'I3 回执记录跑了持证子集' "proven=$($doc1.plan.proven)"
Assert-True ($doc1.verdict -match 'proven subset') 'I4 verdict 说明是持证子集' $doc1.verdict

$I5 = Join-Path $Work 'av-unproven'
New-File (Join-Path $I5 'conftest.py') ''
New-File (Join-Path $I5 'pkg\lonely.py') "def g(): return 2`n"
New-File (Join-Path $I5 'tests\test_core.py') "def test_x(): assert True`n"
$rc5 = Join-Path $Work 'rc5.json'
& pwsh -NoProfile -File $av -Root $I5 -Changed (Join-Path $I5 'pkg\lonely.py') -Lang python -DryRun -Receipt $rc5 | Out-Null
$code5 = $LASTEXITCODE
$doc5 = Get-Content $rc5 -Raw | ConvertFrom-Json
Assert-True ($code5 -eq 0) 'I5 unproven 时 dry-run 仍 exit=0（只说明不拦）' "exit=$code5"
Assert-True ($doc5.plan.proven -eq $false) 'I6 回执记录 proven=false' "proven=$($doc5.plan.proven)"
Assert-True (@($doc5.plan.commands)[0] -eq 'pytest -q') 'I7 回退到全量 pytest' (@($doc5.plan.commands) -join ';')

$I8 = Join-Path $Work 'av-fail'
New-File (Join-Path $I8 'conftest.py') ''
New-File (Join-Path $I8 'pkg\core.py') "def f(): return 1`n"
New-File (Join-Path $I8 'tests\test_core.py') "from pkg.core import f`ndef test_write():`n    open('out.txt','w').write('x')`ndef test_fail(): assert f() == 2`n"
$rc8 = Join-Path $Work 'rc8.json'
& pwsh -NoProfile -File $av -Root $I8 -Changed (Join-Path $I8 'pkg\core.py') -Lang python -Profile workspace-write -Receipt $rc8 -Store (Join-Path $Work 'store8') | Out-Null
$code8 = $LASTEXITCODE
$doc8 = Get-Content $rc8 -Raw | ConvertFrom-Json
Assert-True ($code8 -eq 1) 'I8 用例失败时整体 exit=1（失败不会被吞掉）' "exit=$code8"
Assert-True ($doc8.verdict -match 'command failed') 'I9 verdict 点名 command failed' $doc8.verdict
Assert-True (@($doc8.changes) -match 'added\s+out\.txt').Count -gt 0 'I10 journal 抓到命令实际写的文件（不信退出码，信磁盘）' (@($doc8.changes) -join ';')
Assert-True ($doc8.plan.proven -eq $false) 'I11 无 git 历史时回执也是 unproven' "proven=$($doc8.plan.proven)"
$raw8 = [IO.File]::ReadAllText($rc8, (New-Object System.Text.UTF8Encoding($false)))
Assert-True ((($raw8 -replace '[^\x00-\x7F]', '').Length) -eq $raw8.Length) 'I12 回执纯 ASCII（换任何宿主读都不会把引号读坏）' ''

""
"== J. memory: 项目级记忆，智能体死了也能读；内核不许塞进来 =="
$mem = Join-Path $tools 'memory.ps1'
$J = Join-Path $Work 'mem-proj'
New-File (Join-Path $J 'README.md') "proj`n"

& pwsh -NoProfile -File $mem -Mode init -Root $J | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'J1 init exit=0' ''
Assert-True (Test-Path (Join-Path $J '.agent\memory\meta.json')) 'J2 init 落盘了 meta' ''

# 没有证据的"结论"直接拒收：记忆里的每句话都要能被复核
& pwsh -NoProfile -File $mem -Mode note -Root $J -Kind decision -Title '无证据的结论' -Detail 'x' 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'J3 无证据的 decision 被拒收（fail-closed）' ""

& pwsh -NoProfile -File $mem -Mode note -Root $J -Kind pitfall -Title '路径里带 test 会把源码全过滤掉' -Detail '用全路径 notmatch test 过滤，目录名含 test 就全丢' -Evidence 'selftest E1 | exit 1 | commit abc1234' -Tags 'tooling' | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'J4 带证据的条目写入成功' ''
& pwsh -NoProfile -File $mem -Mode note -Root $J -Kind pitfall -Title '路径里带 test 会把源码全过滤掉' -Detail '用全路径 notmatch test 过滤，目录名含 test 就全丢' -Evidence 'selftest E1 | exit 1 | commit abc1234' -Tags 'tooling' | Out-Null
$entries = @([IO.File]::ReadAllText((Join-Path $J '.agent\memory\log.jsonl')) -split "`n" | Where-Object { $_.Trim() })
Assert-True ($entries.Count -eq 1) 'J5 同一条主张写两次仍是一条（不堆重复）' "entries=$($entries.Count)"

# 智能体"换了一个进程"也要能读到：这里就是新进程，零上下文
$bri = & pwsh -NoProfile -File $mem -Mode brief -Root $J
Assert-True (@($bri) -match '路径里带 test').Count -gt 0 'J6 新进程只靠磁盘就读到了历史坑' ''
Assert-True (@($bri).Count -le 42) 'J7 brief 有硬行数上限（每会话都付的上下文成本）' "lines=$(@($bri).Count)"

$hit = & pwsh -NoProfile -File $mem -Mode recall -Root $J -Query 'test'
Assert-True (@($hit) -match 'pitfall').Count -gt 0 'J8 recall 能按词取回条目' (@($hit) -join ';')
$miss = & pwsh -NoProfile -File $mem -Mode recall -Root $J -Query '不存在的词'
Assert-True (@($miss) -match 'no hit').Count -gt 0 'J9 取不到时明确说没有，而不是空返回' (@($miss) -join ';')

# 手工塞一条无证据的进日志，audit 必须判红
[IO.File]::AppendAllText((Join-Path $J '.agent\memory\log.jsonl'),
    ('{"id":"mFAKE001","at":"2026-01-01T00:00:00","kind":"fact","scope":"project","title":"手写条目","detail":"","evidence":"","tags":"","key":"fact|手写条目|x"}' + "`n"),
    (New-Object System.Text.UTF8Encoding($false)))
& pwsh -NoProfile -File $mem -Mode audit -Root $J | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'J10 audit 抓到手工塞进来的无证据条目' ''

# 内核不许塞进项目记忆
& pwsh -NoProfile -File $mem -Mode note -Root $J -Kind fact -Scope kernel -Title '内核内部实现' -Detail 'x' -Evidence 'y' 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'J11 project 仓拒绝 scope=kernel' ''
& pwsh -NoProfile -File $mem -Mode note -Root $J -Kind fact -Title '外部路径' -Detail ('见 ' + 'D:' + '\' + 'KF' + '\trit\src\lib.rs') -Evidence 'z' 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'J12 证据里出现工作区外路径也拒收' ''
& pwsh -NoProfile -File $mem -Mode note -Root $J -Kind todo -Title 'password=abc123 忘了改' 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'J13 疑似凭据的内容拒收' ''

# 把记忆目录整份复制到另一个项目，必须被 owner 校验挡住
$J2 = Join-Path $Work 'mem-other'
New-File (Join-Path $J2 'x.txt') 'y'
Copy-Item (Join-Path $J '.agent') (Join-Path $J2 '.agent') -Recurse -Force
& pwsh -NoProfile -File $mem -Mode note -Root $J2 -Kind pitfall -Title '搬家过来的记忆' -Detail 'x' -Evidence 'y' 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'J14 记忆不可跨项目搬运（owner_root 校验）' ''

# J15: 项目开了记忆之后，入口跑完会自动落一条带证据的命令记录（下次会话可读）
$J3 = Join-Path $Work 'av-mem'
New-File (Join-Path $J3 'conftest.py') ''
New-File (Join-Path $J3 'pkg\core.py') "def f(): return 1`n"
New-File (Join-Path $J3 'tests\test_core.py') "from pkg.core import f`ndef test_f(): assert f() == 1`n"
& pwsh -NoProfile -File $mem -Mode init -Root $J3 | Out-Null
$rc3 = Join-Path $Work 'rc3.json'
& pwsh -NoProfile -File $av -Root $J3 -Changed (Join-Path $J3 'pkg\core.py') -Lang python -Receipt $rc3 -Store (Join-Path $Work 'store3') | Out-Null
$doc3 = Get-Content $rc3 -Raw | ConvertFrom-Json
$names3 = @($doc3.steps | ForEach-Object { $_.step })
Assert-True ($names3[-1] -eq 'memory-note') 'J15 开了记忆时最后一步是落账' ($names3 -join ',')
$bri3 = & pwsh -NoProfile -File $mem -Mode brief -Root $J3
Assert-True (@($bri3) -match 'pytest').Count -gt 0 'J16 下次会话的 brief 里能看到上次跑过什么' (@($bri3) -join ';')

""
"== K. constraints: 禁止操作要能被机器判红 =="
$cons = Join-Path $tools 'constraints.ps1'
$K = Join-Path $Work 'cons-proj'
New-File (Join-Path $K 'crates\trit-orch\src\lib.rs') "pub fn a() {}`npub fn b() {}`n"
New-File (Join-Path $K 'crates\trit-orch\src\verdict.rs') "pub fn derive() {}`n"
New-File (Join-Path $K 'crates\trit-orch\tests\kernel\main.rs') "mod a;`n"
New-File (Join-Path $K 'crates\trit-orch\tests\kernel\a.rs') "#[test] fn t_one() {}`n#[test] fn t_two() {}`n"
& git -C $K init -q 2>&1 | Out-Null
& git -C $K -c user.email=s@t -c user.name=s add -A 2>&1 | Out-Null
& git -C $K -c user.email=s@t -c user.name=s commit -qm base 2>&1 | Out-Null
& pwsh -NoProfile -File $cons -Mode init -Root $K | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'K1 init 写出默认规则' ''
& pwsh -NoProfile -File $cons -Mode check -Root $K | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'K2 无改动时 pass' ''

function Reset-K {
    & git -C $script:K reset -q --hard 2>&1 | Out-Null
    # -e .agent: the constraint table is untracked in this fixture; a plain clean would
    # delete it and every later case would silently report "not initialised".
    & git -C $script:K clean -fdq -e .agent 2>&1 | Out-Null
}

New-File (Join-Path $K 'crates\trit-orch\tests\kernel\a.rs') "#[test] fn t_one() {}`n"
& pwsh -NoProfile -File $cons -Mode check -Root $K | Out-Null
$k3 = $LASTEXITCODE
Assert-True ($k3 -eq 1) 'K3 删掉一个 #[test] 判红' "exit=$k3"
Reset-K

New-File (Join-Path $K 'crates\trit-orch\src\lib.rs') "pub fn a() {}`npub fn b() {}`nfn c() { unsafe { } }`n"
& pwsh -NoProfile -File $cons -Mode check -Root $K | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'K4 新增 unsafe 不给 SAFETY 说明判红' ''
Reset-K

New-File (Join-Path $K 'crates\trit-orch\src\lib.rs') "pub fn a() {}`npub fn b() {}`nfn c() { // SAFETY: 边界已校验`n    unsafe { } }`n"
& pwsh -NoProfile -File $cons -Mode check -Root $K | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'K5 给了 SAFETY 说明就放行' ''
Reset-K

New-File (Join-Path $K 'crates\trit-orch\src\lib.rs') "pub fn a() {}`n"
& pwsh -NoProfile -File $cons -Mode check -Root $K | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'K6 删掉 pub fn 判红（公开面变化）' ''
& pwsh -NoProfile -File $cons -Mode check -Root $K -Allow 'public-api-change' | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'K7 显式 -Allow 放行' ''
Reset-K

New-File (Join-Path $K 'crates\trit-orch\src\verdict.rs') "pub fn derive() {}`n// Forecast 只用于提示`n"
& pwsh -NoProfile -File $cons -Mode check -Root $K 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'K8 Forecast 出现在判定层判红' ''
Reset-K

New-File (Join-Path $K 'crates\trit-orch\src\lib.rs') "pub fn a() {}`npub fn b() {}`nfn c() { dbg!(1); }`n"
& pwsh -NoProfile -File $cons -Mode check -Root $K | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'K9 dbg! 进 src 判红' ''
Reset-K

New-File (Join-Path $K 'crates\trit-orch\src\lib.rs') "pub fn a() {}`npub fn b() {}`nfn c() { let x = 1i32; x.to_string().unwrap(); }`n"
$k10 = & pwsh -NoProfile -File $cons -Mode check -Root $K
Assert-True ($LASTEXITCODE -eq 0) 'K10 新增 unwrap 只 warn 不拦' "exit=$LASTEXITCODE"
Assert-True (@($k10) -match 'WARN').Count -gt 0 'K11 warn 要被打印出来（不是静默通过）' (@($k10) -join ';')
Reset-K

# J17: 过期结论要能原地更正，而不是留一条旧的在旁边
& pwsh -NoProfile -File $mem -Mode note -Root $J3 -Kind command -Title 'selftest 通过条数' -Detail '64 条' -Evidence 'selftest | exit 0 | 64 passed' -Tags 'verify' | Out-Null
$before = @([IO.File]::ReadAllText((Join-Path $J3 '.agent\memory\log.jsonl')) -split "`n" | Where-Object { $_.Trim() }).Count
$revId = (@([IO.File]::ReadAllText((Join-Path $J3 '.agent\memory\log.jsonl')) -split "`n" | Where-Object { $_ -match 'selftest 通过条数' }) | Select-Object -Last 1 | ConvertFrom-Json).id
& pwsh -NoProfile -File $mem -Mode revise -Root $J3 -Id $revId -Detail '75 条' -Evidence 'selftest | exit 0 | 75 passed' | Out-Null
$revOk = $LASTEXITCODE
$after = @([IO.File]::ReadAllText((Join-Path $J3 '.agent\memory\log.jsonl')) -split "`n" | Where-Object { $_.Trim() }).Count
Assert-True ($revOk -eq 0) 'J17 revise 成功' "exit=$revOk"
Assert-True ($after -eq $before) 'J18 revise 不新增条目（原地更正）' "before=$before after=$after"
$bri3b = & pwsh -NoProfile -File $mem -Mode brief -Root $J3
$rec3b = & pwsh -NoProfile -File $mem -Mode recall -Root $J3 -Query '通过条数'
Assert-True (@($rec3b) -match '75 条').Count -gt 0 'J19 更正后取回的是新细节（brief 只列标题，细节走 recall）' (@($rec3b) -join ';')
Assert-True (@($rec3b | Where-Object { $_ -match '64 条' }).Count -eq 0) 'J20 旧值没有被留在旁边' (@($rec3b) -join ';')

""
"== L. timeline: 问题当时间序列，边界会到期，接受也不等于永久 =="
$tl = Join-Path $tools 'timeline.ps1'
$Lr = Join-Path $Work 'tl-proj'
New-File (Join-Path $Lr 'x.txt') 'y'

$l1 = & pwsh -NoProfile -File $tl -Mode open -Root $Lr -Kind boundary -Title 'Rust 受影响分析只到包级' -ReviewAfterDays 14 -Evidence 'affected.ps1 只按包算' -Now '2026-01-01T00:00:00'
$l1id = ($l1 -join ' ') -replace '.*opened (\w+).*', '$1'
Assert-True ($LASTEXITCODE -eq 0) 'L1 open 成功' "exit=$LASTEXITCODE"
Assert-True ($l1id -match '^b') 'L2 open 返回了可引用的 id' $l1id

$dup = & pwsh -NoProfile -File $tl -Mode open -Root $Lr -Kind boundary -Title 'Rust 受影响分析只到包级' -Evidence 'again' -Now '2026-01-01T00:00:00'
Assert-True ($LASTEXITCODE -eq 3) 'L3 同标题不收第二条（提示去 touch）' "exit=$LASTEXITCODE"

& pwsh -NoProfile -File $tl -Mode touch -Root $Lr -Id $l1id -Evidence '第二次又撞上' -Now '2026-01-03T00:00:00' | Out-Null
$doc = [IO.File]::ReadAllText((Join-Path $Lr '.agent\timeline.json'), (New-Object System.Text.UTF8Encoding($false))) | ConvertFrom-Json
Assert-True (@($doc.items[0].occurrences).Count -eq 2) 'L4 touch 追加一次发生（不是新开条目）' "occurrences=$(@($doc.items[0].occurrences).Count)"

& pwsh -NoProfile -File $tl -Mode due -Root $Lr -Now '2026-01-05T00:00:00' | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'L5 未到期时 due 不报警' ''
$dueOut = & pwsh -NoProfile -File $tl -Mode due -Root $Lr -Now '2026-01-20T00:00:00'
Assert-True ($LASTEXITCODE -eq 1) 'L6 过了复核期 due 报警（暂时的问题必须回头看一眼）' "exit=$LASTEXITCODE"
Assert-True (@($dueOut) -match '已存活').Count -gt 0 'L7 到期项带上存活天数与发生次数' (@($dueOut) -join ';')

& pwsh -NoProfile -File $tl -Mode resolve -Root $Lr -Id $l1id -Now '2026-01-21T00:00:00' 2>&1 | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'L8 无证据结案被拒（"修好了"不能只是句话）' ''
& pwsh -NoProfile -File $tl -Mode resolve -Root $Lr -Id $l1id -Evidence '改为按模块计算，实测 3.1s' -Now '2026-01-21T00:00:00' | Out-Null
$tr = & pwsh -NoProfile -File $tl -Mode trend -Root $Lr -Id $l1id
Assert-True (@($tr) -match '结案').Count -gt 0 'L9 trend 里能看到结案事件' (@($tr) -join ';')
Assert-True (@($tr | Where-Object { $_ -match '存活' }).Count -eq 0) 'L10 trend 不再把它当未解决' ''
& pwsh -NoProfile -File $tl -Mode due -Root $Lr -Now '2026-02-01T00:00:00' | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'L11 已结案的条目不再到期' ''

# 接受 ≠ 永久：accept 之后自己的期限到了，必须重新出现
$l12 = & pwsh -NoProfile -File $tl -Mode open -Root $Lr -Kind limitation -Title 'Node 适配器未在真项目验证' -ReviewAfterDays 7 -Evidence '只在 fixture 上过' -Now '2026-02-01T00:00:00'
$l12id = ($l12 -join ' ') -replace '.*opened (\w+).*', '$1'
& pwsh -NoProfile -File $tl -Mode accept -Root $Lr -Id $l12id -ReviewAfterDays 30 -Evidence '本轮不做，先看 dsh-orch 依赖补齐' -Now '2026-02-02T00:00:00' | Out-Null
& pwsh -NoProfile -File $tl -Mode due -Root $Lr -Now '2026-02-10T00:00:00' | Out-Null
Assert-True ($LASTEXITCODE -eq 0) 'L12 接受后的新期限内不报警' ''
& pwsh -NoProfile -File $tl -Mode due -Root $Lr -Now '2026-03-10T00:00:00' | Out-Null
Assert-True ($LASTEXITCODE -eq 1) 'L13 接受不等于永久：自己的期限到了还会再出现' ''

""
"== M. bash 入口：默认执行面，且与 PS 台账互通 =="
# 5.1 是坏数据的来源（UTF-8 当 ANSI 读），所以默认执行面是 bash。这里既验证 bash 入口
# 的行为与 L 组一致，也验证两边的 JSON 是同一份（读写互通），还验证 5.1 再也进不来。
$bashExe = @('C:\Program Files\Git\bin\bash.exe', 'C:\Program Files\Git\usr\bin\bash.exe', '/usr/bin/bash') |
    Where-Object { Test-Path $_ } | Select-Object -First 1
$skipped = 0
if (-not $bashExe) {
    "  SKIP  M0 这台机器没有 bash，跳过 bash 入口检查（默认执行面缺失本身就是问题）"
    $skipped++
} else {
    function ToPosix([string]$p) {
        $x = $p -replace '\\', '/'
        if ($x -match '^([A-Za-z]):') { $x = '/' + $matches[1].ToLower() + $x.Substring(2) }
        return $x
    }
    $sh = ToPosix (Join-Path $tools 'timeline.sh')
    $Mr = Join-Path $Work 'tl-bash'
    New-File (Join-Path $Mr 'x.txt') 'y'

    $b1 = & $bashExe $sh -Mode open -Root (ToPosix $Mr) -Kind boundary -Title 'Rust 减集只到包级' -Evidence '只按包算' -ReviewAfterDays 14 -Now '2026-01-01T00:00:00'
    $b1code = $LASTEXITCODE
    $bid = (@($b1) -join ' ') -replace '.*opened (\w+).*', '$1'
    Assert-True ($b1code -eq 0) 'M1 bash open 成功' "exit=$b1code"
    Assert-True ($bid -match '^b') 'M2 bash open 返回 id' $bid

    & $bashExe $sh -Mode open -Root (ToPosix $Mr) -Kind boundary -Title 'Rust 减集只到包级' -Evidence dup -Now '2026-01-01T00:00:00' | Out-Null
    Assert-True ($LASTEXITCODE -eq 3) 'M3 bash 同标题不收第二条（与 L3 一致）' "exit=$LASTEXITCODE"

    & $bashExe $sh -Mode touch -Root (ToPosix $Mr) -Id $bid -Evidence '又撞上' -Now '2026-01-03T00:00:00' | Out-Null
    $bdoc = [IO.File]::ReadAllText((Join-Path $Mr '.agent\timeline.json'), (New-Object System.Text.UTF8Encoding($false))) | ConvertFrom-Json
    Assert-True (@($bdoc.items[0].occurrences).Count -eq 2) 'M4 bash touch 追加发生' "occurrences=$(@($bdoc.items[0].occurrences).Count)"

    & $bashExe $sh -Mode due -Root (ToPosix $Mr) -Now '2026-01-05T00:00:00' | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'M5 bash 未到期不报警' ''
    & $bashExe $sh -Mode due -Root (ToPosix $Mr) -Now '2026-01-20T00:00:00' | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'M6 bash 到期报警' ''

    & $bashExe $sh -Mode resolve -Root (ToPosix $Mr) -Id $bid -Now '2026-01-21T00:00:00' | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'M7 bash 无证据结案被拒' ''

    # 双向互通：bash 写的台账，PS 转发器读得懂；PS 写的台账，bash 也读得懂。
    $psList = @(& pwsh -NoProfile -File $tl -Mode list -Root $Mr)
    Assert-True (@($psList | Where-Object { $_ -match [regex]::Escape($bid) }).Count -eq 1) 'M8 bash 写的台账 PS 读得到' (@($psList) -join ' / ')
    # PS 转发器写一笔，bash 再读——互通必须两边都验过才算（曾写死本机仓库根，
    # 在别的机器上退化成"仓库根恰好有台账就绿"的环境彩票，见 L99）。
    & pwsh -NoProfile -File $tl -Mode touch -Root $Mr -Id $bid -Evidence 'ps-interop' | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'M9a PS 转发器 touch 成功' "exit=$LASTEXITCODE"
    $bList = @(& $bashExe $sh -Mode list -Root (ToPosix $Mr))
    Assert-True ($LASTEXITCODE -eq 0 -and (@($bList) -join ' ') -match [regex]::Escape($bid)) 'M9 PS 写的台账 bash 读得懂（interop）' "rows=$(@($bList).Count)"

    # 5.1 必须进不来：不是偏好，是数据完整性。
    if (Get-Command powershell.exe -ErrorAction SilentlyContinue) {
        $g = & powershell.exe -NoProfile -File (Join-Path $tools 'memory.ps1') -Mode brief -Root $Mr 2>&1
        $gc = $LASTEXITCODE
        Assert-True ($gc -ne 0) 'M10 5.1 直跑工具被版本闸拒绝' "exit=$gc"
        Assert-True ((@($g) -join ' ') -match '#requires|requires') 'M11 拒绝理由说清是 #requires' (@($g) -join ' ' | ForEach-Object { $_.Substring(0, [math]::Min(60, $_.Length)) })
    } else {
        "  SKIP  M10 没有 powershell.exe，跳过 5.1 拒绝检查"
        $skipped++
    }
}

""
$enc = New-Object System.Text.UTF8Encoding($false)

"== N. affected / costprobe：迁移不改行为，且测量不再被 Shell 污染 =="
# 迁移前后落点一致是硬要求（不一致就等于"减集"悄悄换了含义）；同时 costprobe 的每个
# 阶段不再经过 Shell 启动，否则被测项目的成本里会混进测量工具自己的启动成本。
$shAff = Join-Path $tools 'affected.sh'
$shCp = Join-Path $tools 'costprobe.sh'
if (-not $bashExe) {
    "  SKIP  N0 没有 bash，跳过 affected/costprobe 的 bash 入口检查"
    $skipped += 5
} else {
    $Npy = Join-Path $Work 'n-pyfix'
    New-Item -ItemType Directory "$Npy\.git", "$Npy\tests", "$Npy\pkg" -Force | Out-Null
    $nl = [char]10
    [IO.File]::WriteAllText("$Npy\pyproject.toml", (@('[project]', 'name="pyfix"', 'version="0.1"', '') -join $nl), $enc)
    [IO.File]::WriteAllText("$Npy\pkg\core.py", 'VALUE = 1' + $nl, $enc)
    [IO.File]::WriteAllText("$Npy\pkg\registry.py", 'from pkg.core import VALUE' + $nl, $enc)
    [IO.File]::WriteAllText("$Npy\tests\test_core.py", 'from pkg.core import VALUE' + $nl, $enc)
    [IO.File]::WriteAllText("$Npy\tests\test_registry.py", 'from pkg.registry import VALUE' + $nl, $enc)
    [IO.File]::WriteAllText("$Npy\tests\test_other.py", 'def test_x(): assert 1' + $nl, $enc)
    [IO.File]::WriteAllText("$Npy\tests\test_dyn.py", (@('import importlib', 'mod = importlib.import_module("pkg.core")', 'def test_y(): assert mod.VALUE') -join $nl) + $nl, $enc)

    $n1 = @(& $bashExe $shAff -Path (ToPosix $repo) -Changed 'crates/trit-orch/src/claim.rs' -Lang rust 2>&1)
    Assert-True (@($n1 | Where-Object { $_ -match 'proven=True' }).Count -eq 1) 'N1 rust 减集仍判 proven' (@($n1) -join ' / ')
    Assert-True (@($n1 | Where-Object { $_ -match 'cargo test -p trit-orch --no-fail-fast' }).Count -eq 1) 'N2 落点仍是 trit-orch 单包' (@($n1) -join ' / ')

    $n3 = @(& $bashExe $shAff -Path (ToPosix $Npy) -Changed 'pkg/core.py' -Lang python 2>&1)
    $planLine = (@($n3) | Where-Object { $_ -match 'plan: pytest' }) -join ' '
    Assert-True ($planLine -match 'test_dyn' -and $planLine -match 'test_registry' -and $planLine -notmatch 'test_other') 'N3 动态导入测试强制纳入、无关测试排除' $planLine

    $Nmulti = Join-Path $Work 'n-multi'
    New-Item -ItemType Directory "$Nmulti\.git", "$Nmulti\src" -Force | Out-Null
    [IO.File]::WriteAllText("$Nmulti\Cargo.toml", (@('[package]', 'name="x"', 'version="0.1.0"', '') -join $nl), $enc)
    [IO.File]::WriteAllText("$Nmulti\package.json", '{"name":"x"}', $enc)
    [IO.File]::WriteAllText("$Nmulti\src\a.rs", 'fn main(){}' + $nl, $enc)
    $n4 = @(& $bashExe $shAff -Path (ToPosix $Nmulti) -Changed 'src/a.rs' -Lang rust 2>&1)
    Assert-True (@($n4 | Where-Object { $_ -match 'proven=False' }).Count -eq 1 -and (@($n4) -join ' ') -match 'workspace') 'N4 多语言未声明隔离时回退全量' (@($n4) -join ' / ')

    $Nrs = Join-Path $Work 'n-rust'
    New-Item -ItemType Directory "$Nrs\src" -Force | Out-Null
    [IO.File]::WriteAllText("$Nrs\Cargo.toml", (@('[package]', 'name="nr"', 'version="0.1.0"', 'edition="2021"', '', '[workspace]', '') -join $nl), $enc)
    [IO.File]::WriteAllText("$Nrs\src\lib.rs", (@('pub fn add(a: i32, b: i32) -> i32 { a + b }', '', '#[cfg(test)]', 'mod tests {', '    use super::*;', '    #[test]', '    fn t() { assert_eq!(add(1, 2), 3); }', '}') -join $nl) + $nl, $enc)
    $cpOut = Join-Path $Work 'n-cost.json'
    $n5 = @(& $bashExe $shCp -Path (ToPosix $Nrs) -Out (ToPosix $cpOut) -IncrementalRuns 2 -WorkRoot (ToPosix (Join-Path $Work 'cp')) -ErrorAction SilentlyContinue 2>&1)
    $cpDoc = Get-Content $cpOut -Raw | ConvertFrom-Json
    Assert-True ($cpDoc.components[0].valid -eq $true -and $null -ne $cpDoc.components[0].cold_total_s) 'N5 costprobe 在可构建仓上报出冷/增量数字' (@($n5) -join ' / ')
    Assert-True (@($cpDoc.components[0].stage_cold).Count -eq 3) 'N6 三段（lint/build/run）都在' ''
    $cmds = (@($cpDoc.components[0].stage_cold) | ForEach-Object { $_.cmd }) -join ' '
    Assert-True ($cmds -notmatch '\$env:') 'N7 记录的 cmd 是人能直接执行的（环境变量不再拼进命令串）' $cmds

    $Nbad = Join-Path $Work 'n-bad'
    New-Item -ItemType Directory "$Nbad\src" -Force | Out-Null
    [IO.File]::WriteAllText("$Nbad\Cargo.toml", (@('[package]', 'name="nb"', 'version="0.1.0"', 'edition="2021"', '', '[workspace]', '') -join $nl), $enc)
    [IO.File]::WriteAllText("$Nbad\src\lib.rs", 'pub fn broken( {' + $nl, $enc)
    $badOut = Join-Path $Work 'n-bad.json'
    & $bashExe $shCp -Path (ToPosix $Nbad) -Out (ToPosix $badOut) -IncrementalRuns 1 -WorkRoot (ToPosix (Join-Path $Work 'cp')) 2>&1 | Out-Null
    $badDoc = Get-Content $badOut -Raw | ConvertFrom-Json
    Assert-True ($badDoc.components[0].valid -eq $false -and $null -eq $badDoc.components[0].cold_total_s) 'N8 构建失败时不报数字（失败看起来很快，快看起来便宜）' "valid=$($badDoc.components[0].valid) cold=$($badDoc.components[0].cold_total_s)"
}

""
"== O. memory 的 bash 入口：裸 mode、去重、预算、拒绝 =="
if (-not $bashExe) {
    "  SKIP  O0 没有 bash，跳过 memory 入口检查"
    $skipped += 7
} else {
    $shMem = Join-Path $tools 'memory.sh'
    $Om = Join-Path $Work 'o-mem'
    New-Item -ItemType Directory $Om -Force | Out-Null

    & $bashExe $shMem init -Root (ToPosix $Om) | Out-Null
    Assert-True ($LASTEXITCODE -eq 0 -and (Test-Path (Join-Path $Om '.agent\memory\meta.json'))) 'O1 裸 mode 也能 init（不用写 -Mode）' "exit=$LASTEXITCODE"

    $o2 = @(& $bashExe $shMem note -Root (ToPosix $Om) -Kind pitfall -Title 'mtime 被保留会让 cargo 判未改动' -Detail 'Copy-Item 保时间戳' -Evidence 'cargo build | noop 56.9s' 2>&1)
    Assert-True (@($o2 | Where-Object { $_ -match 'recorded m' }).Count -eq 1) 'O2 bash note 落一条' (@($o2) -join ' / ')

    & $bashExe $shMem note -Root (ToPosix $Om) -Kind pitfall -Title 'mtime 被保留会让 cargo 判未改动' -Detail 'Copy-Item 保时间戳' -Evidence 'cargo build | noop 56.9s' 2>&1 | Out-Null
    $ol = [IO.File]::ReadAllText((Join-Path $Om '.agent\memory\log.jsonl'), $enc)
    Assert-True ((@($ol -split "`n" | Where-Object { $_.Trim() }).Count -eq 1)) 'O3 同一 claim 不叠加（只刷新时间）' "lines=$(@($ol -split "`n" | Where-Object { $_.Trim() }).Count)"

    & $bashExe $shMem note -Root (ToPosix $Om) -Kind decision -Title '无证据的决策' -Detail 'x' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'O4 bash 拒绝无证据条目' "exit=$LASTEXITCODE"

    & $bashExe $shMem note -Root (ToPosix $Om) -Kind fact -Title '外部路径' -Detail 'ok' -Evidence 'cat D:\Windows\win.ini | exit 0' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 1) 'O5 bash 拒绝工作区外路径的证据' "exit=$LASTEXITCODE"

    $o6 = @(& $bashExe $shMem brief -Root (ToPosix $Om) -MaxLines 6 2>&1)
    $o6txt = (@($o6) -join "`n")
    Assert-True ($o6txt -match '已截断') 'O6 brief 超预算时明说被截断（不静默丢内容）' $o6txt.Substring(0, [math]::Min(60, $o6txt.Length))

    & $bashExe $shMem audit -Root (ToPosix $Om) 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'O7 bash audit 干净' "exit=$LASTEXITCODE"
}

""
"== P. constraints 的 bash 入口：规则真的在跑，范围真的生效 =="
if (-not $bashExe) {
    "  SKIP  P0 没有 bash，跳过 constraints 入口检查"
    $skipped += 7
} else {
    $shCon = Join-Path $tools 'constraints.sh'
    $Pc = Join-Path $Work 'p-con'
    New-Item -ItemType Directory "$Pc\.agent" -Force | Out-Null
    & $bashExe $shCon init -Root (ToPosix $Pc) 2>&1 | Out-Null
    $p1 = @(& $bashExe $shCon list -Root (ToPosix $Pc) 2>&1)
    Assert-True (@($p1 | Where-Object { $_ -match 'no-test-deletion' }).Count -eq 1 -and @($p1).Count -eq 9) 'P1 八条默认规则 + 表头都在（main-tree-raw-delete 入表）' "rows=$(@($p1).Count)"

    $pd = Join-Path $Work 'p-diffs'; New-Item -ItemType Directory $pd -Force | Out-Null
    $nl = [char]10
    [IO.File]::WriteAllText("$pd\debug.patch", (@('--- a/crates/x/src/a.rs', '+++ b/crates/x/src/a.rs', '@@ -1,2 +1,3 @@', ' fn f() {', '+    println!("hi");', ' }') -join $nl) + $nl, $enc)
    $p2 = @(& $bashExe $shCon check -Root (ToPosix $Pc) -Diff (ToPosix "$pd\debug.patch") 2>&1)
    Assert-True ($LASTEXITCODE -eq 1 -and (@($p2) -join ' ') -match 'BLOCK \[no-debug-output\]') 'P2 调试输出被拦（exit 1）' (@($p2) -join ' / ')

    [IO.File]::WriteAllText("$pd\unsafe-ok.patch", (@('--- a/crates/x/src/a.rs', '+++ b/crates/x/src/a.rs', '@@ -1,2 +1,4 @@', ' fn f() {', '+    // SAFETY: 越界已在外面判过', '+    let x = unsafe { 1 };', ' }') -join $nl) + $nl, $enc)
    & $bashExe $shCon check -Root (ToPosix $Pc) -Diff (ToPosix "$pd\unsafe-ok.patch") 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'P3 有 // SAFETY: 时放行（companion 满足）' "exit=$LASTEXITCODE"

    [IO.File]::WriteAllText("$pd\unwrap.patch", (@('--- a/crates/x/src/a.rs', '+++ b/crates/x/src/a.rs', '@@ -1,2 +1,3 @@', ' fn f() {', '+    let v = g().unwrap();', ' }') -join $nl) + $nl, $enc)
    $p4 = @(& $bashExe $shCon check -Root (ToPosix $Pc) -Diff (ToPosix "$pd\unwrap.patch") 2>&1)
    Assert-True ($LASTEXITCODE -eq 0 -and (@($p4) -join ' ') -match 'WARN \[no-new-unwrap\]') 'P4 warn 只报不拦（exit 0）' (@($p4) -join ' / ')

    & $bashExe $shCon check -Root (ToPosix $Pc) -Diff (ToPosix "$pd\unsafe-ok.patch") -Allow 'unsafe-needs-safety-note' 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'P5 -Allow 显式放行可用' "exit=$LASTEXITCODE"

    # 这一条是回归测试：历史上的 bug 是"先 escape 再替换 **"，通配符变成字面量后
    # 所有按路径作用域的规则静默不触发——规则表看起来在，实际一条都没跑。
    $probeFile = Join-Path $Work 'p_glob_probe.py'
    [IO.File]::WriteAllText($probeFile, (@(
            'import sys',
            ("sys.path.insert(0, r'" + ('D:' + '\' + 'KF') + "\trit-inv\tools')"),
            'import constraints as c',
            "print(c.in_scope('crates/trit-orch/src/a/b.rs', 'crates/**/src/**'),",
            "      c.in_scope('tools/x.py', 'crates/**/src/**'))"
        ) -join $nl) + $nl, $enc)
    $probe = @(& $bashExe -c "python3 '$(ToPosix $probeFile)'" 2>&1)
    Assert-True ((@($probe) -join ' ') -match 'True False') 'P6 路径作用域真的匹配（** 未被 escape 成字面量）' (@($probe) -join ' ')

    [IO.File]::WriteAllText("$pd\outside.patch", (@('--- a/tools/x.py', '+++ b/tools/x.py', '@@ -1,1 +1,2 @@', ' print(1)', '+print(unsafe)') -join $nl) + $nl, $enc)
    & $bashExe $shCon check -Root (ToPosix $Pc) -Diff (ToPosix "$pd\outside.patch") 2>&1 | Out-Null
    Assert-True ($LASTEXITCODE -eq 0) 'P7 范围外的文件不误伤' "exit=$LASTEXITCODE"
}

""
