/-
trit-formal / WSPDiffExactRowLayer.lean

`WSPDiffExactRow` 给了行级编辑（`swapRows` / `negateRow`）对单层幅度的真实动作，
`WSPDiffExactLayer` 给了“层”这一维，但那一层模型里行级编辑仍被当成不动。Rust 侧
`edit/exact/mag.rs::reconcile` 是逐层调用的，而 `net.rs::swap_rows` / `negate_row`
会在自己那一层上换位 / 取反 `bias_f32`。两边合起来要回答的是同一个问题：

**某层的目标幅度为空、源幅度非空，补丁里是不是一定有一条点名该层的 `setBias`？**

在逐点补丁下这条已由 `WSPDiffExactLayer.runM_cleared` 给出；本模块把行级编辑放回去，
证它在**任意** `EditL` 序列上仍成立（`runRL_nil_imp_mem_setBias`），同时给出反方向
（没有点名该层的 `setBias` ⇒ 非空保持非空，`runRL_ne_nil`）。两条合起来是 `reconcile`
首档判定的完整依据，不再依赖“行级编辑不在补丁里”这个假设。

投影定理 `runRL_getElem?` 把多层模型在第 `l` 层上的读数折成“筛出同层编辑后跑
`WSPDiffExactRow.runMag`”，于是单层那套结论可以逐层搬运。零依赖：只用 Lean 核心库与
两个已有模块。
-/
import TritFormal.WSPDiffExactLayer
import TritFormal.WSPDiffExactRow
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace DiffExactRowLayer

open Trit
open DiffExact (Edit)
open DiffExactLayer (EditL Mags stripEdit layerEdits)
open DiffExactRow (stepMag runMag)

/-- 带层号编辑的层号。 -/
def layerOf : EditL → Nat
  | .setTrit l _ _ => l
  | .setBias l _ _ => l
  | .setScale l _ _ => l
  | .swapRows l _ _ => l
  | .negateRow l _ => l
  | .setTile l _ _ => l

/-- 去掉层号，得到 `WSPDiffExactRow` 认得的原子编辑。 -/
def editOf : EditL → Edit
  | .setTrit _ i t => .setTrit i t
  | .setBias _ i t => .setBias i t
  | .setScale _ i s => .setScale i s
  | .swapRows _ a b => .swapRows a b
  | .negateRow _ i => .negateRow i
  | .setTile _ i t => .setTile i t

/-- 单条编辑：把行级动作落到它点名的那一层，别的层一位不动。层号越界时 `List.set`
原样返回，与 `runM` 一致。 -/
def stepRL (m : Mags) (e : EditL) : Mags :=
  m.set (layerOf e) (stepMag ((m[layerOf e]?).getD []) (editOf e))

/-- 整串编辑。 -/
def runRL (m : Mags) : List EditL → Mags
  | [] => m
  | e :: es => runRL (stepRL m e) es

/-- `m.set i x` 在位置 `i` 上读到 `x`；`i` 越界时整表原样，读数为 `none`。 -/
theorem getElem?_set_self_map (m : List α) (i : Nat) (x : α) :
    (m.set i x)[i]? = (m[i]?).map (fun _ => x) := by
  rw [List.getElem?_set]
  by_cases h : i < m.length
  · simp [h]
  · have hm : m[i]? = none := List.getElem?_eq_none_iff.mpr (by omega)
    simp [h]

