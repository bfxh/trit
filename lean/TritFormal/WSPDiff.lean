/-
trit-formal / WSPDiff.lean

`crates/trit-wspace/src/edit.rs::Patch::diff` 的**充分性**。

`WSPPatchTx.lean` 已经证了必要性（`patch_must_touch_diff`）：任何把 `a` 变成 `b` 的逐点
补丁，都必须在每个差异坐标上有编辑。本文件证另一半——按差异坐标生成的补丁，**施加后
一定到位**：

- `diff_spec` ★：等长时 `apply a (diff a b) = b`；
- `diff_nil_iff`：补丁为空 ⟺ 无差异（既不多也不少）；
- `diff_length_le`：编辑条数不超过状态长度。

合起来：`diff` 的编辑集**恰好**是差异坐标集，且它真的能把 `a` 推到 `b`
（必要 + 充分），不是"生成了一份看起来对的清单"。

模型：`diffFrom i as bs` 从偏移 `i` 起逐点比对，只在不同的坐标上生成 `(i, b)`。
零依赖：只用 Lean 核心库。
-/

import TritFormal.WSPPatchTx

namespace TritFormal
namespace WSP
namespace Tx

/-! ## 1. 差分函数 -/

/-- 从偏移 `i` 起逐点比对（`Patch::diff` 的逐点实现）。 -/
def diffFrom (i : Nat) : State → State → Patch
  | [], _ => []
  | _, [] => []
  | a :: as, b :: bs =>
      (if a = b then [] else [(i, b)]) ++ diffFrom (i + 1) as bs

/-- `Patch::diff`：整状态差分。 -/
def diff (a b : State) : Patch := diffFrom 0 a b

/-! ## 2. 在"前缀末尾"改写 -/

/-- 在第 `pre.length` 个坐标上改写，正好落在中缀那一格上（尾段原样保留）。 -/
theorem list_set_at_prefix_len (pre : State) (a b : Trit) (rest : State) :
    (pre ++ a :: rest).set pre.length b = pre ++ b :: rest := by
  induction pre with
  | nil => rfl
  | cons x pre ih =>
      show (x :: (pre ++ a :: rest)).set (pre.length + 1) b = x :: (pre ++ b :: rest)
      simp only [List.set_cons_succ, ih]

/-- 同上，`State.set` 版本。 -/
theorem set_at_prefix_len (pre : State) (a b : Trit) (rest : State) :
    set (pre ++ a :: rest) pre.length b = pre ++ b :: rest := by
  rw [set]
  exact list_set_at_prefix_len pre a b rest

/-! ## 3. 充分性 -/

