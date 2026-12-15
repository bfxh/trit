# 口令审计（PWAUDIT）M0–M2：设计与判据（2026-12-14）

> 一句话：不是「造一个破解器」，而是把「给定预算内能不能还原口令」做成**可复算的三值判定**——
> `Cracked` / `NotWithinBudget` / `Unknown`，并把「没跑完」和「破不了」永远分开。

## 0. 它接在哪条线上

主仓 `bfxh/trit` 的安全线已有三块存量：

- **网络面**：`docs/security/SECURITY-NET.md`（pcap → 双向流 → 三值弃权判决）、
  `docs/security/WSP-SHIELD.md`，以及 `crates/trit-wspace/examples/` 下的
  `ddos_shield` / `spam_redteam` / `dga_redteam` / `row_guard` / `adaptive_defense`。
- **逆向面**：`crates/trit-re`（18,294 行 / 217 测试）+ `docs/security/SECURITY-RE.md`。
- **端点与免疫面**：`trit-procscan`（2,624 行 / 33 测试）、`trit-fsguard`（309 行 / 12 测试）、
  `trit-immune`（21,268 行 / 283 测试）。

这三块回答的都是「这段流量 / 这个工件像不像攻击」。缺的一格是**口令面**：没有资产回答
「这套口令策略在当前预算下有多容易被还原」。PWAUDIT 只补这一格，不碰已经立过边界的东西。

## 1. 边界（先写不做）

**不做**

- **在线爆破 / 撞库 / 口令喷洒**：模块没有网络栈。输入里出现 URL、host、端口形态直接报错退出。
- **从系统里取凭据**：不读 SAM / LSASS / 浏览器口令库 / NTFS，不做内存抓取。输入只能是使用者自己给出的哈希清单文件。
- **针对第三方的清单**：输入必须带 `--i-own-this` 授权声明，声明文本与清单 `sha256` 一起进台账；无声明不跑、声明与清单对不上不跑。
- **慢哈希**（bcrypt / scrypt / argon2）：M0 不实现，一律 `Unknown`（`unsupported_kdf`），不假装「破不了」。
- **生成式猜测模型**（PassGAN 一类）：M0 不做，理由写在 §6。

**做**

离线、单机、可复算的口令强度审计：给定哈希清单 + 字典/规则/掩码 + 预算，回答「哪些口令在预算内可还原、哪些没跑完」。

## 2. 三值判定

| 值 | 含义 | 不许写成 |
|---|---|---|
| `Cracked` | 在预算内找到候选使 `H(候选) == 目标` | 「口令弱」（命中只说明这条规则覆盖到了，不说明强度分布） |
| `NotWithinBudget` | 预算耗尽，搜索按计划走完 | 「强口令」「破不了」 |
| `Unknown` | 算法/参数不在能力面内、输入坏、字典截断、没给预算 | 静默跳过，或折成 False |

纪律沿用主仓 `docs/security/SECURITY-RE.md` §3.1：`NotWithinBudget` 只承诺「本次预算内没找到」；
`Unknown` 不许被下游折成 False。

## 3. 模块划分（`crates/pwaudit/`）

