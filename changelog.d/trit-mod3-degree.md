### Formal（Lean：trit 和 mod 3 的 F₂ ANF 满次数 vs F₃ 二次）

- 新增 `lean/TritFormal/TritMod3.lean`（零 Mathlib，`TritFormal.lean` 引入）：
  对「`n` 个 trit 之和 ≡ c (mod 3)」的双轨函数证明 F₂/F₃ 代数分离。
- `valEq_full_coeff`：`c = 1,2` 时满单项（全部 `2n` 个布尔变量）ANF 系数为 `1`
  ⇒ ANF 次数 = `2n`；`valEq_full_coeff_zero`：`c = 0` 时满单项系数为 0。
- `valEq_sparsity_ge`：`c = 1` 时 ANF 非零小项数 ≥ `2^(n−1) − 1`（指数级稠密）。
- `indicator_quadratic` / `valEq_quadratic`：F₃ 侧同一谓词为次数 ≤ 2 多项式
  （`1+2t²` / `2t²+2t` / `2t²+t`）。
- 辅助：`W_succ` / `W_parity`（计数递推与奇偶）、`pvec_period`（子集 mod 3 奇偶向量
  周期 3）、`A01_ge`（`card mod 3` 计数下界）。`scripts/trit_mod3_repro.py` 对 n ≤ 4
  复算读数（`c=1,2` 单项数 `(2/3)(4^n−1)`、`c=0` 为 `(2·4^n+1)/3`）；
  `docs/research/TRIT-MOD3-DEGREE.md` 记结论（[A] 表示层）与边界。
- 边界：模型层代数结论，不是运行时长读数；`(1,1)` 取零延拓；无 `sorry` / `axiom` /
  `native_decide`。
