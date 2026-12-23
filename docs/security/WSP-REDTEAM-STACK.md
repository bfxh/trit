# trit 容器栈红队：结构化攻击读数（2026-11-14）

> 状态：**已收口（2026-12-23，第六十轮 R252–R255）**。当前攻击面扫描到此为止，MCP HTTP 请求/响应/连接生命周期及此前各公开入口边界均已覆盖；本文件保留为历史读数与回归索引，不再维护下一轮候选清单。后续只有用户给出具体新问题或新证据时，才对对应点补一条单点记录。

攻击对象是**本仓自己的软件**（授权红队）。方法不是随机 fuzz，而是**带着解析器的
逆向知识构造结构化恶意输入**：所有容器尾部校验和都是无密钥 FNV-1a，攻击者可以
自行计算 ⇒ 「校验和合法但内容恶意」是基线攻击假设。攻击套件固定在
`crates/trit-wspace/tests/redteam.rs` + `tests/redteam_round2.rs` + `tests/redteam_round3.rs` + `tests/redteam_round4.rs` + `tests/redteam_round5.rs` + `tests/redteam_round6.rs` + `tests/redteam_round7.rs` + `tests/redteam_round8.rs` + `tests/redteam_round9.rs` + `tests/redteam_round10.rs` + `tests/redteam_round11.rs` + `tests/redteam_round12.rs` + `tests/redteam_round13.rs` + `tests/redteam_round13_cli.rs` + `tests/redteam_round14.rs` + `tests/redteam_round15.rs` + `tests/redteam_round16.rs` + `tests/redteam_round17.rs` + `tests/redteam_round18.rs` + `tests/redteam_round19.rs` + `tests/redteam_round20.rs` + `tests/redteam_round21.rs`（共 91 条，CI 常跑），每条对应下面一个发现。

## 发现与修复（同 PR 修复）

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R1 | **WSP2 行数分配炸弹**：`from_wsp2` 在校验和之后直接 `Vec::with_capacity(rows)`，rows 取自容器头（u32）。15 字节的 `rows=u32::MAX` 文件让 64 位平台试图分配 ~16GB ⇒ `handle_alloc_error` abort | 高（DoS） | 15 B | 分配前护栏：`rows × 4` ≤ 剩余字节（每行至少 4 B scale），否则 `Wire` 错误 |
| R2 | **WSP3 声明长度炸弹**：`from_wsp3` 把头部 `raw_len`（u64）直通 `rle_decode` 的 `with_capacity`。13 字节文件声明 2^40 ⇒ TB 级分配 abort | 高（DoS） | 13 B | 护栏：`raw_len ≤ 压缩数据 × 130`（PackBits 理论最大展开率），超出报「解压上界」 |
| R3 | **WSP4 符号数炸弹**：`huffman_decode` 的 `with_capacity(raw_len)` 同型。266 字节（256 码长表 + 头）声明 2^40 符号 ⇒ abort | 高（DoS） | 266 B | 护栏：每个符号至少 1 bit ⇒ `raw_len ≤ 位流字节 × 8` |
| R4 | **WSPM blob 偏移溢出**：`start + len`（均取自 entry，u64）在 usize 上直接相加——debug 构建溢出 panic，release 回绕后可能落到错误区间 | 中 | 修改 8 字节 | `u64::checked_add` 后再与 `payload_end` 比较，溢出显式报错 |
| R5 | **manifest 路径穿越读**：`pack-model` / `export-gguf` / `export-safetensors-dir` 对清单 `tensors[].file` 直接 `Path::join`——`Path::join` 遇绝对路径直接覆盖前缀，`../` 也能走出目录 ⇒ 攻击者给的清单能让打包命令把**任意文件**打进容器 | 中（信息泄露） | 改 1 个 JSON 字段 | 新增 `cli/safe_path.rs`：只接受清单目录内的普通相对路径（拒绝绝对路径/`..`/空串），三个读取点统一接入 |
| R6 | 解析器里残留的 `expect`（截断场景）逐一复核：均在长度前置检查之后（`bytes.len() < HEADER+8` 等），不可达 ⇒ 记录在案，不改 | 信息 | — | 无 |

未改的近似点（已自然安全）：`rle_decode` 逐条 `checked_add` + 超长即断；
`huffman_decode` 位流 `bits.get(pos/8)` 显式截断错误；`canonical_codes` Kraft
不等式校验在解码侧拦截恶意码表；`wspm` 的 `count.min(1024)` 限制 capacity、
`bias_ref` 自引用/越界/重复名/零形状在 blob 解码前拒绝。

## 攻击者模型与边界

- **在范围内**：能投递容器/清单文件给 trit CLI 或库的攻击者（供应链投毒、
  下载的模型包、共享目录）；目标是崩溃（DoS）、OOM abort、越界读、把本地
  文件走私进容器。
- **不在范围内**：内存安全（全仓 `#![forbid(unsafe_code)]`，无 unsafe ⇒ 无
  RCE 级原语）；密码学校验和绕过（FNV 本来就不是抗篡改承诺，防篡改走审计
  哈希链，见 `docs/audit` 相关文档）；有密钥场景的对抗。

## 复算

```bash
cargo test -p trit-wspace --test redteam
```

修复前用同一文件可在 Windows 上复现 abort（R1/R2/R3 在 Linux overcommit 下
表现为分配成功后优雅报错或慢速 OOM，平台差异本身也是读数的一部分）。

## 范围边界与收口说明

第六十轮（R252–R255）后本栈红队收口，以上发现均已有回归测试与变异锚点，MCP HTTP 与其余公开入口边界不再拆成新轮次：

- 模型侧（比特翻转攻击三值工件）见 `docs/security/WSP-REDTEAM-MODEL.md`；
- 审计日志的篡改/重放已有哈希链与重放测试覆盖；
- 写锁是 advisory（`docs/research/WSP-WRITE-LOCK.md`），本地多用户场景不在威胁模型内。

## 第二轮补挖（2026-12-18）

同一攻击模型（投递恶意容器 / 索引 / 分片 / JSON 给 CLI 或库）下继续对解析器做
算术与分配审计，新增 6 个发现，全部已修并固化为 `tests/redteam_round2.rs` 的 R7–R12
（总数 9 → 15）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R7 | **WSP4 码长 32 移位溢出**：`canonical_codes` 用 `u32` 执行 `>> len` / `<<= len`；单个码长 32 的 270 字节容器在 debug 下移位溢出 panic，release 下移位被掩码成 0，绕过 Kraft 校验 | 中（debug DoS / release 校验绕过） | 270 B | 码字计算改用 `u64`，保留 Kraft 上界检查后再 `u32::try_from` |
| R8 | **WSP2 索引 JSON 偏移溢出**：`from_json` 校验 row_block 时 `trits_offset + first` 裸加，`usize::MAX` 附近的偏移可触发 debug 溢出 panic | 中（DoS） | 1 个索引 JSON | 改为 `checked_add` + 结构化 `Wire` 错误 |
| R9 | **分片 header `count` 分配炸弹**：`parse_shard` 直接 `Vec::with_capacity(count)`，count 取自不可信 header；`count=usize::MAX` 触发 capacity overflow abort | 高（DoS） | 1 行 JSON | 预分配封顶 `count.min(1024)`，实际条目数仍由 `entries.len() == count` 精确核对 |
| R10 | **分片 `oracle_parent + 1` 溢出**：父分片号接近 `usize::MAX` 时裸加 panic | 中（DoS） | 1 行 JSON | 改为 `checked_add(1)` 比较 |
| R11 | **CLI `task-scale --block-size 0` 除零**：`cols.div_ceil(block_size)` 在参数校验前执行；MCP 同路径补防御（schema 已限制 `minimum: 1`） | 中（DoS） | 1 条命令 | `cols.div_ceil(block_size.max(1))` 避免展示总数计算除零；0 仍由 `scale_task_blocks` 拒绝（MCP schema 已限制 minimum 1） |
| R12 | **JSON 三值数字截断**：`row_trits` 把任意 `i64` 直接 `as i8`，`257` 被接受为 `+1` 混入验证集 | 中（语义/校验绕过） | 1 个 oracle JSON | 先 `i8::try_from` 再 `Trit::from_i8`，越界返回 `Wire` 错误 |

## 第三轮补挖（2026-12-18）

本轮沿「不可信容器 / JSON / MCP 参数」面审计分配放大与状态不变量，新增 6 个发现，
全部已修并固化为 `tests/redteam_round3.rs` 的 R13–R18（总数 15 → 21）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R13 | **分类混淆矩阵平方分配放大**：`eval::evaluate` / `wire::classification_value` 把输出维度当类别数并分配 `classes × classes`；1025 类只需 1025×1 小网络 + 单样本 oracle，却尝试分配 ~8MB，放大到 3 万类时 ~7.2GB ⇒ OOM abort | 高（DoS） | ~1MB WSP1 + 小 oracle | 类别数上限 1024，超出返回 `Wire` 错误 |
| R14 | **采样数无上限分配**：`behavior_set` / `Oracle::sampled_behavior` 对 `samples` 直接 `Vec::with_capacity(samples)`，`usize::MAX` 触发 capacity overflow panic | 高（DoS） | 1 个 CLI `--keep-samples` / MCP 参数 | 采样数上限 65_536，超出返回 `Wire` 错误；两处入口共用同一上限 |
| R15 | **manifest 条数合计溢出**：`ShardManifest::verify_texts` 对来自 JSON 的分片 `count` 裸加 `total += item.count`，两片 `count=usize::MAX` 与 `1` 在 digest 匹配时触发 debug 溢出 panic（MCP `wsp_audit_shards` 直接可打） | 中（DoS） | 1 个 manifest JSON | 改为 `checked_add` + `Audit` 错误 |
| R16 | **MCP `wsp_shard` 分页溢出**：`start + limit` 裸加；`start=1`、`limit=usize::MAX` 在只有 1 片时触发 debug 溢出 panic | 中（DoS） | 1 次 MCP 调用 | 改为 `start.saturating_add(limit).min(total)` |
| R17 | **检查点计数溢出**：`checkpoint_from_value` 不校验 `applied/rolled_back/skipped/behavior_checked` 与 `entries` 的一致性，伪造 `applied=usize::MAX` 后 MCP/CLI 续放时 `applied += 1` debug 溢出 panic | 中（DoS） | 1 个 checkpoint JSON | 校验「已应用 + 已回滚 + 跳过 == entries」且 `behavior_checked <= entries`；重放计数改用 `checked_add` 返回 `Audit` 错误 |
| R18 | **检查点越过分片数被接受**：MCP `wsp_audit_shards` 只在下一片才用 checkpoint 的 head/seq 校验，`shard > 分片数` 时循环跳过全部分片仍返回 `valid: true` 与伪造 `entries` | 中（审计结果伪造） | 1 个 checkpoint JSON | 新增 `checkpoint_guard::verify`：校验 `shard <= 分片数`，重算前缀并核对 `shard_count` / `entries` / `head`，不一致返回 `valid: false` |


## 第四轮补挖（2026-12-18）

本轮沿「审计状态伪造、库输入 panic、递归/分配放大与 CLI/库边界」审计，新增 7 个发现，
全部已修并固化为 `tests/redteam_round4.rs` 的 R19–R25（总数 21 → 28）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R19 | **检查点状态与分片前缀未绑定**：R18 后仍只核对 `shard/entries/head`，检查点里的 `artifact` 校验和、`oracles` 有效表与 `applied/rolled_back/skipped/behavior_checked` 可任意伪造；`shard == 分片数` 时 MCP 直接返回 `valid: true` 与伪造的 `final_checksum` | 中（审计结果伪造） | 1 个 checkpoint JSON | 新增 `shard::verify_checkpoint`：重算前缀链，核对最后一条 `entry.after` 与 `artifact` 校验和、有效 oracle 表、四类计数及 `shard=0` 空状态；MCP 与 CLI 共用该入口（原内联校验删除） |
| R20 | **domain oracle 先分配后校验表**：`oracle_from_value` 的 boolean/ternary 分支先用 `2^vars`/`3^vars` 构造整张 `Oracle`（vars=20 约 100MB 含克隆），之后才检查 `table` 长度与字符；36 B JSON 即可触发大分配，检查点 `oracles` 数组可重复放大 | 高（DoS） | ~36 B JSON | 先校验 `vars` 域上限、计算期望长度并核对 `table.chars()`，通过后才逐项分配输入/输出，且不再复制第二份 inputs；输入字典序保持不变 |
| R21 | **`GaugeRule::parse` 递归无深度上限**：`seq (` 嵌套文本递归下降直接吃栈，深层输入可栈溢出；`GaugeRule::Display` / `patch` 同型 | 中（DoS） | ~KB 级规则文本 | 解析器带深度参数，`MAX_RULE_DEPTH = 128` 超限返回 `Parse` 错误 |
| R22 | **`normalize_rule` 左深 `Seq` 链 + 规则表无上限**：`normalize_rules` 将两两交换规则左折叠成数万层深 `Seq`，`apply`/`patch`/`Display`/drop 递归栈溢出；每次 `rule.apply` 还做大网 checksum，构造小网即可放大 CPU | 中/高（DoS） | 小 WSP1 网络 | 改为平衡折叠（迭代成对合并，深度对数级）；`normalize_rules` 加 `MAX_NORMALIZE_RULES = 65_536`；内部规则应用走无 Journal 的 `apply_edits_only`，`normalize` 逐条应用避免深树 |
| R23 | **GPTQ `bits` 断言 panic**：`quantize_grouped_bits` 对公共 API 的 `bits` 直接 `assert!((2..=8))`，不可信 bits 触发 panic 而非返回错误 | 中（库 DoS） | 1 次库调用 | 改为返回 `Error::Wire` 并带实际 bits |
| R24 | **CLI 非 UTF-8 参数 panic**：`std::env::args()` 遇非法 UTF-8 字节直接 panic；Linux 上传入 `0xff` 参数即可触发（退出码 101） | 低/中（CLI DoS） | 1 条命令参数 | 新增 `cli/args_utf8.rs` 用 `args_os` + `into_string` 收集参数；失败按正常 `FAIL` 退出码 1 返回 |
| R25 | **`Weights::to_layer_with_bias` 形状未校验即切片**：公共结构体字段可构造 `values.len() < rows*cols`，随后切片 panic；`rows*cols` 裸乘溢出 | 中（库 DoS） | 1 次库调用 | 先拒绝零维、`checked_mul` 计算面积并核对 `values.len()`，再构造 `Layer`；新增空维/溢出/短数组回归 |

## 第五轮补挖（2026-12-18）

本轮沿「权重程序协议、库输入 panic 与递归/分配放大」审计，新增 3 个发现，
全部已修并固化为 `tests/redteam_round5.rs` 的 R26–R28（总数 28 → 31）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R26 | **`LowRankGate` 重复 rows/cols 放大 Edit 向量**：`apply` 按 `rows.len() * cols.len()` 做 `Vec::with_capacity` 并生成整份 Edit 列表；1×1 小网上传两个各 10 万项的重复索引向量即可请求超大分配（OOM abort）与 10^10 次重复写入，尽管重复坐标写入同一 `to` 幂等 | 高（库 DoS） | 1 次库调用（两个小 Vec） | 用 `HashSet` 对 rows/cols 去重并逐项校验越界，所有校验通过后按去重坐标直接 `Layer::set_trit` 写入；保持 Lean `gateTritEdits` 的幂等重复语义，不再构造 `rows×cols` 的 Edit 向量与重复写入 |
| R27 | **`Layer::with_scales` / `Layer::zeros` 面积裸乘溢出**：公共构造入口 `rows * cols` 未检查；如 `2 × (usize::MAX/2+1)` 在 debug 下乘法溢出 panic，`zeros` 还可能在检查前按溢出/超大面积分配 | 中（库 DoS） | 1 次库调用 | 两处统一 `checked_mul` 计算面积，溢出返回 `Error::Wire`；形状核对照使用校验后的面积 |
| R28 | **手工构造深 `Seq` 绕过解析深度上限**：`GaugeRule::parse` 已有 `MAX_RULE_DEPTH = 128`，但公共 enum 可手工构造任意深 `Seq` 再交给 `patch`/`check`/`apply` 或 `WeightProgram::digest`；`patch` 递归与 `hash_rule` 递归直接吃栈 | 中（库 DoS） | 1 次库调用（手工链） | `GaugeRule::patch` 入口加迭代深度检查复用 `MAX_RULE_DEPTH`（超限返回 `Parse`）；`weight_program::digest::hash_rule` 改显式栈前序遍历，保持摘要字节序不变；新增 130 层手工 `Seq` 回归（`apply_program` 拒绝且不改网、`digest` 不递归） |

## 第六轮补挖（2026-12-18）

本轮沿「脚本事务语义与错误路径」审计，新增 1 个发现，已修并固化为
`tests/redteam_round6.rs` 的 R29（总数 31 → 32）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R29 | **原子脚本遇子步骤 `Err` 不回滚**：`Script::run` 的原子序列先克隆快照，但循环内 `step.run(net, oracle)?` 在子步骤返回 `Err` 时直接 `?` 逃逸，快照被丢弃；前序步骤对 `net` 的修改留在调用方，违反原子序列「任一步失败恢复原样」契约（如 step1 合法改 bias、step2 越界补丁返回 `Err`，调用方看到 `Err` 但网络已被改） | 中（事务语义破坏） | 1 个脚本 JSON / 库调用 | 循环内显式匹配 `Err`：若 `atomic` 则把快照写回 `net` 再返回错误；非原子保持部分执行语义；同步更新 `WSPProgram.lean` 模型/定理与 `script_sequence_atomic_error_rolls_back` 向量；新增 `redteam_round6.rs` 回归 |

## 第七轮补挖（2026-12-18）

本轮沿「公共 enum 手工深树导致递归 trait / 格式化 / 线格式吃栈」审计，新增 2 个发现，
全部已修并固化为 `tests/redteam_round7.rs` 的 R30–R31（总数 32 → 34）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R30 | **手工深 `GaugeRule::Seq` 的派生 trait 吃栈**：R28 只堵住了 `patch` / `hash_rule` 的递归入口，但 `GaugeRule` 的 `#[derive(Clone, Debug, PartialEq)]`、`Display` 与递归 `Drop` 在公共 enum 被手工构造极深 `Seq` 时仍会逐层递归，格式化 / 克隆 / 比较 / 析构任一项都可栈溢出 | 中（库 DoS） | 1 次库调用（手工链） | 拆分 `gauge/rule_traits.rs`：`Display`、`Debug`、`Clone`、`PartialEq` 与 `Drop` 全部改显式栈迭代（`Drop` 用 `mem::replace` 拆子节点）；新增 50 000 层深树回归覆盖格式化、相等、克隆与析构 |
| R31 | **手工深 `Script` / 深 JSON 脚本吃栈**：`Script` 的派生 trait、`Debug` / `Drop` 与 `wire` 的 `script_to_value` / `script_from_value` / `script_report_to_value` 递归；手工构造深 `when` 或深嵌套 JSON 可绕过解析在运行、序列化或析构时栈溢出，且 `Script::run` 本身无深度守卫 | 中（库 DoS） | 1 次库调用 / 1 个 JSON | 新增 `program/traits.rs`：`MAX_SCRIPT_DEPTH = 128`，`Script::run` 入口迭代检查深度并报「嵌套超过上限」；`Clone` / `PartialEq` / `Drop` 迭代化，`Debug` 按深度截断，`ScriptReport::failed` 迭代化；`wire/compose/script.rs` 拆出脚本线格式，`script_to_value` / `script_report_to_value` 迭代构造、`script_from_value` 带同一深度守卫；新增深 `Script` 与 140 层 JSON 脚本回归 |

## 第八轮补挖（2026-12-19）

本轮沿「手工索引绕过、计划复核与多块读取的二次方放大」审计，新增 3 个发现，
全部已修并固化为 `tests/redteam_round8.rs` 的 R32–R34（总数 34 → 37）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R32 | **手工构造 `BlockIndex` 绕过几何校验进入读路径 panic**：`BlockIndex` / `LayerIndex` / `RowBlock` 字段全公开，几何校验只在 `from_json` 调用；手工构造 `rows=usize::MAX, cols=usize::MAX` 后调用 `read_rows` / `read_rows_io` 会在 `Vec::with_capacity(rows.saturating_mul(info.cols))` 触发容量溢出 panic，流式路径亦有多处未校验偏移运算 | 高（库 DoS） | 1 次库调用（手工结构体） | 新增 `wsp2/read_guard.rs`，`BlockIndex::layer()` 在取层前统一重跑本层几何校验 `geom::check_layer`（溢出 / 越界 / 行块覆盖），切片与流式读入口全部走该守卫并返回 `Error::Wire` |
| R33 | **`verify_plan` 重复步骤检查 O(n²)**：`seen` 用 `Vec::contains` 线性扫描，宽浅网 + 大量步骤的伪造计划在输入 O(n) 下产生 O(n²) 比较 CPU 放大 | 中（CPU 放大） | 1 个伪造计划 JSON | 把 `compile_patch` / `verify_plan` 拆到 `plan/verify.rs`，`seen` 改为 `HashSet` 判重，复核语义保持不变（重新编译、事务应用、逐步 before/after、changed、row checks 与最终 oracle exact） |
| R34 | **多行块索引逐块读取 O(B²)**：`read_rows` / `read_rows_io` 在 while 循环里每行都从 `row_blocks` 起始 `.iter().find(...)`；合法多块划分（每块至少 1 行）跨越大量块时形成 O(B²) 扫描 | 中（CPU 放大） | 1 个合法多块索引 | `read_guard::block_for_row` 改用 `partition_point` 二分定位并校验 `row_start <= row < row_end`（同时覆盖行间隙），切片与流式读路径统一调用 |

补充审计记录：本轮同时复核了 `WeightProgram` 的 `apply_program` 事务回滚与 `Certificate::verify` 证书绑定（失败均发生在 candidate 上，`net` 不被改写；`seal` 为私有字段绑定 behavior signature 等字段），以及 plan 编辑证书的篡改路径（复核语义由 R33 的回归覆盖），未发现新的可利用问题。

## 第九轮补挖（2026-12-19）

本轮沿「公共库 API 的尺寸乘加溢出、先分配后校验与按裸尺寸直接分配」审计，新增 5 个发现，
全部已修并固化为 `tests/redteam_round9.rs` 的 R35–R39（总数 37 → 42）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R35 | **`LowRankResidual::build` 面积裸乘溢出**：公共入口先算 `weight.len() != rows * cols` / `trits.len() != rows * cols` 与 `rows * groups`；`2 × (usize::MAX/2+1)` 在 debug 下乘法溢出 panic，release 下回绕为 0 可绕过权重 / trit 长度检查，零长度输入可进一步让 `rows * groups` 回绕并通过 scale 检查 | 中（debug DoS / release 校验绕过） | 1 次库调用 | 放宽 `net/shape.rs::checked_area` 可见性并复用于 `build`：先算 area 再核对 weight / trits 长度；`groups <= cols` 且 `rank <= min(rows, cols)` 保证后续乘积落在 area 内 |
| R36 | **`write_tensors` 张量面积裸乘溢出**：`TensorOut` 公开字段可手工构造 `rows=2, cols=usize::MAX/2+1`；`tensor.rows * tensor.cols` 在 debug 下 panic，release 下回绕为 0 可让空 `values` 通过校验并写出形状与数据不符的 safetensors 头 | 中（debug DoS / release 校验绕过） | 1 次库调用 | `write_tensors` 改用 `checked_area(tensor.rows, tensor.cols)?` 计算并核对面积；零维仍返回 `EmptyLayer`，溢出返回 `Error::Wire` |
| R37 | **`Layer::from_f32` 面积裸乘溢出**：`weights.len() != rows * cols` 与 `Vec::with_capacity(rows * cols)` 均未做 checked_mul；`2 × overflow` debug 下 panic，release 下回绕为 0 通过权重检查后在按行切片 `weights[0..cols]` 越界 panic | 中（库 DoS） | 1 次库调用 | 入口先 `checked_area(rows, cols)?`，权重检查、容量预留与后续行切片统一以校验后的 area 为准 |
| R38 | **分配型构造器按裸尺寸直接分配 / 先分配后校验**：`Layer::new` 先 `vec![1.0; rows]` 再交给 `with_scales` 校验，`Layer::new(usize::MAX, 1, &[], &[])` 在拒绝 `trits` 前触发容量溢出 panic/abort；`Layer::zeros` / `Net::zeros` / `Net::random` 对面积未溢出但远超可用内存的尺寸（如 `usize::MAX × 1` 或 `1 × 2^25`）直接分配，触发容量溢出 panic 或 OOM abort | 高（库 DoS） | 1 次库调用 | `Layer::new` 按调用方已有的 `bias.len()` 预置默认 scale，形状不匹配时先由 `with_scales` 返回形状错误且不按 dimensions 分配；新增 `net/alloc.rs::checked_alloc_area`（`1 << 24` 元素上限，与 WSP1 `codec::sizes::MAX_ELEMS` 同口径），`Layer::zeros` / `Net::zeros` / `Net::random` 超限返回 `Error::Wire` |
| R39 | **`Net::random` 面积裸乘溢出**：`Vec::with_capacity(rows * cols)` 与 `0..rows * cols` 均使用裸乘；`Net::random(&[2, usize::MAX], 1)` 在 debug 下 panic，release 下回绕为巨大容量触发容量溢出 panic | 中（库 DoS） | 1 次库调用 | `Net::random` 改为 `checked_alloc_area(rows, cols)?`，在容量预留与循环前同时拒绝溢出与超限分配 |

补充审计记录：本轮同时复核了 `gptq` 的 `check_shape`（已用 `checked_mul`）、`codec::sizes::parse`（相邻维度面积上限 `MAX_ELEMS`）、`dare` 的 `rate` / `block` 校验与 `wsp2` 索引读取守卫（R32），未发现新的可利用问题；`Layer::with_scales` / `Layer::from_f32` 仍只对调用方已持有的已有切片做校验，不新增按尺寸直接分配的点。

## 第十轮补挖（2026-12-19）

转向语义层：审计残差跳连标志（`Layer::resid`）在行置换、前激活、合并投票与分片入口中的传播。
带 `resid` 的层输出是 `sign(act(x) + x)`，任何只翻 `act` 或丢弃标志的变换都会静默改变行为，
共新增 4 个发现并固化为 `tests/redteam_round10.rs` 的 R40–R43（总数 42 → 46）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R40 | **`Net::permute_rows` 忽略残差跳连**：对残差层或“下一层是残差”的隐藏层做行置换时，只置换 `act` 与下一层列，跳连通道 `x` 未跟着置换；`forward` 输出改变，`merge::align` / `merge_aligned` 也继承该错误并返回语义不同的网 | 中（静默语义破坏） | 1 次库调用或 `merge --aligned` | `permute_rows` 在输出层检查后拒绝目标层或下一层 `is_residual()`（`Error::Wire`）；Lean `WSPNetF32` 新增 `residBlocksPermute` 并接入 `permuteRowsF`，`NetF32Vectors` 新增目标层 / 下一层 / 隐藏残差层拒绝 3 例 |
| R41 | **`Net::pre_activations` 漏做下游残差跳连**：层间直接把 `sign(pre)` 作为下一层输入，未加本层跳连 `x`，后续层 pre-activation 与 `forward` 不一致；残差层行列不等时也不会报形状错 | 中（探针 / 局部化读数错误） | 1 次库调用 | 每层算出 `next` 后执行 `residual::skip(&mut next, &current)?` 再传给下一层，保留本层 `pre` 为跳连前的整数累加值；回归覆盖跳连改变第二层 pre 与行列不等报 `Error::Shape` |
| R42 | **`merge_vote` 丢残差标志 / 接受异构跳连**：两个网络 `arch` 相同就能投票，结果层经 `Layer::with_scales` 重建为普通层；两网 `resid` 不一致也被接受，投票结果静默丢失跳连 | 中（静默语义破坏） | 1 次库调用或 `merge --vote` | 任意层 `a.is_residual() != b.is_residual()` 返回 `Error::Wire`；一致为残差时对结果层调用 `.residual()` 保留标志 |
| R43 | **`artifact_shard::split` 静默丢弃单层残差标志**：单层 `resid` 网通过分片校验后按行重建分片层，WSP1 无 `resid` 语法，合并回来变成普通层且校验和仍合法 | 中（静默语义破坏） | 1 次库调用或分片命令 | `split` 在切片前拒绝 `layer.is_residual()`（`Error::Wire`），普通单层分片 / 合并保持原样 |

补充审计记录：`Net::readout` / `WSPNetF32.readoutF` 对残差跳连的忽略是已建模并逐例对拍的既有口径（`NetF32Vectors` 的 readout 段），未在本轮改变；`Net::state_hash` / `state_key` 已覆盖 `resid`（既有测试 `tests/net_state_key.rs`），`diff_exact` / gauge 结构规则也已有残差守卫（`tests/resid_gauge.rs`）。

## 第十一轮补挖（2026-12-19）

本轮沿残差跳连标志在线格式、校验和、差集与 JSON 索引入口中的盲区审计，新增 4 个发现，
全部已修并固化为 `tests/redteam_round11.rs` 的 R44–R47（总数 46 → 50）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R44 | **WSP1 与 `checksum` 不绑定 `resid`**：规范文本只写权重/偏置/scale/bias_f32，同权重普通网与残差网校验和相同；`to_wsp` 静默把残差层写成普通层，`from_wsp` 读回后丢掉跨层跳连，且 `Certificate::verify` 仅比对 `checksum`，普通网的精确证书可跨用到残差权重对；`TaskVector.base` 等摘要同样把两种拓扑视为同一基准 | 中（静默语义破坏 / 证书跨用） | 1 次库调用或 WSP1 往返 | 规范层头写 `layer N resid`，`from_wsp` 解析并恢复 `.residual()`，普通网 WSP1 文本与既有校验和逐字节不变；`checksum` 覆盖 `resid`，证书摘要、任务基准与审计重放随之绑定拓扑 |
| R45 | **`to_wsp2` 静默丢弃残差标志**：WSP2 flags 只保留 bit0 `bias_f32`，写出循环未检查 `is_residual()`；残差网可编码为普通 WSP2 字节且 FNV 合法，读回后变成普通层并静默改变行为 | 中（静默语义破坏） | 1 次库调用或编码命令 | `to_wsp2` 在层循环开头拒绝残差层（`Error::Wire`）；Lean `WSPWire` 为 `WLayer` 增加 `resid`、`encLayerCheck` 拒绝残差并新增 `toWsp2_residualFile`，`Wsp2WireVectors` 重新生成带 `resid := false` |
| R46 | **`Patch::diff` 忽略残差拓扑差异**：差集只比较 trit / bias / scale，两个同权重但 `resid` 不同的网得到空补丁；`diff_exact` 虽有残差守卫，但直接调用公共 `Patch::diff` 或其 CLI / MCP 包装仍会得到不能把 `from` 变成 `to` 的差集 | 中（静默语义破坏） | 1 次库调用或 diff 命令 | `Patch::diff` 在逐层循环开始比对 `is_residual()`，不一致返回 `Error::Wire`（含层号与 resid 提示）；同权重普通网与残差网不再返回空补丁 |
| R47 | **`BlockIndex::from_json` 绕过 4096 层上限并预分配放大**：`scan` 与 `from_wsp2` 都限制 `MAX_LAYERS = 4096`，JSON 入口只判空，随后在解析任何元素前执行 `Vec::with_capacity(entries.len())`；数 MB 的 `{}` 数组即可触发按 `LayerIndex` 尺寸的大额预分配后才报错 | 中（内存放大 / 护栏绕过） | 1 个小型索引 JSON | `from_json` 在读条目与预留容量前检查 `entries.len() > MAX_LAYERS` 并返回 `Error::Wire`；Lean `WSP2IndexJson.indexFromJson` 同步 `4096 < entries.length` 拒绝分支 |

补充审计记录：本轮同时复核了 `WeightProgram::apply_program` 的事务失败路径与证书封签字段、`plan::verify_plan` 的步骤/补丁一致性与 `diff_exact` 的既有残差守卫，未发现新的可利用问题；`WSP2` 解码侧没有 `resid` 位，残差网只允许通过 WSP1 `layer N resid` 语法往返。

## 第十二轮补挖（2026-12-19）

继续检查 WSP1 `layer N resid` 进入线格式之后的下游导入 / 导出与分片入口，发现 3 处仍会把残差层静默写成普通层，
已修复并固化为 `tests/redteam_round12.rs` 的 R48–R50（总数 50 → 53）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R48 | **safetensors 单文件 / 目录导出静默丢掉 `resid`**：`export-safetensors` 从 WSP1 装载含残差层的网络后按权重展开为 f32 张量，`export-safetensors-dir` 读取每片单层 WSP1 后直接 `to_wsp` 写普通层；两条导出路径均未看 `is_residual()`，残差网络导出再导入后退化为普通网络且张量内容看起来完全合法 | 中（静默语义破坏 / 不可逆导出丢失） | 1 次 CLI 导出调用 | 两条路径在写出任何张量前检查 `Layer::is_residual()`，命中返回含“残差层”的错误且不生成目标文件 |
| R49 | **GGUF 导出与审计静默丢掉 `resid`**：`export-gguf` 与 `gguf-audit` 共用的 `read_source` 逐个读取单层 WSP1，只转 trits / bias / scale 到 GGUF，不检查 `is_residual()`；残差源目录会被编码成普通 GGUF 模型，回导后跳连消失，审计也不报告 | 中（静默语义破坏 / 审计漏报） | 1 次 CLI 导出或审计调用 | `read_source` 在组装张量前拒绝残差层并带上文件名，`export-gguf` 与 `gguf-audit` 同步拒绝 |
| R50 | **`artifact_shard::join` 接受残差分片并丢弃标志**：第十轮 R43 只让 `split` 拒绝残差网络；R44 放开 WSP1 `layer N resid` 后，手工构造 manifest 与残差单层分片调用 `join`，会读取分片后重建普通层并返回，残差标志被静默清除 | 中（静默语义破坏 / 分片入口绕过） | 1 份手工 manifest + 1 个单层 WSP1 分片 | `join` 在读取每个分片网络后立即检查 `is_residual()`，命中返回 `Error::Wire`；普通分片合并与 WSP1 往返回归保持不变 |

补充审计记录：同一轮还核对了 `safetensors` / `GGUF` 的反向导入路径（导入输入是张量或 GGUF，本身无残差位，构造普通层属于格式定义），以及 `task` / `merge` / `repair` / `plan` 入口均经库内 `Patch` 或克隆保留 `resid`；`gguf-audit` 的 `tensor_core_equal` 仍只比较 trits / bias / scale，但残差源已在 `read_source` 前被拒，不会再出现“审计通过但语义已丢”的路径。

## 第十三轮补挖（2026-12-19）

