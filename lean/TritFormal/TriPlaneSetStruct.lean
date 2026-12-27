/-
trit-formal / TriPlaneSetStruct.lean

**`TriPlaneSetAt` 的同字重复写入结构语义**：在同一 `i` 连续写两次时，
后一次不仅决定 `get` 的读出，也完整覆盖 `ones` / `unknowns` 两条字平面。

- `setAt_setAt_ones`：`((setAt i x).setAt i y).ones = (setAt i y).ones`；
- `setAt_setAt_unknowns`：`((setAt i x).setAt i y).unknowns = (setAt i y).unknowns`，
  覆盖 `clearUnknowns` 的全零折回 `None` 与惰性 `ensureUnknowns` 分配两条分支；
- `setAt_setAt_structure`：两条平面同时成立；
- `setAt_setAt_heap`：进一步合成整堆等式 `(setAt i x).setAt i y = setAt i y`；
- `trySet_trySet_same` / `trySet_trySet_idem`：成功路径上 `trySet` 的两次 bind
  等于直接写后一次，同一值重复 `trySet` 幂等。

字级布尔恒等式用显式位引理关闭；不引入新的公理或未解释常量。
边界：不建模 `Option<Vec<u64>>` 的堆分配 / `Vec` 容量 / 扩容，也不建模
`&mut self` 的别名、借用与写回时序。
-/

import TritFormal.TriPlaneSetUpdate
import Init.NotationExtra

namespace TriPlane
namespace HeapVec

private abbrev clearPlane (p : WordVec) (w : Nat) (m : Word64) : WordVec :=
  p.set w (heapWordAt p w &&& ~~~m)

private theorem heapWordAt_set_self_aux (p : WordVec) (w : Nat) (hw : w < p.length) (a : Word64) :
    heapWordAt (p.set w a) w = a := by
  unfold heapWordAt
  rw [List.getElem?_set_self hw]
  simp

private theorem and_not_and_not (a m : Word64) : (a &&& ~~~m) &&& ~~~m = a &&& ~~~m := by
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_not]
  cases h : m[j] <;> simp

private theorem and_not_or (a m : Word64) : (a &&& ~~~m) ||| m = a ||| m := by
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_or, BitVec.getElem_not]
  cases h : m[j] <;> simp

private theorem or_and_not (a m : Word64) : (a ||| m) &&& ~~~m = a &&& ~~~m := by
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_or, BitVec.getElem_not]
  cases h : m[j] <;> simp

private theorem or_or (a m : Word64) : (a ||| m) ||| m = a ||| m := by
  ext j
  simp only [BitVec.getElem_or]
  cases h : m[j] <;> simp

private theorem and_not_self (a : Word64) : a &&& ~~~a = 0 := by
  ext j
  simp only [BitVec.getElem_and, BitVec.getElem_not]
  cases h : a[j] <;> simp

private def onesStep (a m : Word64) (x : Ternary) : Word64 :=
  match x with
  | .True => a ||| m
  | _ => a &&& ~~~m

private def onesPlane (p : WordVec) (w : Nat) (m : Word64) (x : Ternary) : WordVec :=
  p.set w (onesStep (heapWordAt p w) m x)

private theorem onesStep_onesStep (a m : Word64) (x y : Ternary) :
    onesStep (onesStep a m x) m y = onesStep a m y := by
  cases x <;> cases y <;> simp [onesStep, and_not_and_not, and_not_or,
    or_and_not, or_or]

private theorem onesPlane_onesPlane (p : WordVec) (w : Nat) (hw : w < p.length)
    (m : Word64) (x y : Ternary) :
    onesPlane (onesPlane p w m x) w m y = onesPlane p w m y := by
  unfold onesPlane
  rw [heapWordAt_set_self_aux p w hw]
  rw [List.set_set]
  rw [onesStep_onesStep]

private theorem setAt_ones_eq (h : HeapVec) (i : Nat) (x : Ternary) :
    (h.setAt i x).ones = onesPlane h.ones (i / 64) (WordBits.withBit i) x := by
  cases x <;> rfl

