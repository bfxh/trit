### 跳连下的 scale 行为无关性：`SetScale` 不改变三值前向（Lean 侧补上一般性定理）

残差跳连上，**结构** gauge 规则（`NegateRow` / `SwapAdjacentRow`）会改变前向，所以
`gauge::normalize_rules` 对残差层整网拒绝——这条已有最小反例
（`TritFormal.WSP.SkipConn.skip_negate_row_breaks` / `resid2x2_negate_breaks`）。但同属
gauge 规则的 `SetScale` 不在其中：Rust `net.rs::set_scale` 只写 `Layer::scales`，而三值
判决路径 `Layer::activate` 与 `residual::skip`（`net/residual.rs`）**都不读 `scales`**，
所以改 scale 在跳连下同样逐点保持前向。

这一条此前只有 Rust 侧的一个单点例子
（`tests/resid_gauge.rs::set_scale_on_residual_layer_still_allowed`），Lean 侧没有对应
证明。新模块 `lean/TritFormal/WSPSkipScale.lean` 补上：

- `skip_act_scale_indep`：层级。`SkipLayer.act` 的定义里没有 `s`，所以是**定义等价**
  （`rfl`），公理面**零**。对照 `WSPNetLayers.lean` 的 `Layer.act_scale_indep` 是
  **非跳连**版，跳连版此前缺失。
- `skipNet_forward_scale_indep`：网络级的一般定理——任意层数、任意层、任意 scale 表、
  任意输入，只要 scale 表与层表等长，逐层改 scale 就不改变前向。这是
  `normalize_rules` 里那条 `SetScale` 规则的正确性依据：把每层每行的 scale 归一到 1
  并逐条施加，在三值 `forward` 上是**恒等**的——包括它拒绝的残差网上也一样
  （`SetScale` 不受残差层限制，只有结构规则受）。公理面 `[propext]`：刻意不用
  `simp only` 同时展开两个递归定义（那会让 simp 走方程匹配，引入
  `Classical.choice`），改用 `show` 精确指定目标形状。
- `resid2x2_setScale_anchor`：2×2 跳连网的实跑锚点，把第 1 层第 0 行的 scale 从 1 改成
  2，前向不变；与 Rust 侧用同一张网、同一组输入、同一处 scale。

Rust 侧新增 `crates/trit-wspace/tests/resid_gauge_scale.rs` 3 条：逐层改 scale（每层
每行都改）后前向逐点不变、scale 确实改了（防空断言）、以及 scale 只进**输出层**的
f32 `readout`（隐藏层走三值 `activate`，幅值被 `sign_f32` 丢弃，所以隐藏层 scale 对
读数无影响）。`resid_gauge.rs` 里的单点例子保留作对照。

**边界**：这条只说**三值前向**不变；scale 仍会改变输出层的 f32 `readout` 读数。
`bias_f32` 与 `resid` 仍不在 Lean 的 `Layer` 模型内。

门禁：`lake build` 748 jobs；`lean_axioms.py` 384 文件 / 0 sorry / 0 axiom /
native_decide 22/22；`lean_engine_matrix.py --verify` 49 个覆盖项 0 pending；
`module_budget.py` debt=0；`lean_scope.py --verify` 135/135 + 0 未证明面；
`wsp_lean_align.py` / `wsp_trace_align.py` 全部一致。
