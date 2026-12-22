/-
trit-formal / PackRowRefines.lean

**`trit-ops::pack::pack_row` 的隔离 refinement 契约**：把 CPU 双导轨
打包器（`crates/trit-ops/src/pack.rs`）建模成按 trit 下标递增的
`railAux`，逐位证明：

- `railAux_set`：每个 trit 下标 `i` 所在的位等于 `trits[i] = want`；
- `railAux_closed`：任何被置 1 的位都来自某个 `want` trit 的对应下标，
  不会出现错位或额外位；
- `railAux_beyond`：`trits.length ≤ bpr * 64` 时，超出 `bpr` 个字的位平面
  保持全零。

`packRow_refines` 把正负两条导轨收束到 `PackRowSpec.PackRowRefines`。
这是 `BitVec 64` 模型层证明；Rust 代码级 `Trit` 不变量与边界检查仍由
单元测试与 `Rail::from_planes` 校验承担。
-/
import TritFormal.Spec.PackRowSpec
import Init.Omega

namespace TritFormal
namespace PackRowRefines

open TriPlane
open TriPlane.WordBits
open PackRowSpec

/-- 单条导轨的递归模型：按 `want`（`+1` 或 `-1`）置位。 -/
def railAux (want : Int) (trits : List Int) (i : Nat)
    (plane : Nat → Word64) : Nat → Word64 :=
  match trits with
  | [] => plane
  | t :: rest =>
      if t = want then
        railAux want rest (i + 1)
          (setWord plane (i / 64) (plane (i / 64) ||| WordBits.withBit i))
      else
        railAux want rest (i + 1) plane

/-- `packRowAux` 的正导轨就是 `railAux 1`。 -/
theorem packRowAux_pos_eq (trits : List Int) (i : Nat)
    (pos neg : Nat → Word64) :
    (packRowAux trits i pos neg).1 = railAux 1 trits i pos := by
  induction trits generalizing i pos neg with
  | nil => rfl
  | cons t rest ih =>
      unfold packRowAux railAux
      by_cases ht : t = 1
      · simp only [ht, ↓reduceIte]
        exact ih (i + 1)
          (setWord pos (i / 64) (pos (i / 64) ||| WordBits.withBit i)) neg
      · simp only [ht, ↓reduceIte]
        exact ih (i + 1) pos
          (if t = -1 then
            setWord neg (i / 64) (neg (i / 64) ||| WordBits.withBit i)
          else neg)

/-- `packRowAux` 的负导轨就是 `railAux (-1)`。 -/
theorem packRowAux_neg_eq (trits : List Int) (i : Nat)
    (pos neg : Nat → Word64) :
    (packRowAux trits i pos neg).2 = railAux (-1) trits i neg := by
  induction trits generalizing i pos neg with
  | nil => rfl
  | cons t rest ih =>
      unfold packRowAux railAux
      by_cases ht : t = -1
      · simp only [ht, ↓reduceIte]
        exact ih (i + 1) pos
          (setWord neg (i / 64) (neg (i / 64) ||| WordBits.withBit i))
      · simp only [ht, ↓reduceIte]
        exact ih (i + 1)
          (if t = 1 then
            setWord pos (i / 64) (pos (i / 64) ||| WordBits.withBit i)
          else pos) neg