/-- 投影出 `some` 就意味着层号对得上。 -/
theorem layerOf_of_stripEdit_some {e : EditL} {l : Nat} {e' : Edit}
    (h : stripEdit l e = some e') : layerOf e = l := by
  cases e <;> simp [stripEdit, layerOf] at h ⊢
  all_goals exact h.1

/-- 投影出 `some e'` 就意味着去掉层号后正是 `e'`。 -/
theorem editOf_of_stripEdit_some {e : EditL} {l : Nat} {e' : Edit}
    (h : stripEdit l e = some e') : editOf e = e' := by
  cases e <;> simp [stripEdit, editOf] at h ⊢
  all_goals exact h.2

/-- 投影成 `none` 等价于层号对不上。 -/
theorem stripEdit_eq_none_iff (e : EditL) (l : Nat) :
    stripEdit l e = none ↔ layerOf e ≠ l := by
  cases e <;> simp [stripEdit, layerOf]

/-- 没点名第 `l` 层的编辑不动第 `l` 层。 -/
theorem stepRL_of_ne (m : Mags) (e : EditL) (l : Nat) (h : layerOf e ≠ l) :
    (stepRL m e)[l]? = m[l]? := by
  simp [stepRL, List.getElem?_set_ne h]

/-- 点名第 `l` 层的编辑只改第 `l` 层，读到的是单层动作的结果。 -/
theorem stepRL_self_map (m : Mags) (e : EditL) (l : Nat) (h : layerOf e = l) :
    (stepRL m e)[l]? = (m[l]?).map (fun f => stepMag f (editOf e)) := by
  rw [← h, stepRL]
  cases hm : m[layerOf e]? with
  | none =>
      have hge : m.length ≤ layerOf e := List.getElem?_eq_none_iff.mp hm
      simp [hge]
  | some f =>
      obtain ⟨hlt, -⟩ := List.getElem?_eq_some_iff.mp hm
      simp [List.getElem?_set_self hlt]

/-- 点名第 `l` 层的编辑把读到的层改成单层动作的结果（层存在时）。 -/
theorem stepRL_self (m : Mags) (e : EditL) (l : Nat) (h : layerOf e = l)
    (hm : m[l]? = some f) : (stepRL m e)[l]? = some (stepMag f (editOf e)) := by
  rw [stepRL_self_map m e l h, hm]
  rfl

/-- **`[]` 只能由 `setBias` 造出来**（逐层版）：某层原本非空、补丁里没有命名该层的
`setBias`，则这一层跑完仍非空。 -/
theorem stepRL_ne_nil (m : Mags) (e : EditL) (l : Nat) (hm : m[l]? = some f) (hf : f ≠ [])
    (h : ∀ i t, e ≠ .setBias l i t) : (stepRL m e)[l]? ≠ some [] := by
  by_cases hl : layerOf e = l
  case pos =>
    rw [stepRL_self m e l hl hm]
    intro hnil
    cases e with
    | setBias l' i t =>
        have hl' : l' = l := hl
        subst hl'
        exact h i t rfl
    | negateRow l' i =>
        simp only [Option.some.injEq] at hnil
        exact DiffExactRow.stepMag_ne_nil f hf (.negateRow i) (by simp) hnil
    | swapRows l' a b =>
        simp only [Option.some.injEq] at hnil
        exact DiffExactRow.stepMag_ne_nil f hf (.swapRows a b) (by simp) hnil
    | setTrit l' i t => exact hf (by simpa [editOf, stepMag] using hnil)
    | setScale l' i s => exact hf (by simpa [editOf, stepMag] using hnil)
    | setTile l' i t => exact hf (by simpa [editOf, stepMag] using hnil)
  case neg =>
    rw [stepRL_of_ne m e l hl]
    intro hnil
    have hsome : some f = some [] := hm ▸ hnil
    injection hsome with hf'
    exact hf hf'

/-- 投影后的单步：`none` 表示这条编辑不属于该层。 -/
def stepMagOpt (f : List Int) : Option Edit → List Int
  | none => f
  | some e => stepMag f e

/-- 单步层面的投影：多层模型第 `l` 层的读数 = 行模型跑投影编辑。 -/
theorem stepRL_getElem? (m : Mags) (e : EditL) (l : Nat) :
    (stepRL m e)[l]? = (m[l]?).map (fun f => stepMagOpt f (stripEdit l e)) := by
  by_cases h : layerOf e = l
  case pos =>
    rw [stepRL_self_map m e l h]
    cases hs : stripEdit l e with
    | none => exact absurd h ((stripEdit_eq_none_iff e l).mp hs)
    | some e' =>
        have he' : editOf e = e' := editOf_of_stripEdit_some hs
        rw [he']
        simp [stepMagOpt]
  case neg =>
    rw [stepRL_of_ne m e l h]
    cases hs : stripEdit l e with
    | none => simp [stepMagOpt]
    | some e' => exact absurd (layerOf_of_stripEdit_some hs) h

/-- **投影定理**：第 `l` 层在行级多层模型里的读数，等于筛出同层编辑后跑单层行模型。 -/
theorem runRL_getElem? (m : Mags) (p : List EditL) (l : Nat) :
    (runRL m p)[l]? = (m[l]?).map (fun f => runMag f (layerEdits l p)) := by
  induction p generalizing m with
  | nil => simp [runRL, layerEdits, runMag]
  | cons e es ih =>
      rw [runRL, ih, stepRL_getElem?]
      cases hs : stripEdit l e with
      | none =>
          have hE : layerEdits l (e :: es) = layerEdits l es := by simp [layerEdits, hs]
          rw [hE]
          cases hm : m[l]? with
          | none => simp
          | some f => simp [stepMagOpt]
      | some e' =>
          have hE : layerEdits l (e :: es) = e' :: layerEdits l es := by simp [layerEdits, hs]
          rw [hE]
          cases hm : m[l]? with
          | none => simp
          | some f => simp [stepMagOpt, runMag]

/-- 层号越界的层不会被任何编辑创建出来。 -/
theorem runRL_getElem?_none (m : Mags) (p : List EditL) (l : Nat) (h : m[l]? = none) :
    (runRL m p)[l]? = none := by
  rw [runRL_getElem?, h]
  rfl

/-- 第 `l` 层跑成空、原本非空 ⇒ 补丁里必有一条点名该层的 `setBias`。 -/
theorem runRL_nil_imp_mem_setBias (m : Mags) (p : List EditL) (l : Nat)
    (hm : m[l]? = some f) (hf : f ≠ []) (h : (runRL m p)[l]? = some []) :
    ∃ e ∈ p, ∃ i t, e = .setBias l i t := by
  rw [runRL_getElem?, hm] at h
  simp only [Option.map_some, Option.some.injEq] at h
  obtain ⟨e, he, i, t, rfl⟩ := DiffExactRow.runMag_nil_imp_mem_setBias f hf (layerEdits l p) h
  obtain ⟨e0, he0, hs⟩ := List.mem_filterMap.mp he
  have hl : layerOf e0 = l := layerOf_of_stripEdit_some hs
  have he' : editOf e0 = .setBias i t := editOf_of_stripEdit_some hs
  cases e0 with
  | setBias l' i' t' =>
      simp only [layerOf] at hl
      simp only [editOf, Edit.setBias.injEq] at he'
      obtain ⟨hi, ht⟩ := he'
      exact ⟨_, he0, i, t, by rw [hl, hi, ht]⟩
  | setTrit l' i' t' => simp [editOf] at he'
  | setScale l' i' s => simp [editOf] at he'
  | swapRows l' a b => simp [editOf] at he'
  | negateRow l' i' => simp [editOf] at he'
  | setTile l' i' t' => simp [editOf] at he'

/-- 反方向：没有点名该层的 `setBias`，非空层跑完仍非空。 -/
theorem runRL_ne_nil (m : Mags) (p : List EditL) (l : Nat) (hm : m[l]? = some f)
    (hf : f ≠ []) (h : ∀ e ∈ p, ∀ i t, e ≠ .setBias l i t) :
    (runRL m p)[l]? ≠ some [] := by
  rw [runRL_getElem?, hm]
  simp only [Option.map_some, Option.some.injEq, ne_eq]
  intro hnil
  have hno : ∀ e ∈ layerEdits l p, ∀ i t, e ≠ .setBias i t := by
    intro e he i t hEq
    obtain ⟨e0, he0, hs⟩ := List.mem_filterMap.mp he
    have hl : layerOf e0 = l := layerOf_of_stripEdit_some hs
    have he' : editOf e0 = e := editOf_of_stripEdit_some hs
    rw [hEq] at he'
    cases e0 with
    | setBias l' i' t' =>
        simp only [layerOf] at hl
        simp only [editOf, Edit.setBias.injEq] at he'
        obtain ⟨hi, ht⟩ := he'
        exact h _ he0 i t (by rw [← hl, ← hi, ← ht])
    | setTrit l' i' t' => simp [editOf] at he'
    | setScale l' i' s => simp [editOf] at he'
    | swapRows l' a b => simp [editOf] at he'
    | negateRow l' i' => simp [editOf] at he'
    | setTile l' i' t' => simp [editOf] at he'
  exact DiffExactRow.runMag_ne_nil f hf (layerEdits l p) hno hnil

/-- 两层演示：第 0 层整行取反，第 1 层原样。 -/
theorem two_layers_row_demo :
    (runRL [[1, 2], [3]] [.negateRow 0 1] = [[1, -2], [3]]) ∧
      (runRL [[1, 2], [3]] [.setBias 1 0 .True] = [[1, 2], []]) := by
  decide

end DiffExactRowLayer
end WSP
end TritFormal

-- @proof-triple positive: runRL_getElem
-- @proof-triple negative: stripEdit_eq_none_iff
-- @proof-triple hardened: getElem
