/-
trit-formal / WSPDiffExact.lean

`Patch::diff` 的**幅度盲区**：逐点编辑没有一条能写 `bias_f32`。

Rust 侧两套偏置：三值 `bias` 可编辑（`Edit::SetBias`），`bias_f32` 不可编辑——
唯一碰它的是 `net.rs::set_bias`，而且动作是**清空整层**。`Patch::diff` 只比
trits / bias / scale，于是：

1. 只差 `bias_f32` 的两个网 `diff` 出空补丁，施加后到不了目标；
2. 目标层带 `bias_f32` 又要改 bias 时，补丁里的 `SetBias` 把幅度清空，同样到不了。

本模块把这两条的**必要性**证出来：任何编辑序列都把幅度变成"原值"或"空"，
所以目标幅度既不是原值也不空时，**不存在**能到达的补丁——`Patch::diff_exact`
的拒绝因此不是保守，而是精确。

"空"这一侧是**可达**的：一条把偏置写回原值的 `setBias` 就会清空整层，所以
`feasible` 不只是必要条件，`feasible_iff_exists` 给出"可行 ⇔ 存在补丁"，
Rust 侧对应 `edit/exact/mag.rs` 的 `reconcile`（目标为空就补这条清空编辑）。

第三条要单独说：目标幅度**等于原值**、但补丁里**已经**有同层 `setBias` 时也不可达。
补丁里一旦出现 `setBias`，幅度就恒为空（`runF32_nil_of_mem_setBias`），非空原值再也
回不来（`runF32_ne_self_of_setBias`）——这正是 `reconcile` 首档的拒绝。

零依赖：只用 Lean 核心库。
-/
import TritFormal.WSP
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace DiffExact

open Trit

/-- 六种原子编辑的形状（`SwapRows` / `NegateRow` / `FillTile` 之类只列构造子）。 -/
inductive Edit where
  | setTrit (i : Nat) (t : Trit)
  | setBias (i : Nat) (t : Trit)
  | setScale (i : Nat) (s : Rat)
  | swapRows (a b : Nat)
  | negateRow (i : Nat)
  | setTile (i : Nat) (t : Trit)

/-- 单条编辑对 `bias_f32` 的作用：只有 `setBias` 会清空，其余原样不动。
（`swapRows` 换位、`negateRow` 取反在 Rust 里确实会动幅度，但都是**保内容**的置换/取反；
本模块只需要"改动幅度一定会经过 `setBias`"这一条，故按投影抽象成不动。） -/
def stepF32 : List Int → Edit → List Int
  | _, .setBias _ _ => []
  | f, _ => f

/-- 整串编辑对 `bias_f32` 的作用。 -/
def runF32 (f : List Int) : List Edit → List Int
  | [] => f
  | e :: es => runF32 (stepF32 f e) es

/-- 逐点编辑：`Patch::diff`（`crates/trit-wspace/src/edit.rs:201`）只会产出 `SetTrit` / `SetBias` / `SetScale`
这三类；换位、取反、整块写都不在差集里。 -/
def Pointwise : Edit → Prop
  | .setTrit _ _ => True
  | .setBias _ _ => True
  | .setScale _ _ => True
  | _ => False

/-- 整条补丁都是逐点编辑。 -/
def PointwisePatch (p : List Edit) : Prop := ∀ e ∈ p, Pointwise e

/-- 单条编辑只可能保留或清空幅度（模型口径：`swapRows` / `negateRow` 按投影不动）。 -/
theorem stepF32_eq (f : List Int) (e : Edit) : stepF32 f e = f ∨ stepF32 f e = [] := by
  cases e <;> simp [stepF32]

/-- 空幅度对任何编辑都保持空。 -/
theorem stepF32_nil : ∀ e : Edit, stepF32 [] e = [] := by
  intro e
  cases e <;> rfl

/-- 从空幅度出发永远是空。 -/
theorem runF32_nil : ∀ es : List Edit, runF32 [] es = [] := by
  intro es
  induction es with
  | nil => rfl
  | cons e es ih => simp [runF32, stepF32_nil, ih]

