# 「n 个 trit 之和 mod 3」的 F₂ 次数爆炸 vs F₃ 二次

Lean 文件：`lean/TritFormal/TritMod3.lean`（零 Mathlib，纯核心 Lean 4.37.1，
`TritFormal.lean` 引入）。数值复算：`scripts/trit_mod3_repro.py`。

## 结论（先归类）

**[A] 表示层**：同一个谓词 `valEq a b c`（`n` 个 trit 之和 `≡ c (mod 3)`），
在**同样的 `2n` 个布尔输入位**（双轨 `a` 轨 `+1`、`b` 轨 `+2`，非法码 `(1,1)` 按 `0`
延拓）上：

- 按 **F₂** 读（每个比特是 GF(2) 元素），其代数正规形（ANF）的次数是**线性**的：
  `c = 1, 2` 时满单项（全部 `2n` 个变量）系数为 `1`，次数 = `2n`；
  `c = 1` 时非零小项数至少 `2^(n−1) − 1`。二进制基线就是同一真值表上的 F₂ ANF，
  同输入、同位数，无字节预算差。
- 按 **F₃** 读（把 `aᵢ, bᵢ ∈ {0,1}` 嵌入 F₃），同一谓词是次数 ≤ 2 的多项式：
  `val3 a b = Σᵢ(aᵢ − bᵢ) mod 3` 是一次式，指示函数再复合一个二次多项式
  `1+2t²` / `2t²+2t` / `2t²+t`（`c = 0,1,2`）。

机制（表示层事实）：每个 trit 用两位 `(a,b)` 的双轨编码把三态压成 GF(2) 的两条
boolean 轨，和 mod 3 的进位/回绕在 F₂ 上展开成满次数；换回 F₃ 值域后只是线性式
加一个单变量二次式。这是代数形状的差距，不是运行时长读数（见文末边界）。

## 模型与记号

| 记号 | 含义 |
|---|---|
| `BV m` | `Fin m → Bool`，一次布尔赋值 |
| `val3 a b` | `(card a + 2·card b) % 3`：`n` 个 trit 的和（`(1,1) ↦ 0` 自然零延拓） |
| `valEq a b c` | `val3 a b == c` 的指示布尔函数 |
| `anf2 f Sa Sb` | `f` 关于两条轨共 `2n` 个变量的 Möbius 系数：`parity (subSum2 f Sa Sb)` |
| `W n c` | `valEq · · c` 在全部 `4^n` 个赋值上的计数 |

## Lean 定理

| 定理 | 内容 |
|---|---|
| `valEq_full_coeff` | `n ≥ 1`、`c ∈ {1,2}`：满单项（全部 `2n` 变量）ANF 系数 = `true` ⇒ 次数 = `2n` |
| `valEq_full_coeff_zero` | `n ≥ 1`、`c = 0`：满单项系数 = `false` ⇒ 次数 ≤ `2n − 1` |
| `valEq_sparsity_ge` | `n ≥ 1`、`c = 1`：ANF 非零小项数 ≥ `2^(n−1) − 1`（指数级稠密） |
| `indicator_quadratic` | 对 `t, c < 3`：`F3Quad.eval (indCoeff c) t == 1 ↔ t == c`（3×3 穷举判定） |
| `valEq_quadratic` | 任意 `a b : BV n`、`c < 3`：`valEq a b c = (F3Quad.eval (indCoeff c) (val3 a b) == 1)` |

辅助引理（都在同一文件）：`W_succ` / `W_succ_zero|one|two`（计数递推
`W_{n+1}(c) = 2W_n(c) + W_n(c+1) + W_n(c+2)`）、`W_parity`（`n ≥ 1` 时
`W n 0` 偶、`W n 1` 与 `W n 2` 奇）、`pvec_period`（子集大小 mod 3 计数奇偶向量
周期 3）、`A_succ0|1|2` / `A_sum` / `A01_ge`（子集按 `card mod 3` 计数）、
`cnt2_ge_cnt_empty`（固定 `Sb = ∅` 的切片给出总非零数的下界）。

公理面：`#print axioms` 显示主定理只依赖 `[propext, Classical.choice, Quot.sound]`
（`indicator_quadratic` 无公理，`valEq_quadratic` 只依赖 `propext`）；无 `sorry`、
无 `axiom`、无 `native_decide`。

## 数值复算（非 Lean 定理）

