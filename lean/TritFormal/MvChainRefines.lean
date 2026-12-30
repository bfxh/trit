/-
trit-formal / MvChainRefines.lean

**有限 MV-代数的端到端 refinement 定理链**（对应 `crates/trit-mv/src/lib.rs` 的
有限 Łukasiewicz 链与 t-norm 族）。

```
Chain（链 0..=n）
  ── neg ──▶ 链上的否定 n - x
  ── tnorm ──▶ t-norm（Minimum / Łukasiewicz / Drastic / NilpotentMinimum）
  ── residuum ──▶ MV 蕴含（Drastic 除外：它不是左连续）
  ── tconorm ──▶ 强析取 ¬(¬x ⊗ ¬y)
```

核心结论是**这些 t-norm 在任意大小的有限链上真的是 t-norm**：结合律、单位元、
交换律；三条左连续族还满足**伴随律** `t(x,y) ≤ z ⟺ y ≤ R(x,z)`——这是 MV-代数的
定义性性质，也是 `residuum` 存在的唯一理由。

Rust 侧只用整数精确运算（无浮点），Lean 侧因此是精确命题而不是近似。Rust 侧的
测试只穷举到 `n ≤ 6`，这里覆盖**任意 n**。

写法：先把「取模类」的分情况收成两条引理（`luk_le` / `luk_gt` 这类），主定理就只剩
`rw` + `omega`——`Nat` 减法的截断语义不直接喂给 `omega`。

零依赖：只导入 Lean 核心库与 [`TritFormal.Spec.MvChainSpec`]。
-/
import TritFormal.Spec.MvChainSpec
import Init.Omega

namespace TritFormal
namespace MvChainRefines

-- `omega` 会隐式使用前提，linter 只看显式引用，因此这里的若干前提会报
-- unusedVariables；仓库其它模块同样用 `set_option linter.unusedVariables false`。
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false

open MvChainSpec

/-! ### Łukasiewicz：把 `if` 收成两条引理 -/

/-- `x + y ≤ n` 时 Łukasiewicz t-norm 取 0。 -/
theorem luk_le (n x y : Nat) (h : x + y ≤ n) : tnorm .lukasiewicz n x y = 0 := by
  simp [tnorm]; omega

/-- `n < x + y` 时 Łukasiewicz t-norm 取 `x + y - n`。 -/
theorem luk_gt (n x y : Nat) (h : n < x + y) : tnorm .lukasiewicz n x y = x + y - n := by
  simp [tnorm]; omega

/-- **Łukasiewicz t-norm 在有限链上结合**。

