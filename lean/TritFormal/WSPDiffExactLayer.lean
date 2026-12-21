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

另有一条**投影定理**把两层模型接起来：`stepM_getElem?` / `runM_getElem?` 证第 `l` 层在多层模型里
的读数，等于把补丁筛成“只含同层编辑、去掉层号”后喂给单层 `runF32` 的结果，于是
`runF32_nil_of_mem_setBias` / `runF32_ne_self_of_setBias` 可以逐层搬运（`runM_ne_of_biasAt`）。
`runM_getElem?_none` 说层号越界的层不会被任何编辑创建出来。

零依赖：只用 Lean 核心库与 `WSPDiffExact`。
-/

import TritFormal.WSPDiffExact
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace DiffExactLayer

open Trit
open DiffExact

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

/-! ### 与单层模型的对齐

逐层模型和 `WSPDiffExact` 的单层模型不是两套语义：把补丁里属于第 `l` 层的编辑挑出来、
去掉层号，单层模型跑一遍，就等于多层模型在第 `l` 层上的读数。这条投影定理是
`mag.rs` 逐层调 `reconcile` 的语义依据——`clears` 只筛同层编辑，其余层与单层模型无关。 -/

/-- 把带层号的编辑投影到第 `l` 层：别的层的编辑返回 `none`。 -/
def stripEdit (l : Nat) : EditL → Option Edit
  | .setTrit l' i t => if l' = l then some (.setTrit i t) else none
  | .setBias l' i t => if l' = l then some (.setBias i t) else none
  | .setScale l' i s => if l' = l then some (.setScale i s) else none
  | .swapRows l' a b => if l' = l then some (.swapRows a b) else none
  | .negateRow l' i => if l' = l then some (.negateRow i) else none
  | .setTile l' i t => if l' = l then some (.setTile i t) else none

/-- 第 `l` 层看到的补丁：只保留同层编辑，层号去掉。 -/
def layerEdits (l : Nat) (p : List EditL) : List Edit := p.filterMap (stripEdit l)

/-- 单步：投影后的编辑作用在单层幅度上。 -/
def stepOpt (f : List Int) : Option Edit → List Int
  | none => f
  | some e => stepF32 f e

/-- 单步层面的投影：多层模型的第 `l` 层读数 = 单层模型跑投影编辑。 -/
theorem stepM_getElem? (m : Mags) (e : EditL) (l : Nat) :
    (stepM m e)[l]? = (m[l]?).map (fun f => stepOpt f (stripEdit l e)) := by
  cases e with
  | setBias l' i t =>
      by_cases h : l' = l
      case pos =>
        have hs : stripEdit l (.setBias l' i t) = some (.setBias i t) := by simp [stripEdit, h]
        rw [stepM, hs, List.getElem?_set]
        simp only [h, stepOpt, stepF32, ↓reduceIte]
        cases hm : m[l]? with
        | none =>
            have hge : m.length ≤ l := List.getElem?_eq_none_iff.mp hm
            simp [hge]
        | some a =>
            obtain ⟨hlt, -⟩ := List.getElem?_eq_some_iff.mp hm
            simp [hlt]
      case neg =>
        have hs : stripEdit l (.setBias l' i t) = none := by simp [stripEdit, h]
        rw [stepM, hs, List.getElem?_set_ne h]
        simp [stepOpt]
  | setTrit l' i t =>
      by_cases h : l' = l <;>
        simp [stepM, stripEdit, h, stepOpt, stepF32]
  | setScale l' i s =>
      by_cases h : l' = l <;>
        simp [stepM, stripEdit, h, stepOpt, stepF32]
  | swapRows l' a b =>
      by_cases h : l' = l <;>
        simp [stepM, stripEdit, h, stepOpt, stepF32]
  | negateRow l' i =>
      by_cases h : l' = l <;>
        simp [stepM, stripEdit, h, stepOpt, stepF32]
  | setTile l' i t =>
      by_cases h : l' = l <;>
        simp [stepM, stripEdit, h, stepOpt, stepF32]

/-- **投影定理**：第 `l` 层在多层模型里的读数，等于单层模型跑“筛掉别的层”后的补丁。 -/
theorem runM_getElem? (m : Mags) (p : List EditL) (l : Nat) :
    (runM m p)[l]? = (m[l]?).map (fun f => runF32 f (layerEdits l p)) := by
  induction p generalizing m with
  | nil => simp [runM, layerEdits, runF32]
  | cons e es ih =>
      rw [runM, ih, stepM_getElem?]
      cases hs : stripEdit l e with
      | none =>
          have hE : layerEdits l (e :: es) = layerEdits l es := by simp [layerEdits, hs]
          rw [hE]
          cases hm : m[l]? with
          | none => simp
          | some f => simp [stepOpt]
      | some e' =>
          have hE : layerEdits l (e :: es) = e' :: layerEdits l es := by simp [layerEdits, hs]
          rw [hE]
          cases hm : m[l]? with
          | none => simp
          | some f => simp [stepOpt, runF32]

/-- 层号越界的层不会被任何编辑创建出来。 -/
theorem runM_getElem?_none (m : Mags) (p : List EditL) (l : Nat) (h : m[l]? = none) :
    (runM m p)[l]? = none := by
  rw [runM_getElem?, h]
  rfl

/-- 投影 + 单层模型的清空定理：第 `l` 层被点名、原本非空，则读数不再是原值。 -/
theorem runM_ne_of_biasAt (m : Mags) (p : List EditL) (l : Nat)
    (h : m[l]? = some f) (hne : f ≠ []) (hb : ∃ e ∈ p, BiasAt l e) :
    (runM m p)[l]? ≠ some f := by
  rw [runM_getElem?, h]
  simp only [Option.map_some, Option.some.injEq, ne_eq]
  intro hr
  have hmem : ∃ e ∈ layerEdits l p, ∃ i t, e = .setBias i t := by
    rcases hb with ⟨e, he, hba⟩
    cases e with
    | setBias l' i t =>
        have hl : l' = l := hba
        refine ⟨Edit.setBias i t, ?_, i, t, rfl⟩
        exact List.mem_filterMap.mpr ⟨EditL.setBias l' i t, he, by simp [stripEdit, hl]⟩
    | setTrit _ _ _ => exact absurd hba (by simp [BiasAt])
    | setScale _ _ _ => exact absurd hba (by simp [BiasAt])
    | swapRows _ _ _ => exact absurd hba (by simp [BiasAt])
    | negateRow _ _ => exact absurd hba (by simp [BiasAt])
    | setTile _ _ _ => exact absurd hba (by simp [BiasAt])
  exact (runF32_ne_self_of_setBias f hne _ hmem) hr

/-- 投影的 `rfl` 小例：两层都改，两层的读数各自等于单层模型。 -/
theorem layerEdits_demo :
    layerEdits 0 [.setBias 0 0 .Unknown, .setBias 1 0 .True] = [.setBias 0 .Unknown] ∧
      layerEdits 1 [.setBias 0 0 .Unknown, .setBias 1 0 .True] = [.setBias 0 .True] := by
  constructor <;> rfl

end DiffExactLayer
end WSP
end TritFormal

-- @proof-triple positive: runM_nil_preserved
-- @proof-triple negative: stepM_of_not_biasAt
-- @proof-triple hardened: stepM_of_biasAt
