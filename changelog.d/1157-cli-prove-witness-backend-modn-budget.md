### Added（`prove --witness`：把赋值搜索单独点名）

- 赋值反例搜索此前只在自动流水线里隐式触发，没法单独跑。现在 `--witness` 把它拎出来当
  后端：`prove --witness "x^2" "x"` 直接给 `x = -1` 处的反例并退出 2，输出与流水线里
  一致（`后端：整数赋值（x = -1）`、`强度：整数上一定不等`）。
- 没命中时退出 **1** 而不是 0：文案是「判不了 … 原因：这些赋值点上两侧都相等 /
  提示：抽样不等于证明；换 `--int` 或默认流水线继续」。`(x+1)^2` 与 `x^2+2*x+1` 在这里
  同样是「判不了」——抽样过了不等于证成，这条边界必须由退出码和文案一起守住。
- 与 `--gf2` / `--gf3` / `--int` / `--mod-n` 互斥（clap `conflicts_with_all`）：点了名就
  只跑这一层，不再自动往下走。写证书的 `route` 字段区分「流水线里顺手找到」`auto` 与
  「用户点名」`witness`，JSON 里两者都有 `route`，未命中也不例外。
- 为什么值得单开：模 `n` 预筛要证「模 `n` 下不等」还得再解释一句「所以整数上不等」，
  赋值反例是整数上的硬结论，代入即可手算复核，不需要任何单向性说明。

### Added（显式 `--mod-n` 受 `--max-terms` 约束）

- 上一轮的项数预算只保护 `--int`。`judge` 不返回项数，所以 `prove --mod-n 5 "(x+y+z)^200"`
  会直接展开（约 135 万项），`--max-terms` 完全没起作用。现在 `judge` 多接一个
  `max_terms: Option<usize>`，在交叉相乘之后、`to_expr` 之前估
  `cross_l.terms_upper().max(cross_r.terms_upper())`，超了就提前返回
  `ModVerdict::OverBudget { terms, limit }`，不构造多项式。
- 输出：「判不了 … 原因：预估展开 N 项，超过 `--max-terms` M / 提示：调大
  `--max-terms`，或改用 `--int`（结论更强，但可能溢出）」并退出 1，JSON
  `reason.kind = "over-budget"`。
- **自动流水线的预筛传 `None`，不受预算约束**。这不是漏做：预筛是降级结论的唯一来源，
  它若也因超预算拒了，`--max-terms 100 "(x+y+z)^40"` 就一句结论都给不出，上一轮那条
  「降级而非失败」的行为会消失。代价写在这里：极大的式子走自动流水线时仍会先把预筛
  展开掉，这一层目前不保护它。

### Changed（拆分与行数）

- 从 `judge.rs` 搬出 `to_expr` / `is_zero` 到 `modn/ast.rs`（PExpr 到 IntExpr 的转换与
  零判定，两个后端共用），`OverBudget` 与 `Unknown` 的渲染合并到 `modn/fail.rs`。
- `witness.rs` 瘦到 120 行，渲染与 `--check` 搬到 `witness/emit.rs`。
- `terms_json` 从链式 `map().collect()` 改成显式循环：rustfmt 的链宽会在 4 行处折断，
  循环反而是 3 行，也更好读。

### Test

- 新增 `tests/prove_witness_explicit_cmd.rs` 3 条：显式命中退出 2、未命中退出 1 且不出现
  「证成」、JSON 的 `reason.kind = no-witness` 与 `route = witness`。
- 新增 `tests/prove_modn_budget_cmd.rs` 3 条：显式 `--mod-n` 超预算退出 1 并报出 861、
  JSON 的 `reason.kind = over-budget`、默认预算下同一对式子能证成。
- 变异 2 条（`witness: 显式后端未命中仍退出 0`、`modn: 显式项数预算不生效`），单条复跑
  均 caught。