```
crates/pwaudit/
  src/main.rs            # 审计主流程、预算、标定、调度、台账写出
  src/cli.rs             # 参数解析
  src/opt.rs             # 参数结构（含 --max-cost-ms / --budget-ms）
  src/sched.rs           # 毫秒预算调度：把总估计毫秒均分后换算成每目标尝试配额
  src/targets.rs         # 清单解析：一行文本 → Target（id / algo / 方案 / 估计耗时）
  src/verdict.rs         # 三值判定与单目标结果类型
  src/lib.rs             # 对外 API：audit(list, rules, budget) -> Verdict
  src/target/mod.rs      # 快哈希识别 + 摘要/十六进制入口 + 向量自校验
  src/target/hash.rs     # 零依赖 MD5 / MD4 / SHA-1 / SHA-256 / SHA-512
  src/kdf/mod.rs         # 慢哈希接入：Scheme / 成本单位 / 参数指纹
  src/kdf/calib.rs       # 标定：每族的 ns/单位，argon2 按 m 分档解「固定开销 + 单位成本」
  src/kdf/crypt7.rs      # crypt(3) 的 `$7$`（scrypt）：参数与标签小端打包，盐不编码
  src/kdf/blowfish.rs    # Blowfish + Eksblowfish（bcrypt 的 key schedule）
  src/kdf/blowfish_tables.rs # π 十六进制展开切出的 P/S 表（由脚本重算对账）
  src/kdf/bcrypt.rs      # bcrypt 的口令编码与 PHC 解析
  src/kdf/scrypt.rs      # scrypt（PBKDF2-HMAC-SHA256 → ROMix → PBKDF2）
  src/kdf/blake2b.rs     # BLAKE2b（argon2 的哈希核）
  src/kdf/argon2.rs      # Argon2 d / i / id 共用填充核（1.0 与 1.3 共用，差别在版本字与写入语义）
  src/kdf/argon2_phc.rs  # argon2 的 PHC 解析：认 `v=16`（1.0）与 `v=19`（1.3）
  src/kdf/pbkdf2.rs      # PBKDF2-HMAC：passlib / Django / LDAP 三种外壳（ab64 与带填充标准 base64）
  src/kdf/pbkdf2_tests.rs # PBKDF2 三套外壳的参考向量（pbkdf2.rs 拆出的单测）
  src/kdf/parse.rs       # 清单文本 → Scheme：PHC / mc3 串、Django/LDAP 外壳与 hex 摘要
  src/kdf/base64.rs      # bcrypt 字母表与 PHC 字母表两套 base64
  src/kdf/tests.rs       # 三族慢哈希的参考向量（Python ground truth）
  src/rules/mod.rs       # 候选生成（字典 / 变异 / 掩码）+ 顺序分发
  src/rules/order.rs     # 五种顺序：word / class / rank / score / feature
  src/rules/feature.rs   # 候选级特征打分（年份尾巴、常见数字、形态、重复串）
  src/rules/mask.rs      # 掩码槽位、空间上界、逐条枚举
  src/rules/score.rs     # 打分模型：块权重、词频、块定义
  src/rules/tests.rs     # 候选集合与顺序的单测
  src/rules/tests_score.rs # 打分模型与打分解析的单测
  src/metrics.rs         # 吞吐 / 单条耗时 p50·p90 / 规则贡献度
```

M0 落在本仓 workspace 成员 `crates/pwaudit/`；源码按上表拆分，每个 `.rs` 不超过模块预算门的 800 行。

各件职责：