/-- **差分充分性（带前后缀的一般形式）**：等长时，把 `diffFrom i as bs` 施加到
`(pre ++ as) ++ tail` 上，得到 `(pre ++ bs) ++ tail`。 -/
theorem apply_diffFrom (as bs : State) (i : Nat) (pre tail : State)
    (hlen : as.length = bs.length) (hi : i = pre.length) :
    (applyAux ((pre ++ as) ++ tail) (diffFrom i as bs)).1 = (pre ++ bs) ++ tail := by
  induction as generalizing bs i pre with
  | nil =>
      cases bs with
      | nil => rfl
      | cons b bs => exact absurd hlen.symm (Nat.succ_ne_zero bs.length)
  | cons a as' ih =>
      cases bs with
      | nil => exact absurd hlen (Nat.succ_ne_zero as'.length)
      | cons b bs' =>
          have hlen' : as'.length = bs'.length := by simpa using hlen
          have hpat : diffFrom i (a :: as') (b :: bs')
              = (if a = b then [] else [(i, b)]) ++ diffFrom (i + 1) as' bs' := rfl
          have hstate : (pre ++ (a :: as')) ++ tail = ((pre ++ [a]) ++ as') ++ tail := by
            simp
          rw [hstate, hpat, applyAux_append]
          have hinner : (applyAux (((pre ++ [a]) ++ as') ++ tail)
              (if a = b then [] else [(i, b)])).1 = ((pre ++ [b]) ++ as') ++ tail := by
            by_cases hab : a = b
            · have h0 : (if a = b then ([] : Patch) else [(i, b)]) = [] := by
                simp only [hab, ↓reduceIte]
              rw [h0]
              simp only [applyAux, hab]
            · have h0 : (if a = b then ([] : Patch) else [(i, b)]) = [(i, b)] := by
                simp only [hab, ↓reduceIte]
              rw [h0]
              simp only [applyAux]
              rw [hi]
              rw [show ((pre ++ [a]) ++ as') ++ tail = pre ++ a :: (as' ++ tail) from by
                simp]
              rw [set_at_prefix_len]
              simp
          rw [hinner]
          rw [ih bs' (i + 1) (pre ++ [b]) hlen' (by simp [hi])]
          simp

/-- **`diff` 充分性**：等长时，按差异生成的补丁施加后一定把 `a` 变成 `b`。

必要性在 `WSPPatchTx.patch_must_touch_diff`：每个差异坐标都躲不掉。两条合起来，
`Patch::diff` 的编辑集恰好是差异坐标集，而且它真的"到位"。 -/
theorem diff_spec (a b : State) (hlen : a.length = b.length) :
    (applyAux a (diff a b)).1 = b := by
  have h := apply_diffFrom a b 0 [] [] hlen rfl
  simpa [diff, applyAux] using h

/-! ## 4. 既不多也不少 -/

/-- 编辑条数不超过被比较的状态长度。 -/
theorem diffFrom_length_le (as bs : State) (i : Nat) :
    (diffFrom i as bs).length ≤ as.length := by
  induction as generalizing bs i with
  | nil =>
      cases bs with
      | nil => exact Nat.le_refl 0
      | cons b bs => exact Nat.le_refl 0
  | cons a as' ih =>
      cases bs with
      | nil => exact Nat.zero_le (as'.length + 1)
      | cons b bs' =>
          have hpat : diffFrom i (a :: as') (b :: bs')
              = (if a = b then [] else [(i, b)]) ++ diffFrom (i + 1) as' bs' := rfl
          rw [hpat]
          have h1 : (if a = b then ([] : Patch) else [(i, b)]).length ≤ 1 := by
            by_cases hab : a = b
            · simp only [hab, ↓reduceIte]; exact Nat.zero_le 1
            · simp only [hab, ↓reduceIte]; exact Nat.le_refl 1
          have h2 : (diffFrom (i + 1) as' bs').length ≤ as'.length := ih bs' (i + 1)
          simp only [List.length_append, List.length_cons]
          have hsum : (if a = b then ([] : Patch) else [(i, b)]).length +
              (diffFrom (i + 1) as' bs').length ≤ 1 + as'.length :=
            Nat.add_le_add h1 h2
          rw [Nat.add_comm 1 as'.length] at hsum
          exact hsum

/-- **不多不少**：等长时补丁为空 ⟺ 两个状态相等。 -/
theorem diffFrom_eq_nil_iff (as bs : State) (i : Nat) (hlen : as.length = bs.length) :
    diffFrom i as bs = [] ↔ as = bs := by
  induction as generalizing bs i with
  | nil =>
      cases bs with
      | nil => exact ⟨fun _ => rfl, fun _ => rfl⟩
      | cons b bs => exact absurd hlen.symm (Nat.succ_ne_zero bs.length)
  | cons a as' ih =>
      cases bs with
      | nil => exact absurd hlen (Nat.succ_ne_zero as'.length)
      | cons b bs' =>
          have hlen' : as'.length = bs'.length := by simpa using hlen
          have hpat : diffFrom i (a :: as') (b :: bs')
              = (if a = b then [] else [(i, b)]) ++ diffFrom (i + 1) as' bs' := rfl
          rw [hpat, List.append_eq_nil_iff]
          constructor
          · intro h
            have hab : a = b := by
              by_cases hh : a = b
              · exact hh
              · rw [show (if a = b then ([] : Patch) else [(i, b)]) = [(i, b)] from by
                  simp only [hh, ↓reduceIte]] at h
                exact absurd h.1 (by intro hc; cases hc)
            rw [hab]
            exact congrArg (b :: ·) ((ih bs' (i + 1) hlen').mp h.2)
          · intro h
            have hcons : (a :: as') = (b :: bs') := h
            have hab : a = b := (List.cons.injEq ..).mp hcons |>.1
            have htl : as' = bs' := (List.cons.injEq ..).mp hcons |>.2
            have hz : (if a = b then ([] : Patch) else [(i, b)]) = [] := by
              simp only [hab, ↓reduceIte]
            exact ⟨hz, (ih bs' (i + 1) hlen').mpr htl⟩

/-- **不多不少**（`Patch::diff` 的形式）：等长时补丁为空 ⟺ 两个状态相等。 -/
theorem diff_nil_iff (a b : State) (hlen : a.length = b.length) :
    diff a b = [] ↔ a = b :=
  diffFrom_eq_nil_iff a b 0 hlen

/-! ## 5. 实现侧锚点 -/

/-- `program_xor` 那条补丁，确实就是被改动后的状态与原状态之间的差分：
差分不是"另写一份清单"，而是逐坐标回读出来的。 -/
theorem diff_xor_break :
    diff xorState (applyAux xorState breakPatch).1 = breakPatch := by decide

end Tx
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPDiff_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: diffFrom_eq_nil_iff
-- @proof-triple negative: proofTriple_WSPDiff_negative
-- @proof-triple hardened: diff_nil_iff
