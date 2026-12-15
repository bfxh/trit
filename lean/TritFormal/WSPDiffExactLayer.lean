/-
trit-formal / WSPDiffExactLayer.lean

`WSPDiffExact` 的模型是**单层**的：`Edit` 不带层号，一条补丁片段视为只作用在这一层，
所以“出现 `setBias` ⇒ 幅度恒空”说的是这层自己的 `setBias`。Rust 那边不是这样：
`Patch::diff_exact` 逐层调用 `reconcile`，`edit/exact/mag/bits.rs::clears` 只问**同层**的
`SetBias`——别的层把幅度清空，不影响这一层。

本模块把这层索引补进模型：多层幅度 `Mags`，`stepM` 只清空被点名的层，其余层保持原样。
证两件事，正好是 `reconcile` 逐层判定依赖的口径：

* `runM_untouched`：补丁里没有第 `l` 层的 `setBias` ⇒ 第 `l` 层一位不动；
* `runM_cleared`：补丁里有第 `l` 层的 `setBias`（且 `l` 在下标范围内）⇒ 第 `l` 层恒空。

`BiasAt` 对应 Rust `clears` 里的 `matches!(edit, Edit::SetBias { layer, .. } if layer == l)`。

零依赖：只用 Lean 核心库与 `WSPDiffExact`。
-/

import TritFormal.WSPDiffExact

namespace TritFormal
namespace WSP
namespace DiffExactLayer

open Trit

/-- 带层号的原子编辑（`WSPDiffExact.Edit` 的逐层版）。 -/
inductive EditL where
  | setTrit (l i : Nat) (t : Trit)
  | setBias (l i : Nat) (t : Trit)
  | setScale (l i : Nat) (s : Rat)
  | swapRows (l a b : Nat)
  | negateRow (l i : Nat)
  | setTile (l i : Nat) (t : Trit)

/-- 多层幅度：每层一条 `List Int`。 -/
abbrev Mags := List (List Int)

/-- 单条编辑：只有 `setBias` 会碰幅度，而且只清空它点名的层（`net.rs::set_bias`）。 -/
def stepM (m : Mags) : EditL → Mags
  | .setBias l _ _ => m.set l []
  | _ => m

/-- 整串编辑。 -/
def runM (m : Mags) : List EditL → Mags
  | [] => m
  | e :: es => runM (stepM m e) es

/-- 这条编辑是不是第 `l` 层的 `setBias`。 -/
def BiasAt (l : Nat) : EditL → Prop
  | .setBias l' _ _ => l' = l
  | _ => False

/-- 没有点名第 `l` 层的编辑不动第 `l` 层。 -/
theorem stepM_of_not_biasAt (m : Mags) (e : EditL) (l : Nat) (h : ¬ BiasAt l e) :
    (stepM m e)[l]? = m[l]? := by
  cases e with
  | setBias l' i t =>
      have hne : l' ≠ l := fun he => h he
      simp [stepM, List.getElem?_set_ne hne]
  | setTrit _ _ _ => rfl
  | setScale _ _ _ => rfl
  | swapRows _ _ _ => rfl
  | negateRow _ _ => rfl
  | setTile _ _ _ => rfl

/-- 点名第 `l` 层的 `setBias` 把第 `l` 层打成空（层号在下标范围内）。 -/
theorem stepM_of_biasAt (m : Mags) (e : EditL) (l : Nat) (h : BiasAt l e)
    (hlen : l < m.length) : (stepM m e)[l]? = some [] := by
  cases e with
  | setBias l' i t =>
      have hle : l' = l := h
      subst hle
      simp [stepM, List.getElem?_set_self hlen]
  | setTrit _ _ _ => cases h
  | setScale _ _ _ => cases h
  | swapRows _ _ _ => cases h
  | negateRow _ _ => cases h
  | setTile _ _ _ => cases h