复查 WSPM 批量容器的公共库入口（`wspm::pack` / `unpack`）与 CLI 清单解析，发现 4 处条目契约、元数据与二次方放大问题，
已修复并固化为 `tests/redteam_round13.rs` 的 R51–R54（总数 53 → 57）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R51 | **WSPM 单层条目契约只靠文档**：`ModelEntry` 的 `rows/cols` 与 `ModelPack.nets` 都声明每个条目是单层网络，但 `wspm::pack` 只取 `layers().first()` 记录形状却把全部层编码进 WSP2/3/4 blob；`wspm::unpack` 也只比较第一层形状，多层网络可通过公共 API 往返，条目元数据只描述第一层 | 中（元数据/内容不一致 / 契约绕过） | 1 次库 API 或 CLI 清单调用 | 新增 `wspm/check.rs::single_layer`，`pack` 在编码前、`unpack` 在解码后拒绝非单层网络 |
| R52 | **`wspm::pack` 接受自引用 bias 并产出无法解包的容器**：bias 解析只检查名字存在，不检查目标是否就是当前条目；手工清单或库调用把 `bias` 指向自身时打包成功，但生成的 WSPM 会被 `unpack` 以“引用了自己”拒绝 | 中（产出自校验失败的工件） | 1 份清单或 1 次库调用 | `pack` 解析 bias 目标时拒绝 `target == index`，与 `unpack` 的错误语义一致 |
| R53 | **`wspm::unpack` 不校验 `entry.method` 与 blob 实际格式**：`decode_auto` 只看 blob 魔数，篡改 entry 的 `method` 并重算 FNV 校验和后仍能解包，返回的 `ModelEntry.method` 与 blob 真实格式不符 | 低/中（元数据完整性） | 1 个手工 WSPM 容器 | 新增 `wspm/check.rs::blob_method`，解码前比对 `WSP2/WSP3/WSP4` 魔数与 `entry.method` |
| R54 | **WSPM 名称唯一性与 bias 解析的二次方扫描**：`wspm::pack` 逐条扫描 `entries` 查重并用 `position` 解析 bias，`wspm::unpack` 逐条扫描历史名称查重，`cli_wspm::pack` 也逐条扫描 `names`；数万条唯一名称的清单或条目表即可放大 CPU | 中（CPU 放大 / DoS） | 1 份大清单或大条目数组 | 三处改用 `HashMap` / `HashSet` 线性查重与 O(1) bias 解析，输出容器与错误语义保持不变 |

补充审计记录：同一轮复核了 `wspm::unpack` 的条目区间不相交校验、形状 `rows/cols == 0` 拒绝、bias 越界拒绝以及 CLI `pack-model` 的单层 WSP1 检查，未发现新的绕过；`Net::readout` 对残差层的既有口径仍按 `WSPNetF32.readoutF` 的约定保留，未在本轮改动。

## 第十四轮补挖（2026-12-19）

本轮沿 WSPM 条目表边界、safetensors 写出入口与审计日志 / 分片验证集存储审计，发现 4 处边界与共享存储问题，
已修复并固化为 `tests/redteam_round14.rs` 的 R55–R58（总数 57 → 61）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R55 | **WSPM blob 起点可落在条目表内**：`wspm::unpack` 的 `intervals::check` 只检查区间不越出 `payload_end` 且两两不相交，未检查 `entry.offset` 不早于条目表末尾；把合法 WSP2 blob 放进张量名字节并令 `offset` 指向名字起点时，条目表自身被当成载荷解码，完整往返可通过 | 中（容器布局边界绕过） | 1 个手工 WSPM 容器 | `intervals::check` 增加 `entries_end` 参数并拒绝 `entry.offset < entries_end`，`unpack` 用读完条目后的 `pos` 传入 |
| R56 | **safetensors 重名张量静默覆盖 header 条目**：`write_tensors` 把张量名直接 `insert` 进 header map，不检查重名；数据区写入两份 f32，但 header 只保留最后一份的 offsets。`export-safetensors-dir` 的 bias 名与权重名或另一个 bias 重名时产出元数据与数据不一致的工件 | 中（数据静默覆盖 / 工件损坏） | 1 次库调用或清单 | `write_tensors` 在写入数据前检查 `header.contains_key(tensor.name)`，重名返回含张量名的错误且不落盘；`export-safetensors-dir` 跳过被其他条目当作 bias 引用的独立张量条目，由权重侧写出带精确 `bias_f32` 的唯一 bias 张量 |
| R57 | **日志 / 分片解析绕过验证集大小上限**：`record_with_oracle` 拒绝超过 `MAX_LOGGED_ORACLE = 4096` 的验证集，但 `AuditLog::from_jsonl` 与 `parse_shard` 只调用 `wire::oracle_from_value`，不检查条数；伪造日志行或分片 header 写入 `vars=13` 的 8192 样本 domain oracle 可通过解析，绕过落盘护栏并放大内存 | 中（护栏绕过 / 内存放大） | 1 行日志或 1 个分片 header | 新增 `audit/limits.rs::check_logged_oracle`，统一核对 `wire::oracle_from_value` 后的 `oracle.len() <= MAX_LOGGED_ORACLE`，两处解析入口复用 |
| R58 | **重复验证集引用逐条深拷贝整份 JSON**：`from_jsonl` 的 `oracle_ref` 分支与 `parse_shard` 的 `oracle_index` 分支对每条记录都 `clone` 完整 `Value`；一个 4096 样本验证集配数千条引用行即可让小日志膨胀成数十倍内存 | 中（内存放大 / DoS） | 1 份带重复引用的日志或分片 | `LogEntry.oracle` 改为 `Option<Arc<Value>>`，`oracle_ref` 直接克隆 `Arc`；分片解析为有效表建立 `Arc` 共享表，同片 `oracle_index` 引用共享同一份存储 |

补充审计记录：同一轮复核了 `wsp2` / `wspm` 既有几何与校验和测试、`wire::oracle_from_value` 的 domain 表长度校验（R20 已有）以及分片 `oracle_parent` / 摘要绑定（R19 已有）；`wire::oracle_from_value` 未限制 2^vars 域大小以外的手写 `inputs` 行数，但日志与分片入口已由 R57 统一拦截，普通 oracle 文件仍按调用方自行控制规模。

## 第十五轮补挖（2026-12-19）

本轮沿 WSPM 载荷布局、权重分片清单、分片验证集表存储与审计日志去重审计，发现 4 处布局 / 形状 / 二次方与共享存储问题，
已修复并固化为 `tests/redteam_round15.rs` 的 R59–R62（总数 61 → 65）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R59 | **WSPM 载荷区间允许未覆盖间隙**：`intervals::check` 只检查区间互不相交且落在 `entries_end..payload_end` 内，未检查是否铺满；在合法 WSPM 末尾追加一个载荷字节并重算 FNV 校验和后仍可解包，隐藏字节 / 非规范编码被静默接受 | 中（容器布局绕过） | 1 个手工 WSPM 容器 | 拆出 `wspm/layout.rs`，按起点排序后拒绝重叠、前导间隙、相邻间隙与尾部未覆盖字节，要求区间严格铺满 `entries_end..payload_end` |
| R60 | **权重分片清单形状与 32 位截断**：`WeightManifest::from_json` 接受 `shard_rows=0` 且用 `as usize` 截断 u64；`join` 不检查 `shard_rows`，也不拒绝 `shard.rows > shard_rows` 或零行分片，清单元数据与实际分片可不一致；`shards` 数组按原始长度预分配 | 中（容器元数据契约绕过 / 资源放大） | 改 1 个 manifest 字段 | `from_json` 拒绝 `shard_rows=0`、校验每片 `1 <= rows <= shard_rows`、`usize::try_from` 并限制预分配 1024；`join` 同样校验 `shard_rows` 与每片声明行数 |
| R61 | **分片累积 oracle 表跨片深拷贝与二次方扫描**：`ShardHeader.oracles` 为 `Vec<Value>`，`from_texts` / `ShardCursor::push` / `into_shards` 每片都深克隆整张累积表（N 片逐片新增时 O(N²) 值复制）；`parse_shard` 用 `Vec::contains` 查本地与父表重复，`shard_text` 用 `position` 找索引，`parse_shard` 还把整张有效表克隆进 `shared` 供条目引用，未引用项也复制 | 高（CPU / 内存放大） | N 个各带 1 条小 oracle 的分片或大表 | `ShardHeader.oracles` 改为 `Vec<Arc<Value>>`，分片间与条目共享同一 `Arc`；新增 `shard/oracles.rs` 以与 `Value` 相等语义一致的 `value_key` 驱动 `HashSet` 去重、索引表与摘要；`parse_shard` / `into_shards` / `shard_text` 改线性路径并复用条目 `Arc`；`from_texts` 直接借用上一片表；增加单表 65_536 与累计 1_000_000 引用上限 |
| R62 | **审计日志重复验证集记录 O(n²) 扫描且不共享存储**：`record_with_oracle` 每条记录遍历全部历史条目逐个完整比较 `Value`，命中后仍 `Arc::new(value)` 新分配一份；大量重复 oracle 记录时 CPU 随条数平方增长、内存仍逐条复制 | 中（CPU / 内存放大） | 连续追加重复 oracle 的记录 | `AuditLog` 增加私有 `oracle_cache`（`HashMap<value_key, (root, Arc<Value>)>`），`record_with_oracle` 命中直接复用 `Arc` 与根序号；`from_jsonl` 同步填充缓存并让重复内嵌验证集共享 `Arc`；字段解析辅助拆到 `audit/fields.rs` |

补充审计记录：同一轮复核了 WSP1 分片 `split` / `join` 的 `resid` 拒绝、`MAX_LOGGED_ORACLE` 统一入口与 `Arc` 共享语义；`audit/fields.rs`、`artifact_shard/manifest.rs`、`shard/oracles.rs`、`shard/text.rs`、`wspm/layout.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记并收紧旧文件上限。

## 第十六轮补挖（2026-12-19）

本轮沿“验证集上限的解析顺序”“检查点输入”“分片产出可读性”和“改动量计算”审计，发现 4 处资源放大 / 溢出与产出不可回读问题，
已修复并固化为 `tests/redteam_round16.rs` 的 R63–R66（总数 65 → 69）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R63 | **日志 / 分片验证集上限在构造后生效，仍可先放大再拒绝**：`check_logged_oracle` 先调用 `oracle_from_value` 构造完整 `Oracle` 再比 `len`；domain 分支也先把任意长 `table` 收集成 `Vec<char>` 再比长度。`boolean vars=20` 的约 1 MiB 表会先展开为 1,048,576 行（百 MB 级分配与 CPU）才被拒绝，`from_jsonl` / `parse_shard` 都可达 | 中（CPU / 内存放大，R57 上限的预检缺口） | 1 条含大 domain 或显式行数组的 JSONL 行 / 分片 header | 拆出 `audit/limits/preflight.rs`，在构造 `Oracle` 前从 JSON 声明估算样本数（显式 `inputs` / `outputs` 取数组最大长度，domain 按 `base^vars`），超过 `MAX_LOGGED_ORACLE` 提前拒绝；`oracle_from_value` 先 `chars().count()` 再收集并保留解析后长度兜底 |
| R64 | **检查点解析绕过验证集上限且 oracle 表项数无上限**：`checkpoint_from_value` 直接 `oracle_from_value` 后丢弃结果，不调用 `check_logged_oracle`，可接受 8192 条乃至 1,048,576 条样本的 oracle；`oracles` 数组先整体 `.cloned()` 再逐项解析，项数无上限，可借 65k+ 项或大验证集放大内存 / CPU | 中（资源放大 / 护栏绕过） | 1 个手工 checkpoint JSON | checkpoint 解析移到 `wire/compose/checkpoint.rs`：非数组直接拒绝，先检 `items.len() <= MAX_SHARD_ORACLES`，再逐项调用 `check_logged_oracle`，通过后才克隆 |
| R65 | **`into_shards` 不执行单分片 oracle 表上限，产出自己拒绝的分片**：`parse_shard` / `from_texts` 限制单表 65,536 项，但 `into_shards` 只查累计 1,000,000 引用；65,537 个不同 oracle 的日志会切出 1 个含 65,537 项的 header 分片，落盘后 `from_texts` 必拒绝（分片不可回读） | 中（产出不可自解析工件） | 65,537 条小验证集日志 | `into_shards` 拆到 `shard/into.rs`，在扩展父表前检查 `inherited + local <= MAX_SHARD_ORACLES`，超限返回错误而不是产出分片；同时释放 `shard.rs` 行数预算 |
| R66 | **`Patch::cost` 对不可信 tile 维度累加溢出**：`cost()` 不校验 tile 越界，`SwapRows` / `NegateRow` / `SetTile` / `FillTile` 的计数与 `touched += rows.saturating_mul(cols)` 使用普通 `+=`；两个 `FillTile{rows: usize::MAX, cols: usize::MAX}` 在 debug 下溢出 panic（release 回绕），而 `Program::run` 在验证补丁前先算 `cost`，script / patch JSON 可触发 | 中（debug panic / 成本回绕） | 1 个含两项超大 tile 的补丁 | 所有计数与 `touched` 改 `saturating_add` / `saturating_mul`，饱和后继续走 `validate` 返回越界错误、网络保持原样；`Program::run` 与 `AuditLog` 记录路径不再溢出 |

补充审计记录：`audit/limits/preflight.rs`、`wire/compose/checkpoint.rs`、`shard/into.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记为上限；`edit.rs` 通过删除空行抵消新增行，`shard.rs` 因移出 `into_shards` 低于旧上限。

## 第十七轮补挖（2026-12-19）

本轮沿“WSP2 索引锚定”“WSP4 解压分配与位流尾随”“分片清单逐片元数据”审计，发现 4 处布局绑定、内存放大与隐藏数据问题，
已修复并固化为 `tests/redteam_round17.rs` 的 R67–R70（总数 69 → 73）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R67 | **WSP2 索引未锚定源文件布局**：`BlockIndex::from_json` 只调用 `geom::check`，而 `geom::check` 只校验层内段长与区间不重叠、`end_offset <= source_bytes`，不校验首层起点、层头长度、层间连续或末层终点是否对齐尾部校验和；`check_source` 也只校验总长度与尾部 8 字节校验和。因此伪造索引可让 `scales/trits` 指向 WSP2 文件头或校验和字节，默认读路径仍能解出“权重” | 中（容器布局绕过 / 伪权重读取） | 1 份手工 JSON 索引 + 1 个合法或伪造的 WSP2 文件 | 新增 `wsp2/anchor.rs`：`check_layout` 要求首层 `layer_offset == 7`、每层 `scales_offset - layer_offset ∈ {8,9}`、相邻层首尾相接、末层 `end_offset == source_bytes - 8`；`check_source_header` / `check_source_header_io` 核对 magic / version / nlayers、各层真实层头 `rows/cols/flags`、`scales_offset` 与终点对齐；`from_json`、`check_source`、`check_source_io` 与 `read_guard::layer` 全部接线；同步更新 Lean `WSP2IndexRead`（`checkLayout` / `layerAccess` / `checkSourceHeader`）与 `WSP2IndexIO` 并重生成 `WspVectors` |
| R68 | **WSP4 解压缺少 `raw_len` 绝对上限**：`wsp3.rs` 有 `MAX_RAW_BYTES = 256 MiB`，但 `wsp4::huffman_decode` 只有“每符号至少 1 bit”的相对护栏，允许约 8 倍内存放大（`from_wsp4` 与公开 `huffman_decode` 均受影响） | 中（内存放大 / DoS） | 1 个最小 WSP4 容器或直接调用 `huffman_decode` | `huffman_decode` 拆到 `wsp4/huffman.rs`，在解码前拒绝 `raw_len > MAX_RAW_BYTES`；`wsp3::MAX_RAW_BYTES` 改为 `pub(crate)` 共用同一上限 |
| R69 | **WSP4 位流尾随 / 非零填充可夹带隐藏数据**：旧 `huffman_decode` 解满 `raw_len` 个符号即返回，忽略同一字节内剩余填充位与位流末尾多余字节；空码表 `used==0 && raw_len==0` 也直接返回空向量并忽略位流。可在 WSP4 中夹带隐藏字节、重算 FNV 后仍被 `from_wsp4` 接受 | 低/中（隐藏数据 / 非规范编码） | 1 个手工 WSP4 容器 | `wsp4/huffman.rs` 跟踪已消费位流长度，解码后要求 `pos.div_ceil(8) == bits.len()` 且末字节低位填充掩码为 0；空码表分支仅允许 `raw_len==0 && data.len()==256` |
| R70 | **`ShardManifest::verify_texts` 未逐片核对元数据**：旧实现只核对每片文本摘要之和、总条数、最后一片 `head == manifest.head`，不检查中间分片 `head`、`first_seq` 连续性、`shard` 序号或文本头字段；篡改中间清单项仍可通过验证 | 中（清单完整性绕过） | 1 份 3 条以上日志的分片清单 + 篡改中间项 | `verify_texts` 拆到 `manifest/verify.rs`，在原有数量/摘要/总条数/链头检查上逐项核对 `item.shard == index`、`item.first_seq == expected_seq`（累加 count 并检查溢出），并解析每个文本首个非空行 JSON 头核对 `shard/first_seq/count/head` 与清单项一致 |

补充审计记录：`wsp2/anchor.rs`、`wsp4/huffman.rs`、`manifest/verify.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记；旧 `tests/redteam_round8.rs` 的 `r34_many_row_blocks_use_binary_search_and_read_correctly` 改为构造真实锚定的 WSP2 文件与索引，保留原二分读取断言。

## 第十八轮补挖（2026-12-19）

本轮沿“分片 JSON 内存放大”“人工构造 WSP2 索引”“WSPM 元数据契约”“safetensors 头部布局与 32 位截断”审计，发现 4 处
校验顺序、索引公式与元数据/布局问题，已修复并固化为 `tests/redteam_round18.rs` 的 R71–R74（总数 73 → 77）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R71 | **`parse_shard` 先深拷贝 `oracles` 再查上限与逐项校验**：旧代码对 header 的 `oracles` 数组先 `.clone()` 整份 `Vec<Value>`，之后才调用 `check_logged_oracle` 并检查 `inherited + local <= MAX_SHARD_ORACLES`；恶意分片头可含远超上限的 oracle 数组，在拒绝前把整份 JSON 数组复制一份造成内存放大，且逐项校验先于项数上限 | 中（内存放大 / 校验顺序） | 1 行超长分片 header | `parse_shard` 改为 `get_mut("oracles")…take()` 直接移出数组（不复制），先做 `MAX_SHARD_ORACLES` 上限检查，再沿用 `check_logged_oracle` 逐项校验；错误文案缩短并同步回归断言 |
| R72 | **人工构造 `BlockIndex` 可绕过行块偏移/长度公式**：`LayerIndex::from_json` 有逐块公式校验，但 `BlockIndex` 字段公开，`geom::check_layer` 只检查行块连续覆盖 `0..rows` 且 trits 区间落在层 trits 内，不拒绝零行块（`row_start >= row_end`），也不重算 `trits_offset` / `trits_len` 的写侧逐块公式；手工索引可让非首块指回本层 trits 起点或插入零行块，仍通过 `read_guard::layer` 并读到错误行字节 | 中（读守卫绕过 / 错行权重） | 1 个手工构造的索引对象 + 合法 WSP2 | 行块校验拆到 `wsp2/geom_blocks.rs`（登记 `lean-scope.txt`），新增 `row_start < row_end` 与 `floor(row_start*cols/4)` / `ceil(row_end*cols/4)` 精确偏移长度公式校验；同步 Lean `Wsp2Geom` 新增 `blockFormulaOk`、`blocksOk` 公式合取、`BlocksChain` 公式字段与 `blocksOk_formula_sound`；`geom.rs` 向量新增 `row_block_offset_formula` / `row_block_zero_rows`（期望 `false`）并重生成 `WspVectors` |
| R73 | **WSPM `vector` 标志与形状脱节**：`wspm::pack` 接受 `vector=true` 但 `rows != 1` 的多行张量并写入容器；`unpack` 只校验 `rows > 0`，不与 `vector` 对照，产出“标记为 1×cols 向量、实际 rows>1”的自相矛盾包（后续 `export-safetensors-dir` 会因 `vector && rows != 1` 拒绝，且元数据语义被伪造） | 低/中（元数据契约绕过 / 产出不可用工件） | 1 个打包调用或修改 1 字节 `vector` 标志 | 新增 `wspm/guard.rs::vector_shape`：`vector=true` 时要求 `rows == 1`；`pack` 经 `single_layer(net, vector, name)` 与 `unpack` 元数据解析及 `single_layer` 解码后配对校验；同时用 `guard::usize_field` 把 WSPM entry 的 rows/cols 改为 `usize::try_from` |
| R74 | **safetensors 头部张量区间可重叠或留下隐藏数据**：`parse_header` 只逐张量检查 `start <= end <= data_len` 与形状字节数，不检查多个张量 `data_offsets` 的重叠、前导间隙或尾部未覆盖字节；重叠张量可让两个名字共享同一段权重，尾部字节可在不报错的情况下夹带隐藏载荷；另 shape 维度与 offsets 的 `u64 as usize` 在 32 位平台截断 | 低/中（隐藏数据 / 别名张量 / 32 位截断） | 1 个手工 safetensors header | 新增 `safetensors/layout.rs`（`dim` / `offset` 用 `usize::try_from`，`check_spans` 排序后要求区间按起点恰好首尾相接覆盖 `0..data_len`，拒绝重叠、前导间隙与尾部未覆盖）；`parse_header` 收集 span 并接线，回归覆盖重叠 / 尾部 / 前导间隙三种坏文件 |

补充审计记录：`wsp2/geom_blocks.rs`、`wspm/guard.rs`、`safetensors/layout.rs`、`examples/lean_vectors/geom_cases.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记；`examples/lean_vectors/geom.rs` 移出夹具用例后低于旧上限，`tests/groups/redteam.rs` 将 `redteam_round18` 追加到既有模块声明行以保持预算。

## 第十九轮补挖（2026-12-19）

本轮沿“库公共递归类型 / 显式 oracle 样本上限 / WSPM bias 引用契约 / learned 分析输入”审计，发现 4 处
深树 trait、资源上限旁路与输入校验/溢出问题，已修复并固化为 `tests/redteam_round19.rs` 的 R75–R78（总数 77 → 81）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R75 | **公共 `ScriptReport` 深树派生 trait 吃栈**：`Script` 已有迭代 `Clone` / `PartialEq` / `Drop` 与深度截断 `Debug`（R30），但公开 enum `ScriptReport`（`chosen: Option<Box<ScriptReport>>`）仍派生 `Clone/Debug/PartialEq`，且 `Sequence.steps` 可任意嵌套；调用方手工构造 5 万层 `ScriptReport::When` 后执行 clone、判等、Debug 格式化或直接 drop 都会递归爆栈（Drop 尤甚，正常返回路径也无法避免） | 中（库 DoS / 进程 abort） | 1 次库调用（手工构造报告链） | 新增 `program/report_traits.rs`（登记 `lean-scope.txt`），为 `ScriptReport` 实现显式栈的 `Clone`、`PartialEq`、`Drop`（detach 子节点）与受 `MAX_SCRIPT_DEPTH` 截断的 `Debug`；新增 50,000 层手工报告回归覆盖克隆/判等/格式化/不同字段与释放 |
| R76 | **显式 `Oracle::new` 绕过 `MAX_SAMPLES` 上限**：`Oracle::boolean` / `sampled_behavior` / `behavior_set` 都强制样本数 ≤ `MAX_SAMPLES = 65_536`，但 `Oracle::new(inputs, outputs)` 与 `wire::oracle_from_value` 的显式 `inputs`/`outputs` 路径只检查非空、等长与维度，不检查总样本数；恶意 oracle JSON/库调用可携带任意多行，放大后续 analyze / repair / evaluate 的逐样本计算成本 | 中（资源上限旁路 / 计算放大） | 1 个超大显式 oracle JSON 或 `Oracle::new` 调用 | `Oracle::new` 在形状检查前拒绝 `inputs.len() > MAX_SAMPLES`，统一所有 oracle 构造路径的样本上限；错误文案给出实际样本数与上限，新增 65,536 接受 / 65,537 拒绝回归 |
| R77 | **WSPM `bias_ref` 目标形状与 `vector` 标记脱节**：`wspm::pack` 只检查目标存在且非自引用，`unpack` 只检查序号越界，不验证目标条目是否为 `vector=true` 且 `cols == 源 rows`；可打包/解码出 bias 指向二维矩阵或长度不符向量的容器，破坏清单 `bias` 语义，后续 `export-safetensors-dir` 会按错误的偏置长度重写覆盖目标张量 | 低/中（元数据契约绕过 / 导出数据错配） | 1 个打包调用或修改 1 字节 vector 标志 | 新增 `wspm/bias.rs`，`pack` 逐条、`unpack` 全表校验目标为 `vector=true` 且 `cols == source.rows`；更新两条旧测试夹具使用合法向量目标，新增 pack 非向量/长度不符与 unpack 伪造非向量目标的回归 |
| R78 | **`learned::samples_from_analysis` 信任手工 `Analysis` 导致 panic/溢出**：`Analysis` 字段公开，候选 `Edit` 可构造越界 `layer/row/col`；旧实现在 `FeatureTable::extract_point` 盲目索引层与 `trit(row,col).expect(..)`、`row(row).expect(..)`，直接 panic；同时 `analysis.before_loss + impact.after_loss` 可被构造为 `usize::MAX + 1` 在 debug 溢出 panic | 低/中（库输入 panic / 溢出） | 1 个手工构造 `Analysis` 调用 | 新增 `learned/samples.rs`，构造样本前对每条候选 `Patch::validate(net)`，形状/坐标非法返回 Err；损失分母改 `saturating_add(...).max(1)`；新增越界候选返回 Err 与 `usize::MAX + 1` 饱和不 panic 回归 |

补充审计记录：`program/report_traits.rs`、`learned/samples.rs`、`wspm/bias.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记；`oracle.rs` 通过压缩 `Oracle::new` 保持预算内，旧 `tests/redteam_round13.rs` 的 R52/R54 夹具同步为合法 vector bias 目标。

## 第二十轮补挖（2026-12-19）

本轮沿“公开结构体/补丁 API 的未校验坐标”“激活文件先整读后检查”“公开 `Evaluation` 字段信任”“低秩残差行号边界”与“任务向量缩放 `dims` 未检查算术”审计，发现 5 处公开库 API 的
溢出 / CPU / 内存放大与 panic 问题，已修复并固化为 `tests/redteam_round20.rs` 的 R79–R83（总数 81 → 86）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R79 | **`certify::patch_facts` 信任未校验 tile 维度**：`tile_is_noop` 检查了 `checked_add` 与层边界，但公开 `patch_facts(base, patch)` 随后调用的 `for_each_target` 对 `SetTile`/`FillTile` 直接 `for r in 0..rows { for c in 0..cols }` 展开坐标并裸算 `row_start + r`/`col_start + c`；手工空 `Patch::new(vec![Edit::FillTile{row_start: usize::MAX, rows: 2, …}])` 可让 debug 构建溢出 panic，`rows=cols=usize::MAX` 可让 release 长时间空转（R66 只修了 `Patch::cost` 饱和累加） | 中（库 DoS / 溢出 panic） | 1 个手工 `Patch` 调用 | 抽出 `checked_tile`（取层、`checked_add` 行尾/列尾并比对层边界），`tile_is_noop` 与 `for_each_target` 共用；非法 tile 直接跳过坐标枚举，`repeated` 不再虚高也不会溢出/空转 | 
| R80 | **激活读取先 `fs::read` 整文件再检查长度/形状**：`activations::read_matrix_with_limit` 与 `read_mask` 注释称有元素上限，但实际先无条件读入整个文件，之后才检查 16 字节头、`elements > limit` 与 `bytes.len() != expected`；大文件或合法小头 + 超大尾部（含特殊文件）会在拒绝前整份分配内存（内存放大/OOM），超出 `MAX_ELEMENTS` 的声明也挡不住先读文件 | 中（内存放大 / 资源护栏旁路） | 1 个巨大激活文件或合法头 + 大尾随文件 | 新增 `activations/bounded.rs`：`open_head` 只用 `take(16)` 读头并校验截断；计算 `expected` 后 `read_payload` 先用 metadata 长度对普通文件早拒，再以 `take(payload + 1)` 有界读取，分配容量也设上限；矩阵/掩码共用该路径，错误文案保留实际长度与期望长度 |
| R81 | **公开 `Evaluation` 字段被 `mismatches_value` 盲目索引**：`Evaluation` 的 `outputs`/`mismatches`/`loss` 全公开，旧方法对 `mismatches` 里的下标直接取 `oracle.inputs()[index]`、`oracle.outputs()[index]`、`self.outputs[index]`；手工构造 `Evaluation{mismatches: vec![1, usize::MAX], outputs: vec![…]}` 调 `mismatches_value(&oracle, 1)` 直接越界 panic | 低/中（公开库 API panic） | 1 次手工 `Evaluation` 调用 | 改用 `get(index)?` 的 `filter_map`，任一来源缺少该下标就跳过见证（保留合法条目的输出与 `count=self.loss`/`truncated` 语义）；越界见证不再 panic，合法条目照常输出 | 
| R82 | **`LowRankResidual::correction` / `correction_direct` 对行号裸乘与切片**：公开方法接收任意 `row: usize`，旧实现 `&self.u[row * self.capacity..row * self.capacity + self.rank]` 未 `checked_mul`/`checked_add` 也未用 `get`；`row=usize::MAX` 在 debug 溢出 panic，`row >= rows` 越界切片 panic（`correction_direct` 同步受影响） | 低/中（公开库 API panic / 溢出） | 1 次越界行号调用 | 新增 `residual/row.rs`：`checked_mul` + `checked_add` + `u.get(start..end)` 链式取值，越界/溢出返回空切片从而修正量为 0；`correction` 委托该入口，`correction_direct` 自动同步 |
| R83 | **`scale_task_units` 信任调用方 `dims` 与缺 lambda 索引**：公开 `scale_task_units`（以及 `scale_task_rows` / `scale_task_blocks`）遍历 `dims` 时裸写 `offset += rows`、`rows * cols.div_ceil(block)`、`offset + row * … + col / block`，不一致 `dims` 可触发 debug 溢出 panic/release 回绕；当 `dims` 让计算出的扁平索引等于 `usize::MAX` 时，缺 lambda 的错误构造 `expected: index + 1` 也溢出 | 低/中（公开库 API panic / 溢出） | 1 次带恶意 `dims` 的库调用 | 新增 `scale/dims.rs`：行/块前缀、层面积、行块乘加全部改 `checked_add`/`checked_mul`，溢出返回 `Error::Shape{what:"dims_index"}`；`ScaleUnit::Block(0)` 兜底拒绝；缺 lambda 错误改 `need_lambda` 用 `saturating_add(1)` 并替换两处旧 `index + 1` |

补充审计记录：`activations/bounded.rs`、`residual/row.rs`、`scale/dims.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记并收紧旧文件上限；`scale.rs` 原有 3 条 `wspace-task-scale` 变异锚点已跟随 `dims::index_of` 搬迁到 `scale/dims.rs` 并继续命中，新增 12 条变异逐条 caught；`eval.rs` 删除 6 行旧模块说明以抵消新增过滤闭包的行数。本轮无 Lean `.lean` 改动，Lean job 只复核既有模型与向量。

## 第二十一轮补挖（2026-12-20）

本轮沿“算法层公开 API 的残差拓扑一致性”“DARE 重标度溢出”“合并缩放中点溢出”与“GPTQ 非有限输入 / 非法 scale”审计，发现 5 处公开库 API 的
拓扑盲区、溢出与无效工件问题，已修复并固化为 `tests/redteam_round21.rs` 的 R84–R88（总数 86 → 91）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R84 | **`merge::align` 对残差拓扑只查形状不查 `resid`**：`align` 只比较 `arch()`；单层网络或输出层 `resid` 不一致时隐藏层循环不触发 `permute_rows` 检查，直接返回 `Ok(other.clone())`，调用方会拿到与 `reference` 拓扑不同的对齐结果 | 低/中（拓扑语义绕过） | 1 次 `align` 库调用 | 新增 `net/topology.rs::Net::check_same_topology`：形状之外逐层比较 `is_residual()`，不一致返回 `Wire`；`align` 改走该入口 |
| R85 | **`transplant_units` 与 `rebase` 漏检残差拓扑**：二者同样只比较 `arch()`；`transplant_units` 可把普通网络单元搬进形状相同的残差网络（或反向），`rebase` 可把普通拓扑补丁重放到残差拓扑并返回干净报告，但补丁无法改变 `resid`，语义不可重放 | 低/中（拓扑语义绕过 / 错误重放报告） | 1 次库调用或 1 份补丁 | `transplant_units`、`rebase` 统一改为 `check_same_topology`，形状或残差标志不一致都报错 |
| R86 | **DARE 漏检残差拓扑且重标度可溢出成非法补丁**：`dare_drop*` 只比较 `arch()`，可在不同残差拓扑间返回 `Ok` 补丁；另一路 `scale * factor` 未检查有限性，`tuned` 的 scale 为 `f32::MAX`、`rate=0.5`（factor 2）时产生 `SetScale { to: inf }`，`dare_drop` 仍返回 `Ok(outcome)`，但该补丁应用前校验必然报 `InvalidScale` | 中（无效补丁 / 契约破坏） | 1 次 DARE 库调用 | `dare_drop_impl` 改走 `check_same_topology`；新增 `dare/scale.rs::rescale`，`scale * factor` 非有限时返回 `Error::InvalidScale`，三处重标度路径统一调用 |
| R87 | **合并缩放 / 偏置中点先加后乘溢出**：`merge_vote` 对 scale 与 `bias_f32` 用 `(x + y) * 0.5`，`task_merge` 的等权 / 加权中位数同样先加后乘；两个合法网络均为 `f32::MAX` 时和在 f32 内变成 `inf`，导致本应得到 `f32::MAX` 的合并返回 `InvalidScale` 或偏置非有限错误 | 低/中（合法输入失败） | 1 次合并调用 | 新增 `merge/mid.rs::midpoint`：同号改用 `a + (b - a) * 0.5`、异号用半值相加，避免溢出且保留次正规数；`merge_vote`、`task_merge` 中位数与加权中位数统一接入 |
| R88 | **GPTQ 接受非有限输入并产出非法 scale**：`absmean` / `quantize_grouped` / `quantize_grouped_bits` 未扫描非有限权重或 Hessian；NaN 在 bits 的 `max` 折叠中被忽略后返回 `Ok` 假 scale，有限大值求和溢出成 `inf`、次正规最大值除位宽上界下溢成 `0` 也都返回 `Ok`，产出不可用于 `Layer::with_scales` 的非法 scale | 中（无效工件 / 数值契约破坏） | 1 次 GPTQ 库调用 | 新增 `gptq/check.rs`：`finite` 拒绝任意 NaN/±∞ 输入（错误含位置与实际值），`scale` 要求结果有限且严格为正；`absmean`、`quantize_grouped`、`quantize_grouped_bits` 全部接入 |