/-- **逐点补丁只可能保留或清空幅度**：没有逐点补丁能把幅度写成新值。
（`swapRows` / `negateRow` 在 Rust 里会置换 / 取反幅度，故不在这条断言的范围内；
`Patch::diff` 不产出这两类，见 `Pointwise`。） -/
theorem runF32_eq (f : List Int) (p : List Edit) (hp : PointwisePatch p) :
    runF32 f p = f ∨ runF32 f p = [] := by
  induction p generalizing f with
  | nil => exact Or.inl rfl
  | cons e es ih =>
      rcases stepF32_eq f e with h | h
      · rcases ih f (fun e' he' => hp e' (by simp [he'])) with h' | h'
        · exact Or.inl (by simpa [runF32, h] using h')
        · exact Or.inr (by simpa [runF32, h] using h')
      · exact Or.inr (by simp [runF32, h, runF32_nil])

/-- 精确差集可行的判据：目标幅度要么等于原值，要么是"空"（被清空）。 -/
def feasible (f t : List Int) : Prop := t = f ∨ t = []

/-- **拒绝是精确的**：目标幅度既不等于原值也不空时，任何**逐点**补丁都到不了。 -/
theorem no_patch_reaches (f t : List Int) (h : ¬ feasible f t) (p : List Edit)
    (hp : PointwisePatch p) : runF32 f p ≠ t := by
  intro hEq
  apply h
  rcases runF32_eq f p hp with h' | h'
  · exact Or.inl (by rw [← hEq, h'])
  · exact Or.inr (by rw [← hEq, h'])

/-- 反例：幅度 `[3]` 的目标 `[-3]` 不可达（对应 Rust 里只差 `bias_f32` 的两个网）。 -/
theorem unreachable_of_sign_flip : ¬ feasible [3] [-3] := by
  intro h
  rcases h with h | h <;> simp at h

/-- 反例：`setBias` 之后幅度必空，所以"带幅度的目标 + 要改 bias"同样不可达。 -/
theorem setBias_clears (f : List Int) (i : Nat) (t : Trit) :
    stepF32 f (.setBias i t) = [] := by
  simp [stepF32]

/-- 一条清空编辑：把偏置写回原值（这里取弃权），幅度随之清空（三值不动）。 -/
def clearMag : Edit := .setBias 0 .Unknown

/-- 清空编辑确实把幅度打成空。 -/
theorem runF32_clear (f : List Int) : runF32 f [clearMag] = [] := by
  simp [clearMag, runF32, stepF32]

/-- **可行性 ⇔ 逐点可达性**：目标要么是原值（空补丁），要么是空（一条清空编辑）。
反过来，任何逐点补丁都只能落在这两种状态上。 -/
theorem feasible_iff_exists (f t : List Int) :
    feasible f t ↔ ∃ p : List Edit, PointwisePatch p ∧ runF32 f p = t := by
  constructor
  · intro h
    rcases h with h | h
    · refine ⟨[], ?_, by rw [runF32, h]⟩
      intro e he
      simp at he
    · refine ⟨[clearMag], ?_, by rw [runF32_clear, h]⟩
      intro e he
      rcases List.mem_singleton.mp he with rfl
      simp [Pointwise, clearMag]
  · rintro ⟨p, hp, hpt⟩
    rcases runF32_eq f p hp with h | h
    · exact Or.inl (by rw [← hpt, h])
    · exact Or.inr (by rw [← hpt, h])

/-- 补丁里只要出现 `setBias`，幅度此后必空：`stepF32` 一次清空，之后 `runF32_nil` 兜住。 -/
theorem runF32_nil_of_mem_setBias (f : List Int) (p : List Edit)
    (h : ∃ e ∈ p, ∃ i t, e = .setBias i t) : runF32 f p = [] := by
  induction p generalizing f with
  | nil => rcases h with ⟨_, he, _⟩; simp at he
  | cons e es ih =>
      obtain ⟨e', he', i, t, hset⟩ := h
      simp only [List.mem_cons] at he'
      rcases he' with rfl | hmem
      · subst hset
        simp [runF32, stepF32, runF32_nil]
      · have ih' := ih f ⟨e', hmem, i, t, hset⟩
        cases e <;> simp [runF32, stepF32, ih', runF32_nil]

/-- **原幅度保不住**：目标幅度等于原值、但补丁里已带 `setBias` 时不可达。
这是 Rust `reconcile` 首档新增的那条拒绝（`SetBias` 已清空，之后没有编辑能重建 f32 幅度）。 -/
theorem runF32_ne_self_of_setBias (f : List Int) (hf : f ≠ []) (p : List Edit)
    (h : ∃ e ∈ p, ∃ i t, e = .setBias i t) : runF32 f p ≠ f := by
  rw [runF32_nil_of_mem_setBias f p h]
  exact fun hEq => hf hEq.symm

end DiffExact
end WSP
end TritFormal

-- @proof-triple positive: runF32_eq
-- @proof-triple negative: runF32_ne_self_of_setBias
-- @proof-triple hardened: stepF32_eq