`python3 scripts/trit_mod3_repro.py` 对 `n = 1..4` 直接做 Möbius 变换（`decide` 之外的
独立路径）。列：`degree` = 最高非零系数次数，`monomials` = 非零 ANF 系数个数，
`W` = 满足和为 `c` 的赋值数，`anf_full` = 满单项系数，`slice_nonzero` = `Sb = ∅`
切片上的非零系数个数。

| n | c | degree | monomials | W | W mod 2 | anf_full | slice_nonzero |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 0 | 1 | 3 | 2 | 0 | 0 | 2 |
| 1 | 1 | 2 | 2 | 1 | 1 | 1 | 1 |
| 1 | 2 | 2 | 2 | 1 | 1 | 1 | 0 |
| 2 | 0 | 3 | 11 | 6 | 0 | 0 | 4 |
| 2 | 1 | 4 | 10 | 5 | 1 | 1 | 2 |
| 2 | 2 | 4 | 10 | 5 | 1 | 1 | 1 |
| 3 | 0 | 5 | 43 | 22 | 0 | 0 | 7 |
| 3 | 1 | 6 | 42 | 21 | 1 | 1 | 4 |
| 3 | 2 | 6 | 42 | 21 | 1 | 1 | 4 |
| 4 | 0 | 7 | 171 | 86 | 0 | 0 | 12 |
| 4 | 1 | 8 | 170 | 85 | 1 | 1 | 9 |
| 4 | 2 | 8 | 170 | 85 | 1 | 1 | 10 |

脚本自检的闭式（仅 `n ≤ 4` 的数值观察，Lean 只证了次数 `2n` 与指数下界，未证闭式）：
`c = 1,2` 时 degree = `2n`、非零小项数 = `(2/3)(4^n − 1)`；`c = 0` 时 degree =
`2n − 1`、非零小项数 = `(2·4^n + 1)/3`；`slice_nonzero` 与 `A n 0 + A n 1 − 1`
（`c = 1`）一致，且 `≥ 2^(n−1) − 1`。

## 证明骨架

1. 满单项系数 = 全部赋值上的奇偶：`anf2_full` 把 `anf2 f (full n) (full n)` 化成
   `parity (W n c)`。
2. `W` 的递推按首 trit 的 4 种 `(a₀,b₀)` 拆分，贡献为 `0,1,2,0`（`W_succ`），
   再证 `n ≥ 1` 时奇偶向量从 `(0,1,1)` 稳定（`W_parity`）。
3. 稠密下界走 `Sb = ∅` 切片：`anf2 f Sa ∅` 是 `Sa` 的子集里 `|T| ≡ c (mod 3)` 个数的
   奇偶，由 `bvec`（`(a,b,c) ↦ (a⊕c, b⊕a, c⊕b)`）算出周期 3 的奇偶向量
   （`pvec_period` / `pvec_p1_iff`）。
4. 切片非零的 `Sa` 个数用 `A n r`（`card ≡ r (mod 3)` 的向量数）计数：
   `A (n+1) 0 + A (n+1) 1 = 2^n + A n 0 ≥ 2^n`，故 `Sa` 侧的切片非零数
   ≥ `2^(n−1) − 1`；`cnt2_ge_cnt_empty` 再把切片计数抬成全部 `(Sa,Sb)` 计数。
5. F₃ 侧 `indicator_quadratic` 对 `t,c ∈ {0,1,2}` 的 9 种组合 `decide`，
   `valEq_quadratic` 把 `val3 a b < 3` 代入。

## 边界

- 满次数依赖零延拓。`n=1,c=1` 时默认谓词为 `a XOR (a AND b)`；改取 `a`
  在三个合法码上完全相同，次数降到 1。见[合法域查询分离](TRIT-PARITY.md)。
- 只证代数形状（ANF 次数、非零小项数下界、F₃ 次数 ≤ 2），不建模 Rust 实现，也
  不是运行时长/吞吐读数：F₃ 多项式运算在二进制硬件上仍要模拟，代数次数差距不直接
  等于运行时间。任何性能比较另走 `docs/research/MDD-VS-BDD-ROUND2.md` 的同机读数口径。
- 精确单项数闭式只在 `scripts/trit_mod3_repro.py` 的 `n ≤ 4` 复算里核过；Lean 证的是
  满次数（`c=1,2`）、`c=0` 满单项为零与 `2^(n−1) − 1` 下界。
- `c = 2` 的稠密下界与 `c = 0` 的精确次数 `2n − 1` 未在 Lean 里单独证明
  （`c = 0` 只证满单项为 0，即次数 ≤ `2n − 1`）。