补充审计记录：`net/topology.rs`、`dare/scale.rs`、`gptq/check.rs`、`merge/mid.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记；原有 `wspace-rebase` / `wspace-transplant` / `wspace-dare` 架构变异与 `wspace-scale` / `wspace-weight` 中位数变异随代码迁移更新锚点并继续 caught；新增 14 条变异逐条 caught。`delta.rs`（NaN/Inf 由 `to_layer_with_bias` 拒绝、`trim` NaN 归一）、`transplant` 的重复行 / 越界（已有 guard）、`task_merge` 加权偏置（f64 累加）经复核未发现新增问题。本轮无 Lean `.lean` 改动，Lean job 只复核既有模型与向量。

## 第二十二轮补挖（2026-12-20）

本轮沿“gauge 对齐的带符号零与残差耦合”“局部化残差层输入重构”“readout 调权架构校验”与“空行记录校验”审计，发现 5 处公开库 API 的等价性、拓扑校验、启发式评分与输入校验问题，已修复并固化为 `tests/redteam_round22.rs` 的 R89–R93（总数 91 → 96）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R89 | **`align_gauge` 的 `bias_f32` 行匹配把带符号零判成不匹配**：`row_matches` 用 `f32::to_bits` 比较偏置幅度；当隐藏行需要符号翻转且 `bias_f32` 为 `+0.0` 时，源行翻转得到 `-0.0`，与目标 `+0.0` 位模式不等，返回 `None`；但 `Layer` 派生 `PartialEq` 认为 `-0.0 == +0.0`，同一置换经 `apply` / `verify` 又确实通过，出现“存在对齐却搜不到”的自相矛盾 | 低（合法输入误拒绝 / 认证不一致） | 1 次 `align_gauge` 库调用 | `plan/gauge/row_match.rs` 的 `bias_f32` 比较改为 `a == b`（与 `Layer::PartialEq` 及 `verify` 同口径），保留 `None` / `Some` 存在性检查与 scale 位模式比较 |
| R90 | **`GaugeAlignment::apply` 不校验目标网络的残差耦合**：`apply` 只检查层数，逐层调用 `transform_layer` 即可；把从普通网络得到的非恒等隐藏置换对齐作用到同形状残差网络时，残差层要求 `Q_l = Q_{l-1}` 却被绕过，返回一个前向行为已改变的网络，调用方会误以为这是合法 gauge 变换 | 低/中（拓扑语义绕过 / 非等价网络） | 1 次 `apply` 库调用 | `apply` 对每层校验残差层为方阵且 `Q_l == Q_{l-1}`，并校验输出层 `Q` 恒等；不满足返回 `Shape` / `Wire`，普通网络及合法残差对齐保持可用 |
| R91 | **`localize::position_scores` 忽略残差跳连，自适应选点打分用了错误输入**：旧实现取 `net.pre_activations(input)?[layer - 1]` 再直接 `sign_of`，但上一层的真实激活还要与跳连输入相加（`sign(act + x)`）；残差前层会让“本层活跃列”被记成 0 分，`localize_row` 在 `max_trits` 受限时选错位置 | 低/中（启发式选点错误 / 漏掉 culprit） | 1 次含残差前层的 `localize_row` 库调用 | 新增 `localize/input.rs::layer_input`：按真实前向逐步重放前 `layer` 层并对残差层做 `sign(act + skip)` 再取符号，`position_scores` 改用该结果 |
| R92 | **`TuneMetric::Readout` 漏检输出维度**：`readout_loss` 直接 `net.readout` 后比较类别下标，没有调用 `oracle.check_arch(net)`；输入维度匹配但输出维度不一致时，`Exact` / `Hamming` / `Argmax` 都返回 `Shape` 错误，只有 `Readout` 静默返回 `Ok(WeightTuning)`，把不可比类别空间的损失当成合法调权结果 | 低/中（无效调权结果 / 契约不一致） | 1 次 `tune_task_weights_metric` 库调用 | `readout_loss` 入口补 `oracle.check_arch(net)?`，与其余指标统一校验输入 / 输出架构 |
| R93 | **`verify_row_checks` 在空 `checks` 时绕过行号与权重长度校验**：公开校验函数只在循环里调用 `row_preactivation` / `row_output` 校验参数；`checks=[]` 时循环不执行，越界 `row` 或错误长度的 `weights` 都返回 `Ok(true)`，调用方会误把无效行记录当成验证通过 | 低（校验绕过） | 1 次 `verify_row_checks` 库调用 | `plan/row/verify.rs` 在遍历 `checks` 前先校验 `row < layer.rows()` 与 `weights.len() == layer.cols()`，空记录也返回 `OutOfBounds` / `Shape` |

补充审计记录：`plan/gauge/row_match.rs`、`localize/input.rs`、`plan/row/verify.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记并收紧 `plan/gauge.rs` / `plan/row.rs` 上限；`.github/lean-scope.txt` 为 `plan/gauge/**` 与 `plan/row/**` 补 glob，避免拆出的子模块掉出证明域。本轮修改了已有 Lean 覆盖面的 `plan/gauge.rs` / `plan/row.rs` 及子模块，既有 Lean 模型与向量未改（新增的带符号零 / 异网 `apply` 拒绝 / 空记录前置校验边界不在现有向量中），`wsp_lean_align.py` 重跑与既有向量一致，Lean job 复核既有证明。`delta.rs`、`explain.rs`、`probe.rs`、`learned/**`、`plan/{candidates,lift,types,verify}.rs`、`weight_program/**` 经复核未发现新增确定问题。

## 第二十三轮补挖（2026-12-20）

本轮沿“差分权重数值溢出”“残差层移植语义”“三方分类对 `bias_f32` 的盲区”与“MCP 工件状态校验口径”审计，发现 5 处公开库 API 的溢出丢数据、拓扑漏检、分类不一致与并发校验绕过，已修复并固化为 `tests/redteam_round23.rs` 的 R94–R98（总数 96 → 101）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R94 | **`delta::diff_weights` 重要性差分在 f32 中溢出后静默丢弃编辑**：`(tuned - base).abs()` 对两个合法有限极值（如 `+2e38` 与 `-2e38`，配合 4 列使 absmean 仍有限）溢出成 `inf`，随后 `!importance.is_finite()` 直接 `continue`；`changed_trits` / `changed_bias` 又由过滤后的候选统计，导致 `trim=1.0` 也漏掉真实三值变化并少报统计 | 低/中（合法输入丢编辑 / 统计失真） | 1 次 `diff_weights` 库调用 | 新增 `delta/importance.rs`，用 `f64::from` 做权重与偏置幅度差并删除非有限跳过；候选排序仍按 `total_cmp`，`trim` 边界行为不变 |
| R95 | **`transplant_units` 未拒绝残差跳连层**：残差层第 r 行输出还包含来自上一层的 skip 通道，只搬 row r 与下一层 column r 不能移植源单元语义，旧实现仍静默返回 `Ok(Patch)` 并产出破坏语义的补丁 | 中（拓扑语义绕过 / 非等价网络） | 1 次 `transplant_units` 库调用 | 取得源 / 目标层后检查 `src.is_residual() || dst.is_residual()`，命中返回 `Error::Wire`，与 align / rebase / DARE 的残差拓扑门禁一致 |
| R96 | **`rebase` 行 / 偏置分类忽略 `bias_f32`**：`row_eq`、`row_eq_negated`、`row_fingerprint` 只比较 trits / bias / scale；`SwapRows` / `NegateRow` 实际会搬动或翻转 `bias_f32`，`SetBias` 实际会清空整层 `bias_f32`，导致 false `Clean`、false `AlreadyApplied` 或漏报冲突 | 中（三方重放误分类 / 静默覆盖） | 1 次 `rebase` 库调用 | 拆出 `rebase/classify/rows.rs`，把行级 `bias_f32` 位模式比较、取反比较与指纹纳入；`SetBias` 按完整 touched state 分类（含整层 `bias_f32` 清空检查），冲突文本带 f32 指纹 |
| R97 | **MCP 结构验证用行为哈希漏掉 `scale` / `bias_f32`**：`mcp/verify.rs` 的成功判定、回滚判定、往返检查与 `before_state` / `after_state` 都基于只覆盖 trits / bias / resid / shape 的 `state_hash`；仅改变 `scale`（或 `bias_f32`）的补丁被判 `state_changed=false`，默认 `verify=auto` 返回 `ok=false`，`verify=strict` 被拒，往返损坏也不可见 | 中（合法补丁误拒绝 / 结构校验盲区） | 1 次 `wsp_patch` MCP 调用 | `mcp/verify.rs` 的往返、变化、回滚与状态输出统一改用完整 `codec::checksum`；`wire::net_summary` 的 `state` 同步为完整校验和，新增 `behavior_state` 保留行为哈希，`tests/wire.rs` 断言同步更新 |
| R98 | **`expect_state` 乐观并发检查漏 `scale` / `bias_f32`**：`check_expect` 比较 `state_hash`，`wsp_read` 返回的 `summary.state` 也是行为哈希；只改变 scale 或 bias_f32 的前进工件仍被旧 `expect_state` 接受，防脏写失效，且调用方拿 `summary.checksum` 传入反而无法匹配 | 中（并发脏写绕过 / 字段口径冲突） | 1 次带 `expect_state` 的 `wsp_patch` 调用 | `check_expect` 改比较 `codec::checksum(net)`，与 `wsp_read` 的 `summary.state`（完整校验和）同口径；保留 `behavior_state` 供行为等价检查；`net_summary.state` 语义变化已在 `tests/wire.rs` 与文档同步 |

补充审计记录：`delta/importance.rs`、`rebase/classify/rows.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记并收紧 `delta.rs` / `transplant.rs` / `rebase/classify.rs` 上限。新增 9 条变异（delta 权重 / 偏置溢出跳过、transplant 残差放行、rebase 行等价 / 行取反 / SetBias 忽略 `bias_f32`、MCP 变更判定回退行为哈希、`net_summary.state` 回退行为哈希、`expect_state` 回退行为哈希）逐条 caught。本轮 `net_summary["state"]` 从行为哈希改为完整工件校验和，是面向 MCP 乐观并发协议的契约修正；行为哈希仍可通过 `behavior_state` 获取，`tests/wire.rs` 已同步。本轮无 Lean 模型或向量改动，Lean 门禁复核既有证明与本轮源码不在证明域内的事实。

## 第二十四轮补挖（2026-12-20）

本轮沿“analyze 组合预算”“DARE scale 差分与层丢弃顺序”“任务缩放 λ 长度校验”与“TIES trim 空票集边界”审计，发现 5 处公开库 API 的组合预算失真、scale 差分丢失、错误顺序溢出与空票集 panic，已修复并固化为 `tests/redteam_round24.rs` 的 R99–R103（总数 101 → 106）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R99 | **`analyze_pairs` / `analyze_triples` 预算把同坐标非法组合算进去**：`repair::candidates(net, false)` 每个 trit / bias 坐标给出 2 个候选，组合循环会跳过 `same_coord` 对，但预算仍用原始 `C(C-1)/2` 与 `C(C-1)(C-2)/6`。1×1 网络 4 个候选只有 4 个合法点对，旧预算却报 6，`max_pairs = 4` 误拒；2×1 网络 8 个候选只有 32 个合法三元组，旧预算报 56，`max_triples = 32` 误拒 | 低/中（合法输入被预算误拒 / 计数契约失真） | 1 次 `analyze_pairs` / `analyze_triples` 库调用 | 新增 `analyze/budget.rs`：按 `(layer, row, col/bias)` 用 `BTreeMap` 分组，`pair_count` 扣除同坐标对、`triple_count` 用分坐标动态规划计数；`analyze.rs` 两处预算改调 helper |
| R100 | **DARE 丢失 scale-only 差分且层丢弃前先重标度**：旧实现只在“行有保留 trit/bias 差分且 `rate > 0`”时发 `SetScale`；`rate = 0` 且只有 scale 差分时不等于完整 `Patch::diff`，`rate > 0` 的丢弃行 / 无差分行也丢 tuned scale；层模式在判 `keep` 前先对全部差异行调用 `scale::rescale`，本应整层丢弃的层仍可能因 `scale * factor` 溢出返回 `InvalidScale` | 中（scale 差分静默丢失 / 合法丢弃序报错） | 1 次 `dare_drop*` 库调用 | 新增 `dare/plan.rs`：`rate = 0` 直接返回 `Patch::diff` 全量差分（`kept` 不数 `SetScale`）；`rate > 0` 层模式先判 `kept_layer`，仅“保留且该行有差分”重标度，其余行原样保留与基准不同的 tuned scale；`dare/scale.rs` 维持 14 行重标度溢出检查 |
| R101 | **`scale_task_units` 对空 / 稀疏任务向量不校验 `lambdas` 长度**：入口只验 λ 有限与 `Block(0)`，长度检查散落在遍历 `vector.edits()` / `vector.scales()` 的 `dims::index_of` 中；`TaskVector::between(&net, &net)` 为空时错误长度（0 条或多条）直接返回 `Ok`，与“lambdas 长度由 Layer / Row / Block 单位决定”的契约不符，多传的 λ 也可静默忽略 | 低（输入校验绕过 / 契约不一致） | 1 次 `scale_task_units` / `scale_task_rows` / `scale_task_blocks` 库调用 | 新增 `scale/expected.rs::expected_len`：按单位与 dims 计算精确长度（Block 面积 checked、Row 饱和防溢出），`scale_task_units` 在既有索引检查之后、返回前精确比对 `lambdas.len()`，不匹配返回 `Shape { what: "unit_lambdas" }`，保留既有 `dims_index` / `unit_lambdas` 错误分类 |
| R102 | **`TrimOptions::keep(0)` 的 `Fraction` 分支 `clamp(1, 0)` panic**：`keep(available = 0)` 在 `TrimTop::Fraction` 下把 `scaled` 做 `clamp(1, 0)`，`usize::clamp` 要求 `min <= max`，公开方法直接 panic；即使调用方已先把空票集处理掉，单测 / 调用方复核 `keep(0)` 也会崩溃 | 低/中（公开 API panic / 输入触发拒绝服务） | 1 次 `TrimOptions::keep(0)` 调用 | `task_merge/trim.rs` 在计算 Fraction 前判断 `available == 0` 返回 0，不改变非空票集的 `ceil` + 至少 1 保留语义 |
| R103 | **`TrimTop::Count(0)` 让加权投票在空票集上 panic**：`trim_and_sum` 按 `Count(0)` 把 `targets` 裁空后 `sum = 0`，`margin = 0` 时不走 `margin > 0` 丢弃分支，接着 `targets.iter().all(...)` 对空集返回 `true`，随后 `targets[0]` 越界 panic；所有票被 trim 规则裁空的配置都会命中 | 低/中（公开 API panic / 对抗 trim 配置拒绝服务） | 1 次带 `TrimTop::Count(0)` 的加权合并调用 | `task_merge.rs::merge_weighted` 在 `trim_and_sum` 后检查 `targets.is_empty()`，命中则 `dropped += 1; continue;`，与 margin 丢弃同口径计入报告 |

补充审计记录：`analyze/budget.rs`、`dare/plan.rs`、`scale/expected.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记并收紧 `analyze.rs` / `dare.rs` 上限；`dare/scale.rs` 保持 14 行上限不变。更新旧变异 `wspace-dare-layer: 整层跳过` 的锚点；新增 8 条变异（analyze 点对 / 三元组预算退回同坐标计数、DARE rate=0 提前返回失效、丢弃层也先重标度、未重标度行丢 scale 差分、空向量跳过 λ 长度校验、Fraction `available=0` 不短路、Count(0) 空票集不丢弃）逐条 caught；R21 的 r86 测试增补 `rate > 0` 残差拓扑拒绝断言，避免 `rate = 0` 快捷路径经 `Patch::diff` 掩盖 DARE 自身拓扑检查的旧变异。本轮无 Lean `.lean` 改动，`.github/lean-scope.txt` 不包含 `analyze` / `dare` / `scale` / `task_merge`，Lean job 只复核既有模型与向量。


## 第二十五轮补挖（2026-12-20）

本轮沿“操作门禁无 oracle 时被静默忽略”“learned 特征表与梯度反向的残差跳连盲区”“LowRankResidual 构造未校验 trit”“ShardCursor 失败推进状态”审计，发现 5 处公开库 API 的门禁绕过、残差语义失真与失败非事务问题，已修复并固化为 `tests/redteam_round25.rs` 的 R104–R108（总数 106 → 111）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R104 | **`ops::apply_patch` 在无 oracle 时静默忽略 `require_before` / `require_after`**：`apply_patch` 只在 `if let Some(oracle)` 分支处理前后置门禁，无验证集时两条 require 标志完全不起作用；`wsp_rebase` / `wsp_transplant` / `wsp_dare_drop` 的 MCP 与对应 CLI 子命令也未像 `wsp_patch` 那样预检，调用方以为启用了行为门禁，实际无条件应用补丁 | 中（行为门禁绕过） | 1 次带 require 标志且无 oracle 的 `apply_patch` / MCP / CLI 调用 | `apply_patch` 入口在无 oracle 分支前显式拒绝 `require_before \|\| require_after`，返回 `Error::Audit("require_before/require_after 需要 oracle")`；带 oracle 的前后置路径与无 require 的直接应用不变 |
| R105 | **`learned::FeatureTable` 忽略残差跳连，特征与梯度前向都用了错误输入**：`FeatureTable::new` 逐层只算 `sign(acc)` 就赋给 `current`，而残差层真实前向是 `sign(acc + x)`；隐藏残差层之后的 `layer_inputs`、`row_activation`、列特征乃至 `gradient_scores` 的输入特征都偏离 `Net::forward`，`propose` / `samples_from_analysis` 会按失真特征排序 | 低/中（启发式特征错误 / 漏掉真实信号） | 1 次含隐藏残差层网络上的 `learned` / `propose` / `gradient_scores` 调用 | `features.rs::FeatureTable::new` 在每层计算后按 `layer.is_residual()` 校验两侧宽度并执行 `sign(slot + skip)`；非残差网络路径不变，宽度不一致返回 `Shape` |
| R106 | **`learned::gradient_scores` 反向漏掉残差恒等项，输出层 raw 也不算 skip**：反向传播只乘下一层权重，没有把下一层残差跳连的 `deltas[next][row]` 加回前一层；输出层 raw 直接取 `scale * acc`，残差输出层漏掉跳连输入；残差网络上的梯度与真实前向不一致，上游权重分数会被系统性低估或归零 | 低/中（梯度启发式失真 / 候选排序错误） | 1 次含残差层的 `gradient_scores` / `propose` 调用 | 前向取 `FeatureTable` 已含残差跳连的 `layer_inputs`；输出层 raw 计入 skip；反向在 `next_layer.is_residual()` 时累加 `deltas[next][row]`；非残差网络分数不变 |
| R107 | **`LowRankResidual::build` 不校验 trit 取值**：公开构造函数只用 `debug_assert!` 依赖 debug 断言，debug 下非法 `i8` 直接 panic，release 下静默把 `2` / `-2` 等非三值乘进低秩残差，产出不可被 `Layer` 表达的错误修正 | 低/中（公开构造 API panic / 非法工件） | 1 次带越界 trit 的 `LowRankResidual::build` 调用 | `build` 在形状与面积校验后扫描 `trits`，任意越界值返回 `Error::InvalidTrit(value)`；合法 `-1/0/+1` 行为不变 |
| R108 | **`ShardCursor::push` 验证失败时已推进链头 / 序号**：`verify_shard` 在逐条校验时直接写 `&mut self.prev` / `&mut self.seq`，分片中途失败返回 `Err` 后游标已停在部分条目状态（entries、head 前进，shards 不变）；调用方重试或继续推送合法分片会被卡在错误链头，且 entries 与已接收分片不一致 | 低/中（失败非事务 / 游标状态损坏） | 1 个合法头 + 中途坏链条目的分片推入游标 | `ShardCursor::push` 先复制 `prev` / `seq` 到局部变量，`verify_shard` 成功后再提交回游标；失败时 head / entries / seq / shard_count 均保持调用前状态，可继续接收原合法分片 |

补充审计记录：`ops.rs`、`learned/features.rs`、`learned/gradient.rs`、`residual.rs`、`shard.rs` 均按既有模块预算原地压行（`gradient.rs` 上限由 117 收紧到 105，新测试 `tests/redteam_round25.rs` 登记 138 行）。更新旧变异 `wspace-shard: 流式游标不验链` 的锚点到局部 `prev` / `seq` 写法；新增 6 条变异（无 oracle 忽略 require 标志、特征表忽略残差、残差跳连接线不叠加、梯度反向漏残差恒等项、低秩残差放行非法 trit、游标失败仍推进链头）逐条 caught，登记表 493 → 499 条。本轮无 Lean `.lean` 改动；`learned/**` 与 `ops.rs` / `residual.rs` / `shard.rs` 不在 `.github/lean-scope.txt`，Lean job 只复核既有模型与向量。


## 第二十六轮补挖（2026-12-20）

本轮沿“WeightProgram 的 `AcceptancePolicy` 组合边界”“手工构造 `ShardManifest` / 空清单链头”“`merge::align` 大形状贪心比较放大”“f32 偏置任务合并二次方扫描”与“分片游标计数溢出”审计，发现 5 处公开库 API 的策略语义绕过、清单形状/创世头缺口、CPU 放大与计数溢出问题，已修复并固化为 `tests/redteam_round26.rs` 的 R109–R113（总数 111 → 116）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R109 | **`AcceptancePolicy` 组合可绕过 `Empirical` 级“严格改善”语义**：`apply_program` 直接按调用方 `policy.probe_rule` 判 `probe_ok`，`LowRankGate`（Empirical）配合 `NonRegression` / `Equal` 时 no-op 或失配数不下降也会通过；`Certificate::verify` 对 Empirical 只检查探针见证存在，不检查 `after < before`，伪造相等见证也能过验 | 中（策略语义绕过 / 无效改动被接受） | 1 次带 `LowRankGate` + 弱 `probe_rule` 的 `apply_program` 调用 | `policy::effective_rule` 对 Empirical 强制返回 `ProbeRule::Improvement`，`apply_program` 的 `probe_ok` 与拒绝原因统一按有效规则；`Certificate::verify` 经 `check_empirical` 要求 Empirical 证书既有失配见证且 `after < before`；同步 Lean `WSPWeightProgram` 的 `effectiveRule` / `freshCertificateOk` / `lossDeclined` / `empiricalNotImproved` 与 `WspVectors` 新向量 |
| R110 | **`ShardManifest` 空清单可伪造任意链头，JSON 形状校验缺口**：`verify_texts(&[])` 跳过 `last.head` 检查，手工构造 `shards=[] entries=0 head=非法值` 直接通过；`verify_texts` 也不检查手工 `version`；`from_value` 只校验版本和分片序号，不校验 `first_seq` 连续性、条目合计、最后一片 `head == manifest.head` 或空清单 `head == GENESIS` | 中（清单完整性绕过 / 伪造链头） | 1 个手工构造的结构体或 JSON 清单 | 新增 `manifest/shape.rs::check`（版本、`first_seq` 连续累加、分片条数 `checked_add` 合计等于 `entries`、最后一片 head 一致、空清单 head 为 `GENESIS`），`from_value` 与 `verify_texts` 共用 |
| R111 | **`merge::align` 的 `greedy_match` 大形状网络 O(rows²·cols) 比较放大**：`align` 对每个隐藏层按 `rows × rows × cols` 评分选择匹配，公开入口无规模上限，`[100, 1024, 1]` 等合法网络即可放大到亿级 trit 比较 | 中（CPU 放大 / 合法输入 DoS） | 1 次大形状网络 `align` 调用 | 新增 `merge/guard.rs`，每层先按 `rows.saturating_mul(rows).saturating_mul(cols+1)` 估算比较量，超过 `MAX_ALIGN_WORK = 100_000_000` 返回 `Error::Wire`（含层号、比较量与上限） |
| R112 | **`task_merge::merge_bias_f32` 逐任务线性查找导致二次方放大**：每个 layer/row/task 都对 `task.bias_f32` 做 `.find(...)`，复杂度 O(rows × tasks × diff_entries)，多任务大偏置表放大明显 | 低/中（CPU 放大 / 合并路径退化） | 1 次多任务加权偏置合并调用 | 每个任务预建 `HashMap<(usize,usize), Option<f32>>`，循环按 `(layer,row)` O(1) 查表并保留目标默认值回退，保持加权合并与缺失清空语义 |
| R113 | **`ShardCursor` 手工 `resume` 后推进计数溢出**：`resume(entries=usize::MAX)` 或 `resume(shard=usize::MAX)` 后成功推入分片时 `seq += 1` / `shards += 1` 在 debug panic、release 回绕，造成条目计数归零或分片计数/创世语义错乱 | 低/中（公开 API panic / 计数回绕） | 1 次手工 `resume` + 合法分片 `push` | `push` 先 `checked_add(1)` 计算 `next_shards`（溢出返回 `Error::Audit("分片计数溢出")`），成功后再提交；`verify_shard` 条目递增改 `checked_add`（溢出返回含分片序号的 `序号递增溢出`），失败保持游标原状态 |