/-- 写第 `w` 个字的 `getLsbD` 读出。 -/
theorem setWord_getLsbD (f : Nat → Word64) (w : Nat) (v : Word64)
    (w' j : Nat) :
    ((setWord f w v) w').getLsbD j =
      if w' = w then v.getLsbD j else (f w').getLsbD j := by
  by_cases h : w' = w <;> simp [setWord, h]

/-- `||| withBit bit` 只影响 `bit % 64` 这一位。 -/
theorem setWord_or_withBit_getLsbD (f : Nat → Word64) (w bit w' j : Nat)
    (hj : j < 64) :
    ((setWord f w (f w ||| WordBits.withBit bit)) w').getLsbD j =
      if w' = w then
        ((f w).getLsbD j || decide (j = bit % 64))
      else (f w').getLsbD j := by
  by_cases h : w' = w
  · subst w'
    simp [setWord, BitVec.getLsbD_or, WordBits.withBit_getLsbD_of_lt bit j hj]
  · simp [setWord, h]

/-- 两个不同下标不可能落在同一个字同一位。 -/
theorem not_same_word_bit {a b : Nat} (h : a ≠ b) :
    ¬ (a / 64 = b / 64 ∧ a % 64 = b % 64) := by
  intro hc
  have ha := Nat.div_add_mod a 64
  have hb := Nat.div_add_mod b 64
  omega

/-- 未被后续下标命中的位，其值保持不变。 -/
theorem railAux_getLsbD_of_not_target (want : Int) (trits : List Int)
    (i0 : Nat) (plane : Nat → Word64) (w j : Nat) (hj : j < 64)
    (hnot : ∀ k, k < trits.length →
      ¬ ((i0 + k) / 64 = w ∧ (i0 + k) % 64 = j)) :
    (railAux want trits i0 plane w).getLsbD j = (plane w).getLsbD j := by
  induction trits generalizing i0 plane with
  | nil => rfl
  | cons t rest ih =>
      unfold railAux
      have hnot0 : ¬ ((i0 / 64 = w) ∧ (i0 % 64 = j)) := by
        simpa using hnot 0 (by simp)
      have hnot_rest : ∀ k, k < rest.length →
          ¬ (((i0 + 1) + k) / 64 = w ∧ ((i0 + 1) + k) % 64 = j) := by
        intro k hk
        have h := hnot (k + 1) (by simp [hk])
        have heq : i0 + (k + 1) = (i0 + 1) + k := by omega
        simpa [heq] using h
      by_cases ht : t = want
      · simp only [ht, ↓reduceIte]
        rw [ih (i0 + 1)
          (setWord plane (i0 / 64) (plane (i0 / 64) ||| WordBits.withBit i0))
          hnot_rest]
        rw [setWord_or_withBit_getLsbD _ _ _ _ _ hj]
        by_cases hw : w = i0 / 64
        · have hjne : j ≠ i0 % 64 := by
            intro hjeq
            exact hnot0 ⟨hw.symm, hjeq.symm⟩
          simp [hw, hjne]
        · simp [hw]
      · simp only [ht, ↓reduceIte]
        exact ih (i0 + 1) plane hnot_rest

/-- 每个 trit 下标对应位的置位结果正确（初始位为 0 时）。 -/
theorem railAux_set (want : Int) (trits : List Int) (i0 : Nat)
    (plane : Nat → Word64)
    (hplane : ∀ k, k < trits.length →
      (plane ((i0 + k) / 64)).getLsbD ((i0 + k) % 64) = false) :
    ∀ k, k < trits.length →
      (railAux want trits i0 plane ((i0 + k) / 64)).getLsbD ((i0 + k) % 64) =
        decide (trits.getD k 0 = want) := by
  induction trits generalizing i0 plane with
  | nil =>
      intro k hk
      simp at hk
  | cons t rest ih =>
      intro k hk
      unfold railAux
      cases k with
      | zero =>
          simp only [Nat.add_zero, List.getD_cons_zero]
          have h0 : (plane (i0 / 64)).getLsbD (i0 % 64) = false := by
            simpa using hplane 0 (by simp)
          by_cases ht : t = want
          · simp only [ht, ↓reduceIte]
            rw [railAux_getLsbD_of_not_target want rest (i0 + 1)
              (setWord plane (i0 / 64)
                (plane (i0 / 64) ||| WordBits.withBit i0))
              (i0 / 64) (i0 % 64) (Nat.mod_lt _ (by decide)) ?_]
            · rw [setWord_or_withBit_getLsbD _ _ _ _ _ (Nat.mod_lt _ (by decide))]
              simp [h0]
            · intro k' hk'
              exact not_same_word_bit (by omega)
          · simp only [ht, ↓reduceIte]
            rw [railAux_getLsbD_of_not_target want rest (i0 + 1) plane
              (i0 / 64) (i0 % 64) (Nat.mod_lt _ (by decide)) ?_]
            · simpa [ht] using h0
            · intro k' hk'
              exact not_same_word_bit (by omega)
      | succ k' =>
          have hk' : k' < rest.length := by simpa using hk
          have heq : i0 + (k' + 1) = (i0 + 1) + k' := by omega
          by_cases ht : t = want
          · simp only [ht, ↓reduceIte]
            rw [heq]
            rw [ih (i0 + 1) _ ?_ k' hk']
            · simp only [List.getD_cons_succ]
            · intro j hj
              rw [setWord_or_withBit_getLsbD _ _ _ _ _ (Nat.mod_lt _ (by decide))]
              have hp := hplane (j + 1) (by simp [hj])
              have heq2 : i0 + (j + 1) = (i0 + 1) + j := by omega
              rw [heq2] at hp
              by_cases hw : ((i0 + 1) + j) / 64 = i0 / 64
              · have hjne : ((i0 + 1) + j) % 64 ≠ i0 % 64 := by
                  intro hmod
                  exact not_same_word_bit (by omega) ⟨hw, hmod⟩
                simp only [hw, ↓reduceIte]
                rw [hw] at hp
                simp [hjne, hp]
              · simp only [hw, ↓reduceIte]
                exact hp
          · simp only [ht, ↓reduceIte]
            rw [heq]
            rw [ih (i0 + 1) plane ?_ k' hk']
            · simp only [List.getD_cons_succ]
            · intro j hj
              have hp := hplane (j + 1) (by simp [hj])
              have heq2 : i0 + (j + 1) = (i0 + 1) + j := by omega
              simpa [heq2] using hp

/-- 任何被置 1 的位都来自某个 `want` trit 的下标（或初始平面）。 -/
theorem railAux_closed (want : Int) (trits : List Int) (i0 : Nat)
    (plane : Nat → Word64) (P : Nat → Nat → Prop)
    (hP : ∀ w j, j < 64 → (plane w).getLsbD j = true → P w j) :
    ∀ w j, j < 64 → (railAux want trits i0 plane w).getLsbD j = true →
      P w j ∨ ∃ k, k < trits.length ∧ (i0 + k) / 64 = w ∧
        (i0 + k) % 64 = j ∧ trits.getD k 0 = want := by
  induction trits generalizing i0 plane P with
  | nil =>
      intro w j hj h
      exact Or.inl (hP w j hj h)
  | cons t rest ih =>
      intro w j hj h
      unfold railAux at h
      by_cases ht : t = want
      · simp only [ht, ↓reduceIte] at h
        let P' : Nat → Nat → Prop :=
          fun w' j' => P w' j' ∨ (w' = i0 / 64 ∧ j' = i0 % 64)
        have hP' : ∀ w' j', j' < 64 →
            (setWord plane (i0 / 64)
              (plane (i0 / 64) ||| WordBits.withBit i0) w').getLsbD j' = true →
            P' w' j' := by
          intro w' j' hj' hbit
          rw [setWord_or_withBit_getLsbD _ _ _ _ _ hj'] at hbit
          by_cases hw : w' = i0 / 64
          · simp only [hw, ↓reduceIte] at hbit
            cases hb : (plane (i0 / 64)).getLsbD j'
            · simp only [hb, Bool.false_or] at hbit
              by_cases hjbit : j' = i0 % 64
              · exact Or.inr ⟨hw, hjbit⟩
              · simp [hjbit] at hbit
            · exact Or.inl (hP w' j' hj' (by simpa [hw] using hb))
          · simp only [hw, ↓reduceIte] at hbit
            exact Or.inl (hP w' j' hj' hbit)
        have hres := ih (i0 + 1)
          (setWord plane (i0 / 64)
            (plane (i0 / 64) ||| WordBits.withBit i0))
          P' hP' w j hj h
        rcases hres with (hPj | ⟨hweq, hjeq⟩) | ⟨k, hk, hw, hj', hval⟩
        · exact Or.inl hPj
        · refine Or.inr ⟨0, by simp, ?_⟩
          simp [ht, hweq, hjeq]
        · refine Or.inr ⟨k + 1, by simp [hk], ?_⟩
          have heq : i0 + (k + 1) = (i0 + 1) + k := by omega
          have hval' : (t :: rest).getD (k + 1) 0 = want := by
            simpa [List.getD_cons_succ] using hval
          exact ⟨by rw [heq, hw], by rw [heq, hj'], hval'⟩
      · simp only [ht, ↓reduceIte] at h
        have hres := ih (i0 + 1) plane P hP w j hj h
        rcases hres with hPj | ⟨k, hk, hw, hj', hval⟩
        · exact Or.inl hPj
        · refine Or.inr ⟨k + 1, by simp [hk], ?_⟩
          have heq : i0 + (k + 1) = (i0 + 1) + k := by omega
          have hval' : (t :: rest).getD (k + 1) 0 = want := by
            simpa [List.getD_cons_succ] using hval
          exact ⟨by rw [heq, hw], by rw [heq, hj'], hval'⟩

/-- 超出 `bpr` 个字的字不会被置位。 -/
theorem railAux_beyond (want : Int) (trits : List Int) (i0 bpr : Nat)
    (plane : Nat → Word64)
    (hb : i0 + trits.length ≤ bpr * 64)
    (hzero : ∀ w, bpr ≤ w → plane w = 0#64) :
    ∀ w, bpr ≤ w → railAux want trits i0 plane w = 0#64 := by
  induction trits generalizing i0 plane with
  | nil =>
      intro w hw
      exact hzero w hw
  | cons t rest ih =>
      intro w hw
      unfold railAux
      have hb' : (i0 + 1) + rest.length ≤ bpr * 64 := by
        simp only [List.length_cons] at hb
        omega
      have hi0lt : i0 < bpr * 64 := by
        simp only [List.length_cons] at hb
        omega
      have hwlt : i0 / 64 < bpr := by
        rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 64)]
        omega
      by_cases ht : t = want
      · simp only [ht, ↓reduceIte]
        apply ih (i0 + 1) _ hb' _ w hw
        intro w' hw'
        have hne : w' ≠ i0 / 64 := by omega
        simp [setWord, hne, hzero w' hw']
      · simp only [ht, ↓reduceIte]
        exact ih (i0 + 1) plane hb' hzero w hw

/-- **端到端 refinement 主定理**：`pack_row` 的双导轨逐位符合隔离契约。 -/
theorem packRow_refines (trits : List Int) (bpr : Nat)
    (hlen : trits.length ≤ bpr * 64) :
    PackRowRefines trits bpr (packRow trits).1 (packRow trits).2 where
  pos_zero_beyond := by
    intro w hw
    rw [packRow, packRowAux_pos_eq]
    exact railAux_beyond 1 trits 0 bpr zeroPlane (by simpa using hlen)
      (fun _ _ => rfl) w hw
  neg_zero_beyond := by
    intro w hw
    rw [packRow, packRowAux_neg_eq]
    exact railAux_beyond (-1) trits 0 bpr zeroPlane (by simpa using hlen)
      (fun _ _ => rfl) w hw
  pos_set := by
    intro i hi
    rw [packRow, packRowAux_pos_eq]
    simpa using railAux_set 1 trits 0 zeroPlane
      (fun k _ => by simp [zeroPlane]) i hi
  neg_set := by
    intro i hi
    rw [packRow, packRowAux_neg_eq]
    simpa using railAux_set (-1) trits 0 zeroPlane
      (fun k _ => by simp [zeroPlane]) i hi
  pos_closed := by
    intro w j hj hbit
    rw [packRow, packRowAux_pos_eq] at hbit
    have hres := railAux_closed 1 trits 0 zeroPlane
      (fun _ _ => False) (fun w' j' _ h => by simp [zeroPlane] at h)
      w j hj hbit
    rcases hres with hfalse | ⟨k, hk, hw, hj', hval⟩
    · exact False.elim hfalse
    · exact ⟨k, hk, by simpa using hw, by simpa using hj', hval⟩
  neg_closed := by
    intro w j hj hbit
    rw [packRow, packRowAux_neg_eq] at hbit
    have hres := railAux_closed (-1) trits 0 zeroPlane
      (fun _ _ => False) (fun w' j' _ h => by simp [zeroPlane] at h)
      w j hj hbit
    rcases hres with hfalse | ⟨k, hk, hw, hj', hval⟩
    · exact False.elim hfalse
    · exact ⟨k, hk, by simpa using hw, by simpa using hj', hval⟩

/-- 正例锚点：负 trit 只写负导轨，正导轨保持全零。 -/
theorem packRow_neg_only_pos_zero :
    (packRow [-1]).1 0 = 0#64 := by
  simp [packRow, packRowAux, zeroPlane]

/-- 反例锚点：`+1` 与 `-1` 落在不同导轨，不能把两条导轨合并。 -/
theorem packRow_pos_ne_neg :
    (packRow [1]).1 0 ≠ (packRow [1]).2 0 := by
  decide

end PackRowRefines
end TritFormal

-- @proof-triple positive: packRow_neg_only_pos_zero
-- @proof-triple negative: packRow_pos_ne_neg
-- @proof-triple hardened: packRow_refines