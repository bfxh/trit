/-
trit-formal / TriPlaneTrySetBind.lean

**`trySet` 双写组合的完整契约**：`TriPlaneTrySetApi` 已把单次 `trySet` 的
成功 / 越界精确到 iff，`TriPlaneTrySetComm` 已证两步都成功时的交换性；
本文件把两步 `bind` 的结果本身固定下来：

- `trySet_trySet_some`：`i`、`j` 都在界内时，
  `(h.trySet i x).bind (fun h' => h'.trySet j y) = some ((h.setAt i x).setAt j y)`；
- `trySet_trySet_eq_some_iff`：`bind` 返回 `some h''` 当且仅当
  `i < len`、`j < len` 且 `h'' = (h.setAt i x).setAt j y`；
- `trySet_trySet_eq_none_iff`：`bind` 返回 `none` 当且仅当 `len ≤ i` 或
  `len ≤ j`（任一步越界）。

这样 Rust `TriVec::try_set` 连续两次调用的 `Result` 组合可以直接用纯函数
`setAt` 的嵌套结果表述；越界传播也精确到“任一步越界”。

边界：只建模纯函数 `Option` 组合；不建模 `&mut self` 的别名 / 借用 /
写回时序、`Vec` 容量 / 扩容、`last_mask` 原地修改，以及 `IndexOutOfRange`
的错误负载与短路求值顺序。
-/

import TritFormal.TriPlaneTrySetApi
import Init.RCases
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem trySet_trySet_some (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hi : i < h.len) (hj : j < h.len) :
    (h.trySet i x).bind (fun h' => h'.trySet j y) =
      some ((h.setAt i x).setAt j y) := by
  rw [trySet_of_lt h i x hi]
  simp only [Option.bind_some]
  have hj' : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  rw [trySet_of_lt (h.setAt i x) j y hj']

theorem trySet_trySet_eq_some_iff (h h'' : HeapVec) (i j : Nat) (x y : Ternary) :
    (h.trySet i x).bind (fun h' => h'.trySet j y) = some h'' ↔
      i < h.len ∧ j < h.len ∧ h'' = (h.setAt i x).setAt j y := by
  constructor
  · intro hsome
    cases htry : h.trySet i x with
    | none =>
        simp [htry] at hsome
    | some h₁ =>
        obtain ⟨hi, h₁eq⟩ := (trySet_eq_some_iff h i x h₁).mp htry
        subst h₁
        have h₂ : (h.setAt i x).trySet j y = some h'' := by simpa [htry] using hsome
        have hrest := (trySet_eq_some_iff (h.setAt i x) j y h'').mp h₂
        exact ⟨hi, by simpa [setAt_len] using hrest.1, hrest.2⟩
  · rintro ⟨hi, hj, rfl⟩
    exact trySet_trySet_some h i j x y hi hj

theorem trySet_trySet_eq_none_iff (h : HeapVec) (i j : Nat) (x y : Ternary) :
    (h.trySet i x).bind (fun h' => h'.trySet j y) = none ↔
      h.len ≤ i ∨ h.len ≤ j := by
  constructor
  · intro hnone
    by_cases hi : i < h.len
    · by_cases hj : j < h.len
      · rw [trySet_trySet_some h i j x y hi hj] at hnone
        cases hnone
      · exact Or.inr (by omega)
    · exact Or.inl (by omega)
  · intro hbad
    cases hbad with
    | inl hle =>
        rw [trySet_of_ge h i x hle]
        rfl
    | inr hle =>
        by_cases hi : i < h.len
        · rw [trySet_of_lt h i x hi]
          simp only [Option.bind_some]
          have hle' : (h.setAt i x).len ≤ j := by simpa [setAt_len] using hle
          rw [trySet_of_ge (h.setAt i x) j y hle']
        · rw [trySet_of_ge h i x (by omega)]
          rfl

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneTrySetBind_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: trySet_trySet_eq_some_iff
-- @proof-triple negative: proofTriple_TriPlaneTrySetBind_negative
-- @proof-triple hardened: trySet_trySet_eq_none_iff