/-- **层独立**：补丁里没有第 `l` 层的 `setBias`，第 `l` 层就一位不动。 -/
theorem runM_untouched (m : Mags) (p : List EditL) (l : Nat)
    (h : ∀ e ∈ p, ¬ BiasAt l e) : (runM m p)[l]? = m[l]? := by
  induction p generalizing m with
  | nil => rfl
  | cons e es ih =>
      have he : ¬ BiasAt l e := h e (by simp)
      have hes : ∀ e' ∈ es, ¬ BiasAt l e' := fun e' h' => h e' (by simp [h'])
      simp only [runM]
      rw [ih (stepM m e) hes, stepM_of_not_biasAt m e l he]

/-- 第 `l` 层已经是空，后续任何编辑都仍然是空。 -/
theorem runM_nil_preserved (m : Mags) (p : List EditL) (l : Nat) (h : m[l]? = some []) :
    (runM m p)[l]? = some [] := by
  induction p generalizing m with
  | nil => exact h
  | cons e es ih =>
      simp only [runM]
      apply ih
      cases e with
      | setBias l' i t =>
          by_cases hl : l' = l
          case pos =>
            subst hl
            obtain ⟨hlt, -⟩ := List.getElem?_eq_some_iff.mp h
            simp [stepM, List.getElem?_set_self hlt]
          case neg => simp [stepM, List.getElem?_set_ne hl, h]
      | setTrit _ _ _ => simpa [stepM] using h
      | setScale _ _ _ => simpa [stepM] using h
      | swapRows _ _ _ => simpa [stepM] using h
      | negateRow _ _ => simpa [stepM] using h
      | setTile _ _ _ => simpa [stepM] using h

/-- **被点名就恒空**：补丁里有第 `l` 层的 `setBias`（且 `l` 在范围内），第 `l` 层必为空。 -/
theorem runM_cleared (m : Mags) (p : List EditL) (l : Nat)
    (h : ∃ e ∈ p, BiasAt l e) (hlen : l < m.length) : (runM m p)[l]? = some [] := by
  induction p generalizing m with
  | nil => rcases h with ⟨_, he, _⟩; simp at he
  | cons e es ih =>
      rcases h with ⟨e', he', hb⟩
      simp only [List.mem_cons] at he'
      have hlen' : l < (stepM m e).length := by
        cases e <;> simp [stepM] <;> omega
      rcases he' with rfl | hmem
      · simp only [runM]
        exact runM_nil_preserved (stepM m e') es l (stepM_of_biasAt m e' l hb hlen)
      · simp only [runM]
        exact ih (stepM m e) ⟨e', hmem, hb⟩ hlen'

/-- `∃ e ∈ p, BiasAt l e` 就是“这一层被 `setBias` 过”，与 Rust `clears` 同形。 -/
theorem cleared_iff (p : List EditL) (l : Nat) :
    (∃ e ∈ p, BiasAt l e) ↔ ∃ e ∈ p, ∃ i t, e = .setBias l i t := by
  constructor
  · rintro ⟨e, he, hb⟩
    cases e with
    | setBias l' i t => exact ⟨_, he, i, t, by rw [show l' = l from hb]⟩
    | setTrit _ _ _ => exact absurd hb (by simp [BiasAt])
    | setScale _ _ _ => exact absurd hb (by simp [BiasAt])
    | swapRows _ _ _ => exact absurd hb (by simp [BiasAt])
    | negateRow _ _ => exact absurd hb (by simp [BiasAt])
    | setTile _ _ _ => exact absurd hb (by simp [BiasAt])
  · rintro ⟨e, he, i, t, rfl⟩
    exact ⟨_, he, rfl⟩

/-- 两层幅度：第 0 层被 `setBias` 清空，第 1 层原样——Rust 逐层 `reconcile` 的直观对照。 -/
theorem two_layers_demo :
    (runM [[1, 2], [3]] [.setBias 0 0 .Unknown] = [[], [3]]) ∧
      (runM [[1, 2], [3]] [.setBias 1 0 .True] = [[1, 2], []]) := by
  decide

end DiffExactLayer
end WSP
end TritFormal