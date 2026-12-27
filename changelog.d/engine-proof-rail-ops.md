### 引擎语义安全包补齐 Rail 整数核心：编解码与点积纳入证明矩阵（16 项覆盖、0 pending）

- 新增纯规格 `lean/TritFormal/Spec/RailBitsSpec.lean` 与证明 `lean/TritFormal/RailBitsRefines.lean`：把 `Rail::from_trits` / `Rail::to_trits` 的双导轨编解码建模为 `fromTritsPos` / `fromTritsNeg`、逐位 `readAt` 与 `toTritsModel`，证明字数等于 `allocWords`、每个 trit 正确落位、合法 trits 往返还原；三件套为正例 `railBits_roundtrip_example`、反例 `toTrits_pos_ne_neg`、加固 `railBits_refines`。
- 新增纯规格 `lean/TritFormal/Spec/RailDotSpec.lean` 与证明 `lean/TritFormal/RailDotRefines.lean`：把 `Rail::dot` / `Rail::dot_scalar` 建模为逐字 `AND + popcount` 点积与逐 trit 标量点积，证明任意合法双导轨上两者相等（主定理 `railDot_refines`）；三件套为正例 `railDot_positive_example`、反例 `railDot_pos_ne_neg`、加固 `railDot_refines`。
- 修复 `Rail::from_planes` 在 `len = 0` 时漏检尾位脏位的真实缺陷：空 Rail 的单个分配字必须干净，否则 `dot` 与 `dot_scalar` 语义分叉；同步统一 `RailSpec.tailMask` / `tailClean` 与 `RailRefines.lean` 的模型并新增空导轨反例锚点。
- 新增独立集成测试 `crates/trit-ops/tests/rail_ops.rs` 并收紧 `module_budget_baseline.json`（`pack.rs` 325→323），满足模块预算棘轮。
- 规格反向变异扩到 26 条（新增 `railbits-spec-neg-bit-wrong-polarity`、`railbits-proof-wrong-rail-polarity`、`raildot-spec-positive-negative-swap`、`raildot-proof-wrong-empty-dirty-guard`）；公理审计扩到 16 个证明模块（`RailBitsRefines` / `RailDotRefines` 仅继承 `Classical.choice`）；覆盖矩阵、基线、`ENGINE-PROOF-MATRIX.md`、`VERIFICATION.md` §4.1 / §7、`LEAN.md` 与 `README.md` 同步更新。