theorem setAt_setAt_ones (h : HeapVec) (i : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    ((h.setAt i x).setAt i y).ones = (h.setAt i y).ones := by
  have hwi := h.wordIndex_lt_ones hw i hi
  calc
    ((h.setAt i x).setAt i y).ones
        = onesPlane (h.setAt i x).ones (i / 64) (WordBits.withBit i) y :=
          setAt_ones_eq (h.setAt i x) i y
    _ = onesPlane (onesPlane h.ones (i / 64) (WordBits.withBit i) x)
          (i / 64) (WordBits.withBit i) y := by
          rw [setAt_ones_eq h i x]
    _ = onesPlane h.ones (i / 64) (WordBits.withBit i) y :=
          onesPlane_onesPlane h.ones (i / 64) hwi (WordBits.withBit i) x y
    _ = (h.setAt i y).ones := (setAt_ones_eq h i y).symm

private theorem heapWordAt_eq_zero_of_allZero_aux (p : WordVec) (w : Nat)
    (hz : allZero p = true) : heapWordAt p w = 0 := by
  unfold heapWordAt
  by_cases hw : w < p.length
  · have hmem : p[w] ∈ p := List.getElem_mem hw
    have hzall := (List.all_eq_true.mp hz) (p[w]) hmem
    have hzero : p[w] = 0 := by simpa using hzall
    rw [List.getElem?_eq_getElem hw, hzero]
    simp
  · rw [List.getElem?_eq_none (Nat.le_of_not_lt hw)]
    simp

private theorem normalizeUnknowns_eq_none_iff_aux (p : WordVec) :
    normalizeUnknowns p = none ↔ allZero p = true := by
  unfold normalizeUnknowns
  by_cases hz : allZero p = true
  · simp [hz]
  · simp [hz]

private theorem normalizeUnknowns_some_eq_aux (p q : WordVec)
    (h : normalizeUnknowns p = some q) : q = p := by
  unfold normalizeUnknowns at h
  by_cases hz : allZero p = true
  · simp [hz] at h
  · simp [hz] at h
    cases h
    rfl

private theorem set_eq_zeroWords_set_of_allZero_clear_aux
    (p : WordVec) (w : Nat) (hw : w < p.length) (m : Word64)
    (hz : allZero (clearPlane p w m) = true) :
    p.set w (heapWordAt p w ||| m) = (List.replicate p.length (0 : Word64)).set w m := by
  have hwclear : heapWordAt (clearPlane p w m) w = 0 :=
    heapWordAt_eq_zero_of_allZero_aux (clearPlane p w m) w hz
  have hwordclear : heapWordAt (clearPlane p w m) w = heapWordAt p w &&& ~~~m := by
    unfold clearPlane
    rw [heapWordAt_set_self_aux p w hw]
  have hwordzero : heapWordAt p w &&& ~~~m = 0 := by
    rw [← hwordclear]
    exact hwclear
  have hwordor : heapWordAt p w ||| m = m := by
    have h := and_not_or (heapWordAt p w) m
    rw [hwordzero] at h
    simpa using h.symm
  rw [hwordor]
  apply List.ext_getElem?
  intro j
  by_cases hj : j = w
  · subst j
    rw [List.getElem?_set_self hw]
    have hw0 : w < (List.replicate p.length (0 : Word64)).length := by simpa using hw
    rw [List.getElem?_set_self hw0]
  · rw [List.getElem?_set_ne (Ne.symm hj), List.getElem?_set_ne (Ne.symm hj)]
    by_cases hjlt : j < p.length
    · have hclear_len : (clearPlane p w m).length = p.length := by simp [clearPlane]
      have hjclear : j < (clearPlane p w m).length := by simpa [hclear_len] using hjlt
      have hmem : (clearPlane p w m)[j]'hjclear ∈ clearPlane p w m :=
        List.getElem_mem hjclear
      have hzall := (List.all_eq_true.mp hz) ((clearPlane p w m)[j]'hjclear) hmem
      have hclear_zero : (clearPlane p w m)[j]'hjclear = 0 := by simpa using hzall
      have hclear_q : (clearPlane p w m)[j]? = p[j]? := by
        unfold clearPlane
        rw [List.getElem?_set_ne (Ne.symm hj)]
      have hp_q : p[j]? = some 0 := by
        rw [← hclear_q, List.getElem?_eq_getElem hjclear, hclear_zero]
      have hzero : p[j]'hjlt = 0 := by
        simpa [List.getElem?_eq_getElem hjlt] using hp_q
      rw [List.getElem?_eq_getElem hjlt,
        List.getElem?_eq_getElem (by simpa using hjlt), hzero]
      simp
    · have hlen : p.length ≤ j := Nat.le_of_not_lt hjlt
      rw [List.getElem?_eq_none hlen,
        List.getElem?_eq_none (by simpa using hlen)]

private theorem clearPlane_idem_aux (p : WordVec) (w : Nat) (hw : w < p.length) (m : Word64) :
    clearPlane (clearPlane p w m) w m = clearPlane p w m := by
  have hw' : (heapWordAt p w &&& ~~~m) &&& ~~~m = heapWordAt p w &&& ~~~m :=
    and_not_and_not (heapWordAt p w) m
  unfold clearPlane
  rw [heapWordAt_set_self_aux p w hw]
  rw [List.set_set]
  rw [hw']

private theorem normalizeUnknowns_some_self_aux (p q : WordVec)
    (h : normalizeUnknowns p = some q) : normalizeUnknowns q = some q := by
  unfold normalizeUnknowns at h ⊢
  by_cases hz : allZero p = true
  · simp [hz] at h
  · simp [hz] at h
    cases h
    simp [hz]

private theorem normalizeUnknowns_clearPlane_bind_aux (p : WordVec) (w : Nat) (hw : w < p.length)
    (m : Word64) :
    (match normalizeUnknowns (clearPlane p w m) with
     | none => none
     | some q => normalizeUnknowns (clearPlane q w m)) =
      normalizeUnknowns (clearPlane p w m) := by
  cases hz : normalizeUnknowns (clearPlane p w m) with
  | none => simp
  | some q =>
      change normalizeUnknowns (clearPlane q w m) = some q
      have hqeq : q = clearPlane p w m :=
        normalizeUnknowns_some_eq_aux (clearPlane p w m) q hz
      rw [hqeq]
      rw [clearPlane_idem_aux p w hw m]
      simpa [hqeq] using normalizeUnknowns_some_self_aux (clearPlane p w m) q hz

private theorem clearUnknowns_none_unknown_aux (n w : Nat) (hw : w < n) (m : Word64) :
    normalizeUnknowns
      ((List.replicate n (0 : Word64)).set w
        (heapWordAt
          ((List.replicate n (0 : Word64)).set w
            (heapWordAt (List.replicate n (0 : Word64)) w ||| m)) w &&& ~~~m)) = none := by
  have hw0 : w < (List.replicate n (0 : Word64)).length := by simpa using hw
  have hz : heapWordAt (List.replicate n (0 : Word64)) w = 0 := by
    unfold heapWordAt
    rw [List.getElem?_replicate]
    simp [hw]
  have hzm : heapWordAt (List.replicate n (0 : Word64)) w ||| m = m := by
    rw [hz]
    simp
  rw [hzm]
  rw [heapWordAt_set_self_aux (List.replicate n (0 : Word64)) w hw0 m]
  have hmm : m &&& ~~~m = 0 := and_not_self m
  rw [hmm]
  have hrep : (List.replicate n (0 : Word64)).set w 0 = List.replicate n (0 : Word64) := by
    simp
  rw [hrep]
  simp [normalizeUnknowns, allZero]

private theorem clearUnknowns_setAt_aux (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    clearUnknowns (h.setAt i x) (i / 64) (WordBits.withBit i) =
      clearUnknowns h (i / 64) (WordBits.withBit i) := by
  have hwi := h.wordIndex_lt_ones hw i hi
  cases hu : h.unknowns with
  | none =>
      cases x with
      | False => simp [setAt, clearUnknowns, hu]
      | True => simp [setAt, clearUnknowns, hu]
      | Unknown =>
          simp [setAt, clearUnknowns, ensureUnknowns, hu]
          exact clearUnknowns_none_unknown_aux h.ones.length (i / 64) hwi (WordBits.withBit i)
  | some p =>
      have hwp := h.wordIndex_lt_unknown hw i hi p hu
      cases x with
      | False =>
          simp [setAt, clearUnknowns, hu]
          change
            (match normalizeUnknowns (clearPlane p (i / 64) (WordBits.withBit i)) with
             | none => none
             | some q => normalizeUnknowns (clearPlane q (i / 64) (WordBits.withBit i))) =
              normalizeUnknowns (clearPlane p (i / 64) (WordBits.withBit i))
          exact normalizeUnknowns_clearPlane_bind_aux p (i / 64) hwp (WordBits.withBit i)
      | True =>
          simp [setAt, clearUnknowns, hu]
          change
            (match normalizeUnknowns (clearPlane p (i / 64) (WordBits.withBit i)) with
             | none => none
             | some q => normalizeUnknowns (clearPlane q (i / 64) (WordBits.withBit i))) =
              normalizeUnknowns (clearPlane p (i / 64) (WordBits.withBit i))
          exact normalizeUnknowns_clearPlane_bind_aux p (i / 64) hwp (WordBits.withBit i)
      | Unknown =>
          simp [setAt, clearUnknowns, ensureUnknowns, hu]
          rw [heapWordAt_set_self_aux p (i / 64) hwp (heapWordAt p (i / 64) ||| WordBits.withBit i)]
          have hw' : (heapWordAt p (i / 64) ||| WordBits.withBit i) &&& ~~~WordBits.withBit i =
              heapWordAt p (i / 64) &&& ~~~WordBits.withBit i :=
            or_and_not (heapWordAt p (i / 64)) (WordBits.withBit i)
          rw [hw']

private theorem ensureUnknowns_setAt_known_aux (h : HeapVec) (i : Nat) (x : Ternary)
    (hx : x ≠ .Unknown) :
    (h.setAt i x).ensureUnknowns =
      (match clearUnknowns h (i / 64) (WordBits.withBit i) with
       | none => List.replicate h.ones.length (0 : Word64)
       | some p => p) := by
  cases hc : clearUnknowns h (i / 64) (WordBits.withBit i) with
  | none =>
      cases x with
      | False => simp [setAt, ensureUnknowns, hc]
      | True => simp [setAt, ensureUnknowns, hc]
      | Unknown => contradiction
  | some p =>
      cases x with
      | False => simp [setAt, ensureUnknowns, hc]
      | True => simp [setAt, ensureUnknowns, hc]
      | Unknown => contradiction

private theorem ensureSet_or_setAt_known_aux (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hx : x ≠ .Unknown) :
    ((h.setAt i x).ensureUnknowns).set (i / 64)
        (heapWordAt (h.setAt i x).ensureUnknowns (i / 64) ||| WordBits.withBit i) =
      (h.ensureUnknowns).set (i / 64)
        (heapWordAt h.ensureUnknowns (i / 64) ||| WordBits.withBit i) := by
  rw [ensureUnknowns_setAt_known_aux h i x hx]
  cases hu : h.unknowns with
  | none =>
      simp [clearUnknowns, ensureUnknowns, hu]
  | some p =>
      have hwp := h.wordIndex_lt_unknown hw i hi p hu
      have hlen : p.length = h.ones.length := by rw [hw.2 p hu, hw.1]
      by_cases hc : clearUnknowns h (i / 64) (WordBits.withBit i) = none
      · simp [hc, ensureUnknowns, hu]
        have hz : allZero (clearPlane p (i / 64) (WordBits.withBit i)) = true := by
          apply (normalizeUnknowns_eq_none_iff_aux (clearPlane p (i / 64) (WordBits.withBit i))).mp
          have hclear_eq : clearUnknowns h (i / 64) (WordBits.withBit i) =
              normalizeUnknowns (clearPlane p (i / 64) (WordBits.withBit i)) := by
            simp [clearUnknowns, hu, clearPlane]
          rw [hclear_eq] at hc
          exact hc
        rw [set_eq_zeroWords_set_of_allZero_clear_aux p (i / 64) hwp (WordBits.withBit i) hz]
        simp [heapWordAt, h.wordIndex_lt_ones hw i hi, hlen]
      · cases hq : clearUnknowns h (i / 64) (WordBits.withBit i) with
        | none => contradiction
        | some q =>
            simp [ensureUnknowns, hu]
            have hqeq : q = clearPlane p (i / 64) (WordBits.withBit i) := by
              have hnorm : clearUnknowns h (i / 64) (WordBits.withBit i) =
                  normalizeUnknowns (clearPlane p (i / 64) (WordBits.withBit i)) := by
                simp [clearUnknowns, hu]
              rw [hnorm] at hq
              exact normalizeUnknowns_some_eq_aux (clearPlane p (i / 64) (WordBits.withBit i)) q hq
            rw [hqeq]
            rw [heapWordAt_set_self_aux p (i / 64) hwp
              (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)]
            rw [List.set_set]
            have hw' : (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i) ||| WordBits.withBit i =
                heapWordAt p (i / 64) ||| WordBits.withBit i :=
              and_not_or (heapWordAt p (i / 64)) (WordBits.withBit i)
            rw [hw']

private theorem setAt_unknown_after_known_aux (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hx : x ≠ .Unknown) :
    ((h.setAt i x).setAt i .Unknown).unknowns = (h.setAt i .Unknown).unknowns := by
  simp only [setAt]
  congr 1
  exact ensureSet_or_setAt_known_aux h i x hw hi hx

private theorem set_or_idem_aux (b : WordVec) (w : Nat) (hw : w < b.length) (m : Word64) :
    b.set w (heapWordAt (b.set w (heapWordAt b w ||| m)) w ||| m) =
      b.set w (heapWordAt b w ||| m) := by
  rw [heapWordAt_set_self_aux b w hw (heapWordAt b w ||| m)]
  have hmm : (heapWordAt b w ||| m) ||| m = heapWordAt b w ||| m :=
    or_or (heapWordAt b w) m
  rw [hmm]

private theorem setAt_unknown_idem_aux (h : HeapVec) (i : Nat)
    (hw : h.WellFormed) (hi : i < h.len) :
    ((h.setAt i .Unknown).setAt i .Unknown).unknowns = (h.setAt i .Unknown).unknowns := by
  have hb_len : h.ensureUnknowns.length = h.ones.length := ensureUnknowns_length h hw
  have hwb : i / 64 < h.ensureUnknowns.length := by
    rw [hb_len]
    exact h.wordIndex_lt_ones hw i hi
  simp [setAt, ensureUnknowns]
  let b := match h.unknowns with
    | none => List.replicate h.ones.length (0 : Word64)
    | some p => p
  change b.set (i / 64)
      (heapWordAt (b.set (i / 64) (heapWordAt b (i / 64) ||| WordBits.withBit i))
        (i / 64) ||| WordBits.withBit i) =
    b.set (i / 64) (heapWordAt b (i / 64) ||| WordBits.withBit i)
  exact set_or_idem_aux b (i / 64) hwb (WordBits.withBit i)

private theorem setAt_known_unknowns_eq_aux (h : HeapVec) (i : Nat) (x : Ternary)
    (hx : x ≠ .Unknown) :
    (h.setAt i x).unknowns = clearUnknowns h (i / 64) (WordBits.withBit i) := by
  cases x with
  | False => rfl
  | True => rfl
  | Unknown => contradiction

private theorem setAt_setAt_unknowns_known_aux (h : HeapVec) (i : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hy : y ≠ .Unknown) :
    ((h.setAt i x).setAt i y).unknowns = (h.setAt i y).unknowns := by
  rw [setAt_known_unknowns_eq_aux (h.setAt i x) i y hy]
  rw [clearUnknowns_setAt_aux h i x hw hi]
  rw [← setAt_known_unknowns_eq_aux h i y hy]

theorem setAt_setAt_unknowns (h : HeapVec) (i : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    ((h.setAt i x).setAt i y).unknowns = (h.setAt i y).unknowns := by
  cases y with
  | False =>
      exact setAt_setAt_unknowns_known_aux h i x .False hw hi (by simp)
  | True =>
      exact setAt_setAt_unknowns_known_aux h i x .True hw hi (by simp)
  | Unknown =>
      cases x with
      | False =>
          exact setAt_unknown_after_known_aux h i .False hw hi (by simp)
      | True =>
          exact setAt_unknown_after_known_aux h i .True hw hi (by simp)
      | Unknown =>
          exact setAt_unknown_idem_aux h i hw hi

theorem setAt_setAt_structure (h : HeapVec) (i : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    ((h.setAt i x).setAt i y).ones = (h.setAt i y).ones ∧
      ((h.setAt i x).setAt i y).unknowns = (h.setAt i y).unknowns :=
  ⟨setAt_setAt_ones h i x y hw hi, setAt_setAt_unknowns h i x y hw hi⟩

theorem setAt_setAt_heap (h : HeapVec) (i : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i x).setAt i y = h.setAt i y := by
  rw [HeapVec.mk.injEq]
  exact ⟨by simp [setAt_len],
    setAt_setAt_ones h i x y hw hi,
    setAt_setAt_unknowns h i x y hw hi⟩

theorem trySet_trySet_same (h : HeapVec) (i : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.trySet i x).bind (fun h' => h'.trySet i y) = h.trySet i y := by
  simp [trySet, hi, setAt_len, setAt_setAt_heap h i x y hw hi]

theorem trySet_trySet_idem (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.trySet i x).bind (fun h' => h'.trySet i x) = h.trySet i x :=
  trySet_trySet_same h i x x hw hi

end HeapVec
end TriPlane


-- @proof-triple positive: normalizeUnknowns_eq_none_iff_aux
-- @proof-triple negative: setAt_unknown_after_known_aux
-- @proof-triple hardened: heapWordAt_eq_zero_of_allZero_aux
