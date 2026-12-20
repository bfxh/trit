/-
trit-formal / TriPlaneHeapAssignDispatch.lean

**`TriVec::and_assign` / `or_assign` 的 `Algebra` 分派**：对应
`crates/trit-core/src/bulk.rs` 中先判 `both_binary`、再按 `Algebra` 选择
K3/Ł3 或 B3 公式的控制流。

Rust 的控制流是：

- `both_binary = self.unknowns.is_none() && other.unknowns.is_none()`；
- `both_binary` 为真时直接走纯二值逐字掩码公式，忽略 `alg`；
- 否则 `Algebra::Bochvar` 走 B3 毒值公式，`Kleene` / `Lukasiewicz` 走
  K3/Ł3 格序公式。

本文件补上这层分派本身：

- `Algebra`：`Kleene` / `Lukasiewicz` / `Bochvar` 三个构造子；
- `bothBinary`：与 Rust `both_binary` 同口径的纯函数；
- `andAssign` / `orAssign`：按 `bothBinary` 与 `alg` 分派到已有的
  `andAssignBinary` / `andAssignK` / `andAssignB`（或 `orAssign*`）；
- 分派等式：`both_binary` 分支忽略算法，非二值分支按 `Algebra` 精确落到
  K3/Ł3 或 B3；
- 字数保持：分派结果与输入同 `len`。

边界：不建模 `&mut self` 的原地写回时序、`Vec` 容量 / 扩容；各分支的
字级语义与 `Packed` 桥已由 `TriPlaneHeapAssignBinary` / `...K` /
  `...KBridge` / `...B` 分别覆盖。
-/

import TritFormal.TriPlaneHeapAssignBinary
import TritFormal.TriPlaneHeapAssignK
import TritFormal.TriPlaneHeapAssignB
import Init.RCases

namespace TriPlane

namespace HeapVec

/-- Rust `Algebra` 的三个三值算法。 -/
inductive Algebra where
  | Kleene
  | Lukasiewicz
  | Bochvar
  deriving DecidableEq

/-- Rust `both_binary`：两侧都没有未知平面。 -/
def bothBinary (a b : HeapVec) : Bool :=
  match a.unknowns, b.unknowns with
  | none, none => true
  | _, _ => false

theorem bothBinary_eq_true_iff (a b : HeapVec) :
    bothBinary a b = true ↔ a.unknowns = none ∧ b.unknowns = none := by
  cases ha : a.unknowns <;> cases hb : b.unknowns <;> simp [bothBinary, ha, hb]

/-- `and_assign` 的 `Algebra` 分派：先判 `both_binary`，再按算法选分支。 -/
def andAssign (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len) : HeapVec :=
  match a.unknowns, b.unknowns with
  | none, none => andAssignBinary a b hlen
  | _, _ =>
      match alg with
      | .Kleene => andAssignK a b hlen
      | .Lukasiewicz => andAssignK a b hlen
      | .Bochvar => andAssignB a b hlen

/-- `or_assign` 的 `Algebra` 分派：先判 `both_binary`，再按算法选分支。 -/
def orAssign (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len) : HeapVec :=
  match a.unknowns, b.unknowns with
  | none, none => orAssignBinary a b hlen
  | _, _ =>
      match alg with
      | .Kleene => orAssignK a b hlen
      | .Lukasiewicz => orAssignK a b hlen
      | .Bochvar => orAssignB a b hlen

theorem andAssign_binary (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    andAssign a b alg hlen = andAssignBinary a b hlen := by
  simp [andAssign, hna, hnb]

theorem orAssign_binary (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len)
    (hna : a.unknowns = none) (hnb : b.unknowns = none) :
    orAssign a b alg hlen = orAssignBinary a b hlen := by
  simp [orAssign, hna, hnb]

theorem andAssign_Bochvar_of_not_both (a b : HeapVec) (hlen : a.len = b.len)
    (h : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    andAssign a b .Bochvar hlen = andAssignB a b hlen := by
  unfold andAssign
  split
  · rename_i hna hnb
    exact (h ⟨hna, hnb⟩).elim
  · rfl

theorem orAssign_Bochvar_of_not_both (a b : HeapVec) (hlen : a.len = b.len)
    (h : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    orAssign a b .Bochvar hlen = orAssignB a b hlen := by
  unfold orAssign
  split
  · rename_i hna hnb
    exact (h ⟨hna, hnb⟩).elim
  · rfl

theorem andAssign_Kleene_of_not_both (a b : HeapVec) (hlen : a.len = b.len)
    (h : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    andAssign a b .Kleene hlen = andAssignK a b hlen := by
  unfold andAssign
  split
  · rename_i hna hnb
    exact (h ⟨hna, hnb⟩).elim
  · rfl

theorem orAssign_Kleene_of_not_both (a b : HeapVec) (hlen : a.len = b.len)
    (h : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    orAssign a b .Kleene hlen = orAssignK a b hlen := by
  unfold orAssign
  split
  · rename_i hna hnb
    exact (h ⟨hna, hnb⟩).elim
  · rfl

theorem andAssign_Lukasiewicz_of_not_both (a b : HeapVec) (hlen : a.len = b.len)
    (h : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    andAssign a b .Lukasiewicz hlen = andAssignK a b hlen := by
  unfold andAssign
  split
  · rename_i hna hnb
    exact (h ⟨hna, hnb⟩).elim
  · rfl

theorem orAssign_Lukasiewicz_of_not_both (a b : HeapVec) (hlen : a.len = b.len)
    (h : ¬ (a.unknowns = none ∧ b.unknowns = none)) :
    orAssign a b .Lukasiewicz hlen = orAssignK a b hlen := by
  unfold orAssign
  split
  · rename_i hna hnb
    exact (h ⟨hna, hnb⟩).elim
  · rfl

@[simp]
theorem andAssign_len (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len) :
    (andAssign a b alg hlen).len = a.len := by
  by_cases h : a.unknowns = none ∧ b.unknowns = none
  · rcases h with ⟨hna, hnb⟩
    rw [andAssign_binary a b alg hlen hna hnb]
    rfl
  · cases alg with
    | Kleene =>
        rw [andAssign_Kleene_of_not_both a b hlen h]
        rfl
    | Lukasiewicz =>
        rw [andAssign_Lukasiewicz_of_not_both a b hlen h]
        rfl
    | Bochvar =>
        rw [andAssign_Bochvar_of_not_both a b hlen h]
        rfl

@[simp]
theorem orAssign_len (a b : HeapVec) (alg : Algebra) (hlen : a.len = b.len) :
    (orAssign a b alg hlen).len = a.len := by
  by_cases h : a.unknowns = none ∧ b.unknowns = none
  · rcases h with ⟨hna, hnb⟩
    rw [orAssign_binary a b alg hlen hna hnb]
    rfl
  · cases alg with
    | Kleene =>
        rw [orAssign_Kleene_of_not_both a b hlen h]
        rfl
    | Lukasiewicz =>
        rw [orAssign_Lukasiewicz_of_not_both a b hlen h]
        rfl
    | Bochvar =>
        rw [orAssign_Bochvar_of_not_both a b hlen h]
        rfl

end HeapVec

end TriPlane

-- @proof-triple positive: bothBinary_eq_true_iff
-- @proof-triple negative: orAssign_Kleene_of_not_both
-- @proof-triple hardened: andAssign_binary