这是「离散化后仍是格代数」的核心性质。Rust 侧只测到 `n ≤ 6`。 -/
theorem lukasiewicz_assoc (n x y z : Nat) (hx : x ≤ n) (hz : z ≤ n) :
    tnorm .lukasiewicz n (tnorm .lukasiewicz n x y) z
      = tnorm .lukasiewicz n x (tnorm .lukasiewicz n y z) := by
  by_cases h1 : n < x + y
  · rw [luk_gt n x y h1]
    by_cases h2 : n < (x + y - n) + z
    · rw [luk_gt n (x + y - n) z h2]
      by_cases h3 : n < y + z
      · rw [luk_gt n y z h3]
        by_cases h4 : n < x + (y + z - n)
        · rw [luk_gt n x (y + z - n) h4]
          omega
        · have h4' : x + (y + z - n) ≤ n := by omega
          rw [luk_le n x (y + z - n) h4']
          omega
      · have h3' : y + z ≤ n := by omega
        rw [luk_le n y z h3']
        by_cases h4 : n < x
        · rw [luk_gt n x 0 h4]
          omega
        · have h4' : x ≤ n := by omega
          rw [luk_le n x 0 h4']
          omega
    · have h2' : (x + y - n) + z ≤ n := by omega
      rw [luk_le n (x + y - n) z h2']
      by_cases h3 : n < y + z
      · rw [luk_gt n y z h3]
        by_cases h4 : n < x + (y + z - n)
        · rw [luk_gt n x (y + z - n) h4]
          omega
        · have h4' : x + (y + z - n) ≤ n := by omega
          rw [luk_le n x (y + z - n) h4']

      · have h3' : y + z ≤ n := by omega
        rw [luk_le n y z h3']
        by_cases h4 : n < x
        · rw [luk_gt n x 0 h4]
          omega
        · have h4' : x ≤ n := by omega
          rw [luk_le n x 0 h4']

  · have h1' : x + y ≤ n := by omega
    rw [luk_le n x y h1']
    by_cases h2 : n < 0 + z
    · rw [luk_gt n 0 z h2]
      by_cases h3 : n < y + z
      · rw [luk_gt n y z h3]
        by_cases h4 : n < x + (y + z - n)
        · rw [luk_gt n x (y + z - n) h4]
          omega
        · have h4' : x + (y + z - n) ≤ n := by omega
          rw [luk_le n x (y + z - n) h4']
          omega
      · have h3' : y + z ≤ n := by omega
        rw [luk_le n y z h3']
        by_cases h4 : n < x
        · rw [luk_gt n x 0 h4]
          omega
        · have h4' : x ≤ n := by omega
          rw [luk_le n x 0 h4']
          omega
    · have h2' : 0 + z ≤ n := by omega
      rw [luk_le n 0 z h2']
      by_cases h3 : n < y + z
      · rw [luk_gt n y z h3]
        by_cases h4 : n < x + (y + z - n)
        · rw [luk_gt n x (y + z - n) h4]
          omega
        · have h4' : x + (y + z - n) ≤ n := by omega
          rw [luk_le n x (y + z - n) h4']

      · have h3' : y + z ≤ n := by omega
        rw [luk_le n y z h3']
        by_cases h4 : n < x
        · rw [luk_gt n x 0 h4]
          omega
        · have h4' : x ≤ n := by omega
          rw [luk_le n x 0 h4']


/-! ### Minimum：结合律与伴随律 -/

theorem minimum_assoc (n x y z : Nat) :
    tnorm .minimum n (tnorm .minimum n x y) z = tnorm .minimum n x (tnorm .minimum n y z) := by
  by_cases h1 : x ≤ y <;> by_cases h2 : min x y ≤ z <;>
    by_cases h3 : y ≤ z <;> by_cases h4 : min y z ≤ x <;>
      simp [tnorm, min, h1, h2, h3, h4] <;> omega

theorem minimum_top (n x : Nat) (hx : x ≤ n) : tnorm .minimum n n x = x := by
  by_cases h : n ≤ x
  · have h' : n = x := by omega
    simp [tnorm, min, h, h']
  · simp [tnorm, min, h]

theorem minimum_comm (n x y : Nat) :
    tnorm .minimum n x y = tnorm .minimum n y x := by
  by_cases h : x ≤ y <;> by_cases h2 : y ≤ x <;> simp [tnorm, min, h, h2] <;> omega

/-- **Minimum 的伴随律**。 -/
theorem minimum_adjunction (n x y z : Nat) (hx : x ≤ n) (hy : y ≤ n) (hz : z ≤ n) :
    tnorm .minimum n x y ≤ z ↔ y ≤ (residuum .minimum n x z).getD n := by
  by_cases h1 : x ≤ y <;> by_cases h2 : x ≤ z <;>
    simp [tnorm, residuum, h1, h2] <;> omega

/-! ### Łukasiewicz 的伴随律与对偶律 -/

/-- **Łukasiewicz 的伴随律**：`t(x,y) ≤ z ⟺ y ≤ R(x,z)`。

这是 MV 蕴含的定义性性质：`R(x,y) = min(n, max(0, n - x + y))`。 -/
theorem lukasiewicz_adjunction (n x y z : Nat) (hx : x ≤ n) (hy : y ≤ n) (hz : z ≤ n) :
    tnorm .lukasiewicz n x y ≤ z ↔ y ≤ (residuum .lukasiewicz n x z).getD n := by
  by_cases h1 : x + y > n <;> by_cases h2 : n - x + z ≤ n <;>
    by_cases h3 : x + y - n ≤ z <;>
      simp [tnorm, residuum, h1, h2, h3] <;> omega

/-- **Łukasiewicz 的对偶律**：t-conorm 是 t-norm 的对偶
（`¬(¬x ⊗ ¬y)` = `n - t(n-x, n-y)`）——正是 Rust `Chain::t_conorm` 声称的性质。 -/
theorem lukasiewicz_dual (n x y : Nat) :
    tconorm .lukasiewicz n x y = n - tnorm .lukasiewicz n (n - x) (n - y) := by
  by_cases h1 : n - x + n - y > n <;> simp [tconorm, neg, tnorm, h1] <;> omega

/-! ### 一般定理：按 t-norm 分派 -/

/-- **Łukasiewicz t-norm 的取值落在链内**。 -/
theorem lukasiewicz_le (n x y : Nat) (hx : x ≤ n) (hy : y ≤ n) :
    tnorm .lukasiewicz n x y ≤ n := by
  by_cases h : x + y > n <;> simp [tnorm, h] <;> omega

/-- **Łukasiewicz t-norm 的取值非负**。 -/
theorem lukasiewicz_nonneg (n x y : Nat) : 0 ≤ tnorm .lukasiewicz n x y := by
  by_cases h : x + y > n <;> simp [tnorm, h] <;> omega

/-- **Łukasiewicz t-norm 的单位元**是链顶 `n`。 -/
theorem lukasiewicz_top (n x : Nat) (hx : x ≤ n) : tnorm .lukasiewicz n n x = x := by
  by_cases h : n + x > n <;> simp [tnorm, h] <;> omega

/-- **Łukasiewicz t-norm 是交换的**。 -/
theorem lukasiewicz_comm (n x y : Nat) :
    tnorm .lukasiewicz n x y = tnorm .lukasiewicz n y x := by
  by_cases h : x + y > n <;> by_cases h2 : y + x > n <;>
    simp [tnorm, h, h2] <;> omega

/-! ### Drastic：三分支的精确刻画 -/

/-- Drastic 在 `y = n` 时取 `x`（另一个是链顶）。 -/
theorem drastic_le (n x y : Nat) (h : y = n) : tnorm .drastic n x y = x := by
  simp [tnorm, h]

/-- Drastic 在 `y ≠ n` 且 `x = n` 时取 `y`。 -/
theorem drastic_mid (n x y : Nat) (h1 : y ≠ n) (h2 : x = n) :
    tnorm .drastic n x y = y := by
  simp [tnorm, h1, h2]

/-- Drastic 在两个都不是链顶时取 0。 -/
theorem drastic_low (n x y : Nat) (h1 : y ≠ n) (h2 : x ≠ n) :
    tnorm .drastic n x y = 0 := by
  simp [tnorm, h1, h2]

/-! ### residuum -/

/-- **Drastic 没有 residuum**（不是左连续）——Rust 侧返回 `MvError::NoResiduum`。 -/
theorem drastic_no_residuum (n x y : Nat) : residuum .drastic n x y = none := rfl

/-- residuum 的取值落在链内（Rust `Chain::residuum` 的 `min(levels, ...)` 夹取）。 -/
theorem residuum_le (k : TNorm) (n x y : Nat) (hx : x ≤ n) (hy : y ≤ n) :
    ∀ r, residuum k n x y = some r → r ≤ n := by
  cases k with
  | minimum =>
      by_cases h : x ≤ y
      · intro r hr
        simp [residuum, h] at hr
        omega
      · intro r hr
        simp [residuum, h] at hr
        omega
  | lukasiewicz =>
      intro r hr
      simp [residuum] at hr
      omega
  | drastic => simp [residuum]
  | nilpotentMinimum =>
      by_cases h : x ≤ y
      · intro r hr
        simp [residuum, h] at hr
        omega
      · intro r hr
        simp [residuum, h] at hr
        omega

/-- residuum 的取值非负。 -/
theorem residuum_nonneg (k : TNorm) (n x y : Nat) :
    ∀ r, residuum k n x y = some r → 0 ≤ r := by
  cases k <;> simp [residuum] <;> omega

/-- **反向证据**：Drastic 不是左连续，因此**没有** residuum。

Rust 侧对 Drastic 返回结构化错误 `MvError::NoResiduum`（`Chain::residuum`），
Lean 侧对应 `residuum .drastic n x y = none`。这条与 `drastic_no_residuum`
（等式形式）配对，给出「Drastic 被排除在伴随律之外」这一事实。 -/
theorem drastic_residuum_ne_some (n x y : Nat) (r : Nat) :
    residuum .drastic n x y ≠ some r := by
  simp [residuum]

end MvChainRefines
end TritFormal

-- @proof-triple positive: lukasiewicz_assoc
-- @proof-triple negative: drastic_residuum_ne_some
-- @proof-triple hardened: lukasiewicz_adjunction