补充审计记录：`manifest/shape.rs`、`merge/guard.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记（`manifest.rs`、`manifest/verify.rs`、`merge.rs`、`shard.rs`、`weight_program.rs`、`weight_program/policy.rs` 原地压行保持预算）；更新旧变异 `wspace-shard: 流式游标不推进分片号` 的锚点到 `next_shards` 提交，把旧 `test:weight_program_semantic` / `test:weight_program_digest` / `test:plan_lean_probe` 目标归并到 `wspace_weights` / `wspace_plan` 分组，并将清单总条数 / `first_seq` 锚点迁到 `manifest/shape.rs`（`verify_texts` 去重）；新增 8 条变异（Empirical 策略不强制严格改善、Empirical 证书放行未严格下降、`verify_texts` / `from_value` 跳过清单形状校验、对齐比较量护栏放行、偏置合并忽略任务索引、分片计数 / 条目序号溢出回绕）逐条 caught，登记表 499 → 507 条。本轮修改 `weight_program.rs` / `weight_program/**` 证明域代码并同步 Lean `WSPWeightProgram.lean` 与重生成 `WspVectors.lean`（新增 `gate_no_improve_policy`，旧宽松模型会对该向量算出 `accepted`，新模型判 `rejectedNone`）；`lake build`、`wsp_lean_align.py`、`lean_scope.py --verify` 与 `lean_proof_triple.py --base HEAD` 均通过。

## 第二十七轮补挖（2026-12-20）

本轮沿“低秩残差 Jacobi 全分解与 GPTQ 求逆的立方计算量”“证书只检查 arch 漏 residual 拓扑”“证书状态哈希沿用行为哈希漏 `scale` / `bias_f32`”与“analyze / explain 全候选筛选无工作护栏”审计，发现 5 处公开库 API 的 CPU 放大、拓扑漏检与归档证书状态口径问题，已修复并固化为 `tests/redteam_round27.rs` 的 R114–R118（总数 116 → 121）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R114 | **`LowRankResidual::build` 无规模上限的 Jacobi 全分解与 Gram 构造**：公开构造入口对合法 512×512 形状直接分配残差 / Gram 并跑 `SWEEPS = 20` 轮 `O(n³)` Jacobi（`n = min(rows, cols)`），加上 Gram 与侧车投影的 `O(rows·cols·min + rows·cols·rank)`，单次调用即可放大到数十亿次 f64 运算 | 中（CPU 放大 / 合法输入 DoS） | 1 次大形状 `LowRankResidual::build` 调用 | 新增 `residual/guard.rs::check`：按 `SWEEPS·n³ + area·n + area·rank` 估算并超过 `MAX_RESIDUAL_WORK = 2_000_000_000` 时返回 `Error::Wire`，在分配残差与 Gram 前拒绝；保留 384 维 MiniLM 侧车，512 维起拒绝 |
| R115 | **GPTQ `quantize_grouped` / `quantize_grouped_bits` 无护栏的 `O(cols³)` Gauss-Jordan 与 `O(rows·cols²)` 补偿**：合法 1024 列 Hessian 仅需约 4 MiB 输入，即触发 `2·cols³ + rows·cols²` 的 f64 求逆和逐列补偿循环，公开入口与 `bits` 路径都无规模前置检查 | 中（CPU 放大 / 合法输入 DoS） | 1 次大列数 `quantize_grouped` / `quantize_grouped_bits` 调用 | `gptq/inverse/guard.rs::check_work(rows, cols)` 按 `2·cols³ + rows·cols²` 估算，超过 `MAX_GPTQ_WORK = 2_000_000_000` 返回 `Error::Wire`（含形状与上限）；`quantize_grouped` 与 `quantize_grouped_bits` 经带检查的 `damped_inverse(hessian, rows, cols)` 共用，保留 768 列 BERT-base 路径并拒绝 1024 列起 |
| R116 | **`certify_nets` / `apply_and_certify` 只检查 `arch()` 不检查 residual 拓扑**：同形状下把非残差层与残差层对比时，只要保持集输出恰好一致，证书直接 `passed=true`；与 R84–R86 后 `align` / `transplant` / `rebase` / DARE 统一使用的 `check_same_topology` 契约不一致 | 低/中（拓扑漏检 / 非同构工件出证书） | 1 次不同 residual 拓扑网络的 `certify_nets` 调用 | `certify_nets` 开头改调 `base.check_same_topology(edited, "certify")?`，形状不同仍返回 `ArchMismatch`，逐层 residual 标志不同返回含 `residual` 的 `Error::Wire` |
| R117 | **`Certificate::{base_state, edited_state}` 沿用 `Net::state_hash` 漏掉 `scale` / `bias_f32`**：证书归档字段只覆盖 trits / bias / resid / shape；仅改 `SetScale` 或 `with_bias_f32` 的两个不同工件生成相同状态哈希，与 R97/R98 之后 MCP `state` / `expect_state` 使用完整 `codec::checksum` 的口径冲突 | 低（归档证书状态盲区 / 字段口径不一致） | 1 次仅改 `scale` 或 `bias_f32` 的 `certify` / `certify_nets` 调用 | `certify_nets` 的 `base_state` / `edited_state` 改存 `codec::checksum(base)` / `codec::checksum(edited)`，证书 JSON `state.base` / `state.edited` 同步覆盖 f32 读数；行为判定仍只依赖保持集 / 编辑集输出 |
| R118 | **`analyze` / `analyze_pairs` / `analyze_triples` / `explain_sample` 物化全部点编辑并逐候选克隆网络，无筛选工作护栏**：候选数为 `2·(trits + bias)`，`96×96` 合法网络的 `explain_sample` 先克隆并前向约 1.86 万个候选（约 1.7 亿次元素操作），`analyze` 还要乘验证集样本数；`limit` / `max_pairs` 只影响返回或组合预算，挡不住候选生成前的内存与 CPU 放大 | 中（CPU / 内存放大，公开 API 合法输入 DoS） | 1 次较大网络上的 `explain_sample` / `analyze` / `analyze_pairs` / `analyze_triples` 调用 | `analyze/work.rs` 新增 `check_candidate_work(net, samples, what)`：按 `2·参数量 × 参数量 × max(samples,1)` 估算，超过 `MAX_CANDIDATE_SCREEN_WORK = 100_000_000` 在 `repair::candidates` 前返回含“全候选筛选计算量”的 `Error::Wire`；四个 analyze 入口与 `explain_sample` 经 `work::prepare` 全部接线 |

补充审计记录：`residual/guard.rs`、`gptq/inverse/guard.rs`、`analyze/work.rs` 为控行数拆出的新模块，已由 `module_budget.py --update` 登记；`gptq/inverse.rs`、`certify.rs`、`analyze.rs`、`explain.rs`、`tests/redteam_round27.rs` 同步收紧上限。新增 7 条变异（低秩残差与 GPTQ 计算量护栏比较方向反转、证书只查架构不查 residual 拓扑、证书前 / 后状态退回行为哈希、全候选筛选护栏比较方向反转、单样本解释跳过候选护栏标签）逐条 caught，登记表 507 → 514 条。本轮无 Lean `.lean` 或向量改动；`residual.rs` / `residual/**`、`gptq/**`、`certify.rs`、`analyze.rs`、`explain.rs` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有证明与向量。

## 第二十八轮补挖（2026-12-21）

本轮沿“验证集构造入口在样本上限前先分配”“WSPM 非规范标志字节”与“流式分片重放失败事务”审计，发现 4 处资源放大、非规范容器与失败状态损坏问题，已修复并固化为 `tests/redteam_round28.rs` 的 R119–R122（总数 121 → 125）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R119 | **`Oracle::boolean` / `boolean_trit` 在样本上限前先分配整域**：公共构造器允许 `n <= MAX_BOOLEAN_VARS = 20`，但 `MAX_SAMPLES = 65_536`；`n = 17..=20` 会先按 `1 << n` 预留并枚举最多 1,048,576 行输入/输出（百 MB 级分配与千万级三值操作），最后才由 `Oracle::new` 拒绝，与 `sampled_behavior` / `behavior_set` 的入口预检口径不一致 | 中（CPU / 内存放大，合法参数 DoS） | 1 次 `Oracle::boolean` / `boolean_trit` 调用 | 新增 `oracle.rs::Oracle::check_boolean_samples`：在容量预留与枚举前检查 `1 << n <= MAX_SAMPLES`，超限返回含域名称、样本数与上限的 `Error::Wire`；`boolean` / `boolean_trit` 共用，16 变量（65,536 行）合法域保持接受 |
| R120 | **`wire::oracle_from_value` 直接入口绕过样本数预检**：显式 `inputs` / `outputs` 先 `parse_rows` 逐行物化全部三值再交给 `Oracle::new`；domain 分支在长度匹配后先 `collect` 全部字符并展开 `base^vars` 行，`vars=20` 的约 1 MiB 表会先分配并展开 1,048,576 行才被 `Oracle::new` 拒绝，绕过 R63 / R76 的上限预检口径 | 中（CPU / 内存放大，解析入口 DoS） | 1 个手工 oracle JSON | `oracle_from_value` 显式分支在 `parse_rows` 前检查 `inputs` / `outputs` 数组长度不超过 `MAX_SAMPLES`；domain 分支保留“先核 `table` 长度”的既有错误顺序，再在 `chars().collect()` 与展开循环前检查 `expected <= MAX_SAMPLES`；两处返回含样本数与上限的 `Wire` 错误 |
| R121 | **WSPM `vector` 字节非规范值被静默接受**：`wspm::read_entry` 用 `fixed[1] != 0` 解释 `vector`，任意 `2..=255` 都被当作 `true`；`wspm::pack` 只写 `0` / `1`，因此手工容器可携带非规范字节通过 `unpack` 并重打包时被静默规范化，与 WSPM 其余字段（version / flags / method / bias / shape）的严格校验口径不一致 | 低/中（非规范容器 / 隐藏字节） | 1 个手工 WSPM 容器 | `read_entry` 对 `vector` 字节改为精确匹配 `0` / `1`，其余值返回含张量名与字节值的 `Error::Wire`（“vector 标志 ... 非规范”）；合法容器与 `pack` 往返不变 |
| R122 | **`ShardReplay::push` 失败非事务**：旧实现先调用 `self.cursor.push(text)` 提交分片计数 / 链头 / oracle 表与游标条目数，再逐条对 `self.state` 执行 `apply_entry`；任一条 `before` / `after` 校验和、行为指纹或计数溢出失败时，游标已消费该分片，且此前成功应用的条目留在 `ReplayState.current`、`entries` 与计数器中，形成“游标前进、工件与计数器部分前进”的损坏状态；与 R108 的 `ShardCursor::push` 失败事务性缺口同类 | 低/中（失败非事务 / 重放状态损坏） | 1 个链合法但条目语义不匹配的分片 | `ShardReplay::push` 先克隆游标，推入成功后再克隆 `ReplayState`（新增 `#[derive(Clone)]`），全部 `apply_entry` 成功后才一次性提交 `self.cursor` / `self.state`；任一阶段失败均保持调用前的分片数、条数、链头、工件与计数器，可继续接收原合法首片 |

补充审计记录：`tests/redteam_round28.rs` 由 `module_budget.py --update` 登记，`oracle.rs` / `wire/mod.rs` 上限分别收紧到 295 / 690；`wspm/entry.rs`、`shard.rs`、`audit.rs` 原地压行保持预算。更新旧变异 `wspace-shard: 流式重放不应用记录` 的锚点到新 `for entry ... state.apply_entry(entry)?;` 写法；新增 8 条变异（boolean / boolean_trit 预检标签移除、boolean 样本上限边界放行到等于、显式 oracle 行数预检放行、domain oracle 样本预检放行、WSPM vector 非规范字节退化、ShardReplay 失败推进游标、ShardReplay 直接改写状态不回滚）逐条 caught，登记表 514 → 522 条。本轮无 Lean `.lean` 改动；`oracle.rs`、`wire/**`、`wspm/**`、`shard.rs`、`audit.rs` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第二十九轮补挖（2026-12-21）

本轮沿 R118 全候选筛选护栏未覆盖的学习式 / 复核 / 探针定位入口与 gauge 行排序审计，发现 4 处公开库 API 的 CPU 放大路径，已修复并固化为 `tests/redteam_round29.rs` 的 R123–R126（总数 125 → 129）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R123 | **`learned` 三个公开入口绕过 R118 筛选护栏**：`learned::propose`、`learned::gradient_scores`、`learned::samples_from_analysis` 均先 `FeatureTable::new` 再遍历全部点编辑候选；`2110` 参数网络配合 6,000 样本即可让 `propose` / `gradient_scores` 超出 1e8 估计工作，12,000 样本即可让只构表的 `samples_from_analysis` 超限 | 中（CPU 放大 / 合法输入 DoS） | 1 次较大网络上的 `learned` 公开入口调用 | `features.rs` 经 `analyze::work::prepare_learning` 统一预留检查：按 `4·样本数·参数量 + 2·候选数·样本数` 估算，超过 `MAX_WORK` 返回含入口名、参数量、样本数与候选数的 `Error::Wire`；候选数为 `2·trit_count` 或 `analysis.candidates.len()` |
| R124 | **`explain_sample` 第二段整验证集复核未计入工作护栏**：R118 的 `prepare(net, oracle, 1, ...)` 只按单样本估算首段筛选；默认 `top=16`（或显式 top）随后对候选逐个克隆并 `oracle.loss` 全验证集前向，6.4 万行验证集 × 1,690 参数网络单 top 即超 1e8，可由默认 CLI 路径放大 | 中（CPU 放大 / 合法输入 DoS） | 1 次大验证集上的 `explain_sample` 调用 | `explain.rs` 在 `preliminary.truncate(full)` 后、复核循环前调用 `analyze::work::check_review_work(net, full, oracle.len(), "单样本解释整验证集复核")`，按 `候选数 × 样本数 × 参数量` 拒绝超限 |
| R125 | **`probe_rows` / `probe_rows_adaptive` / `localize_row` 无总工作量护栏**：行探针每行清零 / 取反都做整验证集前向（基线 + 2×探针行前向，自适应再加 pilot），行内定位对每个位置另外两个取值各做整验证集前向；`budget=0`（CLI 默认）或 `max_trits=0` 表示全量，大网×大验证集可放大到亿级前向元素操作，R118 未覆盖这些探针路径 | 中（CPU 放大 / 合法输入 DoS） | 1 次大验证集上的 `probe_rows` / `probe_rows_adaptive` / `localize_row` 调用 | `probe.rs` 入口在 `Baseline::new` 前调用 `check_probe_work`（探测行上界计基线 / 2×选中行 / 自适应 pilot），`localize.rs` 在 `Baseline::new` 前调用 `check_localize_work`（位置数按 `max_trits` 截断），超过 `MAX_WORK` 返回含探针行 / 位置数的 `Error::Wire` |
| R126 | **`gauge::normalize_rules` 隐藏层冒泡排序二次方放大**：公开入口按相邻行键比较排序，最坏比较量 `rows² × (cols + 1)`；7,100 × 1 的合法隐藏层即超 1e8，零网络所有键相等且无规则发出，循环完整跑满，R118 未覆盖该规范化入口 | 低/中（CPU 放大 / 合法输入 DoS） | 1 次大隐藏层网络的 `gauge::normalize_rules` 调用 | 新增 `analyze/work/guard.rs::check_normalize_work` 在克隆与排序前只对隐藏层按 `rows² × (cols + 1)` 估算，超过 `MAX_WORK` 返回含参数量与行数的 `Error::Wire`；单层网络输出层不参与排序，既有小网行为不变 |

补充审计记录：`analyze/work/guard.rs` 与 `tests/redteam_round29.rs` 由 `module_budget.py --update` 登记，`analyze/work.rs` 收紧为薄入口；更新旧变异 `wspace-analyze: 全候选筛选计算量护栏比较方向反转` 的锚点到 `analyze/work/guard.rs`；新增 6 条变异（学习式特征入口跳过护栏、学习式提议候选计数退化为零、整验证集复核跳过护栏、行探针跳过护栏、行内定位跳过护栏、gauge 行排序跳过护栏）逐条 caught，登记表 522 → 528 条。本轮无 Lean `.lean` 改动；`learned/**`、`explain.rs`、`probe.rs`、`localize.rs`、`gauge.rs`、`analyze/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十轮补挖（2026-12-21）

本轮沿 `bias_f32` 这一 f32 读数/侧车字段与 `SetBias` / `NegateRow` / `SwapRows` / 任务向量 / 合并 / 移植的交互边界审计，发现 4 处公开 API 的状态口径缺口，已修复并固化为 `tests/redteam_round30.rs` 的 R127–R130（总数 129 → 133）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R127 | **`certify::patch_facts` 的 `noop` 忽略 `bias_f32`**：`SetBias` 目标三值偏置不变时被算作空操作，但应用仍会清空整层 `bias_f32`；`NegateRow` 对全零三值行会翻转 `bias_f32` 符号；`SwapRows` 三值行相同但 `bias_f32` 不同时仍是实际状态变化，三种情况都被误报为 noop | 低/中（证书事实误判 / 空操作读数失真） | 1 次带 `bias_f32` 网络的 `patch_facts` 调用 | `is_noop` 的 `SetBias` 要求 `bias_f32` 为空、`NegateRow` 要求 `bias_f32` 为空、`SwapRows` 追加被交换行 `bias_f32` 位模式比较 |
| R128 | **`TaskVector::apply` 丢失 base→tuned 的 `bias_f32`**：`between` 对“只改三值偏置但保留相同 `bias_f32`”生成 `SetBias` 编辑但无 `bias_f32` 差分；`apply` 先执行 `SetBias` 清空整层 `bias_f32`，随后无差分可恢复，往返结果丢掉整层幅度 | 中（任务向量往返状态损坏 / 幅度静默丢失） | 1 次带 `bias_f32` 且改三值偏置的 `TaskVector::between` + `apply` | `TaskVector::apply` 在应用编辑与 scale 后先 `copy_bias_f32(base, &mut net)` 恢复基准 `bias_f32`，再套用稀疏 `bias_f32` 差分 |
| R129 | **`merge_tasks` / `merge_tasks_weighted` 在 `SetBias` 后丢失未变化行的 `bias_f32`**：投票产生 `SetBias` 会清空整层 `bias_f32`，而 `merge_bias_f32` 只输出相对基准位模式有变化的行；当任务保留基准幅度、加权平均与基准位模式相同时差分为空，合并结果整层丢失幅度（DARE/per-task DARE 经投票路径同样受影响） | 中（投票合并静默丢失 f32 偏置 / 与 R128 同源） | 1 次带 `bias_f32` 任务的 `merge_tasks` / `merge_tasks_weighted` 调用 | 两个合并入口在 `apply_bias_f32` 前先 `copy_bias_f32(base, &mut net)` 恢复基准 `bias_f32`，再套用合并差分；`copy_bias_f32` 提为 `pub(crate)` 复用 |
| R130 | **`transplant_units` 对带 `bias_f32` 的层静默破坏幅度**：移植到目标的 `SetBias` 会清空目标层整层 `bias_f32`（包括未移植行），且源单元的 `bias_f32` 无法由普通三值 `Patch` 表达；此前只拒绝残差层，未拒绝 `bias_f32` 层 | 低/中（移植静默清空幅度 / 语义不完整） | 1 次带 `bias_f32` 层的 `transplant_units` 调用 | `transplant_units` 在源或目标当前层 `bias_f32` 非空时返回含“f32 偏置”的 `Error::Wire` 拒绝，与残差层口径一致 |

补充审计记录：`tests/redteam_round30.rs` 由 `module_budget.py --update` 登记，`transplant.rs` 收紧上限，`certify/facts.rs`、`task.rs`、`task_merge.rs` 原地压行保持预算；`copy_bias_f32` 改为 `pub(crate)`。更新旧变异 `wspace-scale: 合并不应用 scale` 与 `wspace: transplant 只查形状不查残差拓扑` 锚点；新增 7 条变异（SetBias / SwapRows / NegateRow 的 noop 忽略 `bias_f32`、任务向量应用前未恢复基准 `bias_f32`、等权 / 加权合并前未恢复基准 `bias_f32`、移植未拒绝带 f32 偏置的层）逐条 caught，登记表 528 → 535 条。本轮无 Lean `.lean` 改动；`certify/facts.rs`、`task.rs`、`task_merge.rs`、`transplant.rs` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十一轮补挖（2026-12-21）

本轮沿公开 API 在极端行号、非有限数值与非法裁剪参数下的输入契约审计，发现 4 处 panic 或静默降级问题，已修复并固化为 `tests/redteam_round31.rs` 的 R131–R134（总数 133 → 137）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R131 | **`repair` 的公开 `RepairOptions.scope` + `row_ops=true` 行号加一溢出**：作用域里的 `Edit::SetTrit { row: usize::MAX, .. }` 进入 `scoped_candidates` 后执行 `if row + 1 < row_count`，debug 构建直接加法溢出 panic，release 构建回绕成 0 并追加非法相邻行交换；发生在任何候选应用前，调用方无法以 `Result` 接住 | 低/中（公开 API panic / 非法作用域） | 1 次带 `usize::MAX` 行号作用域与 `row_ops=true` 的 `repair` 调用 | `scope.rs` 改用 `row.checked_add(1).is_some_and(|next| next < row_count)`，只对存在后继的合法相邻行生成 `SwapRows`，越界作用域编辑由应用阶段返回 `Error::OutOfBounds` |
| R132 | **`LowRankResidual::build` 静默接受非有限权重**：`weight` 含 `NaN` / `±∞` 时仍构造残差并跑 Jacobi 分解，产出全 NaN 侧车并返回成功，后续 `correction` 只能得到 NaN；与 GPTQ 入口显式拒绝非有限权重的口径不一致 | 中（非法输入静默产出 NaN 侧车） | 1 次带 `NaN` / `±∞` 权重的 `LowRankResidual::build` 调用 | 新增 `residual/input.rs::check`，在构造残差前逐元素检查权重有限性，非有限值返回含“非有限值”的 `Error::Wire`（带元素下标） |
| R133 | **`LowRankResidual::build` 静默接受零 / 负数 / 非有限 scale**：`scales` 中 `0`、负数、`NaN`、`∞` 均可通过形状检查并直接参与 `weight - trit * scale`；零 scale 抹掉该行、负 scale 翻转语义、非有限值污染侧车，且没有像 GPTQ `check::scale` 那样返回 `Error::InvalidScale` | 低/中（非法 scale 静默接受 / 侧车失真） | 1 次带 `0` / 负数 / `NaN` / `∞` scale 的 `LowRankResidual::build` 调用 | `residual/input.rs::check` 同步逐项检查 `scales` 有限且大于 0，非法值返回带行号的 `Error::InvalidScale { row, value }` |
| R134 | **TIES 裁剪参数未校验导致静默降级**：`merge_tasks_weighted_trim_report` 直接使用 `TrimOptions`；`TrimTop::Fraction(NaN / 负 / ∞)` 在 `keep` 中经饱和转换后被夹成 1 票或全部票，`margin` 为 `NaN` / 负数 / `∞` 时门槛失效或等价于不裁剪，调用方收到成功结果却不知道裁剪规则已被改写 | 低/中（非法参数静默降级 / 合并语义漂移） | 1 次带非法 `Fraction` 或 `margin` 的 `merge_tasks_weighted_trim_report` 调用 | 新增 `task_merge/trim/trim_check.rs::validate`：`margin` 要求有限非负、`Fraction(ratio)` 要求有限非负，否则返回含 `margin` / `Fraction` 字段名的 `Error::Wire`，在 `merge_weighted` 前拒绝 |

补充审计记录：`residual/input.rs`、`task_merge/trim/trim_check.rs` 与 `tests/redteam_round31.rs` 由 `module_budget.py --update` 登记（2810 文件全部有上限），`residual.rs` 与 `task_merge/trim.rs` 以注释压行保持预算不动并拆出校验模块。新增 5 条变异（作用域行原语对 `usize::MAX` 行号加一溢出、低秩残差跳过非有限权重检查、低秩残差跳过非法 scale 检查、TIES margin 跳过有限非负校验、TIES Fraction 跳过有限非负校验）逐条 caught，登记表 535 → 540 条；既有 `wspace-mcp-http: chunked 不再拒（当空体解析）` 随 `parse_head` 迁入 `head.rs` 并迁移锚点，已重新 caught。本轮无 Lean `.lean` 改动；`repair/scope.rs`、`residual/**`、`task_merge/trim/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十二轮补挖（2026-12-21）

沿学习式提议、MCP 引用解析、审计日志标志与打分器模型 JSON 四条公开输入边界继续审计，发现 4 处工作量估算缺口、UTF-8 panic、矛盾状态记录与元数据静默降级问题，已修复并固化为 `tests/redteam_round32.rs` 的 R135–R138（总数 137 → 141）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R135 | **`learned::propose` 工作量预算漏算候选逐行特征扫描**：`prepare_learning` 原估算为 `4·样本数·参数量 + 2·候选数·样本数`，未计入 `FeatureTable::extract` 对每个候选扫描整行 `cols` 的 `O(cols)` 成本；小样本大列网络（如 `[1,3000,1]`）可绕过 1e8 估算护栏放大 CPU | 中（公开入口计算量护栏绕过 / CPU 放大） | 1 次小型大列网络上的 `learned::propose` 调用 | `analyze/work/guard.rs::prepare_learning` 将估算改为 `2·候选数·(样本数 + 最大列数)` 并保留样本前向项，超限返回含“学习式提议”与“超过上限”的 `Error::Wire`；`[1,4,2]` 小网仍正常出提议 |
| R136 | **MCP 缓存引用形状检查在非 ASCII 输入上按字节偏移切片 panic**：`mcp/cache.rs::is_reference` 原先以 `starts_with` + `raw[2..]` 检查 22 字节引用；经 `text_of` 放行的 22 字节字符串（首字节前缀后紧跟多字节 UTF-8，且含换行以走内联文本路径）会让 `raw[2..]` 落在字符中间并 panic，MCP 服务可被单次不可信输入打崩 | 中（MCP 服务 panic / 不可信输入） | 1 次 `wsp_read` 的 `artifact` 传 22 字节非 ASCII 字符串 | `mcp/cache.rs::is_reference` 改成纯字节级检查：`strip_prefix` 后要求 21 字节、`rest[0] == b':'` 且剩余字节均为 ASCII 十六进制；测试确认返回 `isError=true` 且不 panic |
| R137 | **审计日志接受自相矛盾的 `applied=false, rolled_back=true`**：`AuditLog::record_with_oracle` 与 JSONL 解析原先不校验两者关系，`replay` 对 `!applied` 只计 `skipped` 而忽略 `rolled_back`，字段语义与计数互相矛盾；手工构造的 JSONL 也可携带该状态通过解析 | 低/中（审计状态机不变量缺失 / 计数语义矛盾） | 1 次 `record_with_oracle(..., false, true, ...)` 或 1 条手工 JSONL | 新增 `audit/flags.rs::check` / `parse`：拒绝 `rolled_back && !applied` 并返回含 `applied=true` 提示的 `Error::Audit`，记录与解析两条路径共用；既有 `tests/tile_edit.rs` 的回滚记录夹具同步改为语义一致的 `true, true` |
| R138 | **`Scorer::from_json` 静默降级元数据校验**：模型 JSON 的 `feature_names` 完全不校验（反序或错误名称仍加载成功，权重顺序被误标）；`samples` / `epochs` / `lr` 类型错误或无法转有限 f32（如 `1e300` 转成 `+∞`）也被静默归零或接受；与 `from_json`“长度/有限值都校验”的公开契约不符 | 低/中（模型元数据静默损坏 / 特征顺序误标） | 1 次带错误 `feature_names` / `lr` / `samples` 的 `Scorer::from_json` 调用 | 新增 `learned/model_check.rs::check`：`feature_names` 存在时要求与 `FEATURE_NAMES` 逐项一致，`samples` / `epochs` 存在时为非负整数，`lr` 存在时为数字且转 f32 有限；缺省字段保留旧模型兼容默认值 |

补充审计记录：`audit/flags.rs`、`learned/model_check.rs` 与 `tests/redteam_round32.rs` 由 `module_budget.py --update` 登记（2813 文件全部有上限），`audit.rs`（565 → 562）与 `learned.rs`（365 → 364）同步收紧。新增 5 条变异（学习式提议预算漏算候选逐行扫描、MCP 引用校验按字节偏移切片导致非 ASCII panic、审计记录路径与 JSONL 解析路径分别跳过回滚标志组合校验、打分器 JSON 跳过元数据校验）逐条 caught，登记表 540 → 545 条；本轮无旧变异锚点迁移。本轮无 Lean `.lean` 改动；`audit/**`、`learned/**`、`mcp/cache.rs` 均不在 `.github/lean-scope.txt`，`program/traits.rs` 保持与 `WSPProgram.lean` 一致的既有语义未动，Lean 门禁只复核既有模型与向量。

## 第三十三轮补挖（2026-12-21）

沿公开输入契约的失配见证限流、safetensors 保留名、delta 裁剪参数与 MCP 选择器互斥四条边界继续审计，发现 4 处公开 API 语义与校验缺口，已修复并固化为 `tests/redteam_round33.rs` 的 R139–R142（总数 141 → 145）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R139 | **`wsp_verify` 的 `limit=0` 与失配见证全量语义冲突**：`mcp_tools/catalog.rs` 声明 `limit` 默认 32、`0=全部`，但 `Evaluation::mismatches_value` 先 `limit.min(len)` 再 `take(limit)`，`wire::mismatches_value` 同样按 `items.len() < limit` 截断；`limit=0` 时 MCP `wsp_verify` 与公开 `wire` 入口都返回空 `items` 且 `truncated=true`，与“0=全部”及 CLI / MCP 说明冲突 | 低/中（公开 API 语义错误 / 失配见证缺失） | 1 次 `wsp_verify` 或 `wire::mismatches_value` 的 `limit=0` 调用 | `Evaluation::mismatches_value` 将 0 解释为全量（`usize::MAX` 再与长度取小），`wire::mismatches_value` 在 `limit == 0` 时跳过截断；两处文档注释同步 `0=全部`，默认 `limit=32` 截断行为不变 |
| R140 | **safetensors 写出器接受保留元数据键 `__metadata__` 作为张量名**：`parse_header` 读取时无条件跳过 `__metadata__`，而 `write_tensors` 只检查 header 内重名，未拒绝该保留名；调用方可写出自产但不自收的文件（读回缺条目或数据区未覆盖） | 低/中（写出器契约不一致 / 生成不可读工件） | 1 次 `write_tensors` 传 `name="__metadata__"` | `write_tensors` 在写头前把 `__metadata__` 与重名一并拒绝，返回含张量名的 `Error::External` 且不创建目标文件；合法张量名写出与读回保持 |
| R141 | **`delta::diff_weights` 静默改写非法 `trim`**：旧实现对非有限 `trim` 回落 `1.0`，对负数或 `>1` 的值 `clamp(0,1)`，调用方传 `NaN` / `±∞` / `-0.1` / `1.1` 仍得到成功结果且统计里显示被改写后的 `trim`，与 TIES 裁剪参数的严格校验口径不一致 | 低/中（非法参数静默降级 / 差分语义漂移） | 1 次非法 `trim` 的公开 `diff_weights` 调用 | `diff_weights` 在构造层与扫描前校验 `trim` 有限且位于 `[0, 1]`，越界返回含 `trim` 的 `Error::Wire`；`0.0` / `0.5` / `1.0` 等合法值保持原语义 |
| R142 | **MCP `wsp_task_scale` 互斥检查漏掉 map / patterns 选择器**：MCP 参数校验只统计 `lambda` / `lambdas` / `layer_lambdas` / `row_lambdas` / `block_lambdas` 五项，CLI 同路径统计全部九项；同时传 `row_lambdas_map`、`block_lambdas_map`、`row_lambdas_patterns`、`block_lambdas_patterns` 与数组 / 彼此选择器时校验放行，执行分支按固定优先级静默忽略其余选择器（甚至忽略缺少 `block_size` 的块选择器） | 低/中（MCP 输入校验缺口 / 选择器静默忽略） | 1 次同时带两个缩放选择器的 `wsp_task_scale` 调用 | MCP 互斥检查改为按原始参数统计全部九项选择器，任意两项同时出现即返回含“只能给一个”的错误；单个 map / patterns 选择器保持原有缩放行为 |

补充审计记录：`tests/redteam_round33.rs` 由 `module_budget.py --update` 登记（2816 文件全部有上限），`delta.rs`（131 → 130）与 `mcp/mcp_task.rs`（639 → 634）同步收紧。新增 5 条变异（`Evaluation` 与 `wire` 的 `limit=0` 截断回退、safetensors 写出器放行保留名、delta 跳过 trim 范围校验、MCP `task_scale` 互斥检查漏掉 map / patterns）逐条 caught，登记表 545 → 550 条；同步更新旧变异 `wspace: safetensors 写张量不查重名` 的锚点到合并后的保留名 / 重名判定。本轮无 Lean `.lean` 改动；`eval.rs`、`wire/**`、`safetensors.rs`、`delta.rs`、`mcp/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十四轮补挖（2026-12-21）

沿 WSP3 直接解压入口的绝对长度上限、稀疏任务缩放对 f32 偏置的判定范围、分组量化 `group=0` 参数与 WSP1 `arch` 层数预检四条边界继续审计，发现 4 处公开 API 边界缺口，已修复并固化为 `tests/redteam_round34.rs` 的 R143–R146（总数 145 → 149）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R143 | **`wsp3::rle_decode` 缺少绝对长度上限**：`from_wsp3` 的 `MAX_RAW_BYTES` 与 `huffman_decode` 的绝对护栏已有，但公开 `rle_decode` 只有 `min(expected, input.len()*130)` 相对容量约束；直接传入超 256 MiB 的 `expected` 与数 MB 合法重复字节流时会在拒绝前预留最高约 130 倍输入长度的缓冲区，绕过容器入口的绝对上限口径 | 低/中（公开解压入口内存放大 / 护栏不一致） | 1 次直接 `rle_decode(input, huge_expected)` 调用 | 新增 `wsp3/rle/guard.rs::output`，在预分配前拒绝 `expected > MAX_RAW_BYTES`，返回含“超过上限”的 `Error::Wire`；`rle_decode` 复用同一 256 MiB 上限，空流与正常往返不变 |
| R144 | **稀疏任务缩放的 `bias_f32` 判定被未命中规则清空**：`scale_task_units` / `scale_task_layers` / `scale_task_rows_patterns` / `scale_task_blocks_patterns` / `scale_task_rows_map` / `scale_task_blocks_map` 的 `keep_bias` 只看全部给定 λ / pattern / map 值；指向不存在行或块的 `λ<=0` 规则，或稠密层 λ 数组中未命中稀疏向量条目的 `λ<=0`，会在 trit / scale 结果完全不变时把稀疏 `bias_f32` 差分清空 | 低/中（稀疏变换语义错误 / f32 偏置静默丢失） | 1 次未命中键的负系数稀疏 map / pattern 或完整层 λ 调用 | 新增 `scale/keep.rs`，六类入口改为只检查 `edits` / `scales` / `bias_f32` 中实际命中条目的 λ；未命中任务的规则不影响 `bias_f32`，命中条目的 `λ<=0` 仍丢弃该任务 f32 偏置 |
| R145 | **分组量化与低秩残差把 `group=0` 静默夹成 1**：`quantize_grouped`、`quantize_grouped_bits` 与 `LowRankResidual::build` 都使用 `group.clamp(1, cols)`；调用方传 0 会得到按列块大小 1 切分的成功结果而不是非法块错误，与 `ScaleUnit::Block(0)` 等入口明确返回 `InvalidBlock` 的口径不一致 | 低/中（非法参数静默降级 / 语义漂移） | 1 次 `group=0` 的 GPTQ 或残差构造调用 | 新增 `gptq/group.rs::checked_group`，三处入口遇到 `group=0` 返回 `Error::InvalidBlock { block: 0 }`；`group > cols` 继续按 `cols` 截断，合法分组输出保持 |
| R146 | **`codec::from_wsp` 按伪造 `arch` 层数预先大块分配**：解析 `arch` 尺寸后立即 `Vec::with_capacity(sizes.len() - 1)`，尚未核对文本是否存在对应层记录；一条只有 `wsp1` 与超长 `arch 1 1 ...` 行的几十 KB 文本可声明数十万层并触发远大于输入的 `Layer` 数组预留，随后才报缺失 `layer` 行 | 低/中（公开解析入口内存放大 / 分配前契约校验缺失） | 1 次伪造超长 `arch` 行的 `from_wsp` 调用 | 新增 `codec/guard.rs::layers`，在预分配前校验后续有效行数不少于 `4·声明层数+2`（layer/scale/bias/row 与 end/checksum），不足时返回含“arch 声明”和“实际只有 N 行”的 `Error::Parse` |

补充审计记录：`codec/guard.rs`、`gptq/group.rs`、`scale/keep.rs`、`wsp3/rle/guard.rs` 与 `tests/redteam_round34.rs` 由 `module_budget.py --update` 登记（2821 文件全部有上限），`wsp3/rle.rs`（73 → 72）同步收紧。新增 7 条变异（`rle_decode` 跳过绝对上限、`positive` 把 λ=0 当保留、`rows_map` 回退按全部规则判偏置、`checked_group` 静默夹 1、`quantize_grouped` 与 `LowRankResidual::build` 绕过 group=0 检查、`from_wsp` 跳过层数行数预检）逐条 caught，登记表 550 → 557 条；本轮无旧变异锚点迁移。本轮无 Lean `.lean` 改动；`wsp3/**`、`scale/**`、`gptq.rs`、`gptq/**`、`residual.rs`、`codec/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十五轮补挖（2026-12-21）

沿 MCP HTTP 慢速连接总期限、任务缩放稀疏规则与单位索引的重复扫描、行为采样样本数与网络规模乘积四条边界继续审计，发现 4 处公开入口工作量护栏缺口，已修复并固化为 `tests/redteam_round35.rs` 的 R148–R150 与 `deadline.rs` 单元测试的 R147（红队目标测试 149 → 152，target 154 → 157）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R147 | **MCP HTTP 请求读取只有逐次读超时、没有整请求总期限**：`configure_stream` 的 15 秒逐次读超时只约束单次 `read`，慢速滴流（每 <15 秒发 1 字节）可让单连接长期占住工作线程，`MAX_CONNS=64` 被少量连接耗尽 | 中（慢速连接占用线程 / 资源边界缺失） | 1 条持续滴流的 TCP 连接 | 新增 `http/request/deadline.rs`：`Deadline::after(budget)` 记录整请求截止时间，每次读取只设置剩余预算为读超时，预算耗尽或读超时映射为 `408 Request Timeout`；`http/request/read.rs::read_request_within` 统一接入头部与请求体循环，`read_request` 仍使用 `REQUEST_WAIT`；`http.rs` 的 `reason()` 增加 408 状态文本 |
| R148 | **`scale_task_rows_patterns` / `scale_task_blocks_patterns` 模式匹配无工作量上限**：每个编辑 / scale / 偏置条目对 `patterns` 做多趟线性扫描（`keep::*_patterns` 与主匹配循环），复杂度约 `3 × 条目数 × 模式包含的 part/range 总数`，大条目数配大量模式可放大 CPU | 中（公开 API 计算量放大） | 1 次大任务向量上的模式缩放调用 | 新增 `scale/guard.rs`：`check_patterns` 按 `3 × 条目数 × 模式成本` 估算（`Any=1`、`Ranges=范围数`），超过 `MAX_SCALE_WORK = 5_000_000` 返回含“超过上限”的 `Error::Wire`；`scale_task_rows_patterns` 与 `scale_task_blocks_patterns` 在排序后、匹配前调用，原有 `validate_patterns` 调用与顺序保持不变 |
| R149 | **`scale_task_units` 单位索引反复扫描 `dims` 无工作量上限**：每个编辑 / scale / 偏置条目经 `dims::index_of` 线性扫描整张 `dims`，`keep::units` 还会再扫一遍，复杂度约 `2 × 条目数 × dims 长度`，大量重复前缀可放大 CPU | 中（公开 API 计算量放大） | 1 次大 `dims` 列表上的单位缩放调用 | `scale/guard.rs::check_units` 在 `ScaleUnit::Layer` 或空 `dims` 外按 `2 × 条目数 × dims 长度` 估算，超过 `MAX_SCALE_WORK` 返回含“超过上限”与条目 / dims 数的 `Error::Wire`；`scale_task_units` 在块号校验后、索引前调用 |
| R150 | **`certify::behavior_set` 与 `Oracle::sampled_behavior` 只限制样本数上限、不限制样本数 × 网络规模**：入口允许最多 65,536 个样本，但宽输入或大参数网络配合中等样本数即可触发数 GB 输入 / 输出分配或数亿次前向元素操作 | 中（公开 API 内存与 CPU 放大） | 1 次宽输入或大网络上的大样本行为采样调用 | 新增 `oracle/sampling_guard.rs::check`：按 `样本数 × (输入宽度 + 输出宽度 + 参数量)` 估算，超过 `MAX_SAMPLING_WORK = 5_000_000` 返回含“超过上限”的 `Error::Wire`；`certify::behavior_set` 与 `Oracle::sampled_behavior` 在样本数校验后、分配或前向循环前调用 |

补充审计记录：`http/request/deadline.rs`、`http/request/read.rs`、`scale/guard.rs`、`oracle/sampling_guard.rs` 与 `tests/redteam_round35.rs` 由 `module_budget.py --update` 登记（2826 文件全部有上限），`http/request.rs`（201 → 156）、`http.rs`（309 → 293）、`scale.rs`（499 → 494）、`oracle.rs`（295 → 291）同步收紧。新增 8 条变异（请求总期限退回固定 15 秒预算、模式匹配工作量上限绕过、rows / blocks patterns 分别绕过模式检查、`scale_task_units` 绕过单位索引检查、采样工作量上限绕过、`behavior_set` 与 `sampled_behavior` 分别绕过采样规模检查）逐条 caught，登记表 557 → 565 条；本轮无旧变异锚点迁移。本轮无 Lean `.lean` 改动；`cli/cli_mcp/http/**`、`scale/**`、`oracle/**`、`certify.rs` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十六轮补挖（2026-12-21）

沿 MCP HTTP 响应写出总期限、隐藏层对齐累计工作量、模式集合排序预处理成本与检查点分片状态不变量四条边界继续审计，发现 4 处公开入口边界缺口，已修复并固化为 `tests/redteam_round36.rs` 的 R152–R154 与 `respond.rs` 单元测试的 R151（红队目标测试 152 → 155，target 157 → 160）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R151 | **MCP HTTP 响应写出只有逐次写超时、没有整份响应总期限**：`respond` 直接三次 `write_all`，`configure_stream` 的 15 秒逐次写超时只约束单次写；大响应配慢读客户端可通过每次少量写入让线程长期存活 | 中（慢速连接占用线程 / 响应写出资源边界缺失） | 1 条持续慢读响应的 TCP 连接 | 新增 `http/respond.rs`：`respond_within` 为响应头、空行与响应体共享同一 `Instant` 截止时间，每次 `write` 前按剩余预算设置写超时，预算耗尽返回 `TimedOut`（`Ok(0)` 与 `Interrupted` 分别按 `WriteZero` / 重试处理）；`http.rs` 的 `respond` 接入该模块 |
| R152 | **`merge::align` 只按单层估算贪心比较量，漏算隐藏层累计克隆成本**：每层 `permute_rows` 都会克隆整个网络，原 `check_work` 只检查单层 `rows²×(cols+1)`，深层大形状可让累计克隆与比较成本远超单层估算 | 中（公开 API 累计 CPU / 复制放大） | 1 次深层大形状网络上的 `align` 调用 | 新增 `merge/guard/total.rs::check`：按 `隐藏层数 × 总权重面积 + Σ(隐藏层 rows²×(cols+1))` 估算累计工作量，超过 `MAX_ALIGN_WORK = 100_000_000` 返回含“隐藏层对齐累计工作量”和“超过上限”的 `Error::Wire`；`merge::align` 在克隆 `other` 后、逐层对齐前调用 |
| R153 | **任务缩放模式集合的克隆与排序预处理成本未计入护栏**：`scale_task_rows_patterns` / `scale_task_blocks_patterns` 先克隆 `patterns` 并 `sort_by_key(Reverse(specificity()))`，`specificity()` 每次比较会重复遍历全部 `parts`；R148 的 `check_patterns` 发生在排序之后且只按 `parts.len()==arity` 计价，空 / 小任务向量配大量长分段模式可绕过 | 低/中（公开 API 预处理 CPU 放大） | 1 次空任务向量配大量长分段模式集合的缩放调用 | 新增 `scale/guard/setup.rs::check`：按 `分段总数 × (2×排序层数 + 1)` 估算克隆与排序工作量，超 `MAX_SCALE_WORK = 5_000_000` 返回含“模式集合排序估计工作量”和“超过上限”的 `Error::Wire`；由 `validate_patterns` 在有限性校验后统一调用 |
| R154 | **检查点 JSON 不校验分片状态自洽**：`wire::checkpoint_from_value` 只校验计数器之和与 `entries`、`behavior_checked` 及 oracles 上限，接受 `shard=0` 却带 entries/head/oracles 的伪起点，或 `shard>entries`（违反每片至少一条记录）的状态，`ShardReplay::resume` 会按畸形进度继续 | 低/中（检查点状态不变量缺失 / 恢复语义错误） | 1 份手工伪造的检查点 JSON | 新增 `wire/compose/checkpoint/check_state.rs::check`：`shard=0` 要求 `entries=0`、`head=GENESIS` 且 `oracles` 为空；`shard>0` 要求 `entries >= shard`；错误返回含 `checkpoint` 与关键字段的 `Error::Wire`；既有 round16 oracle 上限测试夹具同步改为合法 `shard=1, entries=1, applied=1` |

补充审计记录：`http/respond.rs`、`merge/guard/total.rs`、`scale/guard/setup.rs`、`wire/compose/checkpoint/check_state.rs` 与 `tests/redteam_round36.rs` 由 `module_budget.py --update` 登记（2835 文件全部有上限），`http.rs`（293 → 273）同步收紧。新增 4 条变异（HTTP 响应写出总期限退化为 15 秒、align 跳过累计工作量检查、模式集合预处理护栏放行、checkpoint 跳过状态自洽检查）逐条 caught，登记表 565 → 569 条；旧变异 `wspace-merge: 对齐比较量护栏放行` 迁移为 `对齐累计工作量护栏放行`，锚点改到 `merge/guard/total.rs` 的累计上限条件（原单层 `check_work` 已被累计护栏覆盖），并同步调整 `redteam_round4.rs` / `redteam_round16.rs` / `redteam_round26.rs` 的检查点夹具与对齐断言以匹配新的前置拒绝。本轮无 Lean `.lean` 改动；`cli/cli_mcp/http/**`、`merge/**`、`scale/**`、`wire/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十七轮补挖（2026-12-21）

沿剩余 `#[rustfmt::skip]` 隐藏公开入口与相邻任务缩放选择器的参数校验一致性继续审计，发现 4 处错误类型吞并、畸形模式静默失配、归约重复选择器静默覆盖与合法有限大权重被拒绝问题，已修复并固化为 `tests/redteam_round37.rs` 的 R155–R158（红队目标测试 160 → 164）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R155 | **检查点 JSON 可选计数错类型被静默吞成 0**：`wire::checkpoint_from_value` 使用 `field("applied").unwrap_or(0)` 等写法读取 `applied` / `rolled_back` / `skipped` / `behavior_checked`，`field` 返回的 `Err` 连同缺失情况一起被 `unwrap_or(0)` 吞掉；`applied="坏"`、`rolled_back=-1`、`skipped=true`、`behavior_checked=1.5` 与缺失字段一样变成 0，畸形检查点在 `entries=0` 时可直接通过 | 低/中（检查点参数校验缺口 / 错类型静默归一） | 1 份带非数字可选计数的手工检查点 JSON | 新增 `wire/compose/checkpoint/counts.rs`：缺失或 `null` 仍按 0 兼容，出现时要求 `as_u64` 且可转 `usize`，否则返回含字段名与“非负整数”的 `Error::Wire`；计数器之和与 `entries`、`behavior_checked` 一致性及溢出校验一并迁入 |
| R156 | **直接构造 `UnitPattern` 的错段数被静默当作永不匹配**：`scale_task_rows_patterns` / `scale_task_blocks_patterns` 只校验 λ 有限性，`parts.len() != arity` 的 pattern 在匹配循环中永远返回不匹配，调用方收到“成功但原样返回”的任务向量；MCP / CLI JSON 入口已拒绝错段数键，公开结构体字段路径却绕过 | 低/中（公开 API 参数校验缺口 / 静默无操作） | 1 次直接传 `parts` 段数不足模式的公开缩放调用 | 新增 `scale/guard/arity.rs`：`validate_patterns` 增加 `arity` 入参，行模式要求 2 段、块模式要求 3 段，否则返回含“需要 N 段，得到 M 段”的 `Error::Wire`；保留 `setup::check` 先执行以不改变 R153 预处理护栏的拒绝口径 |
| R157 | **任务缩放 map / patterns 选择器归约后重复键被静默覆盖**：MCP 与 CLI 各自解析 `row_lambdas_map` / `block_lambdas_map` / `*_patterns`，把键解析成 `usize` 后直接 `BTreeMap::insert` 或追加 `Vec`；`{"0:0":0.0,"00:0":1.0}` 这类文本不同但归约坐标相同的键只保留一条，等价模式也按输入顺序静默压掉其余规则 | 低/中（选择器静默覆盖 / 结果依赖键顺序） | 1 次含泛化等价重复键的 MCP 或 CLI 缩放调用 | 新增 `scale/selectors.rs`，MCP 与 CLI 共用同一套行 / 块 map 与模式解析：归约坐标已存在返回含“同一坐标”的错误，`parts` 已存在返回含“重复”的模式错误；`mcp/mcp_task.rs` 与 `cli/cli_task.rs` 仅保留 JSON 装载包装 |
| R158 | **`Weights::to_layer_with_bias` 拒绝合法有限大权重且非有限错误归类不一致**：隐藏 skip 入口直接调 `trit_learn::ternarize`，行绝对值在 f32 求和；`[f32::MAX, f32::MAX]` 等合法有限行求和溢出为 `+∞`，scale 变成非有限后被 `Layer::with_scales` 以 `InvalidScale` 拒绝；手工构造 `Weights` 传入 `NaN` / `±∞` 也先跑完量化才报 `InvalidScale`，与 `read_values` 的前置“非有限值”口径不一致 | 中（合法公开输入被拒绝 / 非有限错误归类不一致） | 1 次 `[f32::MAX, f32::MAX]` 或含非有限值的 `Weights::to_layer` 调用 | 新增 `safetensors/quant.rs`：入口先逐元素检查权重与偏置有限性，非有限值返回含行 / 列下标与“非有限值不能三值化”的 `Error::Wire`；行 absmean 保持原 f32 快路径，仅当 f32 求和非有限时以 f64 求和后再转回 f32，再走 `quantize_with_scale` |

补充审计记录：`wire/compose/checkpoint/counts.rs`、`scale/guard/arity.rs`、`scale/selectors.rs`、`safetensors/quant.rs` 与 `tests/redteam_round37.rs` 由 `module_budget.py --update` 登记（2840 文件全部有上限），`wire/compose/checkpoint.rs`（65 → 60）、`scale/guard.rs`（74 → 73）、`mcp/mcp_task.rs`（634 → 530）、`cli/cli_task.rs`（674 → 588）、`safetensors.rs`（473 → 453）同步收紧。新增 4 条变异（checkpoint 可选计数错类型被吞成 0、模式段数校验放行、选择器重复坐标检查放行、有限大权重三值化溢出兜底失效）逐条 caught，登记表 569 → 573 条；旧变异 `wspace-task-scale: 模式优先级反了`、`区间顺序不校验`、`集合只取第一段`、`* 混用不报错` 与 `bias: 符号反转` 随解析 / 量化逻辑搬迁同步迁移锚点并重新逐条 caught。本轮无 Lean `.lean` 改动；`scale/**`、`wire/**`、`mcp/mcp_task.rs`、`cli/cli_task.rs`、`safetensors/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第三十八轮补挖（2026-12-21）

沿公开 `Layer::from_f32` 与其余 `#[rustfmt::skip]` 隐藏入口继续审计，发现 3 处有限大权重三值化边界、检查点直接构造状态校验与 GPTQ 空形状校验问题，已修复并固化为 `tests/redteam_round38.rs` 的 R159–R161（红队目标测试 164 → 167）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R159 | **`Layer::from_f32` 拒绝合法有限大权重且非有限错误归类不一致**：公开构造入口仍直接调用 `trit_learn::ternarize` 做行绝对值 f32 求和，`[f32::MAX, f32::MAX]` 等合法有限权重求和溢出成 `+∞`，scale 非有限后被 `Layer::with_scales` 以 `InvalidScale` 拒绝；手工传入 `NaN` / `±∞` 权重也只能得到同类 `InvalidScale`，与 `safetensors` 入口的前置“非有限值”口径不一致 | 中（合法公开输入被拒绝 / 非有限错误归类不一致） | 1 次 `Layer::from_f32` 或 `Net::from_f32` 调用 | `safetensors/quant.rs` 的 `layer_parts` 提升为 `pub(crate)` 并复用：先逐元素检查权重（带行列下标）与 bias 有限性并返回含“非有限值不能三值化”的 `Error::Wire`，行 absmean 以 f32 快路径 + f64 溢出兜底计算；`Layer::from_f32` 收回为共享 helper 调用，`Net::from_f32` 传递修复 |
| R160 | **`ShardReplay::push` 不校验直接构造检查点的状态不变量**：`Checkpoint` 字段公开，`ShardReplay::resume` 直接接收并传入 `ShardCursor` / `ReplayState`；JSON 入口（R154 / R155）与 `verify_checkpoint` 会拒绝的 `shard=0` 带计数或表、`shard>entries`、计数之和与 `entries` 不等或 `behavior_checked > entries` 等畸形检查点，在公开结构体构造路径上可被继续重放并生成不一致的 `ReplayReport` | 低/中（公开 API 状态不变量绕过 / 重放计数错误） | 1 个手工构造的 `Checkpoint` 加一次 `ShardReplay::resume().push()` | 新增 `shard/resume.rs::check`：`ShardReplay::push` 在解析下一分片前校验 oracle 表数量上限与逐项合法性、`shard=0` 的创世空起点、`shard>0` 的 `entries >= shard`、计数和与 `entries` 一致且 `behavior_checked <= entries`，不满足返回含“检查点”的 `Error::Audit` |
| R161 | **`gptq::absmean` 对空形状返回成功**：`absmean` 只做 `check_shape` 和有限性检查，未像 `quantize_grouped` / `quantize_grouped_bits` / `Weights::to_layer_with_bias` 一样拒绝零行或零列；`absmean(&[], 0, 0)`、`absmean(&[], 1, 0)` 会返回空结果或带 `1.0` scale 的伪层结果，与相邻入口的 `EmptyLayer` 契约不一致 | 低（非法形状静默返回 / 调用方契约不一致） | 1 次空形状 `gptq::absmean` 调用 | `gptq::absmean` 在形状与有限性检查后新增 `rows == 0 || cols == 0` 判断，返回 `Error::EmptyLayer { rows, cols }`，与其余 GPTQ / 三值化入口一致 |

补充审计记录：`shard/resume.rs` 与 `tests/redteam_round38.rs` 由 `module_budget.py --update` 登记（2842 文件全部有上限），`net.rs`（665 → 648）按实际代码收紧；`gptq.rs` 保持 115 行上限。新增 3 条变异（`Layer::from_f32` 绕过共享偏置非有限预检、`ShardReplay::push` 跳过检查点计数校验、`gptq::absmean` 跳过空形状检查）逐条 caught，登记表 573 → 576 条；旧变异 `wspace-shard: 流式重放失败推进游标` 与 `流式重放直接改写状态不回滚` 随 `ShardReplay::push` 行布局调整迁移锚点并重新 caught。本轮无 Lean `.lean` 改动；`net.rs` 属证明域，`lean_proof_triple`、`wsp_lean_align` 与 `lake build` 复核通过，`gptq.rs` 与 `shard/**` 不在 `.github/lean-scope.txt`。

## 第三十九轮补挖（2026-12-21）

沿验证集评估工作量护栏、MCP HTTP 会话生命周期与恢复游标继承 oracle 表三条边界继续审计，发现 3 处公开 API 边界缺口，已修复并固化为 `tests/redteam_round39.rs` 与 `cli/cli_mcp/http_round39_tests.rs` 的 R162–R164（红队目标测试 167 → 169）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R162 | **`Oracle::outputs_of` 缺少验证集评估工作量护栏**：`outputs_of` 只做 `check_arch` 后逐样本前向，未调用已有的 `oracle::sampling_guard::check`；`Behavior::of`、`mismatches` / `loss` / `exact` / `accuracy`、`eval::evaluate`、`wire::classification_value` 等公开路径可被大样本 × 大网络触发未受护栏的工作量放大，与 R150 覆盖的行为采样入口口径不一致 | 中（公开 API 计算量放大 / 护栏不一致） | 1 次大样本验证集上的 `outputs_of` 或 `evaluate` 调用 | `outputs_of` 在 `check_arch` 后调用 `sampling_guard::check(net, self.len(), "验证集评估")`，按 `样本数 × (输入宽度 + 输出宽度 + 参数量)` 估算并复用 `MAX_SAMPLING_WORK = 5_000_000`，超过上限返回含“超过上限”的 `Error::Wire`；小样本评估保持可用，R124 旧夹具改为 `top=100`、1000 样本以继续命中复核护栏 |
| R163 | **MCP HTTP 的 `initialize` 通知也创建会话**：`is_initialize` 只检查 `method == "initialize"`，缺 `id` 时仍视为握手，无 `Mcp-Session-Id` 的 `POST /mcp` 发送通知式 `initialize` 仍命中握手分支并调用 `sessions.open()` 返回 202 与 `Mcp-Session-Id`；重复 64 次可耗尽 `MAX_SESSIONS = 64`，使随后合法 `initialize` 请求收到 `503` | 低/中（会话表耗尽 / 通知与请求语义混淆） | 64 条无 `id` 的 `initialize` 通知 | `is_initialize` 增加 `message.get("id").is_some()` 条件，通知式 `initialize` 返回 `400` 且不创建会话 / 不写会话头；合法带 `id` 握手继续返回 `200` 与 `Mcp-Session-Id` |
| R164 | **`ShardCursor::resume` 接受未经校验的继承 oracle 表**：公开不可错构造器直接接收 `Vec<Value>`，`ShardCursor::push` 的 `parse_shard` 只校验局部 oracle 表，不校验继承的 `self.table`；直接传入 `vec![Value::Null]` 后推入局部空表且 `oracle_parent: Some(0)` 的下一分片可绕过检查返回成功，R160 只覆盖了 `ShardReplay::resume` 路径 | 低/中（公开构造器状态不变量绕过 / 非法 oracle 表进入审计） | 1 次 `ShardCursor::resume` 注入伪造表后 `push` 合法分片 | 新增 `shard/resume.rs::check_cursor`：校验继承 oracle 表数量上限与逐项 `check_logged_oracle`，要求 `shard=0` 为 `entries=0` / 创世链头 / 空表，`shard>0` 时 `entries >= shard`；`ShardCursor::push` 在解析前调用，R113 分片计数溢出夹具同步使用合法 `entries == shard == usize::MAX` |

补充审计记录：`cli/cli_mcp/http_round39_tests.rs` 与 `tests/redteam_round39.rs` 由 `module_budget.py --update` 登记（2844 文件全部有上限），`http.rs`（273 → 272）与 `shard/resume.rs`（51 → 45）同步收紧；`oracle.rs` 保持 291 行、`shard.rs` 保持 655 行上限。新增 3 条变异（`outputs_of` 跳过验证集评估工作量护栏、`initialize` 通知也开新会话、`ShardCursor::push` 跳过继承 oracle 表校验）逐条 caught，登记表 576 → 579 条；本轮无旧变异锚点迁移。同步调整 `redteam_round26.rs` 的 R113 游标构造与 `redteam_round29.rs` 的 R124 样本数 / top 参数以匹配新不变量与前置护栏。本轮无 Lean `.lean` 改动；`oracle.rs`、`shard/**`、`cli/cli_mcp/http.rs` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第四十轮补挖（2026-12-21）

沿分析与解释护栏的剩余入口、`repair` 公开搜索 API 及隐藏 `#[rustfmt::skip]` MCP `wsp_repair` 分支继续审计，发现 3 处工作量与预算护栏缺口，已修复并固化为 `tests/redteam_round40.rs` 的 R165–R167（红队目标测试 169 → 172）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R165 | **`analyze_pairs` / `analyze_triples` 组合枚举未计入工作量护栏**：两个入口只调用 `work::prepare` 按单候选筛选（`2×参数量²×样本数`）估算，未乘组合数；组合数预算由调用方传入，公开 API 与 MCP `wsp_propose` 可传 `usize::MAX`，中等参数网络可通过单候选护栏后在每个点对 / 三元组上克隆网络并前向，形成二/三次方放大 | 中（公开 API 组合枚举 CPU 放大 / 护栏口径不一致） | 1 次中等网络配超大 `max_pairs` 或 `max_triples` 的公开分析调用 | 新增 `analyze/work/combination.rs::check_combination_work`：按 `组合数 × 样本数 × 参数量` 估算，超过 100,000,000 返回含“双编辑分析组合枚举计算量” / “三编辑分析组合枚举计算量”和“超过上限”的 `Error::Wire`；`analyze_pairs` 与 `analyze_triples` 在组合预算校验后、枚举循环前调用 |
| R166 | **`repair` 缺少全候选筛选与半径 1 种子内存护栏**：公开 `repair` 仅受单次 `oracle.loss` 的 R162 评估护栏约束，未像 `analyze` / `explain_sample` 一样按全候选筛选估算；大参数网络配单样本验证集可通过单次评估后物化 `O(参数量)` 个候选、逐个克隆网络并保存全部种子状态，公开 API、MCP `wsp_repair` 与 CLI `repair` 均可触发 | 中（公开 API 内存与 CPU 放大 / 护栏不一致） | 1 次大参数网络配单样本验证集的 `repair` 或 MCP `wsp_repair` 调用 | 新增 `repair/guard.rs::check_candidates`，按 `候选数 × 参数量 × 样本数 × 2` 估算（候选数覆盖无作用域与带作用域 / 行原语展开），超过 100,000,000 返回含“精确修补全候选筛选计算量”和“超过上限”的 `Error::Wire`；`repair` 在精确解与 `max_edits==0` 早退后、进入 BFS 或物化候选前调用，返回参数量 |
| R167 | **`repair` 搜索预算参数无工作量护栏**：`RepairOptions` 的 `exhaustive_states`、`exhaustive_pairs`、`beam_width` 与 `max_edits` 均为公开字段，MCP schema 只设 `minimum: 1`；放大 `exhaustive_states` 可让小网络绕过默认 200,000 状态上限进入 BFS，放大 `exhaustive_pairs` 可放开半径 2 穷举，放大束宽 / 编辑数可让束搜索按 `深度 × 束宽 × 候选 × 样本 × 参数` 放大，公开与 MCP / CLI 路径共享同一缺口 | 中（公开 API 与 MCP 搜索预算放大 / 资源边界缺失） | 1 次小网络配超大 `exhaustive_states`、`exhaustive_pairs` 或 `beam_width` 的 `repair` 调用 | `repair/guard.rs` 新增三处估算并在执行前拒绝超限：`bfs_candidates` 按状态空间上界 × 候选 × 样本 × 参数 × 2，`exhaustive_pairs` 按候选对 × 样本 × 参数 × 2 且资格检查改用 `checked_mul`，`beam_seeds` 在排序前按 `(max_edits-1) × 束宽 × 候选 × 样本 × 参数 × 2`；超限返回含对应标签与“超过上限”的 `Error::Wire`，小网络默认 BFS / 半径 1 与合法束搜索保持原行为 |

补充审计记录：`analyze/work/combination.rs`、`repair/guard.rs` 与 `tests/redteam_round40.rs` 由 `module_budget.py --update` 登记（2847 文件全部有上限），`analyze.rs`（353）、`analyze/work.rs`（6）与 `repair.rs`（242）维持原上限。新增 4 条变异（组合枚举、全候选筛选、BFS 搜索与束搜索护栏比较方向反转）逐条 caught，登记表 579 → 583 条；本轮无旧变异锚点迁移与旧夹具调整。`repair.rs` 与 `repair/**` 属 `.github/lean-scope.txt` 证明域，本轮无 Lean `.lean` 改动，Lean 门禁复核既有 WSPNetRepair 模型与向量并通过；`analyze.rs` 与 `analyze/work/**` 不在证明域。

## 第四十一轮补挖（2026-12-21）

沿调权评估次数、三方重放逐编辑分类与多任务 f32 偏置合并三条公开 API 工作量边界继续审计，发现 3 处工作量护栏缺口，已修复并固化为 `tests/redteam_round41.rs` 的 R168–R170（红队目标测试 172 → 175）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R168 | **`tune_task_weights*` 坐标下降评估次数与合并 / 验证工作量无护栏**：`tune_with` 的最坏评估次数为 `1 + rounds × 任务数 × 网格大小`，每次评估都会重新合并并验证；公开 `rounds=usize::MAX`、超大任务列表或网格可让 `tune_task_weights_metric` / `tune_task_weights_with` 与 MCP / CLI 调权路径持续放大 CPU | 中（公开 API 评估循环 CPU 放大 / 资源边界缺失） | 1 次超大 `rounds` 或任务 × 网格组合的调权调用 | 新增 `tune/guard.rs::check`：按最大评估次数 ×（合并工作量 + 样本验证工作量）估算，超过 100,000,000 返回含“任务权重调优估计计算量”和“超过上限”的 `Error::Wire`；`tune_task_weights_metric` 与 `tune_task_weights_with` 在网格校验后、坐标下降前调用 |
| R169 | **`rebase` 逐编辑分类无工作量护栏**：`SetBias` 每次比较整层 `bias_f32`、冲突时哈希整层；行操作比较 / 指纹整行，tile 操作复制比较整个矩形；公开 `Patch` 的重复编辑与大形状网络可把分类成本放大到补丁条数 × 层规模 | 中（公开 API 逐编辑 CPU 放大） | 1 次大行数层配大量重复 `SetBias` 的 `rebase` 调用 | 新增 `rebase/guard.rs::check`：按 `SetBias` 的 `4×行数`、行操作 `4×列数`、tile 操作 `4×元素数` 估算逐编辑分类成本，超过 100,000,000 返回含“三方重放逐编辑分类估计计算量”和“超过上限”的 `Error::Wire`；`rebase` 在 `patch.validate` 后、分类循环前调用 |
| R170 | **多任务 `f32` 偏置合并按行 × 任务循环无护栏**：`merge_bias_f32` 对每一行遍历全部非零权重任务并做 `HashMap` 查询，`merge_tasks` / `merge_tasks_weighted*` 及调权验证均可由大行数网络配大量任务放大到 `行数 × 参与任务` 次循环 | 中（公开 API 合并 CPU 放大 / 护栏不一致） | 1 次大行数网络配大量任务的加权或普通 `merge_tasks*` 调用 | 新增 `task_merge/bias/guard.rs::check`：按 `行数 × 参与任务 + 偏置条目` 估算，超过 100,000,000 返回含“多任务 f32 偏置合并估计计算量”和“超过上限”的 `Error::Wire`；`merge_bias_f32` 在建索引和逐行循环前调用，所有多任务合并入口共用 |

补充审计记录：`tune/guard.rs`、`rebase/guard.rs`、`task_merge/bias/guard.rs` 与 `tests/redteam_round41.rs` 由 `module_budget.py --update` 登记（2851 文件全部有上限）；`tune.rs`（362）、`rebase.rs`（81）与 `task_merge/bias.rs`（100）维持原上限。新增 3 条变异（调权评估、三方重放分类与偏置合并护栏比较方向反转）逐条 caught，登记表 583 → 586 条；本轮无旧变异锚点迁移与旧夹具调整。本轮无 Lean `.lean` 改动；`tune.rs` / `tune/**`、`rebase.rs` / `rebase/**`、`task_merge.rs` / `task_merge/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第四十二轮补挖（2026-12-21）

沿单元移植大行集输出、每任务 DARE 零权重任务与加权 DARE rate 校验顺序三条公开 API 边界继续审计，发现 3 处输出放大与计数 / 错误优先级不一致，已修复并固化为 `tests/redteam_round42.rs` 的 R171–R173（红队目标测试 175 → 178）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R171 | **`transplant_units` 大行集输出无规模护栏**：入口校验行号越界 / 重复、目标层非残差与无 `bias_f32` 后，逐行复制本层 `src.cols()` 行权重及下一层 `next_src.rows()` 列出边并直接构造 `Vec<Edit>`；`Vec` 容量按行集与层规模线性叠加，公开入口可传大行集把输出 `Patch` 放大到远超两个网络的数千万条编辑，且 `Layer::with_scales` 只做表面积溢出校验、未复用分配上限 | 中（公开 API 输出内存放大） | 1 次大列数 / 大下一层网络配大行集切片的 `transplant_units` 调用 | 新增 `transplant/guard.rs::check`：按 `选中行数 ×（本层列数 + 下一层行数 + 2）` 以 u128 饱和计算估算，超过 5,000,000 返回含“单元移植输出估计计算量”和“超过上限”的 `Error::Wire`；`transplant_units` 在解析目标下一层、进入编辑循环前调用 |
| R172 | **每任务 DARE 对零权重任务仍做过滤与克隆并计入 `dropped`**：`merge_tasks_weighted_per_task_dare_report` 在 `rate > 0` 时对包括 `weights[index] == 0.0` 在内的全部任务执行 DARE 过滤、克隆保留编辑与 `scales` / `bias_f32`，并把丢弃数累加到报告；随后加权合并完全忽略零权重任务，导致 `ignored_tasks > 0` 时 `dropped` 仍含被忽略任务的丢弃数（例如单任务权重 0、编辑被过滤时 `dropped = 1`、`voted = 0`、结果等于 base），与“零权重任务完全不参与”的语义不一致 | 低/中（报告计数语义不一致 / 无效过滤开销） | 1 次含零权重任务的每任务 DARE 合并 | 新增 `task_merge/dare/guard.rs::sparse_task`：`weight == 0.0` 时直接返回 `task.empty()`，跳过过滤与克隆且不改 `dropped`；正权重任务沿用原过滤、克隆与丢弃计数，R172 回归覆盖活跃任务保留 / 丢弃与零权重任务 `dropped = 0` |
| R173 | **加权 DARE 对非法 rate 校验过晚且错误优先级不一致**：`merge_tasks_weighted_dare_report` 先跑完整加权投票、scale 与偏置合并，最后才在 `sparse_after_vote` → `dare_drop` 中校验 rate；每任务 DARE 变体则在任何合并前校验。非法 rate（`1.0`、`-0.5`、`NaN`）会先触发完整合并乃至 R170 偏置合并护栏，基准不一致且 rate 非法时先返回 `Error::Audit` 而非 `Error::InvalidRate` | 低/中（参数校验过晚 / 错误优先级不一致） | 1 次非法 rate 的 `merge_tasks_weighted_dare` 或 `merge_tasks_dare` 调用 | 新增 `task_merge/dare/guard.rs::validate_rate` 并由两个加权 DARE 变体共用；`merge_tasks_weighted_dare_report` 开头依次执行 `validate_weights` 与 `validate_rate`，保持 weights 错误优先，再进入合并，R173 回归覆盖三种非法 rate、不匹配 base 与 weights 错长度 |

补充审计记录：`transplant/guard.rs`、`task_merge/dare/guard.rs` 与 `tests/redteam_round42.rs` 由 `module_budget.py --update` 登记（2854 文件全部有上限）；`transplant.rs`（88 → 82）与 `task_merge/dare.rs`（164 → 151）同步收紧。新增 3 条变异（单元移植输出、每任务 DARE 零权重跳过与加权 DARE rate 校验条件反转）逐条 caught，登记表 586 → 589 条；旧变异 `wspace-per-task: 任务编辑不丢弃`、`wspace-scale: per-task 丢任务 scale`、`dare: per-task 丢弃计数不累加` 随过滤逻辑搬迁到 `task_merge/dare/guard.rs` 迁移锚点并重新逐条 caught。本轮无 Lean `.lean` 改动；`transplant.rs` / `transplant/**` 与 `task_merge.rs` / `task_merge/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第四十三轮补挖（2026-12-21）

沿权重差分、批量行内定位与学习式全点打分三条公开 API 输出 / 累计成本边界继续审计，发现 3 处规模护栏缺口，已修复并固化为 `tests/redteam_round43.rs` 的 R174–R176（红队测试实际 `--list` 179 → 182，含既有 CLI 回归 1 条；上一轮文档基线记 178 条）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R174 | **`delta::diff_weights` 大形状候选向量与排序无规模护栏**：完成 `trim` 与形状校验后直接把两份 `Weights` 三值化成层并逐行逐列扫描，三值变化时向 `candidates: Vec<(f64, Edit)>` 追加编辑，随后排序并克隆前 `keep` 条进 `Patch`；公开 `Weights` 字段构造大形状（如 1000×1000）可用两份 4 MB 输入把候选与克隆峰值放大到百万级编辑及排序成本，且此前只在 R94 / R141 修过重要度溢出与 `trim` 校验 | 中（公开 API 输出内存 / 排序放大） | 1 次 1000×1000 `Weights` 配 `trim=1.0` 的 `diff_weights` 调用 | 新增 `delta/guard.rs::check`：在 `to_layer_with_bias` 与扫描前按 `rows × cols + rows` 以 u128 饱和估算候选规模，超过 `MAX_DIFF_CELLS = 1_000_000` 返回含“权重差分候选计算量”和“超过上限”的 `Error::Wire`；小形状正常差分保持原结果 |
| R175 | **`localize::localize` 批量行内定位累计工作量漏算**：两级入口先跑行探针（受 `check_probe_work` 约束），再对 `probe.top` 的每行调用 `localize_row`；单行护栏只估算单行 `(1 + 2×位置数) × 样本数 × 参数量`，`top_rows` 放大时整批行内复核总量是行数倍，1000 行×单列网络配 20 样本可通过 40M 行探针护栏和 0.2M 单行护栏，却累计约 200M 前向元素操作 | 中（公开 API 批量定位 CPU 放大 / 护栏口径不一致） | 1 次 1000 行单列网络配 20 样本的 `localize` 调用（`row_budget=top_rows=1000`、`max_trits=0`） | 新增 `localize/guard.rs::check`：按 `row_budget` 与总行数确定可定位行上界，再与 `top_rows` 取小，按最大列数 + 1 与 `max_trits` 确定探测位置数，估算 `行数 × (1 + 2×位置数) × sample.max(1) × 参数量`（u128 饱和），超过 100,000,000 返回含“行内定位批量复核计算量”和“超过上限”的 `Error::Wire`；`localize` 在 `probe_rows_adaptive` 前调用，`localize_row` 单行护栏不变 |
| R176 | **`learned::propose` / `gradient_scores` 全点输出候选无规模上限**：两入口先调用 `prepare_learning` 的 CPU 估算（`2 × 候选数 × (样本数 + 最大列数)`），再物化 `2 × 参数量` 条 `ScoredEdit`（含 `Edit` 与分数）并全量排序；单样本窄列网络（如一层 1×300000，参数量 600000）只有 7.2M 估算工作即可通过护栏，却可产出 1,200,000 条候选并占用数十 MB 以上内存，`gradient_scores` 还额外建立按行分配的梯度缓存 | 中（公开 API 输出内存放大 / 护栏缺口） | 1 次 `Net::zeros(&[1, 300000])` 配 1 样本验证集的 `propose` 或 `gradient_scores` 调用 | 新增 `learned/guard.rs::check_output`：先 `oracle.check_arch(net)?` 再按 `2 × trit_count` 估算输出候选数，超过 `MAX_LEARNED_OUTPUT = 1_000_000` 返回含“{入口}输出候选”和“超过上限”的 `Error::Wire`；`propose` 与 `gradient_scores` 在 `FeatureTable::new` 前调用，`samples_from_analysis` 保持原路径 |

补充审计记录：`delta/guard.rs`（17）、`localize/guard.rs`（51）、`learned/guard.rs`（19）与 `tests/redteam_round43.rs`（78）由 `module_budget.py --update` 登记（2854 → 2858 文件全部有上限，debt=0）；`delta.rs`（130）、`localize.rs`（279）、`learned.rs`（364）与 `learned/gradient.rs`（105）通过合并空行保持原上限。新增 3 条变异（权重差分候选护栏、行内定位批量复核护栏与学习式输出候选上限比较方向反转）逐条 caught，登记表 589 → 592 条；本轮无旧变异锚点迁移。本轮无 Lean `.lean` 改动；`delta.rs` / `delta/**`、`localize.rs` / `localize/**`、`learned.rs` / `learned/**` 均不在 `.github/lean-scope.txt`，Lean 门禁只复核既有模型与向量。

## 第四十四轮补挖（2026-12-22）

沿 `Patch::diff_exact` 行级 gauge 搜索、`Patch::diff` 候选编辑输出与 MCP HTTP JSON-RPC 批次响应放大三条公开入口边界继续审计，发现 3 处资源边界缺口，已修复并固化为 `tests/redteam_round44.rs` 的 R177–R178 与 `cli/cli_mcp/http_round44_tests.rs` 的 R179（红队目标测试 182 → 184，lib 单元测试同步 +1）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R177 | **`Patch::diff_exact` 行级 gauge 搜索无工作量护栏**：入口在架构校验后立即克隆整网，随后 `rows::align` 调用 `gauge_ops` 对每个目标行扫描剩余行并比较整行 trits、bias、scale 与 `bias_f32`，最坏成本为 `O(rows² × cols)`；逆序行层（例如 5000 行单列、各行唯一 scale）用很小输入即可把行比较放大到约 125,000,000 估算工作量 | 中（公开 API 二次方 CPU 放大） | 1 次 5000 行单列、目标行逆序的 `Patch::diff_exact` 调用 | 新增 `edit/guard.rs::check_exact`：在克隆与逐层对齐前按各层 `rows² × (cols + 4)` 以 u128 饱和累计，超过 100,000,000 返回含“diff_exact: 行级 gauge 对齐工作量”和“超过上限”的 `Error::Wire`；小形状行置换、取反与 scale 对齐保持原结果 |
| R178 | **`Patch::diff` 大层差异生成候选编辑无规模上限**：入口只校验架构一致后逐层逐点扫描，任何差异都会向 `Vec<Edit>` 推入 `SetTrit` / `SetBias` / `SetScale`；单层最多产生 `rows × cols + 2 × rows` 条编辑，1001×1000 的零权重网对即可把约 200 万字节输入放大为百万级编辑向量与数十 MB 内存 | 中（公开 API 输出内存放大） | 1 次 1001×1000 网络的 `Patch::diff` 调用 | 新增 `edit/guard.rs::check_diff`：在分配编辑向量前按各层 `rows × cols + 2 × rows` 以 u128 饱和累计，超过 1,000,000 返回含“权重补丁候选编辑估算”和“超过上限”的 `Error::Wire`；小形状差集与残差拓扑校验保持原行为 |
| R179 | **MCP HTTP JSON-RPC 批次条目无上限，可放大响应内存与写出量**：`POST /mcp` 解析 32 MiB 内任意非空数组后逐条派发并收集 `responses: Vec<Value>`，再统一序列化；单条 `tools/list` 请求仅数十字节却返回完整工具表，批次可把输入成倍放大为响应树与线协议体量，并复用到 64 条并发连接线程 | 中（公开入口输出内存放大 / 并发放大） | 1 次 65 条以上 `tools/list` 或 `ping` 的 `POST /mcp` 批次 | 新增 `cli/cli_mcp/http/batch.rs`：`MAX_BATCH = 64`，空批次检查后、打开会话与派发前条目超过 64 时返回 HTTP 413 与含“JSON-RPC 批次条目”和“超过上限”的 JSON-RPC 错误体；小批次与单请求保持原语义 |

补充审计记录：`edit/guard.rs`（41）、`cli/cli_mcp/http/batch.rs`（17）、`cli/cli_mcp/http_round44_tests.rs`（55）与 `tests/redteam_round44.rs`（43）由 `module_budget.py --update` 登记（2858 → 2862 文件全部有上限，debt=0）；`edit/exact.rs`（35 → 34）与 `cli/cli_mcp/http.rs`（272 → 271）同步收紧，`edit.rs`（263）与 `tests/groups/redteam.rs`（9）保持原上限。新增 3 条变异（权重补丁候选编辑护栏、精确差集行级对齐护栏与 MCP HTTP 批次上限比较方向反转）逐条 caught，登记表 592 → 595 条；既有 `wspace: diff_exact 不看 resid` 随 `edit/exact.rs` 改动进入 changed-crates 复跑，原测试只检查 `resid` 子串会被后置 `Patch::diff` 残差错误兜住而存活；同步收紧 `tests/diff_exact.rs` 断言要求 `diff_exact:` 前缀后 caught。本轮无旧变异锚点迁移。本轮无 Lean `.lean` 改动；`edit.rs` / `edit/**` 属 `.github/lean-scope.txt` 证明域，护栏不改变小输入语义，Lean 对齐与证明三件套门禁复核既有模型和向量并通过；`cli/cli_mcp/http/**` 不在证明域。

## 第四十五轮补挖（2026-12-22）

沿 MCP HTTP 请求头条目数、非 POST 请求体读取与并发在途请求体内存预算，以及 `LowRankGate` 外积写入规模四条入口边界继续审计，发现 4 处资源边界缺口，已修复并固化为 `cli/cli_mcp/http_round45_tests.rs` 的 R180–R182 与 `tests/redteam_round45.rs` 的 R183（红队目标测试 184 → 185，lib 单元测试 113 → 116）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R180 | **MCP HTTP 请求头条目数无上限**：`parse_head` 只受 64 KiB 整头字节上限约束，合法请求行下可切出上万条碎片头并逐条分配 `String`；配合 64 条并发连接可放大解析工作量与头条目堆内存 | 中（公开入口解析与内存放大 / 并发放大） | 1 个 64 KiB 内携带上万条 `X-...` 碎片的 `POST /mcp` 请求 | 新增 `cli/cli_mcp/http/request/head.rs` 并抽出 `parse_head` / `is_token_byte`：`MAX_HEADERS = 128`，解析每条非空头行前检查 `headers.len() >= MAX_HEADERS`，超限返回 HTTP 431 与“请求头数量超过上限 128”；`request.rs` 以 `pub(super) mod head` 向测试暴露常量，保持既有头解析规则与单次分配语义 |
| R181 | **非 POST 请求也被完整读取请求体**：`read_request` 对 `GET` / `HEAD` / `DELETE` 等最终不使用 body 的方法同样按 `Content-Length` 读取最多 32 MiB；64 条并发慢速连接可无谓占用线程与请求体内存 | 中（公开入口慢速占用与内存放大） | 1 条声明 `Content-Length: 33554432` 但不发送 body 的 `GET /mcp` 连接 | 新增 `cli/cli_mcp/http/request/read_head.rs::read_head`：`read_request` 在 `parse_head` 与 `Content-Length` 上限检查后，对 `method != "POST"` 直接返回空 body 且不读取剩余字节，`POST` 继续走 `read_body`；R181 回归验证不完整 `GET` 在 600ms 内收到 405，随后合法 `POST initialize` 仍返回 200 |
| R182 | **并发在途请求体没有全局字节预算**：单连接最多占 32 MiB，`MAX_CONNS = 64` 可把请求体内存线性放大到约 2 GiB；每条连接各自预留容量并等待慢速 body，公开 HTTP 服务缺少跨连接总预算 | 中（公开入口并发内存放大） | 2 条同时声明 32 MiB 请求体但不发送 body 的 `POST /mcp` 连接 | 新增 `cli/cli_mcp/http/request/body.rs`：`MAX_INFLIGHT_BODY = MAX_BODY`，`BodyBudget` 以 `Arc<AtomicUsize>` 共享已占字节并通过 CAS 预留，超过上限返回 HTTP 503 与含“并发请求体在途字节 {next} 超过上限 {MAX_INFLIGHT_BODY}”的文本；`BodyPermit` 在 `Drop` 时释放，`Request` 新增私有许可字段，`serve_on` 在每个服务实例建立共享预算并随连接 clone；R182 回归验证两条上限请求放行一条、另一条 503，关闭连接后小请求恢复处理 |
| R183 | **`LowRankGate` 外积写入工作量无上限**：`LowRankGate::apply` 对去重后的行集合 × 列集合逐点调用 `set_trit`，公开 `WeightProgram` 可用中等大层（如 1001×1001）配全行全列集合触发百万级以上写入，且在验收策略执行前已完成整片改动 | 中（公开 API CPU / 写入量放大） | 1 次 `LowRankGate` 对 1001×1001 隐藏层的全行全列外积写入 | 新增 `weight_program/semantic/gate/guard.rs`：`MAX_GATE_WRITES = 1_000_000`，`unique` 以不预分配的 `HashSet` 去重并保持越界 `Error::OutOfBounds` 校验，`check_writes` 以 u128 饱和计算去重后笛卡尔积写入数，超过上限返回含“LowRankGate 外积写入 {writes} 超过上限 {MAX_GATE_WRITES}”的 `Error::Wire`；`gate.rs` 改用 guard 并保留既有 `layer.set_trit(row, col, self.to)` 写入锚点，R26 重复索引幂等语义保持 |

补充审计记录：`cli/cli_mcp/http/request/head.rs`（73）、`body.rs`（91）、`read_head.rs`（41）、`cli/cli_mcp/http_round45_tests.rs`（150）、`weight_program/semantic/gate/guard.rs`（38）与 `tests/redteam_round45.rs`（44）由 `module_budget.py --update` 登记（2866 → 2872 文件全部有上限，debt=0）；`cli/cli_mcp/http/request.rs`（156 → 101）、`read.rs`（63 → 51）与 `weight_program/semantic/gate.rs`（73 → 48）同步收紧，`http.rs`（271）与 `tests/groups/redteam.rs`（9）保持原上限。新增 4 条变异（请求头条目上限、非 POST 提前返回条件、在途请求体预算上限与 LowRankGate 外积写入上限比较方向反转）逐条 caught，登记表 595 → 599 条；本轮无旧变异锚点迁移。R147 超时测试改为直接调用 `read_request_within_budget(&mut server, ..., None)` 复用无预算入口，移除仅测试使用的 `read_request_within` 包装层。本轮无 Lean `.lean` 改动；`weight_program.rs` / `weight_program/**` 属 `.github/lean-scope.txt` 证明域，护栏不改变小输入语义，`wsp_lean_align`、`lean_scope`、`lean_proof_triple` 与 `lake build` 复核通过；`cli/cli_mcp/http/**` 不在证明域。

## 第四十六轮补挖（2026-12-22）

沿 GPTQ 有限大权重三值化、编辑计划验证集前向与隐藏候选评分工作量，以及 gauge 隐藏行匹配四条公开库入口继续审计，发现 5 处合法输入误拒绝与工作量护栏缺口，已修复并固化为 `tests/redteam_round46.rs` 的 R184–R188（红队目标测试 185 → 190）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R184 | **`gptq::absmean` 仍直接调用 `trit_learn::ternarize`，拒绝合法有限大权重**：公开 absmean 入口对每行做 f32 绝对值求和；`[f32::MAX, f32::MAX]` 等合法有限行求和溢出成 `+∞`，scale 变成非有限后被 `check::scale` 以 `InvalidScale` 拒绝，与 R158 / R159 已修复的 `Weights::to_layer_with_bias` / `Layer::from_f32` 口径不一致 | 中（合法公开输入被拒绝 / 同口径遗漏） | 1 次 `[f32::MAX, f32::MAX]` 的 `gptq::absmean` 调用 | 新增 `safetensors/quant/mean.rs::absmean_scale`（f32 快路径 + f64 溢出兜底），`quant.rs::row_quantized` 提升为 `pub(crate)` 并复用该 helper；`gptq::absmean` 改走 `row_quantized`，有限大权重返回有限 scale 与三值码，全零行保持 `1.0` scale |
| R185 | **`gptq::quantize_grouped` 分组 absmean 仍做 f32 求和，拒绝合法有限大权重**：每个分组独立累加 `|w|`，有限大权重分组求和溢出成 `+∞` 后被 `check::scale` 拒绝；`quantize` 委托该入口同样受影响 | 中（合法公开输入被拒绝 / 分组量化路径遗漏） | 1 次 `[f32::MAX, f32::MAX]` 配 `group = 2` 的 `gptq::quantize_grouped` 或 `quantize` 调用 | 分组均值改调共享 `absmean_scale`，保持 `scales` 布局与 `check::scale` 校验；R88 旧夹具同步改为断言有限大权重成功，旧 `GPTQ grouped scale 检查被绕过` 变异迁移为 `gptq/check.rs` 的 `GPTQ scale 检查被绕过` |
| R186 | **`plan_edits_detailed` 与 `lean_hidden_candidates` 绕过验证集采样护栏**：两个公开入口直接调用 `candidates::collect_activations` 逐样本收集各层激活，未复用 `oracle::sampling_guard`；大样本 × 宽网络可绕过 `Oracle::outputs_of` 的 R162 护栏，先把整验证集前向与激活表物化出来 | 中（公开 API 验证集前向 CPU / 内存放大 / 护栏不一致） | 1 次 `[1, 10000, 1]` 网络配 501 样本验证集的 `plan_edits_detailed` 或 `lean_hidden_candidates` 调用 | 新增 `plan/guard.rs::check_sampling`，先 `oracle.check_arch(net)`，再以 `sampling_guard::check(..., "编辑计划搜索")` 拦截超限采样前向；两个入口在收集激活前调用，`plan/guard.rs` 登记进 `.github/lean-scope.txt` |
| R187 | **`candidates::hidden_candidates` 全量构建并评分隐藏候选无工作量上限**：对每个隐藏行、每个失配样本的翻转变体（零激活两项）都复制样本长度目标向量、建哈希去重并逐样本重放上层前向，最后才按 `max_branch` 截断；宽输入小网络可用少量样本把总评分放大到数亿级 | 中（公开 API 全量候选与逐样本重放 CPU 放大） | 1 次 `[1000, 50, 1]` 网络配 10 个失配样本的 `lean_hidden_candidates` 或 `plan_edits_detailed` 调用 | 新增 `plan/guard.rs::check_candidates`：按隐藏行 × `(2 × 失配 + 2)` × 样本 × 参数量以 u128 饱和估算，超过 `MAX_CANDIDATE_WORK = 100,000,000` 返回含“编辑计划隐藏候选评分”与“超过上限”的 `Error::Wire`；`hidden_candidates` 在生成模式前调用 |
| R188 | **`align_gauge` 隐藏普通层行匹配无二次方工作量护栏**：`match_rows` 对每个目标行扫描剩余源行并比较整行 trits、bias、scale 与 `bias_f32`，最坏 `O(rows² × cols)`；5000 行单列零权重网络输入只有数千字节即可把行匹配估算放大到 150,000,000，R111 / R152 的 `merge::align` 护栏未覆盖该入口 | 中（公开 API 二次方 CPU 放大 / 同算法入口遗漏） | 1 次 5000 行单列零权重网络的 `align_gauge` 调用 | 新增 `plan/gauge/guard.rs::check`：对隐藏非残差层按 `rows² × (cols + 5)` 以 u128 饱和累计，超过 `MAX_GAUGE_WORK = 100,000,000` 返回含“gauge 对齐行匹配”与“超过上限”的 `Error::Wire`；`align_gauge` 在逐层搜索前调用 |

补充审计记录：`plan/guard.rs`（35）、`plan/gauge/guard.rs`（28）、`safetensors/quant/mean.rs`（14）与 `tests/redteam_round46.rs`（69）由 `module_budget.py --update` 登记（2878 → 2882 文件全部有上限，debt=0）；`gptq.rs`（115 → 108）、`safetensors/quant.rs`（73 → 67）与 `tests/redteam_round21.rs`（169 → 167）同步收紧，`plan/mod.rs`（27）、`plan/lift.rs`（326）、`plan/candidates.rs`（196）、`plan/lean_probe.rs`（28）、`plan/gauge.rs`（340）与 `tests/groups/redteam.rs`（9）保持原上限。新增 5 条变异（absmean 绕过共享三值化、quantize_grouped 绕过共享 absmean 兜底、编辑计划入口跳过采样护栏、隐藏候选评分上限比较方向反转与 gauge 行匹配上限比较方向反转）逐条 caught，登记表 599 → 604 条；既有 `wspace-safetensors: 有限大权重三值化溢出兜底失效` 随 helper 迁到 `safetensors/quant/mean.rs` 并更新锚点，既有 `wspace: GPTQ grouped scale 检查被绕过` 改为 `wspace: GPTQ scale 检查被绕过` 锚到 `gptq/check.rs`，均重新 caught；同步调整 R88 夹具中有限大权重断言为成功。本轮无 Lean `.lean` 改动；`plan/**` 与 `safetensors/quant/mean.rs` 中前者属 `.github/lean-scope.txt` 证明域，护栏不改变小输入语义，Lean 对齐与 `lake build` 复核既有模型和向量；`gptq.rs` / `gptq/**` 与 `safetensors/**` 不在证明域。

## 第四十七轮补挖（2026-12-22）

沿差分统计公开字段、WSP4 打包格式与原样长度上限，以及补丁应用 / 脚本执行累计工作量五条公开入口边界继续审计，发现 5 处计数溢出、静默回退与资源边界缺口，已修复并固化为 `tests/redteam_round47.rs` 的 R189–R193（红队目标测试 190 → 195）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R189 | **`DiffStats::changed` / `kept` 对公开字段直接相加**：`changed_trits`、`changed_bias` 等字段公开可手工构造，`usize::MAX` 配少量计数时普通加法在 debug 触发溢出 panic，在 release 回绕成小值，统计口径与饱和成本不一致 | 低/中（公开字段算术溢出 / release 回绕） | 1 次手工构造 `changed_trits = usize::MAX, changed_bias = 1` 的 `DiffStats::changed` 或 `kept` 调用 | 两个合计方法改用 `saturating_add`，正常差分统计保持原值，极端公开字段返回 `usize::MAX` |
| R190 | **`wsp4::encode` 未知格式静默回退 WSP2**：入口只显式匹配 `"wsp3"` 与 `"wsp4"`，其余字符串全部落入 `_ => to_wsp2(net)`，拼错格式或未知格式会被静默当成 WSP2 编码，错误类型与实际产物不一致 | 低/中（参数校验缺失 / 静默错误编码） | 1 次 `wsp4::encode(net, "wsp9")` 调用 | `encode` 显式匹配 `"wsp2"`、`"wsp3"`、`"wsp4"`，其它格式返回含格式名的 `Error::Wire("未知打包格式 ...")`；合法三种格式保持原输出 |
| R191 | **`from_wsp4` method 0 原样分支跳过绝对长度上限并整段复制**：该分支只检查 `body.len() == raw_len` 后直接 `body.to_vec()`，未复用 WSP3/WSP4 Huffman 的 256 MiB `MAX_RAW_BYTES` 绝对护栏，且多一次整段复制；伪造 `raw_len` 超过上限且 body 长度一致时可绕过统一上限口径 | 中（公开 API 分配放大 / 护栏口径不一致） | 1 个 method=0、`raw_len = 256 MiB + 1` 且空 body 的伪造 WSP4 容器 | method 0 先检查 `raw_len > MAX_RAW_BYTES` 并返回含“WSP4 原始长度 ... 超过上限 ...”的 `Error::Wire`，长度一致后直接 `from_wsp2(body)`；method 1 解 Huffman 后走同一 `from_wsp2` 路径 |
| R192 | **合法补丁重复编辑无累计应用工作量上限**：`Patch::validate` 只逐条检查编辑合法性，`apply_edits_only` 也直接循环 `apply_one`；`SetTile` / `FillTile`、行交换 / 取反等合法大操作可重复堆叠，小补丁放大 CPU 与 `Journal` 快照内存 | 中（公开 API CPU / 内存放大） | 1 个重复大量合法大 tile 编辑的 `Patch` 调用 `validate` / `apply` / `apply_edits_only` | 新增 `edit/apply_guard.rs::check_apply`：SetTrit / SetBias / SetScale 计 1，SwapRows 计 `cols`，NegateRow 计 `cols + 1`，SetTile / FillTile 计 `rows × cols × 2`，逐条再加 1，超过 `MAX_PATCH_APPLY_WORK = 100,000,000` 返回含“补丁应用估计工作量”和“超过上限”的 `Error::Wire`；`Patch::validate` 与 `apply_edits_only` 共用该护栏，小补丁保持原行为 |
| R193 | **`Script::run` 平铺步骤与累计行为评估无工作量上限**：入口只有嵌套深度 `MAX_SCRIPT_DEPTH = 128` 守卫，平铺 `Sequence` 的步骤数与每个 Step 的行为评估无合计约束；宽网络配大验证集时短脚本也可通过单次 `Behavior::of` 护栏后在数百上千步骤上累计放大 CPU | 中（公开 API 累计 CPU 放大） | 1 个平铺大量 Step 的 `Sequence` 脚本配 `[1, 100000, 1]` 网络与 100 样本验证集的 `Script::run` 调用 | 新增 `program/work.rs::check_work`：在 `check_depth` 后、实际执行前迭代遍历脚本树，按 Step 3 次 / Sequence 1 次 / When 2 次累计评估次数，每评估按 `oracle.len() × (input_dim + output_dim + trit_count)` 估算，并累加每 Step 的 `Patch::cost(net)` 中 `max(touched, edits)`；超过 `MAX_SCRIPT_WORK = 100,000,000` 返回含“脚本执行估计工作量”和“超过上限”的 `Error::Wire`，短脚本保持原执行语义 |

补充审计记录：`edit/apply_guard.rs`（32）、`program/work.rs`（49）、`wsp4/encode.rs`（31）与 `tests/redteam_round47.rs`（107）由 `module_budget.py --update` 登记（2882 → 2886 文件全部有上限，debt=0）；`wsp4.rs` 因 `to_wsp4` 拆到 `wsp4/encode.rs` 并由根部重导出，上限由 236 收紧到 224，`edit.rs`（263）、`edit/guard.rs`（41）、`program.rs`（272）、`program/traits.rs`（305）、`delta.rs`（130）与 `tests/groups/redteam.rs`（9）保持原上限。新增 5 条变异（差分统计不饱和、未知编码格式回退、原样 method 跳过长度上限、补丁应用与脚本执行护栏比较方向反转）逐条 caught，登记表 604 → 609 条；补丁应用与脚本执行两条新变异锚点随实现迁到 `edit/apply_guard.rs` 与 `program/work.rs` 并重新 caught，`wspace-wsp4` 两条锚点保持在 `wsp4.rs`。本轮无 Lean `.lean` 改动；`edit.rs` / `edit/**` 与 `program.rs` / `program/traits.rs` / `program/work.rs` 属 `.github/lean-scope.txt` 证明域，其中 `program/work.rs` 为本轮新增并登记进 scope，护栏不改变小输入语义，Lean 对齐、scope 校验与 `lake build` 复核既有模型和向量；`wsp4.rs` / `wsp4/encode.rs` 与 `delta.rs` 不在证明域。

## 第四十八轮补挖（2026-12-22）

沿补丁事实重复目标统计、公开检查点恢复与行探针均匀抽样三条公开入口边界继续审计，发现 3 处内存 / 状态校验缺口，已修复并固化为 `tests/redteam_round48.rs` 的 R194–R196（红队目标测试 195 → 198）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R194 | **`certify::patch_facts` 的 repeated 统计按坐标物化 `BTreeMap`**：合法的 `SetTile` / `FillTile` 会双层展开全部 `rows × cols` 并在堆上为每个坐标建节点；1024×1024 合法 tile 即产生百万级节点，公开直接调用不受 `Patch::validate` 的 100M 估算约束，4096×4096 可放大数千万节点 | 中（公开 API 内存 / CPU 放大） | 1 个 1024×1024 零网配两次全块 `FillTile` 的 `patch_facts` 调用 | 新增 `certify/facts/seen.rs::Seen`：合法层内 trit / bias / scale 使用按层延迟分配的位图（层面积 / 8 字节），层外与越界坐标走稀疏 `HashSet`；`facts.rs` 改为 `seen.mark(base, key)` 判定重复，保持 repeated / noop / touched 与随机暴力对拍口径 |
| R195 | **`ShardReplay::resume` 直接接受公开 `Checkpoint` 全部字段**：`Checkpoint` 字段公开，调用方伪造 `applied = 2, entries = 1` 等状态后，`resume(...).finish()` / `.checkpoint()` 绕过 `resume::check` 直接产出计数不自洽的重放报告与检查点；`push` 上的自洽检查在该路径上不会执行 | 中（公开检查点伪造 / 状态不变量绕过） | 1 个手工构造 `applied = 2, entries = 1` 的 `Checkpoint` 调 `ShardReplay::resume` 后 `finish` | `ShardReplay::resume` 返回 `Result<Self>`，新增 `shard/replay_resume.rs::replay` 先调用 `resume::check`（泛化为 `Borrow<Value>` 兼容 `Value` 与 `Arc<Value>`）校验 shard / entries / head、计数总和与 oracle 表，再构造 `ShardReplay`；CLI `cli_audit.rs` 与 MCP `mcp_core.rs` 调用点用 `map_err(err)?` 传播 |
| R196 | **`probe_with` 均匀抽样前先物化全部 `(layer, row)`**：无论预算多小都先遍历每层所有行压入 `all_rows`，`100_000 × 1` 零网配 `budget = 1` 仍为全行坐标分配向量；`check_probe_work` 只约束前向计算量，不约束该向量内存 | 中（公开 API 内存放大 / 抽样成本失真） | 1 个 `[1, 100000]` 零网配 `budget = 1` 的 `probe_rows` 调用 | 新增 `probe/rows.rs`：`count` 按层饱和累计行数，`all` 仅在 `budget == 0 \|\| rows <= budget` 时枚举，`uniform` 按层前缀偏移直接跳跃 `0, stride, 2·stride, ...`，只分配选中行数量级；`probe.rs` 保持原 `stride` / 选中行 / 排序语义 |

补充审计记录：`certify/facts/seen.rs`（75）、`probe/rows.rs`（40）、`shard/replay_resume.rs`（36）与 `tests/redteam_round48.rs`（139）由 `module_budget.py --update` 登记（2886 → 2890 文件全部有上限，debt=0）；`probe.rs`（477 → 473）、`shard.rs`（655 → 640）与 `tests/shard.rs`（382 → 381）同步收紧，`certify/facts.rs`（210）、`shard/resume.rs`（45）、`cli_audit.rs`（306）、`mcp/mcp_core.rs`（515）与 `tests/groups/redteam.rs`（9）保持原上限。新增 6 条变异（位图去重丢失重复目标、层外与层内越界稀疏去重失效、`ShardReplay::resume` 跳过检查点自洽校验、均匀选行偏移错位、行探针均匀步长多跳一格）逐条 caught，登记表 609 → 615 条；既有 `wspace-mcp: 忽略检查点` 与 `wspace-checkpoint: resume 丢 oracle 表` 随实现迁移锚点并重新 caught。本轮无 Lean `.lean` 改动；新增文件不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope`、`lean_proof_triple` 与 `lake build` 复核既有模型和向量。

## 第四十九轮补挖（2026-12-22）

沿任务缩放标量 λ 批处理、模式选择器解析与仅含 f32 偏置的层缩放三条公开入口边界继续审计，发现 3 处规模 / 校验缺口，已修复并固化为 `tests/redteam_round49.rs` 的 R197–R199（红队目标测试 198 → 201）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R197 | **MCP `wsp_task_scale` / CLI `task-scale --lambdas` 标量 λ 批处理无规模上限**：`lambdas` 数组长度只受请求体 / 参数长度约束，每个 λ 都执行一次 `scale_task`、`apply`、`Patch::diff` 与 `patch_to_value` 并把整份结果压入 `results`；小输入用大量 λ 可线性放大 CPU 与响应内存，宽网络再乘上格数放大（如 141×141 网络 51 个 λ 估算约 1,013,982 格次）；`wsp_task_scale` schema 的 `lambdas` 也没有 `maxItems` | 中（公开入口 CPU / 输出内存放大） | 1 次 257 个 λ 的 `wsp_task_scale` 或 `task-scale --lambdas` 调用 | 新增 `scale/guard/scan.rs::check_scan_batch`：标量 `lambda` / `lambdas` 分支在 `TaskVector::between` 与结果物化前检查 `λ 数 ≤ 256` 且 `λ 数 × (网络格数 + 1) ≤ 1,000,000`，超出返回含“任务缩放 λ 扫描数量”或“任务缩放 λ 扫描估计工作量”和“超过上限”的 `Error::Wire`；MCP 与 CLI 共用该护栏，小批量正常语义不变 |
| R198 | **`parse_unit_patterns` 解析期 O(n²) 重复检查且无模式数量上限**：解析 JSON 对象时每个新模式的 parts 都与 `patterns` 全表线性比较判重，32 MiB 请求体可塞入数万模式，先逐项分配 `UnitPart` 向量再做平方级比较，全部解析完才进入 `validate_patterns` 的排序与匹配工作护栏 | 中（公开入口解析 CPU / 内存放大） | 1 个含 4097 个不同模式键的 `row_lambdas_patterns` JSON 对象 | 模式解析移入 `scale/selectors/patterns.rs`：解析与分配前先检查 `object.len() ≤ MAX_UNIT_PATTERNS = 4096`，重复检查改为规范化范围键 `HashSet`（保持 `*`、区间顺序与数值前导零归一下的重复判定语义），超出或重复继续返回带模式数 / 键名的错误 |
| R199 | **`scale_task_layers` / `scale_task_units` 对仅含 `bias_f32` 的越界层漏检**：`keep::layers` 用 `lambdas.get(layer).is_none_or(|lambda| positive(*lambda))`、`keep::units` 用 `is_some_and(|lambda| !positive(*lambda))` 判定偏置保留，缺失 λ 被当成正系数；`scale_task_layers` 后续只对 edits / scales 查缺失层，`scale_task_units` 在 `ScaleUnit::Layer` 且 `dims` 为空时 `expected_len` 返回 `None`，因此两层网络仅第 1 层 f32 偏置有差分、只给 1 个 λ 时仍返回 `Ok` 并保留偏置，违反“超出 lambdas 长度的层会判 Shape”契约 | 中（公开 API 校验缺失 / 越界偏置被保留） | 1 个仅第 1 层 `bias_f32` 有差分的两层 `TaskVector` 配 `lambdas = [1.0]` 调用 `scale_task_layers` 或 `scale_task_units(..., Layer)` | `keep/checked.rs` 的 `units` 与 `layers` 改为返回 `Result<bool>`，遍历全部条目（包括 `bias_f32`）逐个要求对应 λ 存在，缺失返回 `Shape` 并累计保留判定避免提前短路漏报；`scale_task_layers` 传播 `?`，命中层 λ≤0 丢弃偏置的既有语义保持不变 |

补充审计记录：新增 `scale/guard/scan.rs`（27）、`scale/keep/checked.rs`（59）、`scale/selectors/patterns.rs`（92）与 `tests/redteam_round49.rs`（196）由 `module_budget.py --update` 登记（2895 → 2899 文件全部有上限，debt=0）；`scale/keep.rs`（120 → 82）与 `scale/selectors.rs`（128 → 63）同步收紧，`scale/guard.rs`（73）、`scale.rs`（494）、`mcp/mcp_task.rs`（530）、`cli/cli_task.rs`（588）与 `tests/groups/redteam.rs`（9）通过合并空行 / 模块拆分保持原上限。新增 6 条变异（λ 批处理数量上限关闭、λ 批处理工作量上限关闭、模式解析数量上限关闭、模式哈希去重判定反转、层缩放缺失 λ 默认保留偏置、单位缩放缺失 λ 默认保留偏置）逐条 caught，登记表 615 → 621 条；既有 3 条模式段解析变异随 `parse_pattern_part` 迁到 `scale/selectors/patterns.rs` 并重新 caught。本轮无 Lean `.lean` 改动；新增文件不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope`、`lean_proof_triple` 与 `lake build` 复核既有模型和向量。

## 第五十轮补挖（2026-12-22）

沿 MCP HTTP 头级校验时机、任务缩放行/块映射选择器解析，以及 `WeightProgram` 步骤与累计工作量三条公开入口边界继续审计，发现 3 处资源边界缺口，已修复并固化为 `cli/cli_mcp/http_round50_tests.rs` 的 R200 与 `tests/redteam_round50.rs` 的 R201–R202（红队目标测试 201 → 203，lib 单元测试 116 → 117）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R200 | **MCP HTTP 在头级校验前读取完整 POST 请求体**：`handle` 先调用 `read_request` 读完最多 32 MiB body 并占用全局 `BodyBudget`，之后才校验 Origin、路径与 Content-Type / 协议版本；`post` 还先 `serde_json::from_slice` 解析 body 再查未知 `Mcp-Session-Id`。无效来源、错误路径 / 类型 / 版本或不存在的会话仍可迫使服务读取全部 body 并占用连接线程与预算 | 中（公开入口慢速占用 / 并发预算放大 / 校验时机过晚） | 2 条声明 32 MiB 请求体但不发送 body、带无效 Origin 或未知会话的 `POST /mcp` 连接 | 新增 `cli/cli_mcp/http/request/checked.rs::read_request_checked`：在 `read_head`、`Content-Length` 上限与路径截取后、`read_body` 前运行回调；新增 `cli/cli_mcp/http/precheck.rs::check` 统一校验 Origin、`/mcp` 路径、POST Content-Type、`MCP-Protocol-Version` 与 `Mcp-Session-Id` 存在性（未知会话直接返回原 JSON-RPC -32001 404 体）；`handle` 改用预检读取并移除重复 Origin / 路径及 `post` 内重复 Content-Type / 版本校验；`Request` 去掉不再使用的 `path` 字段，`request/read.rs` 仅保留给 R147 截止时间单测使用 |
| R201 | **`parse_row_map` / `parse_block_map` 无键数上限**：两个共享选择器解析器对任意 `Map<String, Value>` 逐项拆分键、解析数字并插入 `BTreeMap`，32 MiB MCP / CLI JSON 可塞入百万级键并先放大为巨大映射，之后才进入缩放护栏 | 中（公开入口解析 CPU / 内存放大 / 护栏口径不一致） | 1 个含 4097 个键的 `row_lambdas_map` 或 `block_lambdas_map` JSON 对象 | 行/块映射解析移入 `scale/selectors/maps.rs`：`MAX_SELECTOR_ENTRIES = 4096`，`check_entries` 在分配 `BTreeMap` 与逐项解析前拒绝超限，返回含“映射键数 {n} 超过上限 4096”的错误；`parse_row_map` / `parse_block_map` 共用该检查，重复坐标与键格式语义保持不变 |
| R202 | **`WeightProgram::apply` / `apply_program` 无总步骤数与累计工作量上限**：`WeightProgram::new` 接受任意步骤列表，事务执行前克隆整网并顺序应用全部步骤；多步合法大 `Gauge`（尤其手工 `Seq` 每层克隆整网）或 `LowRankGate` 外积可把累计写入 / 克隆成本放大到单步上限的 N 倍，探针程序还会执行最多 4 次整验证集评估 | 中（公开 API 累计 CPU / 内存放大） | 1 个 1000×1000 网络配 101 个 `Gauge(Seq(Nop, Nop))` 步骤的 `WeightProgram::apply` 调用 | 新增 `weight_program/guard.rs::check`：`MAX_PROGRAM_STEPS = 4096`、`MAX_PROGRAM_WORK = 100_000_000`；在执行前按 `2 × (参数量 + 输入宽度 + 输出宽度)` 计事务克隆 / 摘要基数、按 4 次整验证集评估计入可选探针成本，再迭代累计每步成本（`Gauge` 原子按层行数 / `Seq` 按整网克隆，`ReadoutEdit` 计 1，`LowRankGate` 按行集 + 列集 + 笛卡尔积），超步骤数返回“权重程序步骤数 {n} 超过上限 4096”，超累计工作量返回含“权重程序累计估算工作量”与“超过上限 100000000”的 `Error::Wire`；`apply_program` 在克隆 `net` 前调用 `guard::check` |

补充审计记录：`cli/cli_mcp/http/precheck.rs`（62）、`cli/cli_mcp/http/request/checked.rs`（44）、`cli/cli_mcp/http_round50_tests.rs`（78）、`scale/selectors/maps.rs`（75）、`weight_program/guard.rs`（76）与 `tests/redteam_round50.rs`（154）由 `module_budget.py --update` 登记（2899 → 2905 文件全部有上限，debt=0）；`cli/cli_mcp/http.rs`（271 → 258）、`cli/cli_mcp/http/request.rs`（101 → 99）、`request/read.rs`（51 → 37）、`scale/selectors.rs`（63 → 6）、`weight_program.rs`（277 → 276）与 `cli/cli_mcp/http_security_tests.rs`（128）同步收紧或保持原上限，`tests/groups/redteam.rs`（9）保持原上限。新增 9 条变异（预检接线、预检 Origin、预检未知会话、映射键数上限关闭、边界方向反转、块映射跳过上限、权重程序步骤上限关闭、累计工作量上限关闭、序列克隆工作量不计入累计）逐条 caught，登记表 621 → 630 条；既有 4 条锚点随实现迁移（Origin / 协议版本到 `precheck.rs`、重复坐标到 `maps.rs`、非 POST 提前返回与未知风格检查随 `read_request_checked` 到 `checked.rs`）并重新 caught。本轮无 Lean `.lean` 改动；`weight_program.rs` / `weight_program/**` 属 `.github/lean-scope.txt` 证明域，护栏不改变小输入语义，`wsp_lean_align`、`lean_scope`、`lean_proof_triple` 与 `lake build` 复核既有模型和向量；`cli/cli_mcp/http/**` 与 `scale/selectors/**` 不在证明域。

## 第五十一轮补挖（2026-12-22）

沿 MCP HTTP 响应写出 / 连接生命周期、`merge::align` 累计护栏预检次序，以及任务缩放模式选择器解析与预处理边界继续审计，发现 5 处边界缺口，已修复并固化为 `cli/cli_mcp/http_round51_tests.rs` 的 R206–R207 与 `tests/redteam_round51.rs` 的 R203–R204（红队目标测试 203 → 205，lib 单元测试 117 → 119）；R205 复用既有 R152 / R111 回归与变异锚点。

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R203 | **模式集合预处理护栏只统计 part 数、不计 `Ranges` 范围条目**：`scale/guard/setup.rs` 按 `parts.len()` 估算 `patterns.to_vec()` 克隆与排序成本；单个 `UnitPart::Ranges` 可携带任意多 `RangeInclusive<usize>`，10 个各含 10 万范围的模式只计 20 段即可绕过 setup 护栏。空任务向量下 `check_patterns` 的 `3 × 条目数 × 成本` 为 0，随后 `patterns.to_vec()` 先复制约 16 MiB 范围向量并排序，违反 R153 的“克隆 / 排序前置护栏”口径 | 中（公开 API 预处理内存 / CPU 放大 / 护栏漏算） | 1 次空 `TaskVector` 配 10 个各含 10 万范围段的 `UnitPattern` 缩放调用 | `scale/guard/setup.rs::check` 改为遍历全部 part：`Any` 计 1、`Ranges(ranges)` 计 `ranges.len().max(1)`，按 `总段/范围数 × (2×排序层数 + 1)` 估算，超过 `MAX_SCALE_WORK = 5_000_000` 返回含“模式集合排序估计工作量”和“超过上限”的 `Error::Wire`；小模式集合语义与既有 R153 夹具保持可用 |
| R204 | **`parse_unit_patterns` 无范围段总数上限**：R198 只限制模式对象键数 `MAX_UNIT_PATTERNS = 4096`，单个键的一个 part 可包含任意多个 `|` 范围段；解析时逐段 `push` `RangeInclusive<usize>`，随后 `pattern_key` 再复制成 `Vec<(usize, usize)>` 存入 `HashSet`，输入 2 字节 `0|` 可放大成约 32 字节范围结构，空任务向量还会跳过后续匹配护栏 | 中（公开入口解析内存放大） | 1 个 `row_lambdas_patterns` 键含 65,537 个范围段的 `wsp_task_scale` 调用 | `scale/selectors/patterns.rs` 新增 `MAX_PATTERN_RANGES = 65_536`，`parse_pattern_part` 在读取每个 `|` 段前累计并检查总数，超限返回“模式范围段总数超过上限 65536”；`pattern_key` 拆到 `scale/selectors/patterns/key.rs` 保持文件预算，键格式、重复判定与 λ 校验语义不变 |
| R205 | **`merge::align` 在累计工作量护栏前克隆整网**：`align` 先 `let mut current = other.clone();` 再调用 `guard::total::check(&current)?`；深层或大形状网络本应被累计工作量护栏拒绝，却先复制整份 `Net`（含各层 trits / bias / scales / `bias_f32`）才报错，超限输入峰值内存翻倍，与 R202 “护栏先于克隆”口径不一致 | 低/中（公开 API 超限输入瞬时内存放大 / 护栏次序缺口） | 1 个 300 层 50×50 网络的 `align` 调用（护栏拒绝前仍克隆整网） | `merge.rs::align` 改为在 `check_same_topology` 后先 `guard::total::check(other)?`，通过后再 `other.clone()`；既有 R111 / R152 回归锁定拒绝语义，`scripts/mutants/trit-wspace.json` 中 `wspace-merge: align 跳过累计工作量检查` 锚点同步迁移并重新 caught |
| R206 | **MCP HTTP 纯文本错误响应被标成 `Content-Type: application/json`**：`respond.rs::respond_within` 对任何非空 body 固定写 `Content-Type: application/json`，而预检 `origin not allowed`、`only /mcp is served`、`Content-Type must be...`、413 `请求体过大`、503 `too many sessions` / `too many connections`、404 `unknown session` 等均为纯文本；严格 JSON 客户端按 JSON 解析失败，且 `respond` 无法区分 JSON-RPC 错误体与纯文本 | 中（公开入口协议响应错误 / 客户端互操作缺陷） | 1 条带异源 Origin 的 `POST /mcp` 请求或 1 条未知会话请求 | `http/respond.rs` 拆分 `respond`（JSON）、`respond_text`（`text/plain; charset=utf-8`）与 `respond_auto`（按 body 首字节 `{` / `[` 区分 `Rejected` 的 JSON-RPC 错误体与纯文本）；`http.rs` 中 503 连接 / 会话上限、DELETE 缺 / 未知会话改用 `respond_text`，`handle` 的 `Rejected` 改用 `respond_auto`，正常 JSON 响应与未知会话 `-32001` 错误体继续 `application/json`；R151 单测迁到 `http/respond_tests.rs` 释放预算 |
| R207 | **MCP HTTP `204 No Content` 仍写 `Content-Length: 0`**：`respond_within` 无条件输出 `Content-Length`，`DELETE` 成功返回 204 时违反 HTTP/1.1 “204 响应不应携带 Content-Length”的分帧要求，严格代理 / 客户端可能拒绝或误判响应边界 | 低/中（公开入口 HTTP 协议合规缺陷） | 1 条成功 `DELETE /mcp` 响应的 204 分帧 | `respond_within` 仅在 `status != 204` 时输出 `Content-Length`，204 继续不输出 `Content-Type` 与 body；204 响应仍保留 `Connection: close`，R207 回归验证删除会话返回 204 且响应头不含 `Content-Length` / `Content-Type` |

补充审计记录：新增 `scale/selectors/patterns/key.rs`（16）、`cli/cli_mcp/http/respond_tests.rs`（61）、`cli/cli_mcp/http_round51_tests.rs`（126）与 `tests/redteam_round51.rs`（65）由 `module_budget.py --update` 登记（2905 → 2909 文件全部有上限，debt=0）；`cli/cli_mcp/http/respond.rs`（131 → 107）与 `scale/selectors/patterns.rs`（92 → 91）同步收紧，`scale/guard/setup.rs`（21）、`merge.rs`（68）、`cli/cli_mcp/http.rs`（258）与 `tests/groups/redteam.rs`（9）保持原上限；`scripts/god_object_surface.json` 同步登记 `respond_tests.rs` 的 `SlowSocket` 与 `http_round51_tests.rs` 的 `Reply` 四条 0 职责面条目（`respond.rs` 旧条目随单测迁移移除），`trit-policy::god_object_surface` 复核通过。新增 6 条变异（模式集合范围条目不计数、模式范围段总数上限关闭、模式范围段总数上限比较方向反转、错误响应 Content-Type 退化为 JSON、文本响应仍标成 JSON、204 响应仍带 Content-Length）逐条 caught，登记表 630 → 636 条；既有 `align` 累计工作量变异锚点随预检次序迁移并重新 caught，R151 响应写总期限变异继续 caught（单测文件迁至 `respond_tests.rs`）。本轮无 Lean `.lean` 改动；`scale/**`、`merge/**` 与 `cli/cli_mcp/http/**` 均不在 `.github/lean-scope.txt` 证明域，仍按既有流程运行 `wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核。

## 第五十二轮补挖（2026-12-22）

沿 DARE 差分候选编辑、MCP 任务批处理护栏与参数校验顺序，以及单元移植输出护栏次序继续审计，发现 4 处资源边界与护栏顺序缺口，已修复并固化为 `tests/redteam_round52.rs` 的 R208–R211（红队目标测试 205 → 209）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R208 | **DARE 各变体在 `rate > 0` 时缺少差分候选规模护栏，且 `dare_drop_layers` 先物化整层编辑**：`rate == 0` 分支走 `Patch::diff` 受 `MAX_DIFF_CANDIDATES = 1_000_000` 约束；`rate > 0` 的坐标级 / 行级 / 块级 / 层模式直接扫描并构造 `Vec<Edit>`，1000×1001 单层网络即可绕过 `Patch::diff` 护栏生成百万级编辑，层模式还会在判断整层保留前先收集整层差异编辑 | 中（公开 API CPU / 内存放大 / 护栏口径不一致） | 1 次 1001×1001 网络的 `dare_drop` / `dare_drop_rows` / `dare_drop_layers` 调用（`rate = 0.5`） | 新增 `dare/guard.rs::check`：扫描前按每层 `rows × cols + 2 × rows` 以 u128 饱和累计候选编辑数，超过 `MAX_DARE_CANDIDATES = 1_000_000` 返回含“DARE 差分候选编辑估算”和“超过上限”的 `Error::Wire`；`dare_drop_impl` 在拓扑与 rate 校验后、`rate == 0` 分支及全部模式扫描前调用；`keep` / `splitmix64` 拆到 `dare/hash.rs` 并由 `crate::dare::keep` 重导出，保持 `task_merge` 每任务 DARE 复用 |
| R209 | **MCP `wsp_task_merge` / `wsp_task_combine` 的 `tasks` 数组无早期上限，重复 `w:` 缓存引用可放大整网克隆与差分；`task_combine` 的 `tasks` / `lambdas` 长度不一致在解析全部任务后才报错**：32 MiB 请求体可塞入大量短引用指向同一缓存网络，每个任务都 `parse_text` 克隆整网并 `TaskVector::between` 扫描整网；`task_combine` 先在循环里逐项解析并建 `TaskVector`，最后由 `combine_tasks` 才判 `Shape` | 中（公开 MCP 入口 CPU / 内存放大 / 校验过晚） | 1 次 1025 条 `w:` 引用或 200 条引用的 `wsp_task_merge` / `wsp_task_combine` 请求 | 新增 `mcp/mcp_task/task_guard.rs::check_batch`：`MAX_TASK_ITEMS = 1024`、`MAX_TASK_WORK = 100_000_000`，按任务数 ×（单任务候选编辑数 + `aligned` 时 `隐藏层数 × 总权重面积 + Σ rows² × (cols + 1)`）以 u128 饱和估算；`task_merge` 在 `Vec::with_capacity` 与解析任务前、`task_combine` 在任务 / λ 长度校验后解析任务前调用；`task_combine` 拆到 `mcp/mcp_task/combine.rs`，长度不一致返回“lambdas 数量 ... 与 tasks 数量 ... 不一致” |
| R210 | **MCP `wsp_task_merge` 的参数互斥 / oracle / weights 长度校验晚于任务解析**：`dare_rate` 与 `dare_per_task` 互斥、`tune_weights` 缺 oracle、`tune_weights` 与 `weights` 互斥、`weights` 与 `tasks` 数量不一致都排在任务循环之后；带 `w:missing` 等无效引用或大任务列表的请求先做整轮解析 / 差分，再报参数冲突 | 低/中（公开入口参数校验过晚 / 工作量浪费） | 1 次带 `w:missing` 任务引用且 `dare_rate` 与 `dare_per_task` 同给 / `tune_weights` 缺 oracle / `weights` 长度不一致的 `wsp_task_merge` 请求 | `task_merge` 在任务循环前解析 `aligned`、DARE 选项、`dare_seed`、oracle 与 `weights`，提前检查 DARE 互斥、`tune_weights` 需要 oracle、`tune_weights` 与 `weights` 互斥、`tune_with_dare` 需要 DARE 速率及 `weights` 数量与 `tasks` 一致；通过后再调用 `task_guard::check_batch` 与解析任务，原调权 / 合并 / 验证返回结构保持不变 |
| R211 | **`transplant_units` 输出护栏晚于行索引 `BTreeSet` 构造**：入口先循环校验行号越界 / 重复并插入 `BTreeSet`，之后才调用 `guard::check`；行数放大时可为超限行集先分配并插入整棵索引树，再被输出规模护栏拒绝 | 低/中（公开 API 超限输入瞬时内存 / 护栏次序缺口） | 1 次 2×26000 层配 300 个重复行号的 `transplant_units` 调用（旧顺序先触发索引去重前的插入） | `transplant.rs` 把下一层 `outgoing` 解析与 `guard::check(rows.len(), src.cols(), next_rows)` 移到 `seen` `BTreeSet` 与行号循环之前；通过护栏后再校验越界 / 重复行与构造 `Patch`，小输入错误语义保持 `Error::OutOfBounds` / `Error::DuplicateRow` |

补充审计记录：`dare/guard.rs`（25）、`dare/hash.rs`（18）、`mcp/mcp_task/task_guard.rs`（45）、`mcp/mcp_task/combine.rs`（48）与 `tests/redteam_round52.rs`（160）由 `module_budget.py --update` 登记（2909 → 2914 文件全部有上限，debt=0）；`dare.rs`（298 → 285）与 `mcp/mcp_task.rs`（530 → 518）同步收紧，`transplant.rs`（82）与 `tests/groups/redteam.rs`（9）保持原上限。新增 9 条变异（DARE 差分候选护栏关闭、任务条数上限关闭、累计工作量上限关闭、`aligned` 对齐工作量不计入、`tasks` / `lambdas` 长度不一致不前置、`dare_rate` 互斥不前置、`tune_weights` 缺 oracle 不前置、`weights` 长度不一致不前置、移植输出规模护栏晚于行索引构造）逐条 caught，登记表 636 → 645 条；5 条旧 DARE 散列变异随 `keep` / `splitmix64` 迁到 `dare/hash.rs` 更新锚点，`wspace-tune: MCP 不接线` 锚点更新为唯一 tuning 分支。本轮无 Lean `.lean` 改动；`dare.rs` / `dare/**`、`mcp/**` 与 `transplant.rs` / `transplant/**` 均不在 `.github/lean-scope.txt` 证明域，仍按既有流程运行 `wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核。

## 第五十三轮补挖（2026-12-22）

沿 MCP HTTP 连接生命周期、MCP 任务参数校验顺序与公开 `ops::apply_patch` 参数门禁继续审计，发现 5 处生命周期与校验顺序缺口，已修复并固化为 `cli/cli_mcp/http_round53_tests.rs` 的 R213–R214 与 `tests/redteam_round53.rs` 的 R212、R215–R216（红队目标测试 209 → 212，lib 单元测试 119 → 121）；`merge::align` 既有护栏复核未见新缺口。

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R212 | **`ops::apply_patch` 在校验 require 标志前克隆整网**：`require_before` / `require_after` 无 `oracle` 时本应立刻拒绝，原函数先 `let mut work = net.clone()` 复制全部层 trits / bias / scales / bias_f32 再返回 `Error::Audit`；大网络调用浪费整网克隆峰值内存 | 低/中（公开 API 无效参数瞬时内存放大） | 1 次 2000×2000 层配 `require_before` 且 oracle 为 `None` 的 `apply_patch` 调用（修复前约 4 MiB 克隆） | `ops.rs` 把 oracle 与 require 标志检查移到 `net.clone()` 前，错误文本保持 `require_before/require_after 需要 oracle`；R212 用计数全局分配器断言拒绝路径分配小于 64 KiB |
| R213 | **MCP HTTP 接受循环遇到任意 `accept` 错误永久退出**：`serve_on` 对 `listener.incoming()` 的每个 `io::Result` 直接 `?` 成 `"accept 失败"`；`Interrupted` / `ConnectionAborted` / `ConnectionReset` 等瞬时握手错误会结束整个 HTTP 服务 | 中（公开入口服务可用性 / 瞬时错误致命） | 1 条在握手阶段中止的连接或一次信号中断 | 新增 `cli/cli_mcp/http/serve.rs` 并将 `serve_on` 迁入：`transient(error)` 仅对 `Interrupted` / `ConnectionAborted` / `ConnectionReset` 执行 `continue`，其他 accept 错误保留 `"accept 失败：{error}"`；新增 `serve_incoming` 注入迭代器与 handler 供 R213 回归，`http.rs` 改 `mod serve; use serve::serve_on;` |
| R214 | **MCP HTTP 连接槽在 handler panic 时泄漏**：原 spawn 闭包在 `handle(...)` 返回后才 `slot.fetch_sub(1, AcqRel)`，处理线程 panic unwind 跳过归还；连续 `MAX_CONNS = 64` 次 panic 后 `live` 永久打满，后续连接全回 503 | 中（公开入口连接槽资源泄漏 / 拒绝服务） | 连续 64 条触发 handler panic 的连接（测试用 limit=1 两次连接复现） | `serve.rs` 新增 `LiveGuard(Arc<AtomicUsize>)` 并在 `Drop` 中 `fetch_sub`；spawn 闭包以 `let _slot = slot;` 持有 guard，正常返回、提前返回与 panic unwind 均归还槽位；`configure_stream` 失败与 spawn 失败直接丢弃 guard，取消原 spawn 失败分支的额外 `fetch_sub` 避免双减；R214 验证 panic 后槽位归零且第二条连接成功处理 |
| R215 | **MCP `wsp_dare_drop` 选择器互斥与 require-oracle 校验晚于整网加载与 DARE 计算**：原函数先 `mc.load` / `mc.load_key("tuned")`，再做 DARE 得到编辑后再解析 `require_before` / `require_after` 与 `optional_oracle`；带无效引用或大网络的冲突参数 / 缺 oracle 请求先付出加载、差分与 DARE 计算 | 低/中（公开入口参数校验过晚 / 工作量浪费） | 1 次带 `w:missing` 引用且 `by_row` 与 `by_layer` 同给，或有效 base、缺失 tuned 且 `require_before` 为真的 `wsp_dare_drop` 请求 | `mcp_dare.rs` 把 rate、seed、行 / 层 / 块选择器解析与互斥检查（`"by_row / by_layer / block 只能给一个"`）及 `optional_oracle` / require 检查（`"require_before/require_after 需要 oracle"`）前移到 `mc.load` 前；`apply_patch` 调用仍传原始标志，返回字段保持原样；文件保持 62 行上限 |
| R216 | **MCP `wsp_task_scale` 选择器互斥与缺 `block_size` 校验晚于 base / tuned 解析**：9 项 λ 选择器互斥与块选择器所需 `block_size` 检查原本在函数中段、晚于 `mc.load_key` 与 `mc.parse_text`；带 `w:missing` tuned 的冲突选择器请求先解析 base / tuned 才报参数错 | 低/中（公开入口参数校验过晚 / 工作量浪费） | 1 次有效 base、缺失 tuned 且同时给 `lambda` / `row_lambdas_map` / `block_lambdas_map`，或给 `block_lambdas` 但省略 `block_size` 的 `wsp_task_scale` 请求 | `task_scale` 与 `render_pattern` 拆到 `mcp/mcp_task/scale.rs`，新增 `precheck` 在最前检查 9 项选择器互斥（错误文本 `lambda/lambdas/layer_lambdas/row_lambdas/block_lambdas 以及 map/patterns 选择器只能给一个`）与块选择器缺 `block_size`（`"block_size 需要正整数"`），通过后再加载 base / tuned；`block_size = 0` 由 inputSchema `minimum: 1` 在 MCP 参数校验层提前拒绝；`mcp_task.rs` 518 → 203 行 |

补充审计记录：`mcp/mcp_task/scale.rs`（353）、`cli/cli_mcp/http/serve.rs`（68）、`cli/cli_mcp/http_round53_tests.rs`（85）与 `tests/redteam_round53.rs`（174）由 `module_budget.py --update` 登记（2914 → 2918 文件全部有上限，debt=0）；`mcp/mcp_task.rs`（518 → 203）与 `cli/cli_mcp/http.rs`（258 → 232）同步收紧，`ops.rs`（82）、`mcp_dare.rs`（62）与 `tests/groups/redteam.rs`（9）保持原上限。新增 7 条变异（require 检查晚于整网克隆、瞬时 accept 错误终止监听、处理线程 panic 泄漏连接槽、DARE 缺 oracle 不前置、DARE 选择器互斥阈值放行两路、task_scale 参数前置检查关闭、task_scale 缺 block_size 不报需要正整数）逐条 caught，登记表 645 → 652 条；8 条既有 MCP task_scale 变异锚点随 `task_scale` 迁到 `mcp/mcp_task/scale.rs` 并重新 caught。本轮无 Lean `.lean` 改动；`ops.rs`、`mcp/**` 与 `cli/cli_mcp/http/**` 均不在 `.github/lean-scope.txt` 证明域，仍按既有流程运行 `wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核。`merge::align` 既有 `merge/guard/total.rs`、`check_work` 与 `permute_rows` 复核未发现新缺口。

## 第五十四轮补挖（2026-12-22）

沿任务组合与任务缩放参数校验顺序、MCP 请求参数处理与 schema 校验路径构造，以及 CLI `task-scale` 选项前置五条公开入口边界继续审计，发现 5 处前置校验与分配放大缺口，已修复并固化为 `tests/redteam_round54.rs` 的 R217–R221（红队目标测试 212 → 217）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R217 | **`combine_tasks` 逐项 λ 校验晚于前序任务缩放，MCP / CLI `task-combine` 晚于加载 base 与任务网**：`combine_tasks` 在循环内逐项检查 λ 有限性，靠后的 `NaN` / `±inf` 会先让前面任务执行 `scale_task` 克隆整份任务向量；MCP `wsp_task_combine` 先 `load_key("base")` 再解析 `tasks` / `lambdas` 并做长度检查，CLI `task-combine` 也先 `load_net` 读入 base 与全部任务网才调用 `combine_tasks` 报长度 / 有限性错误，非有限 JSON 数字 `1e39` 转 `f32` 为 `inf` 时仍能先完成大输入加载 | 低/中（公开入口参数校验过晚 / 无效输入分配放大） | 1 次后位 λ 为 `inf` 的大任务向量 `combine_tasks` 调用，或带 `w:missing` / 缺失路径且 λ 非有限或数量不一致的 MCP / CLI `task-combine` 请求 | `scale.rs::combine_tasks` 在 `scaled` / `weights` 分配与循环前半部预先检查全部 λ 有限性；新增 `mcp/mcp_task/combine/args.rs::parse_lambdas` 做 λ 转换与有限性拒绝；`task_combine` 先解析 `tasks` / `lambdas`、检查数量一致与 λ 有限性后再 `load_key("base")` 与 `check_batch`；CLI `task-combine` 在加载文件前调用新增 `cli_task_combine/args.rs::check` 检查数量与有限性 |
| R218 | **MCP `wsp_task_scale` 的 λ 数组在数量 / 长度检查前先物化 `Vec<f32>`，标量 / 数组 λ 非有限性也到后段才发现**：`lambdas` / `layer_lambdas` / `row_lambdas` / `block_lambdas` 均先逐项 `as_f64() as f32` 压入新向量，之后才检查 `lambdas` 数量上限或各模式所需长度；100000 个 `lambdas` 会先分配约 400 KiB，长度不符的 200000 个 `row_lambdas` 在 2×2 网下同样全额物化；标量 `lambda = 1e39` 也先加载 base / tuned 才在 `scale_task` 拒绝 | 中（公开入口无谓数组物化 / 参数校验过晚） | 1 次 100000 个 λ 的 `lambdas`、200000 个 `row_lambdas` 配 2×2 小网的 `wsp_task_scale` 请求，或 `base: "w:missing"` 配 `lambda: 1e39` / 257 个 λ 的请求 | `mcp/mcp_task/scale/precheck.rs` 新增统一 `precheck`：返回已解析的小 `lambdas` 数组，加载 base / tuned 前检查标量 `lambda` 有限性、数组 `lambdas` 数量上限 256 与元素有限性，并校验 `layer_lambdas` / `row_lambdas` / `block_lambdas` 的 JSON 类型；`task_scale` 保留原始数组切片，在各分支按层数 / 总行数 / 总块数核对长度后才调用 `parse` 转 `Vec<f32>`，既有错误文本与 `InvalidLambda` 语义保持不变 |
| R219 | **MCP `dispatch` / `tools_call` 在任何工具名校验与 schema 校验前深拷贝整份 `params` / `arguments`**：`dispatch` 每次 `request.get("params").cloned()`，`tools_call` 又无条件 `arguments.cloned()`；32 MiB 请求体可在未知工具、未知方法或参数不合法路径上先产生两份完整参数副本，且 `verify=exact` 之外的普通调用也无谓复制全部字符串 / 数组 | 中（公开入口拒绝路径内存放大） | 1 条 `arguments.blob` 为 1 MiB 的未知工具 `tools/call`、未知方法或合法工具参数不合法请求（修复前约 1–2 MiB 参数深拷贝） | `dispatch` 改为借用 `request.get("params")`（缺失时用本地空对象引用）；`tools_call` 直接借用 `original = params.get("arguments")`；新增 `mcp/exact.rs::inject`，仅在 `policy.requires_exact()` 时克隆并写入 `require_after`，其余校验 / 分发 / 拒绝路径零参数深拷贝 |
| R220 | **MCP schema 校验器对合法数组逐项构造路径字符串**：`validate_value` 在 `Value::Array` 分支为每个元素执行 `format!("{}[{index}]", display_path(path))` 再递归，即使元素完全合法没有违规，100000 个数字的数组在进入工具 handler 前就分配约 2 MiB 路径字符串；对象分支的 `join(path, name)` 同样会在合法嵌套值上分配 | 低/中（公开入口校验阶段内存 / CPU 放大） | 1 次含 100000 个合法数字的 `row_lambdas` 且 `base: "w:missing"` 的 `wsp_task_scale` 请求（校验通过后才报 base 错） | 新增 `mcp/validate/value/lazy.rs::revalidate`：先用父路径校验子值，合法时零路径格式化分配；出现违规才截断该子值的违规并以精确 `name` / `[index]` 路径重跑，既有错误路径与 `violations` 顺序保持不变；`join` / `display_path` / `compact` 同步拆到 `lazy.rs` 保持 `value.rs` 预算 |
| R221 | **CLI `task-scale` 选项解析与互斥 / `--block-size` 校验晚于加载 base / tuned / oracle**：`task_scale` 先 `load_net` 读入两份网络与验证集，再解析 `--lambda` / `--lambdas` 等逗号列表、读 map / patterns 文件并检查选择器互斥；带缺失 base 路径的冲突选项请求先报文件错误，且 `--block-size 0` 只在块分支后段 `req_usize` 后进入缩放才暴露 | 低/中（公开 CLI 参数校验过晚 / 无效请求读入大文件） | 1 次不存在 base / tuned 路径配冲突 `--lambda` / `--row-lambdas`、`--block-lambdas --block-size 0` 或非法 `--lambda not-a-number` 的 `task-scale` 调用 | 将 CLI `task_scale` 与选择器解析工具拆到 `cli/cli_task/cli_task_scale.rs`（`cli_task.rs` 588 → 213 行）；先解析 λ 选项并按 `parsed.values` 键名检查选择器互斥、在块选择器下提前要求并校验 `--block-size ≥ 1`，再读取 map / patterns 文件，全部通过后才 `load_net` / `load_oracle`；错误文本保持既有前缀与 `--block-size` 提示 |

补充审计记录：`cli/cli_task/cli_task_scale.rs`（405）、`cli/cli_task/cli_task_combine/args.rs`（16）、`mcp/mcp_task/scale/precheck.rs`（76）、`mcp/mcp_task/combine/args.rs`（23）、`mcp/exact.rs`（13）、`mcp/validate/value/lazy.rs`（48）与 `tests/redteam_round54.rs`（263）由 `module_budget.py --update` 登记（2918 → 2925 文件全部有上限，debt=0）；`cli/cli_task.rs`（588 → 213）、`mcp/mcp_task/scale.rs`（353 → 285）、`mcp/mcp_task/combine.rs`（48 → 39）、`mcp/validate/value.rs`（277 → 259）与 `mcp.rs`（590 → 589）同步收紧，`scale.rs`（494）、`scale/guard.rs`（73）、`scale/guard/scan.rs`（27）与 `tests/groups/redteam.rs`（9）保持原上限。新增 12 条变异（`combine_tasks` 前置关闭、MCP λ 有限性关闭、MCP 先加载 base、CLI 数量 / 有限性关闭、λ 数量上限前移关闭、标量 λ 有限性关闭、行 λ 长度前置关闭、dispatch 深拷贝 params、tools_call 深拷贝 arguments、校验器逐项路径格式化、CLI 选择器互斥阈值放行、CLI block-size 零值放行）逐条 caught，登记表 652 → 664 条；既有 16 条相关变异锚点随 CLI / MCP `task_scale` 拆分与 `task_combine` 调整更新并重新 caught。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。


## 第五十五轮补挖（2026-12-22）

沿公开检查 / 补丁 / 回放 / 行为 / MCP 入口的校验与分配顺序继续审计，发现 5 处“先深拷贝或解析大输入、后发现参数或状态非法”的分配放大缺口，已修复并固化为 `tests/redteam_round55.rs` 的 R222–R226（红队目标测试 217 → 222）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R222 | **`certify::apply_and_certify` 在补丁校验前克隆整网**：`apply_and_certify` 先 `base.clone()` 再 `patch.apply(&mut edited)`，越界坐标、坏 tile 或 apply 工作量超限等非法补丁会先深拷贝整份大网络后才在校验中失败 | 低/中（公开入口无效输入分配放大） | 1 次 2000×2000 网络配含越界坐标的补丁 `apply_and_certify` 调用（修复前先克隆约 16 MiB 网络） | `apply_and_certify` 先 `patch.validate(base)?` 再克隆并调用新增 `Patch::apply_validated`；`edit.rs` 的 `apply_validated` 仅执行 `ops::apply_one`，不再重复校验，`apply_edits_only` 保持原错误语义 |
| R223 | **`ShardReplay::try_resume` 在校验手工 `Checkpoint` 前克隆网络与 oracle 表**：公开 `Checkpoint` 字段可手工构造非法状态，原 `restore` 先 `ShardCursor::resume(... checkpoint.oracles.clone())` 与 `ReplayState::resume(&checkpoint.net, ...)`（内部克隆整网），最后才调用 `ValidatedShardCursor::check`，非法状态或大 oracle JSON 会先产生整网 / 表副本 | 低/中（公开入口无效输入分配放大） | 1 次 2000×2000 网络配 `applied=2, entries=1` 的非法检查点，或带 2,000,000 字节日志 blob 的非法空 oracle 表 `try_resume` 调用 | `try_resume` 先调用 `resume::check(checkpoint.shard, checkpoint.entries, checkpoint.head, &checkpoint.oracles, counters)?`（Oracle 表项数 / 逐项校验与计数自洽先执行），通过后才构造 `ShardCursor` 与 `ReplayState`；删除已无调用者的 `ValidatedShardCursor::check`，`replay.rs`（120 → 101）与 `validated.rs`（96 → 82）同步收紧 |
| R224 | **`wire::behavior_from_value` 不限制 `outputs` 行数**：行为解析直接 `parse_rows(outputs)` 并交给 `Behavior::from_outputs`，未复用 `Oracle::new` 的 `MAX_SAMPLES = 65_536` 上限；大 JSON `outputs` 可在进入行为校验前逐行分配大量 `Vec<Trit>`，与验证集 / 显式 oracle 样本上限口径不一致 | 低/中（公开入口数组分配放大 / 上限不一致） | 1 次含 65,537 行 `outputs` 的行为 JSON 解析请求（超限行每行可触发一次向量分配） | 新增 `wire/compose/behavior.rs`，在 `parse_rows` 前检查 `outputs` 数组行数，超过 `MAX_SAMPLES` 返回含“behavior outputs 行数”和上限的 `Error::Wire`；非数组仍交回 `parse_rows` 保持原错误语义，`wire/compose.rs`（52 → 33）收紧 |
| R225 | **MCP 写工具在参数校验 / 互斥检查前装载大工件或解析大检查点**：`tools_call` 为 mutation 在 `self.call` 前无条件 `mutation_input(...).ok()` 解析原始工件，handler 即使先做前置校验也会被 dispatch 抵消；`wsp_patch` / `apply_candidate` / `rebase` / `transplant` / `run_script` 与 `wsp_task_merge` 在解析 patch / candidate / script / layer / rows / weights 前先 `load` / `load_key`；`wsp_audit_shards` 先 `checkpoint_from_value` 解析大 checkpoint，再检查 manifest 互斥或 `verify_chain` / checkpoint guard | 中（公开 MCP 入口无效请求分配放大 / 互斥校验顺序） | 1 次带畸形 patch / 数量不符 weights / `manifest`+`checkpoint` 互斥的 512×512 大 WSP 工件请求（修复前先装载或解析大载荷）；合法但不存在引用仍应正常装载后报引用错 | `tools_call` 将 `before` 计算移到 `self.call` 成功之后、`postprocess` 之前；新增 `mcp/mcp_edit.rs`（148 行）承载 5 个 handler，把 patch / candidate / script / layer / rows 与 require-oracle 检查全部前移到 `load` / `load_key` 之前；`task_merge` 把 `load_key("base")` 移到 raws / DARE 互斥 / weights 长度与有限性 / `tune_weights` 校验之后；`wsp_audit_shards` 把 `manifest`+`checkpoint` / `checkpoint`+artifact 互斥前移到 `checkpoint_from_value` 前，并在 `ShardReplay::resume` 前完成 `verify_chain` 与 checkpoint guard；`mcp_core.rs`（515 → 378）只保留委托 |
| R226 | **`wire::checkpoint_from_value` 状态自洽校验晚于 oracle 表解析与克隆**：原顺序先逐项 `check_logged_oracle` 解析每个 oracle 并 `items.clone()`，之后才解析 shard / entries / counts 与 `check_state`；`shard=2, entries=1` 或 `shard=0` 带大 oracle 表等非法状态会先构造完整 oracle 表 | 低/中（公开入口无效检查点分配放大） | 1 次 `shard=2, entries=1, applied=1` 配 2,000,000 字符 oracle 输入，或 `shard=0` 带大 oracle 表的 `checkpoint_from_value` 调用 | 新增 `wire/compose/checkpoint/oracles.rs`，拆出只借出 `Option<&Vec<Value>>` 并校验数组类型的 `raw` 与负责条数上限 / 逐项解析 / clone 的 `parse`；先解析 shard / entries / counts 并执行 `check_state`，通过后才解析 oracle；`checkpoint.rs`（60 → 44）与 `check_state.rs`（23 → 21）收紧 |

补充审计记录：`mcp/mcp_edit.rs`（148）、`wire/compose/behavior.rs`（36）、`wire/compose/checkpoint/oracles.rs`（33）与 `tests/redteam_round55.rs`（261）由 `module_budget.py --update` 登记（2931 → 2935 文件全部有上限，debt=0）；`mcp/mcp_core.rs`（515 → 378）、`shard/replay.rs`（120 → 101）、`shard/validated.rs`（96 → 82）、`wire/compose.rs`（52 → 33）、`wire/compose/checkpoint.rs`（60 → 44）、`wire/compose/checkpoint/check_state.rs`（23 → 21）与 `edit.rs`（263 → 260）同步收紧，`certify.rs`（368）、`mcp.rs`（589）、`mcp/mcp_task.rs`（203）与 `tests/groups/redteam.rs`（9）保持原上限。新增 8 条变异（`apply_and_certify` 校验前克隆、`try_resume` 校验前克隆、行为输出行数上限关闭、`tools_call` 预装载 before、`wsp_patch` 先载工件、`task_merge` 先载 base、`audit_shards` 先解析 checkpoint、checkpoint 状态校验晚于 oracle 解析）逐条 caught，登记表 666 → 674 条；既有 10 条相关变异锚点随 `mcp_edit.rs` / `oracles.rs` 拆分与 `replay.rs` / `checkpoint.rs` 调整迁移并重新 caught。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。


## 第五十六轮补挖（2026-12-22）

沿补丁克隆与校验顺序、MCP 行数组物化、分类评估护栏时机、MCP 只读工具 oracle 解析顺序与 HTTP accept 生命周期继续审计，发现 7 处“先克隆 / 先物化 / 先评估 / 先装载 / 先退出”的边界缺口，已修复并固化为 `tests/redteam_round56.rs` 的 R227–R231 与 `cli/cli_mcp/http_round56_tests.rs` 的 R232–R233（红队目标测试 222 → 227，lib 单元测试 121 → 123）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R227 | **`ops::apply_patch` 在补丁校验前克隆整网**：原函数先 `let mut work = net.clone()` 再在无 oracle 分支调用 `Patch::apply` 内部校验；越界坐标、坏 tile 或 apply 工作量超限的补丁会让 2000×2000 大网络先复制整份 trits / bias / scales 后才失败，与 R222 `apply_and_certify` 口径不一致 | 低/中（公开入口无效输入分配放大） | 1 次 2000×2000 网络配越界 `SetTrit` 的 `ops::apply_patch` 调用（修复前先克隆约 4 MiB 网络） | 拆出 `ops/apply.rs` 并由 `ops.rs` 重导出 `PatchOutcome` / `apply_patch`：`precheck` 先检查 require-oracle 门禁，并在 `oracle.is_none() \|\| !require_before` 时先执行 `patch.validate(net)`；`with_oracle` / `direct` 只在通过后才克隆整网，`direct` 走 `Patch::apply_validated` 避免二次校验；R227 用计数全局分配器断言拒绝路径分配小于 64 KiB |
| R228 | **MCP 补丁写工具在校验或应用前无条件克隆 `Patch`**：`apply_candidate` 在 `optional_oracle` / `require_after` 检查与 `load` 前先 `patch.clone()`，即使无 `log` 参数或马上就要拒绝也复制整份编辑向量；`rebase` 克隆 `report.clean`、`transplant` 克隆生成的 patch、`dare_drop` 克隆 `outcome.patch` 后才调 `ops::apply_patch`，返回值却仍保留原 patch 供序列化 | 低/中（公开 MCP 入口无效输入内存放大） | 1 次 100000 条合法 `edits` 的候选补丁配 `require_after=true` 且无 oracle 的 `wsp_apply_candidate` 请求（修复前解析后再克隆约一倍编辑向量） | 新增 `ops::apply_patch_ref` 借用 `&Patch`（仅在走 `Program` 时按需克隆），`mcp_edit.rs` 的 `apply_candidate` / `rebase` / `transplant` 与 `mcp_dare.rs` 的 `dare_drop` 全部改用借用入口；`apply_candidate` 的日志路径直接移动已拥有的 `patch`，不再保留 `patch_for_log` 副本 |
| R229 | **MCP `wsp_transplant` 在行数上限检查前把整个 `rows` 数组物化为 `Vec<usize>`**：`transplant` 先 `Vec::with_capacity(raws.len())` 逐项转换 `usize`，之后才加载源 / 目标层并交给 `transplant::guard`；32 MiB 请求体可用大量 `0` 塞入约 170 万行，先分配 13.6 MiB 行向量再在加载 / 护栏处失败 | 中（公开 MCP 入口数组分配放大 / 护栏顺序缺口） | 1 次 `rows` 含 1,700,000 个 `0`、`source="w:missing"` 的 `wsp_transplant` 请求（修复前先物化约 13.6 MiB `usize` 向量） | 新增 `mcp/mcp_edit/rows.rs::parse`：在 `Vec::with_capacity` 前按任意层形状的最小每行成本 3 检查 `raws.len() ≤ transplant::guard::max_rows()`（`5_000_000 / 3 = 1_666_666`），超限返回含“rows 数量 ... 超过上限 ...”的错误；`transplant.rs` 保持 `guard::max_rows` 只读暴露，合法小行集仍逐项校验非负整数与 `usize` |
| R230 | **`eval::evaluate` 与 `wire::classification_value` 在类别数上限检查前跑完整验证集前向**：两个入口先 `oracle.outputs_of(net)?` 逐样本前向并物化全部输出行，之后才按 `classes > 1024` 拒绝；1025 维输出的零网络配 1000 样本时先执行约 100 万 trit 运算与 1 MiB 输出向量分配，再返回“分类类别数 1025 超过上限 1024” | 中（公开 API 无效输入 CPU / 内存放大 / 隐藏 `#[rustfmt::skip]` 入口护栏时机不一致） | 1 次 `[1, 1025]` 网络配 1000 样本 × 1025 维输出的 `eval::evaluate` 或 `wire::classification_value` 调用 | 两个入口在 `outputs_of` 前先 `check_arch`、读取 `oracle.outputs()` 计算 `classes` 并执行 1024 上限检查，通过后才运行前向；一维 2 类与正常分类结果语义不变；R230 用计数分配器断言拒绝路径小于 64 KiB |
| R231 | **MCP 只读验证 / 修补 / 提议 / 解释 / 探针 / 局部化工具先装载大工件再解析 oracle**：`wsp_verify`、`wsp_repair`、`wsp_propose`、`wsp_explain`、`wsp_probe`、`wsp_localize` 六个 handler 都先 `self.load(args)?` 解析并克隆 WSP 工件，之后才 `required_oracle(args)?`；畸形验证集或超限 oracle 会先完成对大工件的解析 | 低/中（公开 MCP 入口无效请求分配放大 / 参数校验顺序） | 1 次 512×512 大 WSP 工件配非法三值 oracle `{"inputs":["x"],"outputs":["+"]}` 的 `wsp_verify` 或 `wsp_propose` 请求（修复前先装载大工件） | `mcp_core.rs` 六个只读 handler 将 `let oracle = self.required_oracle(args)?;` 移到 `let net = self.load(args)?;` 之前，畸形 oracle 直接返回 `线格式错误` 而不解析工件；合法 oracle 与大工件的评估结构保持不变 |
| R232 | **MCP HTTP accept 循环对 fd / 内存耗尽错误直接退出**：R213 只把 `Interrupted` / `ConnectionAborted` / `ConnectionReset` 视为瞬时错误；进程 fd 耗尽（`EMFILE` / `ENFILE`）或内核缓冲 / 内存不足（`ENOBUFS` / `ENOMEM`）时 `accept` 返回的其他错误会结束整个 `serve_incoming`，资源释放后服务也不再恢复 | 中（公开入口服务可用性 / 资源耗尽致命） | 1 次 `accept` 返回 `EMFILE`（Unix `raw_os_error = 24`，Windows `WSAEMFILE = 10024`）后紧跟合法连接 | 新增 `cli/cli_mcp/http/serve/accept.rs` 归并 `transient` / `pause`：在既有信号与握手错误外，Unix 把 `12 / 23 / 24 / 105`、Windows 把 `8 / 14 / 10014 / 10024 / 10055` 视为资源耗尽瞬时错误，短暂 `sleep(10ms)` 退避后继续监听；`serve.rs` 改调 `accept::transient` / `accept::pause`，R232 用注入 `raw_os_error(24)` 后接合法连接验证仍 200 |
| R233 | **MCP HTTP `POST /mcp` 缺少 `Content-Length` 时未按 411 拒绝**：`parse_head` 未记录 `Content-Length` 时直接返回 `unwrap_or(0)`，请求进入 body 读取与 JSON 解析后才以 400 失败；代码注释与 `Rejected` 约定“411 缺长度 / 不支持 TE”，但只有 `Transfer-Encoding` 分支返回 411，缺少分帧长度的 POST 没有被协议层拒绝 | 低/中（公开入口 HTTP 协议合规缺陷 / 错误分类偏差） | 1 条无 `Content-Length`、无 body 的 `POST /mcp HTTP/1.1` 请求（修复前返回 400 JSON 解析失败） | `parse_head` 循环结束后把方法归一化为大写；当 `method == "POST" && content_length.is_none()` 返回 `reject(411, "只接受带 Content-Length 的请求")`；合法带 `Content-Length` 的 POST 与 GET / DELETE 继续原路径；R233 在真实监听服务上验证缺长度为 411、补长度后 initialize 返回 200 |

补充审计记录：新增 `ops/apply.rs`（110）、`mcp/mcp_edit/rows.rs`（20）、`cli/cli_mcp/http/serve/accept.rs`（34）、`cli/cli_mcp/http_round56_tests.rs`（79）与 `tests/redteam_round56.rs`（139）由 `module_budget.py --update` 登记（2935 → 2940 文件全部有上限，debt=0），`scripts/god_object_surface.json` 同步登记新公开类型 `ops/apply.rs::type::PatchOutcome`（职责面 4）；`ops.rs`（82 → 29）、`mcp/mcp_edit.rs`（148 → 141）、`cli/cli_mcp/http/request/head.rs`（73 → 72）、`cli/cli_mcp/http/serve.rs`（68 → 63）与 `wire/mod.rs`（690 → 689）同步收紧，`eval.rs`（660）、`mcp/mcp_core.rs`（378）、`mcp/mcp_dare.rs`（62）、`transplant.rs`（82）、`transplant/guard.rs`（20）、`cli/cli_mcp/http.rs`（232）与 `tests/groups/redteam.rs`（9）保持原上限。新增 9 条变异（apply_patch 先克隆再校验补丁、候选直用恢复无条件克隆、transplant 行数组上限关闭、分类类别数上限晚于整评估 ×2、wsp_verify / wsp_propose 校验 oracle 前装载工件、fd 耗尽错误重新终止监听、POST 缺 Content-Length 不再 411）逐条 caught，登记表 674 → 683 条；既有 7 条相关变异锚点随 `ops/apply.rs` / `mcp_edit` / `eval` / `wire` / `serve.rs` / `head.rs` 拆分与顺序调整迁移并重新 caught。逐条复核其余 `#[rustfmt::skip]` 隐藏入口（`oracle.rs` 的 `new` / `sampled_behavior` / `check_arch` / `outputs_of`、`certify::behavior_set`、`eval::evaluate`、`analyze::mismatches`、`ops::apply_patch`、`gptq` / `gptq/bits`、`safetensors::Weights::to_layer_with_bias`、`shard/checkpoint.rs::verify_checkpoint`、`wire::oracle_from_value` / `classification_value`、`wspm/entry.rs::read_entry`、`transplant_units`、`mcp/cache.rs::is_reference`、`shard/resume.rs` / `shard/replay.rs` 与新增 `guard::max_rows` / `parse_head`）未发现除 R230 外的其他确定性新缺口；MCP HTTP 响应写总期限、错误 Content-Type 与 204 分帧继续由 R151 / R206 / R207 覆盖，连接槽 panic 回收由 R214 覆盖。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。

## 第五十七轮补挖（2026-12-22）

沿 MCP 写工具 oracle / 选择器 / 数值数组校验顺序、`wsp_audit_shards` 互斥顺序与任务 DARE 零丢弃分配继续审计，发现 7 处“先装载 / 先克隆 / 先物化 / 先解析”的边界缺口，已修复并固化为 `tests/redteam_round57.rs` 的 R234–R240（红队目标测试 227 → 234）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R234 | **MCP `wsp_rebase` / `wsp_transplant` 的 oracle 与 require 门禁晚于大工件装载，`rebase` 被拒绝分支还完全跳过 oracle 校验**：`rebase` 先加载 target / base 并计算重放，`rejected=true` 时直接返回，畸形 oracle 被静默忽略且 `require_before/require_after=true` 无 oracle 也不再拒绝；`transplant` 先加载 dest / source 并完成移植后才解析 oracle | 中（公开 MCP 入口无效请求分配放大 / 门禁绕过） | 1 次 512×512 大 WSP 配畸形 oracle 的 `wsp_rebase` / `wsp_transplant` 请求，或 512×512 冲突重放配 `require_before=true` 无 oracle | 新增 `mcp/mcp_edit/guard.rs::oracle`：先解析 `optional_oracle` 并统一检查 require-oracle 门禁（错误文本保持 `require_before/require_after 需要 oracle`）；`wsp_patch`、`wsp_rebase`、`wsp_transplant` 都在 `mc.load` / `mc.load_key` 前调用，`rebase` 的 rejected 早退路径改为在门禁之后；合法重放与移植返回结构不变 |
| R235 | **MCP `wsp_task_scale` 的 oracle 与 map / patterns 选择器解析晚于 base / tuned 装载**：`precheck` 通过后先 `load_key("base")` 与 `parse_text(tuned)`，之后才 `optional_oracle` 与 `parse_row_map` / `parse_block_map` / `parse_unit_patterns`；畸形 oracle、坏 map 键或超限模式会先解析两份大工件 | 低/中（公开 MCP 入口无效请求分配放大） | 1 次 512×512 大 base / tuned 配畸形 oracle，或配 `row_lambdas_map: {"bad":1.0}` 的 `wsp_task_scale` 请求 | 新增 `mcp/mcp_task/scale/maps.rs::parse` 并前移到 base / tuned 装载前，同时把 `optional_oracle` 移到装载前；既有 map / pattern 键错误与数值解析语义保持不变 |
| R236 | **MCP `wsp_task_merge` / `wsp_task_combine` 的任务条数上限检查晚于 base 装载**：`task_guard::check_batch` 在 `load_key("base")` 之后才检查 `tasks > 1024`，1025 条任务请求会先解析大 base 才被护栏拒绝；`task_combine` 还会先解析 λ 数组 | 低/中（公开 MCP 入口无效请求分配放大 / 护栏顺序） | 1 次 1025 条 `tasks` 配 512×512 大 base 的 `wsp_task_merge` 或 `wsp_task_combine` 请求 | `task_guard.rs` 拆出 `check_count(tasks)` 并在 `task_merge` raws 解析后、`task_combine` λ 长度校验后立即调用；`check_batch` 继续调用 `check_count` 并保留按 base 形状的累计工作量估算；错误文本 `tasks 数量 1025 超过上限 1024` 不变 |
| R237 | **MCP `wsp_task_combine` 的 `lambdas` 与 `wsp_task_merge` 的 `weights` 在长度不一致前先物化 `Vec<f32>`，`weights` 的 f32 溢出也等到装载后才校验**：`parse_lambdas` 先 `collect` 整个数组再在 `combine.rs` 比长度；`task_merge` 先 `Vec::with_capacity(items.len())` 逐项转换再比长度；`1e308` 通过 schema 的 `minimum: 0` 后转成 `inf`，直到装载 base、解析任务后才由 `validate_weights` 拒绝 | 中（公开 MCP 入口数组分配放大 / 校验过晚） | 1 次 1,000,000 个数字的 `lambdas` / `weights` 配 1 条 `tasks` 的请求，或 512×512 大 base 配 `weights: [1e308]` 的 `wsp_task_merge` 请求 | `combine/args.rs::parse_lambdas(args, task_count)` 先比 `items.len()` 与 `task_count` 再转 `Vec<f32>`；新增 `mcp/mcp_task/weights.rs::parse` 先比 `items.len()` 与 `raws.len()` 再分配，并逐项检查转换后的 f32 有限非负（`Error::InvalidWeight` 文本不变）；两者都在装载 base 前完成，长度不一致错误文本保持原样 |
| R238 | **MCP `wsp_audit_shards` 在 `manifest` / `checkpoint` 互斥检查前克隆全部 `shards` 字符串**：handler 先把 `shards` 数组每项 `as_str` 克隆成 `Vec<String>`，之后才检查 manifest 与 checkpoint 互斥以及 checkpoint 与 artifact / path 互斥；大分片文本会在报错前整段复制 | 低/中（公开 MCP 入口无效请求分配放大） | 1 次 1 MiB `shards` 字符串配同时给 `manifest: {}` / `checkpoint: {}` 的 `wsp_audit_shards` 请求 | `mcp_core.rs` 把两组互斥检查与 `checkpoint_from_value` 前移到 `shards` 字符串克隆之前，错误文本 `manifest 与 checkpoint 不能同时用` / `checkpoint 与 artifact/path 不能同时用` 不变；分片校验与返回结构不变 |
| R239 | **`merge_tasks_weighted_dare_report` 的 `rate == 0` 路径额外克隆整份合并网络**：投票得到 owned `combined` 后 `sparse_after_vote(base, &combined, rate, seed)` 在 `rate == 0` 分支返回 `combined.clone()`；零丢弃语义只是原样返回投票结果，却多分配一份 `Net`（200×200 夹具约 41 KiB） | 低/中（公开 API 分配放大） | 1 次 `rate = 0` 的 200×200 网络任务 DARE 合并调用（修复前额外克隆合并网络） | `sparse_after_vote` 改为接收 owned `Net`：`rate == 0` 直接 `Ok((combined, 0))`，`rate > 0` 才借用 `&combined` 做 `dare_drop` 与 `copy_bias_f32`；R239 用计数全局分配器断言总分配低于 500,000 字节（修复前多出约 41 KiB）且结果与加权投票一致 |
| R240 | **MCP `wsp_task_merge` 的调权选项解析晚于 base / 任务向量准备**：`tune_rounds`、`tune_metric`、`tune_grid`、`tune_with_dare` 与 `TuneMerge` 校验位于 `load_key("base")` 及任务循环之后；`tune_grid: [1e308]` 通过 schema `minimum: 0` 后转成 `inf`，会先装载大 base、准备任务向量才在 `tune_task_weights_metric` 报 `InvalidGrid` | 低/中（公开 MCP 入口无效请求分配放大 / 校验过晚） | 1 次 512×512 大 base 配合法小 oracle、`tune_weights: true`、`tune_grid: [1e308]`（或空网格 `[]`）的 `wsp_task_merge` 请求 | 新增 `mcp/mcp_task/tune_options.rs::parse`：在装载 base 前解析 rounds / metric / grid / merge 方式，校验网格元素有限非负、网格非空与 metric 取值，错误文本分别保持有限非负数与空网格长度提示；合法调权路径与输出字段不变 |

补充审计记录：新增 `mcp/mcp_edit/guard.rs`（13）、`mcp/mcp_task/scale/maps.rs`（43）、`mcp/mcp_task/tune_options.rs`（92）、`mcp/mcp_task/weights.rs`（33）与 `tests/redteam_round57.rs`（285）由 `module_budget.py --update` 登记（2940 → 2945 文件全部有上限，debt=0），`scripts/god_object_surface.json` 同步登记 `mcp/mcp_task/scale/maps.rs::type::Maps`（职责面 4）与 `mcp/mcp_task/tune_options.rs::type::Options`（职责面 6）；`mcp_edit.rs`（141 → 139）、`mcp_task.rs`（203 → 155）、`mcp_task/combine.rs`（39 → 33）、`mcp_task/combine/args.rs`（23 → 22）与 `mcp_task/scale.rs`（285 → 266）同步收紧，`mcp_task/task_guard.rs`（45）、`mcp_core.rs`（378）、`task_merge/dare.rs`（151）与 `tests/groups/redteam.rs`（9）保持上限。新增 12 条变异（rebase / transplant 装载后再解析 oracle、写工具 oracle 门禁吞错放行、task_scale 选择器与 oracle 回到装载后、task_merge / task_combine 任务数检查回到装载后、lambdas 先物化再比长度、weights f32 溢出检查失效、audit_shards 互斥前克隆分片、DARE 零丢弃回归克隆、task_merge 调权参数回到装载后、tune_grid 有限性检查失效）逐条 caught，登记表 683 → 695 条；既有 19 条相关变异锚点随 `sparse_after_vote` / `mcp_task` helper 拆出 / `combine/args` / `task_guard` / `scale/maps` / `tune_options` 迁移并重新 caught（覆盖 DARE 投票稀疏化、调权接线与网格、task_scale map 与 patterns、任务批处理上限、combine 与 weights 长度前置、补丁前置等）。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。


## 第五十八轮补挖（2026-12-23）

沿 DARE / 任务合并 / 任务缩放 / CLI 参数与 oracle 前置顺序继续审计，发现 7 处“先装载 / 先解析大工件 / 先克隆、后校验”的边界缺口，已修复并固化为 `tests/redteam_round58.rs` 的 R241–R247（红队目标测试 234 → 241）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R241 | **MCP `wsp_dare_drop` 的 `rate` 转 f32 后可能舍入成 `1.0`，参数与块大小校验晚于 base / tuned 装载**：`0.999999999` 通过 JSON Schema 的 `< 1`，转成 f32 后成为 `1.0`，原实现先加载两份大工件才在 `dare_drop_impl` 拒绝；块大小与选择器互斥也只在加载后处理 | 低/中（公开 MCP 入口参数校验过晚 / 无效输入分配放大） | 1 次 512×512 大工件配 `rate = 0.999999999` 的 `wsp_dare_drop` 请求，或同规模配非法块大小 / 冲突选择器的请求 | 新增 `dare/check.rs` 统一 `rate` 与 `block` 校验；新增 `mcp/mcp_dare/options.rs` 在装载 base / tuned 前解析并校验 rate、block、`by_row` / `by_layer` / `block` 互斥与 seed，并用 `usize::try_from` 防截断；`mcp_dare.rs` 改用 `Options` 并保留 `ops::apply_patch_ref`；新增 `options_tests.rs` 单测覆盖 rate 舍入、block=0 与选择器互斥 |
| R242 | **CLI `task-scale` 先加载 base 与 tuned、最后才加载 oracle，且 λ 数组长度校验在 tuned 之后**：畸形 oracle 或与 base 形状不符的 oracle 会先读入 tuned，`--layer-lambdas` / `--row-lambdas` / `--block-lambdas` 长度不符也要等两份网络都装载后才报错 | 低/中（公开 CLI 参数校验过晚 / 无效请求读入大文件） | 1 次不存在 tuned 路径配畸形 oracle、形状不符的合法 oracle 或长度不符的层 / 行 / 块 λ 数组的 `task-scale` 调用 | `cli/cli_task/cli_task_scale.rs` 调整为：先解析选项与选择器 / `--block-size` / map / patterns，再加载 oracle，加载 base 后立即 `oracle.check_arch(&base)`，随后在加载 tuned 前调用新增 `cli_task_scale_dims.rs::check` 核对三类数组长度，最后才加载 tuned |
| R243 | **MCP `wsp_task_scale` 的 λ 数组长度校验在解析 `tuned` 之后**：`layer_lambdas` / `row_lambdas` / `block_lambdas` 与 base 形状不匹配时仍先解析大 `tuned` 工件，`block_size` 也在块分支后段才检查 | 中（公开 MCP 入口无效请求分配放大 / 校验过晚） | 1 次小 base 配 512×512 大 tuned 与长度不符 `layer_lambdas` / `row_lambdas` 的 `wsp_task_scale` 请求 | 新增 `mcp/mcp_task/scale/shape.rs` 在解析 tuned 前按 base 层形状校验三类数组长度；新增 `mcp/mcp_task/scale/block_size.rs` 提供正整数 / usize / 非零块大小前置校验，`scale/precheck.rs` 改调该 helper；移除 `scale.rs` 内重复长度检查 |
| R244 | **MCP `wsp_task_merge` 的 `dare_rate` / `dare_per_task` 校验晚于 base / tasks 装载**：`1e308` 转 f32 溢出成 `inf`、`0.999999999` 转 f32 舍入成 `1.0` 都能先触发大 base 装载；互斥检查也在后段 | 低/中（公开 MCP 入口参数校验过晚 / 无效输入分配放大） | 1 次 512×512 大 base 配 `dare_rate: 0.999999999`（或 `dare_per_task` 同值）且缺失 tasks 路径的 `wsp_task_merge` 请求 | 新增 `mcp/mcp_task/dare_options.rs` 在装载 base 前解析并校验 DARE rate 有限且位于 `[0, 1)`、两参数互斥与 seed；`mcp_task.rs` 改用 `dare_options::parse`，错误文本保持原样 |
| R245 | **CLI `dare-drop` 的 rate / block / 选择器互斥 / oracle / require 门禁都在加载 base 与 tuned 之后，应用前还克隆整份 `Patch`**：非法 rate、block=0、冲突选择器或畸形 oracle 会先读入两份大网络，应用阶段额外复制编辑向量 | 低/中（公开 CLI 参数校验过晚 / 分配放大） | 1 次不存在 base / tuned 路径配 `--rate 1.5`、`--block 0`、`--by-row --by-layer`、畸形 oracle 或 `--require-after` 无 oracle 的 `dare-drop` 调用 | 新增 `cli/cli_dare.rs::dare_drop`：先解析全部选项并检查 rate / block / 选择器互斥 / require-oracle 门禁，再加载 oracle，最后加载 base / tuned；改用 `ops::apply_patch_ref` 去掉整份 `Patch` 克隆，`cli.rs` 删除旧 handler 并委托 |
| R246 | **CLI `task-merge` 先加载 base 与全部 tuned 任务、再解析 dare / trim / weight / tune 参数与 oracle，且 `write_out` 发生在 oracle verify 之前**：非法选项或畸形 oracle 会先读入大网络与全部任务文件，输出文件也可能在验证失败前写出 | 低/中（公开 CLI 参数校验过晚 / 无效请求读入大文件） | 1 次不存在 base / 任务路径配 `--dare-rate 1.5`、互斥 dare 参数、`--tune-weights` 缺 oracle、非法 `--weight` / `--trim-margin` / `--tune-metric` / `--tune-grid` 或畸形 oracle 的 `task-merge` 调用 | 新增 `cli/cli_task/cli_task_options.rs` 承载全部参数解析与前置校验（DARE rate / 互斥 / seed、trim、weight 解析与 `validate_weights`、tune rounds / metric / grid / merge、`--tune-weights` 需要 oracle 且与 `--weight` 互斥、`tune-with-dare` 所需 rate）；`cli_task.rs` 先 parse options、再加载 oracle、加载 base 后立即 `oracle.check_arch(&base)`、之后才加载任务；verify 计算移到 `write_out` 前并复用已加载 oracle；`tune::validate_grid` 提升为 `pub(crate)` 供 CLI / MCP 共用 |
| R247 | **CLI `script` / `patch` / `apply-candidate` / `rebase` / `transplant` / `explain` / `probe` / `localize` 先装载网络或工件、再解析补丁 / 脚本 / 候选 / oracle 或检查 require 门禁**：坏补丁、坏脚本、畸形 oracle 与缺失 oracle 门禁都会先读入大工件；`cmd_script` 还无条件克隆整网，`perform_patch` / `rebase` / `transplant` 无条件克隆 `Patch` | 低/中（公开 CLI 参数校验过晚 / 分配放大） | 1 次不存在网络 / 目标 / 源路径配坏脚本、坏补丁、畸形 oracle 或冲突 require 的对应子命令调用 | `cli.rs` 各 handler 调整为先解析 payload / 选项 / require 门禁与 oracle，再装载工件；新增 `require_oracle` helper 统一门禁错误；`cmd_script` 直接移动已拥有的 `net` 去掉克隆；`perform_patch`、`cmd_rebase`、`cmd_transplant` 改用 `ops::apply_patch_ref` 借用补丁 |

补充审计记录：新增 `dare/check.rs`（19）、`mcp/mcp_dare/options.rs`（43）、`mcp/mcp_dare/options_tests.rs`（23）、`mcp/mcp_task/dare_options.rs`（36）、`mcp/mcp_task/scale/block_size.rs`（43）、`mcp/mcp_task/scale/shape.rs`（41）、`cli/cli_dare.rs`（90）、`cli/cli_task/cli_task_options.rs`（157）、`cli/cli_task/cli_task_scale_dims.rs`（44）与 `tests/redteam_round58.rs`（341）由 `module_budget.py --update` 登记（2945 → 2955 文件全部有上限，debt=0）；`scripts/god_object_surface.json` 同步登记 `cli_task_options.rs::type::MergeOptions`（0）、`cli_task_options.rs::type::TuningOptions`（0）、`mcp_dare/options.rs::type::Options`（0）与 `mcp_task/dare_options.rs::type::Options`（0）；`dare.rs`（289 → 283）、`mcp_dare.rs`（62 → 53）、`mcp_task.rs`（155 → 146）、`mcp_task/scale.rs`（266 → 236）、`mcp_task/scale/precheck.rs`（76 → 73）、`cli.rs`（641 → 582）、`cli_task.rs`（213 → 143）与 `cli_task_scale.rs`（405 → 392）同步收紧，`tune.rs`（362）与 `tests/groups/redteam.rs`（9）保持上限。新增 12 条变异（MCP dare rate 范围、MCP dare block 零值、CLI task-scale oracle 架构、CLI task-scale 层 λ 长度、MCP task_scale 数组长度、MCP task_merge DARE rate、CLI dare-drop rate、CLI dare-drop oracle 顺序、CLI task-merge 选项 / base 顺序、CLI patch、CLI script、CLI explain 顺序）逐条 caught，登记表 695 → 707 条；既有 28 条相关变异锚点随 `dare/check.rs`、`options`、`cli_dare`、`cli_task_options`、`cli_task_scale_dims`、`dare_options`、`scale/shape`、`scale/block_size` 与 CLI / MCP 入口拆分迁移并逐条复核 caught。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。


## 第五十九轮补挖（2026-12-23）

沿任务缩放选择器与数组 λ 的数值有限性、CLI 参数前置校验，以及 MCP HTTP 请求头协议边界继续审计，发现 3 处确定性边界缺口，并修复 R214 测试时序稳定性，已修复并固化为 `tests/redteam_round59.rs` 的 R248–R249 与 `cli/cli_mcp/http_round59_tests.rs` 的 R250–R251（红队目标测试 241 → 243，lib 单元测试 125 → 127）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R248 | **MCP `wsp_task_scale` 的 λ 数组 / 选择器非有限数值与 map 非对象值未前置拒绝**：`layer_lambdas` / `row_lambdas` / `block_lambdas` 的数组元素与 map / patterns 选择器内的 JSON 数字 `1e300` 转 f32 后为 `inf` / `NaN`，原实现会先装载 base / tuned 与大工件再在缩放阶段报错；`row_lambdas_map` / `block_lambdas_map` / `row_lambdas_patterns` / `block_lambdas_patterns` 给出非 JSON 对象时还会静默当作缺省，继续读入大工件 | 中（公开 MCP 入口非有限参数 / 无效选择器导致无效装载与资源浪费） | 1 次 512×512 大工件配 `1e300` 的任意 λ 数组或选择器 map / patterns，或四类 map / patterns 给非对象值的 `wsp_task_scale` 请求 | 新增 `scale/selectors/lambda.rs::parse` 统一把 JSON 数字转 f32 后检查 `is_finite()`，非有限返回 `Error::InvalidLambda`（`任务向量缩放系数 ...` 有限性提示），`selectors/maps.rs` 与 `selectors/patterns.rs` 改调该 helper；新增 `mcp/mcp_task/scale/array.rs` 逐项校验三类 λ 数组（非数字或非有限即拒绝）且不提前物化 `Vec<f32>`，由 `scale/precheck.rs` 在既有循环中调用；`mcp/mcp_task/scale/maps.rs` 新增 `object` helper，对非对象值返回 `{key} 需要 JSON 对象` 并内嵌 `scale_tests.rs` 单测覆盖 handler 防御路径 |
| R249 | **CLI `task-scale` / `task-combine` 的 λ 非有限值晚于装载网络与任务网**：标量 `--lambda NaN` / `1e39`、`--lambdas 1,inf`、层 / 行 / 块 λ 列表与 map / patterns 文件中的 `1e300`，以及 `task-combine --lambdas NaN` 原先在解析后直接进入加载 base / tuned / 任务文件，直到缩放阶段才失败；无效 λ 会先读入大文件 | 低/中（公开 CLI 参数校验过晚 / 无效请求读入大文件） | 1 次不存在 base / tuned / 任务路径配非有限 `--lambda` / λ 列表 / map / patterns 文件或 `--lambdas` 的 CLI 调用 | 新增 `cli/cli_task/cli_task_scale_lambda.rs`：`finite` 统一返回 `Error::InvalidLambda`，`parse_lambdas` 逐项解析后校验有限性；`task-scale` 标量 λ、层 / 行 / 块 λ 列表、map / patterns 读取值与 `task-combine --lambdas` 全部在加载 base / tuned / 任务网前拒绝 `NaN`、`inf` 与溢出为 `inf` 的 `1e39`；`cli_task_scale.rs` 以 `#[path]` 内嵌该 helper 并移除旧解析实现 |
| R250 | **MCP HTTP 请求可缺 Host、空 Host 或重复单值安全头**：`parse_head` 虽解析并缓存 `Host` / `Origin` / `Content-Type` / `Mcp-Session-Id` / `Mcp-Protocol-Version`，但未要求请求携带 Host，也允许空 Host 与同名单值头重复；HTTP/1.1 要求携带 Host，重复的 `Content-Type` / 会话头 / 协议头也会造成代理与处理器解释歧义 | 低/中（公开 HTTP 入口协议合规 / 请求走私面边界） | 1 条缺 Host、空 Host 或重复单值安全头的 `POST /mcp` 请求 | 新增 `cli/cli_mcp/http/request/headers.rs`：`single_valued` 覆盖 `host` / `origin` / `content-type` / `mcp-session-id` / `mcp-protocol-version`；`check_line` 拒绝空 Host（`Host 不能为空`）与重复单值头（`重复的 {name} 请求头`，大小写不敏感），允许 `X-Trace` 等可重复普通头；`check_end` 要求至少一个 Host（`缺少 Host 请求头`）；`head.rs` 接入逐行与收尾检查，缺省安全头路径返回 400 |
| R251 | **R214 回归测试固定 120ms 等待的时序 flake（非产品漏洞）**：`r214_connection_slot_released_when_handler_panics` 在 macOS CI 调度延迟下第二次连接收到 503，`calls` 仍为 1；固定 sleep 不能可靠覆盖处理线程释放连接槽的时序 | 低（测试稳定性 / CI 噪声） | macOS CI 调度抖动即可复现 | 将 R214 测试从 `http_round53_tests.rs` 迁到 `http_round59_tests.rs`，通过 `mpsc::channel` 注入服务端流并用真实 `TcpListener` 重试连接：槽位未归还时断言 503 并 1ms 后重试，最多 1000 次，收到 `ok` 后关闭发送端并 `join` 服务线程，最后断言 `calls == 2`；不再依赖固定 120ms sleep |

补充审计记录：新增 `scale/selectors/lambda.rs`（11）、`mcp/mcp_task/scale/array.rs`（19）、`mcp/mcp_task/scale/scale_tests.rs`（22）、`cli/cli_task/cli_task_scale_lambda.rs`（24）、`cli/cli_mcp/http/request/headers.rs`（39）、`cli/cli_mcp/http_round59_tests.rs`（160）与 `tests/redteam_round59.rs`（160）由 `module_budget.py --update` 登记（2955 → 2962 文件全部有上限，debt=0）；`cli/cli_mcp/http_round53_tests.rs`（85 → 42）、`cli/cli_task/cli_task_scale.rs`（392 → 382）、`mcp/mcp_task/scale/precheck.rs`（73 → 71）与 `scale/selectors.rs`（6 → 5）同步收紧，`mcp/mcp_task/scale/maps.rs`（43）、`http/request/head.rs`（72）、`http.rs`（232）与 `tests/groups/redteam.rs`（9）保持原上限；`scripts/god_object_surface.json` 无需新增条目，`trit-policy::god_object_surface` 复核通过。新增 10 条变异（MCP 数组 λ 逐项有限性校验关闭、MCP 数组 λ 前置检查未接线、选择器 λ 有限性校验关闭、MCP map 选择器非对象静默忽略、CLI task-scale/combine λ 有限性校验关闭、CLI task-scale 标量 λ 未走有限性校验、安全单值头重复不再拒绝、单值头清单漏掉 Content-Type、空 Host 不再拒绝、缺失 Host 不再拒绝）逐条 caught，登记表 707 → 717 条；3 条既有锚点（CLI task-scale 标量 λ 接线、MCP 行 map 与 patterns 选择器接线）迁移并复核 caught，R214 连接槽变异继续 caught。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。

## 第六十轮补挖（2026-12-23）

沿 MCP HTTP 响应与连接生命周期、`#[rustfmt::skip]` 隐藏入口参数校验一致性，以及 `merge::align` / `scale_task_*` 大形状或稀疏输入资源边界继续审计，发现 4 处确定性边界缺口并修复，固化为 `cli/cli_mcp/http_round60_tests.rs` 的 R252 与 `tests/redteam_round60.rs` 的 R253–R255（红队目标测试 243 → 246，lib 单元测试 127 → 128）：

| # | 发现 | 严重度 | 攻击成本 | 修复 |
|---|---|---|---|---|
| R252 | **MCP HTTP 在 JSON 解析前缺少规模预检**：`http.rs::post` 先对最多 32 MiB 的请求体执行 `serde_json::from_slice` 构造完整 `Value`，之后才调用 `batch::error_if_large`；`[[], [], ...]` 这类短元素数组解析后的节点与容器开销远大于文本长度，顶层批次条目超限也会在完整解析后才报错 | 中（公开 HTTP 入口解析内存放大 / 无效大请求占用连接线程） | 1 条 32 MiB 级别的短元素 JSON 数组 `POST /mcp` 请求，或 65 条批次后接非法尾字节 | 新增 `cli/cli_mcp/http/batch/guard.rs`：`precheck` 无分配扫描请求体，识别顶层数组深度 1 的逗号数达到 `MAX_BATCH = 64` 即返回既有批次上限错误体（65 条以上 HTTP 413），并累计 JSON 结构节点数超过 `MAX_JSON_NODES = 1_000_000` 时返回 `JSON 节点数 {nodes} 超过上限 1000000` 的 `-32600` 错误体（HTTP 413）；字符串内逗号、转义引号不参与计数；`http/batch.rs` 保留上限常量与 `error_if_large` / `precheck` 重导出，`http.rs::post` 在解析前调用 `batch::precheck` |
| R253 | **task_scale 选择器的超长键先物化分段 Vec 并完整回显**：`scale/selectors/maps.rs` 与 `patterns.rs` 用 `key.split(':').collect::<Vec<_>>()` 解析，32 MiB 冒号键会先分配巨大分段表；非法键与片段错误直接拼接完整 `{key}` / `{part}` / `{piece}`，超长键请求还会把错误响应体放大 | 中（公开 MCP / 选择器入口解析内存与响应放大） | 1 次 `wsp_task_scale` 请求，行 map 键含 12 万字符或 10 万个冒号，或模式键含 12 万字符非法段 | 新增 `scale/selectors/label.rs`：`text` 按 80 个 Unicode 字符截断并追加 `…`，`segments` 先用 `split(':').take(arity + 1).count()` 判断段数，再返回小 `Vec`；行/块映射实现迁入 `scale/selectors/maps/parse.rs` 并改用 `label::{text, segments}` 与 `lambda::parse(&label, value)`，`maps.rs` 改为薄重导出层；`patterns.rs` 改用 `label::segments` / `label::text`，错误消息使用截断后的 `label`、`part_label`、`piece_label` |
| R254 | **wire 补丁 edits 数组在数量校验前按未校验长度预分配**：`patch_from_value` 与 `patch_from_candidate` 用 `Vec::with_capacity(edits.len())` 为任意 JSON 数组预分配 `Edit`，32 MiB 短元素数组可驱动巨大预分配并在逐项解析前占用内存 | 中（公开 MCP / wire 入口内存放大） | 1 个含 1,000,001 个 `null` 的 `edits` 数组，或经 MCP HTTP 32 MiB 请求体送出的百万级短元素数组 | 新增 `wire/limit.rs`：`MAX_EDITS = 1_000_000`，`check_edits` 在超限时返回 `补丁 edits 数量 {count} 超过上限 1000000`；`wire/mod.rs` 的 `patch_from_value` 与 `patch_from_candidate` 均先调用 `limit::check_edits(edits.len())?`，随后把 `Vec::with_capacity` 改为 `Vec::new()` |
| R255 | **`merge::align` 累计工作量漏算初始整网克隆**：`merge/guard/total.rs::check` 只按 `hidden * total_area + greedy` 估算，而 `merge::align` 实际先执行 `other.clone()`，再对每个隐藏层调用 `permute_rows` 克隆整网，共 `hidden + 1` 次整网克隆；极小内存的 90 层交替形状网络可略过 100,000,000 累计工作量上限 | 低/中（公开 align 入口累计 CPU / 内存放大） | 1 个 90 层交替 `(1010, 1)` / `(1, 1010)` 的零权重网络调用 `align(&net, &net)` | `merge/guard/total.rs` 改为 `let clones = hidden.saturating_add(1) as u128; let work = clones.saturating_mul(total_area).saturating_add(greedy);`，回归测试验证旧口径允许的 90 层网络现在返回含“累计工作量”与“超过上限”的错误 |

补充审计记录：新增 `cli/cli_mcp/http/batch/guard.rs`（88）、`cli/cli_mcp/http_round60_tests.rs`（57）、`scale/selectors/label.rs`（18）、`scale/selectors/maps/parse.rs`（76）、`wire/limit.rs`（14）与 `tests/redteam_round60.rs`（81）由 `module_budget.py --update` 登记（2963 → 2969 文件全部有上限，debt=0）；`cli/cli_mcp/http/batch.rs`（17 → 6）、`merge/guard/total.rs`（35 → 34）与 `scale/selectors/maps.rs`（75 → 6）同步收紧，`cli/cli_mcp/http.rs`（232）、`scale/selectors/patterns.rs`（91）与 `scale/selectors.rs`（5）保持原上限；`scripts/god_object_surface.json` 无需新增条目，`trit-policy::god_object_surface` 复核通过。新增 9 条变异（HTTP 预检未接线、预检批次逗号阈值放行超限批次、预检节点预算检查关闭、选择器错误标签不截断、选择器分段数校验反转、模式键错误回显未截断、模式范围片段错误回显未截断、补丁 edits 上限关闭、对齐累计克隆计数漏掉初始克隆）逐条 caught，登记表 717 → 726 条；8 条既有锚点（组合候选首条、区间顺序、`*` 混用、选择器重复坐标、HTTP 批次上限比较方向、映射键数上限两条、块映射键数上限）为匹配新源码迁移并复核 caught。本轮无 Lean `.lean` 改动；本轮改动路径均不在 `.github/lean-scope.txt` 证明域，`wsp_lean_align`、`lean_scope --verify`、`lean_proof_triple --base HEAD` 与 `lake build` 复核既有模型和向量。
