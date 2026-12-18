### Added（Lean 收口：net/repair 进证明域 + 三件套历史豁免清零）

- `.github/lean-pending.txt` 最后 4 条 WSP 路径（`net.rs` / `net/**` / `repair.rs` /
  `repair/**`）收口进 `.github/lean-scope.txt`，当前未证明面为空。
- `crates/trit-wspace`：`repair.rs` 的 `visited` 从 `HashSet<u64>`（`state_hash` 非单射）
  换成 `HashSet<Vec<u8>>` + 无损 `Net::state_key()`（`net/state/key.rs`：层数、行列、
  resid、trit 与 bias 编码，排除 scale）；新增 `tests/net_state_key.rs` 三测试与
  `examples/net_repair_vectors.rs` 生成 Lean 向量。
- 新增 Lean 证明模块 `WSPNetReadout`（f32 读数分支与正 scale guard）、
  `WSPNetStateKey`（状态键字段单射与字节布局）、`WSPRepairDedup`（精确键逐层去重保持
  首次命中深度 + 非单射键丢解反例），以及 Rust 实跑生成的 `WSPNetRepairVectors`
  （3 组 readout / state_key / repair 向量 `by decide`）。
- `scripts/lean_proof_triple.py` 显式排除非证明入口（构建配置、转储、导入伞、脚本目录），
  把 192 条历史豁免全部补齐 positive / negative / hardened 三件套并清空
  `lean_proof_triple_baseline.json`（`files: []`，此后基线冻结为空表）。
- `scripts/wsp_lean_align.py` 同时比对 `WspVectors.lean` 与 `WSPNetRepairVectors.lean`；
  `lean.yml` 允许 `lean-pending.txt` 为空（`grep -vc` 返回 0 不再误红）。
- 合并最新 `main` 的 WSP 新模块（`WSPNetRest` / `WSPRepairCore` / `WSPRepairSearch`）：
  `WSPRepairSearch` 的 `visited` 与 `rank` 键从 `stateHash` 换成 `WSPNetStateKey` 投影的
  无损字节键（探针表哈希只作 Oracle 索引），与 Rust `Net::state_key()` 对齐。
- 同步更新 `docs/engineering/LEAN.md`（bulk 数据桥已完成状态）、`lean/README.md` 边界栏
  与 `WSPRepair.lean` / `WSPPatchTx.lean` 头部说明，并登记 module budget 基线。