1. **target/**：识别 `md5 / sha1 / sha256 / sha512 / ntlm`（按长度 + 自校验）→ `hash.rs` 的零依赖实现 → 用 NIST 测试向量自校验；识别失败给 `Unknown(unknown_algo)`，不猜。
1.1 **kdf/**（M2）：慢哈希走 PHC 串，参数全部从清单读，不从命令行猜。
   - 认 `$2a$ / $2b$ / $2y$`（bcrypt）、`$scrypt$ln=..,r=..,p=..$salt$tag`、`$7$`（crypt scrypt）、`$argon2id|i|d$v=16|v=19$m=..,t=..,p=..$salt$tag`、`$pbkdf2(-sha256|-sha512)?$<rounds>$<盐>$<标签>`（passlib 的 ab64 盐/标签，`+` 写成 `.`）、Django 的 `pbkdf2_sha256$<rounds>$<原文盐>$<标准 base64 标签>` / `pbkdf2_sha1$…`（标签带 `=` 填充）、LDAP 的 `{PBKDF2-SHA256|SHA512|SHA1}<rounds>$<ab64 盐>$<ab64 标签>`（`{PBKDF2}` 是 SHA-1）；
   - 外壳认 algo 列与串内 ident 对得上：大小写归一、`_` 当 `-`、去掉 `{}`；写通用族名 `pbkdf2` 也认，写别族（如 `bcrypt`）仍 `algo_hash_mismatch`；
   - 口径分开：`matches()` 只比字节（唯一判定入口）；`cost_units()` 与 `mem_bytes()` 只喂 ETA、闸门与内存预算，**不参与判定**；
   - 参数缺失/越界/族与串不符一律 `Unknown`，理由分别是 `unsupported_kdf` / `bad_input` / `algo_hash_mismatch` / `unsupported_param` / `unsupported_version`；
   - 单候选成本闸门 `--max-cost-ms`（0=不设）：超过就记 `Unknown(cost_over_cap)` 且 `tries=0`，不跑到一半再停。
2. **rules/**：候选生成，全部确定、可枚举、可算总数（`mod.rs` 管规则与顺序，`mask.rs` 管掩码，`score.rs` 管打分模型）。
   - 字典：本地词表按行读，UTF-8，去重保序；
   - 变异：大小写三档、后缀数字 `0..9999`、年份 `1900..2099`、leet 替换（`a→@4 e→3 i→1 o→0 s→$5`）、反转与重复；
   - 掩码：`?l/?u/?d/?s` 子集，**带显式空间上界**（默认 `--mask-max-space 10⁹`），算不出空间或超界直接拒绝，不悄悄截断；
   - 顺序：`--order word`（按词走完全部规则，旧口径）/ `--order class`（按规则类别铺开：字典变体 → 数字升序 → 年份降序 → 掩码）/ `--order rank`（在 `class` 上把尾巴按常见度分块：1/2/3 位数字 → 年份 → 符号类 → 四位数字 → 补零四位 → 掩码）/ `--order score`（按 `--score` 权重文件给 16 个块排序、`--freq` 给块内词排序）/ `--order feature`（逐候选特征打分后重排）。五者候选多重集合相同，只有命中前的猜测数不同（J7）；`rank` / `score` 的 `via` 会在年份与四位数字重叠处改归因。
   - `score` 的权重 = 块命中密度（命中数 / 块大小），由 `scripts/pwaudit_train.py` 只在合成明文上训练；词频 = 同一批明文的词命中次数。产物只有数字，不含明文；训练/评测按 seed 切开（1–5 训、6–10 评），不碰真实清单。空权重文件等价于 `rank`，已用同一 seed 的 `tries` 逐条核对。
   - 规则集：预设 `--preset dict|basic|full|wide`（纯字典 / +后缀数字 0..99 / +后缀数字 0..9999 与年份 / 再加符号后缀、符号+数字、补零四位），
     也可用 `--rules <path>` 外置：行式 `key = value`（`variants`、`digit_max`、`years`），
     不引第三方 TOML 解析器以保持零依赖；未知键 / 未知变体 / 重复变体 / 越界区间一律报错。
     展开型变体（`symbol` / `sep` / `pad4`）各自带固定 `width()`，候选总数仍可先算后跑。
3. **main.rs / sched.rs**：预算四件——`--budget-tries`、`--time-limit-ms`、`--budget-ms` 收敛为 `NotWithinBudget`（`budget_hit` 写清是 `tries` / `time` / `ms` 哪个先耗光，`space` 表示候选空间走完）；`--max-ram-mb` 在运行前按「清单 + 词表 + 规则文件 + 每线程 1 MiB + 每线程 KDF 峰值」估峰值，超限退出 3——内存不足是运行级拒绝，不伪装成 `NotWithinBudget`。KDF 峰值取清单里最大的一个方案的 `mem_bytes()`（argon2 的 `m` 就是兆级，不算进去会静默 OOM）。
   `--budget-ms B`（0=关）是**静态等估计毫秒配额**：先算每个会跑目标的单次估计耗时 `c_t`（慢哈希用 `kdf_calib` 的 `est_ms`；快哈希用实测单次 `matches` 的 `fast_try_ns`，只含哈希核、不含候选生成），设 N 为会跑的目标数（解析失败与被 `--max-cost-ms` 闸掉的不计），每目标配额 = `floor((B/N)/c_t)`，再以 `--budget-tries` 封顶。理由：若各目标命中位次同分布（先验 `p(第 k 次命中) ∝ 1/k`），总估计毫秒约束下的贪心最优是给每目标分**相等的估计毫秒**，不是相等的尝试次数——否则 25 000 轮的 PBKDF2 目标会把快哈希目标的预算一起拖没。台账 meta 记 `budget_ms` 与 `fast_try_ns`，配额可按 `budget_ms` + `kdf_calib` + `fast_try_ns` 复算；剩余份额不重分配（早命中、候选空间耗尽、闸门目标都会留下未用预算），与 tries 口径一样不承诺花满。
   慢哈希的成本用**每族实测标定**换算，成本单位分别是 bcrypt `2^cost`、scrypt `N·r·p`、argon2 `m·t`、pbkdf2 `rounds × 块数`。bcrypt / scrypt 跑两次标定实例取较快值，得到 `ns/单位`，估计 = 单位 × 系数；scrypt 的标定实例沿用目标自己的 `r`、`p`（访存形状一变，单位成本就变），只把 `ln` 压到 12 以内；pbkdf2 按 PRF（sha1 / sha256 / sha512）各量一次 1000 轮。
   argon2 不能这么算：一次调用要先按 `m` 分配并清零内存（64 MiB 就是 16k 次缺页），这块固定开销**与 `t` 无关**，用最小实例（`m=8`）外推会把它摊在单个单位上、把系数抬高一个量级。所以对清单里出现的每个 `m` 档量 `t=1` 与 `t=2` 两个点，解 `T1 = F + m·c`、`T2 = F + 2m·c`，得到 `F`（每次调用的固定毫秒）与 `c`（每单位纳秒），估计 = `F + m·t·c`。最多标 4 档，超出取最近档。
   标定结果写进台账 meta 的 `kdf_calib`（argon2 是一个按 `m` 排序的数组），任何人可据此复算 ETA。
   并行用 `--jobs N` **按目标分片**（一个目标只由一个线程跑完，结果按输入顺序落台账）：按候选分片会让 `tries` 随调度漂移、破坏 J2；按目标分片时 1 线程与 N 线程的目标行逐字段一致，已实测。
4. **metrics.rs**：`tries/s`、单目标耗时 p50/p90、命中按规则归因（哪条规则贡献了多少命中）。
5. **台账**：`audit.jsonl`，schema `pwaudit/1`，一行一目标：

```json
{"schema":"pwaudit/1","id":"u1","algo":"sha256","kdf":null,"family":"sha256","verdict":"cracked","found_sha256":"<sha256 of candidate>","length":8,"via":"rule:leet+digits","tries":123456,"elapsed_ms":42,"est_ms":0,"budget_hit":"tries"}
{"schema":"pwaudit/1","id":"u2","algo":"bcrypt","kdf":{"family":"bcrypt","cost":5},"family":"bcrypt","verdict":"cracked","found_sha256":"<sha256 of candidate>","length":7,"via":"dict","tries":3,"elapsed_ms":6,"est_ms":2.03,"budget_hit":null}
```

**不落明文口令**：只落命中候选的 `sha256` 与长度，要复核就自己重算。输入清单、授权声明、规则表各记一个 `sha256`，台账首行写齐。meta 行另记 `budget_ms` 与 `fast_try_ns`（未启用毫秒调度时为 0 / 0.000000）；目标行 `budget_hit="ms"` 表示被毫秒配额截停。

## 4. 判据（每条都能一条命令复算）

| # | 判据 | 口径 | 判红条件 |
|---|---|---|---|
| J1 | 三值纪律 | 合成用例四类：不在能力面的 KDF、坏输入、字典被截断、预算为 0 | 任一出 `False` / 冒充 `Cracked` 即红 |
| J2 | 可复算 | 同输入同参数重跑，`audit.jsonl` 除 `elapsed_ms` 外逐字节一致 | 任一字段漂移即红 |
| J3 | 命中率 | 合成语料 1000 条：规则覆盖内 ≥ 60%、覆盖外 ≤ 5% | 覆盖内 < 60% 判红；覆盖外「命中」> 5% 须写清是哪条规则泄漏 |
| J4 | 吞吐 | release、单线程 `tries/s`；给绝对值 **和** 同机对照（有 hashcat 就并排跑，没有就标「不可比」） | 只报「快」不给基线即红 |
| J5 | 隐私 | 台账无明文、无用户名/来源字段、无盘符路径 | 出现任一即红 |
| J6 | 护栏 | 输入含 URL/host、缺 `--i-own-this`、声明与清单 `sha256` 不符、掩码非法或空间超 `--mask-max-space` | 任一放行即红 |
| J8 | 慢哈希成本口径 | `--max-cost-ms` 前后各跑一次同清单；台账 `est_ms` 与 `elapsed_ms/tries` 对账；`cost_over_cap` 必须 `tries=0` | 估算与实测差一个数量级以上、或超闸门仍被跑、或闸门关掉时不得拒绝 |
| J9 | 慢哈希可复算 | `scripts/pwaudit_replay.py --targets` 用另一套实现（pycryptodome bcrypt / hashlib.scrypt / argon2-cffi）重算标签；篡改明文必须判红 | 任一条"自己说自己对"、或缺库时静默通过 |
| J10 | PHC 参数不猜 | 清单只给算法名不给 PHC 串（如 `bcrypt` + 十六进制）必须 `Unknown(unsupported_kdf)`；族与串不符必须 `algo_hash_mismatch` | 任一处按默认参数硬跑 |
| J7 | 排序不增删候选 | 同规则集下 `word` / `class` / `rank` / `score` / `feature` 的候选多重集合完全相同；台账命中结果（`id/verdict/found_sha256/length`）逐条一致 | 任一候选缺失或多出、或恢复结果不同即红 |

J7 附注（`rank` 引入）：`via` 是归因标签，不是恢复结果。一个候选可同时属于两个规则族（`w1990` 既是四位数字、也是年份），块的先后变了，先命中的族就换了标签。实测 `classic` 168 条、`wide` 74 条由 `rule:digits` 改标 `rule:year`，`found_sha256` 全部不变；这类差异必须逐条可数、可解释，不允许出现无法归因的 `via` 漂移。

负结果留档：M0 若「字典 + 规则」命中率不高于纯字典，就按负结果入册，不靠加规则凑数。

## 5. 复算

```powershell
# 1. 造合成语料（已知口令，只用于评测）
python -X utf8 scripts/pwaudit_corpus.py --n 1000 --out out/corpus1k.jsonl --plain out/plain1k.jsonl

# 2. 跑审计（--i-own-this 必填）
cargo build --release
.\target\release\pwaudit.exe --targets out\corpus1k.jsonl --dict out\demo.dict --preset full --order class --jobs 4 `
  --budget-tries 5000000 --time-limit-ms 600000 --max-ram-mb 512 `
  --i-own-this "自建合成语料，用于本仓评测" --out out\audit.1k.jsonl

# 3. 台账复核：逐条重算判定与 sha256
python -X utf8 scripts/pwaudit_replay.py out/audit.1k.jsonl --plain out/plain1k.jsonl

# 4. 负结果对照：纯字典 vs 字典+规则
python -X utf8 scripts/pwaudit_compare.py out/audit.dict.jsonl out/audit.1k.jsonl

# 5. 慢哈希（M2）：清单里直接放 PHC 串，成本闸门与台账字段一起验
cargo build --release -p pwaudit
./target/release/pwaudit --targets out/slow.tsv --dict out/demo.dict --order class \
  --budget-tries 1000 --max-cost-ms 5 \
  --i-own-this "自建合成语料，用于本仓评测" --out out/audit.slow.jsonl
python -X utf8 scripts/pwaudit_replay.py out/audit.slow.jsonl --plain out/slow.plain.jsonl --targets out/slow.tsv

# 6. Blowfish 表 = π 的十六进制展开：脚本重算后逐字对账
python -X utf8 scripts/pwaudit_pi_tables.py

# 7. 毫秒预算调度：总估计毫秒 B 均分给每个会跑的目标（配额 = floor((B/N)/c_t)）
./target/release/pwaudit --targets out/mixed.tsv --dict out/demo.dict --preset dict \
  --budget-ms 600 --i-own-this "自建合成语料，用于本仓评测" --out out/audit.sched.jsonl
```

M0 实测读数与逐条证据见 [`PWAUDIT-READINGS.md`](PWAUDIT-READINGS.md)。

## 6. 未证栏

- **未在真实口令集上评测**（也不该有）：合成语料的分布不代表任何真实人群，命中率只能读作「这套规则在这个语料上」。
- **未实现 GPU 核**：M0 只有 CPU；与外部工具的对比只在 CPU 上成立。
- **慢哈希的覆盖边界**：只做 bcrypt(`$2a/$2b/$2y`) / scrypt（两种写法：`$scrypt$` 的 PHC 形式与 crypt(3) 的 `$7$`）/ argon2(d/i/id，v=16 与 v=19 两个版本) / PBKDF2-HMAC（passlib 三 ident §10.24；Django 的 `pbkdf2_sha256$…` / `pbkdf2_sha1$…` 与 LDAP 的 `{PBKDF2-SHA256|SHA512|SHA1|}` 外壳 §10.25）。**不做**：`$6$`（sha512crypt）等其它 crypt(3) 变体、`$md5crypt$`/`{SSHA}` 等 LDAP/Unix 其它方案——遇到就 `Unknown`，不猜参数。
- **慢哈希没有候选级并行**：一个目标一个线程；`--jobs` 的多线程加速靠清单条数。bcrypt/argon2 本身可并行（lane 级、块级），但会改变 `tries` 与耗时口径，暂不做。
- **标定是这台机器的数**：`kdf_calib` 随时钟、内存带宽与编译器版本漂移，只用于 ETA 与闸门，不参与判定；换机器必须重新标定（跑一次审计即可）。
- **成本是粗粒度单位**：`2^cost` / `N·r·p` / `m·t` 只是同族可比的"工作量"，跨族不可比（bcrypt 一个单位比 scrypt 一个单位便宜得多），所以只用同族标定系数换算 ETA，不做跨算法强度结论。
- **模型排序的边界**：只允许在公开/合成语料上训练与评测，只对确定性规则已生成的候选做**排序**，不生成新候选、不接真实清单。已落地的 `score` 是**块权重 + 词频**的线性排序（`--score` / `--freq`），`rank` 不含任何参数；`feature` 是逐候选特征打分，但 v1 实测**不如** `rank`（中位 42.5k vs 17.1k 次，`PWAUDIT-READINGS.md` §10.10），只作可复现对照、不作默认；候选数上限 800 万，且全量序列在起线程前**只算一次**、所有目标共用（wide 预设 2.0s / 416MB，与目标数无关，§10.11）。
- **数字后缀层序（§10.13）**：`score` 的 0–9 与 10–99 两层按公开口令频次降序排（`rules/digit_order.rs`，只改顺序、不增删候选）。实测 p75 −32%、p90 −36%（目标集由数字后缀主导时中位 −45%），代价是低频后缀更靠后，p75 在另一套目标上基本持平。
- **预算口径（§10.22）**：`--budget-tries` 是每目标上限，400 目标 200 万 = 8 亿总额；全体共用 200 万时覆盖 2.0%，要 7.6 亿才到 50%。增量 pp 都是每目标口径。
- **毫秒预算调度（§10.26）**：`--budget-ms` 只做静态等估计毫秒配额（`floor((B/N)/c_t)`，剩余不重分配，也不建模各目标不同的命中位次先验）；`p(k)∝1/k` 下等份额是「各目标同分布」时的贪心最优，跨分布仍是启发式。快哈希 `fast_try_ns` 只量 `matches` 哈希核（混合语料实测含候选生成约 350 ns/try，比核的 274 ns 慢约 1.3×），慢哈希 `kdf_calib` 每次运行重标有噪声；与 `--time-limit-ms` 同属运行时预算，不承诺 J2 逐字节复现（配额可按台账 meta 的 `budget_ms` / `kdf_calib` / `fast_try_ns` 复算）。合成混合语料 5 seed：B=600 命中 0 → 9、B=2000 命中 4 → 11（§10.26）。
- **词+词（§10.21，成本墙）**：留出片 40.7% 是两词拼接，但 max(rank) 中位数 23 200，K×K 交叉在 200 万空间只捞 0.72pp、900 万捞 3.84pp。覆盖率天花板 ~50% 是结构性的。
- **键盘走位（§10.20，判负）**：194 条走位候选（行/列/对角/小键盘线的 4 字符以上子串）在留出片命中 0；那 571 条非日期数字串也不是走位（回文 53、每位重复 42、三连 106、其它 370，等差只有 3 条）。不立项。
- **日期块（§10.19）**：规则文件 `dates = on`（`scripts/pwaudit_dates.rules`）打开纯数字生日（`DDMMYYYY`/`YYYYMMDD`/`DDMMYY`，1900–2099，热区年份优先），空间 219 147 条；281 条真日期口令定向评测 0% → 91.1%，折算等权覆盖 +0.6pp；美式 MMDDYYYY 试过收益为零已回退，但 `class`/`rank` 顺序里走不到、只有 `score` 给权重才吃得到，且会挤掉数字尾巴目标（p90 205 258 → 418 641）。`pwaudit_train.py` 补了 `date` 族（§10.23）：按密度训出的权重 0.000256 排在 `d1` 之后，200 万预算吃不到，250 万才吃到 256/852。
- **覆盖优先词典（§10.18）**：`scripts/pwaudit_dict.py` 把「词干频次 + google 20k + 公开姓名/姓氏/影视表」拼成 173 050 词的 `.dict`（manifest 记每段条数与 sha256）。配 `--preset basic --budget-tries 2000000` 跑出 52.0% 的预算内命中率；换词表不涉及 J7，但跨词表只能比命中率、不能比 tries。
- **拼词块判负（§10.17）**：把前 K 个词的两两拼接当词表项量过。K=200/500 时整体命中率 25.0%/22.0%（对照 24.0%），只看词+词口令是 2.0%/6.0%；要覆盖多数词+词需要 K≈5 000（25M 空间），200 万预算吃不到。拼词是「拿尾部目标换词+词目标」，净额取决于 K 与预算之比，暂不立项。
- **预算内覆盖率（§10.16）**：`scripts/pwaudit_coverage.py` 从留出片等权抽目标（不在候选空间里的也算没命中）。等权口径下大词表把覆盖从 24.0% 抬到 52.0%（200 万预算即吃到，天花板是词表不是预算），代价是同一份 400 目标命中 396 → 338、p75 4.4×。覆盖与已覆盖目标的速度是同一件事的两面。
- **覆盖率与预算是同一根杠杆（§10.15）**：`basic` 静态覆盖 25.3%，未覆盖里 53% 是词表外单词、22% 是词+词。并入 zxcvbn 公开频率表（173 050 词）后静态覆盖 52.2%，但空间涨到 18.5M，固定 200 万预算下同一份 400 目标命中 396 → 338、p75 差 4.4×——静态覆盖率不能单独当指标，后续口径改为「预算内覆盖率」。
- **词表裁剪判负（§10.14）**：按公开口令词干频次裁剪/重排词表不采用。同规模只换顺序中位 18 280 → 18 667（变差）；裁到 10 000 词中位 −40%，但命中 396 → 298。默认仍是全量 19 404 词。`basic` 静态覆盖 25.3%，下一步是覆盖率不是排序。
- **公开分布上的重排收益（§10.12）**：zxcvbn 频次表 + google 20k 词表下，`rank` 相对 `word` 34×（中位 18.2k vs 623k），`score` 的中位与 `rank` 持平但 p75 快 3.0×（59.0k vs 176.5k）——收益全部落在数字后缀块内部（170 个 `rule:digits` 目标从 178k 压到 59k），字典块本来就排在最前。`feature` 在这份语料上是 `rank` 的 93×，第二次判负。
- **重排收益也在合成语料上量过**：13.32×（`class`）/ 23.4×（`rank`，对比 `word`）/ 3.92×（`score`，对比 `class`，多 seed 中位）都来自「12–184 个词 + 窄后缀」的构造，真实词表分布下会摊薄；`score` 的权重还是用同一生成器训练出来的，属于同分布留出，不是跨分布泛化。没有真实语料可量，也不该去找。
- **`wide` 语料仍是合成的**：184 个通用词、12 种风格、`--skew` 只是粗频率模型；它能让「规则缺口」暴露得更准，但不构成分布拟合。
- **规则集只到 M0 手写集合**：未做大规模搜索/调参，规则贡献度读数只作诊断，不作强度结论。
- **并行只到目标级**：候选级并行没做（会让 `tries` 随调度漂移、破坏 J2）；`--jobs` 的加速比受清单条数与单条耗时分布限制。
- **内存预算按输入估峰值**：不做运行中 RSS 采样，峰值主要由清单 / 词表规模与线程数决定。
- **未与 hashcat 并排**：本机未装，J4 只有绝对值，按判据标「不可比」。

## 7. 与主仓边界的对齐

- 不做攻击反制、不做真人定位 —— 沿用主仓 `docs/security/WSP-SHIELD.md` 立过的边界。
- 「未命中」不等于「不存在」 —— 沿用主仓 `docs/security/SECURITY-RE.md` §3.1 的三值语义。
- 台账可复算、`sha256` 主键、逐条证据 —— 沿用 `trit-re` 的台账口径。
- 不针对第三方、不联网、不取凭据 —— 本模块自己加的三条，写进 J6 判据，不靠自觉。

