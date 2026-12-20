/-
trit-formal / TriPlaneSetFrame.lean

**`TriPlaneSetAt` 的 frame 定理**：写入第 `i` 位不应改变其他有效位 `j ≠ i` 的读出。
`TriPlaneSetAt` 已给出 `setAt` / `trySet` 与写后读；本文件补：

- `heapBitAt_of_allZero`：全零字列表任意位读出为 `false`；
- `heapBitAt_set_and_ne` / `heapBitAt_set_or_ne`：`p.set (i / 64)` 只改第
  `i % 64` 位，`j ≠ i` 时第 `j` 位读出不变；
- `onesBit_setAt_ne` / `unknownBit_setAt_ne`：`setAt i x` 对 `j ≠ i` 的
  `ones` / `unknowns` 位读出不变（含未知平面全零折回 `None` 的分支）；
- `get_setAt_ne` / `get?_setAt_ne`：`j ≠ i` 时写入前后 `get` / `get?` 读出相同。

边界：与 `TriPlaneSetAt` 相同，只建模纯函数返回值；不建模 `&mut self` 的别名 /
借用、`Vec` 容量 / 扩容与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneSetAt
import Init.Omega

namespace TriPlane
namespace HeapVec

theorem heapBitAt_of_allZero (p : WordVec) (i : Nat)
    (hz : allZero p = true) : heapBitAt p i = false := by
  unfold allZero at hz
  unfold heapBitAt
  by_cases hi : i / 64 < p.length
  · have hmem : p[i / 64] ∈ p := List.getElem_mem hi
    have hword : p[i / 64] = 0 := by
      have h := (List.all_eq_true.mp hz) (p[i / 64]) hmem
      simpa using h
    rw [List.getElem?_eq_getElem hi, hword]
    simp
  · rw [List.getElem?_eq_none (Nat.le_of_not_lt hi)]

theorem heapBitAt_set_and_ne (p : WordVec) (i j : Nat)
    (hwi : i / 64 < p.length) (hji : j ≠ i) :
    heapBitAt (p.set (i / 64) (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) j =
      heapBitAt p j := by
  by_cases hw : j / 64 = i / 64
  · have hmod : j % 64 ≠ i % 64 := by
      intro hm
      apply hji
      have hi := Nat.div_add_mod i 64
      have hj := Nat.div_add_mod j 64
      omega
    have hjlt : j % 64 < 64 := Nat.mod_lt j (by decide)
    have hwfalse : (WordBits.withBit i).getLsbD (j % 64) = false := by
      simp [WordBits.withBit_getLsbD, hmod]
    have hwfalse' : (WordBits.withBit i)[j % 64] = false := by
      simpa [BitVec.getLsbD_eq_getElem hjlt] using hwfalse
    unfold heapBitAt
    rw [hw]
    rw [List.getElem?_set_self hwi]
    rw [List.getElem?_eq_getElem hwi]
    simp [heapWordAt, List.getElem?_eq_getElem hwi, BitVec.getElem_and,
      BitVec.getElem_not, hwfalse', hjlt]
  · simpa using heapBitAt_set_ne p j (i / 64) _ hw

theorem heapBitAt_set_or_ne (p : WordVec) (i j : Nat)
    (hwi : i / 64 < p.length) (hji : j ≠ i) :
    heapBitAt (p.set (i / 64) (heapWordAt p (i / 64) ||| WordBits.withBit i)) j =
      heapBitAt p j := by
  by_cases hw : j / 64 = i / 64
  · have hmod : j % 64 ≠ i % 64 := by
      intro hm
      apply hji
      have hi := Nat.div_add_mod i 64
      have hj := Nat.div_add_mod j 64
      omega
    have hjlt : j % 64 < 64 := Nat.mod_lt j (by decide)
    have hwfalse : (WordBits.withBit i).getLsbD (j % 64) = false := by
      simp [WordBits.withBit_getLsbD, hmod]
    have hwfalse' : (WordBits.withBit i)[j % 64] = false := by
      simpa [BitVec.getLsbD_eq_getElem hjlt] using hwfalse
    unfold heapBitAt
    rw [hw]
    rw [List.getElem?_set_self hwi]
    rw [List.getElem?_eq_getElem hwi]
    simp [heapWordAt, List.getElem?_eq_getElem hwi, BitVec.getElem_or,
      hwfalse', hjlt]
  · simpa using heapBitAt_set_ne p j (i / 64) _ hw

theorem onesBit_setAt_ne (h : HeapVec) (i j : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i) :
    (h.setAt i x).onesBit j = h.onesBit j := by
  have hwi := h.wordIndex_lt_ones hw i hi
  cases x with
  | False =>
      dsimp [setAt, onesBit]
      exact heapBitAt_set_and_ne h.ones i j hwi hji
  | True =>
      dsimp [setAt, onesBit]
      exact heapBitAt_set_or_ne h.ones i j hwi hji
  | Unknown =>
      dsimp [setAt, onesBit]
      exact heapBitAt_set_and_ne h.ones i j hwi hji

theorem unknownBit_clearUnknowns_ne (h : HeapVec) (i j : Nat)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i) :
    TriPlane.HeapVec.optionBit (clearUnknowns h (i / 64) (WordBits.withBit i)) j =
      h.unknownBit j := by
  cases hu : h.unknowns with
  | none =>
      simp [clearUnknowns, hu, TriPlane.HeapVec.optionBit, HeapVec.unknownBit]
  | some p =>
      have hwi := h.wordIndex_lt_unknown hw i hi p hu
      let p' := p.set (i / 64) (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)
      have hframe : heapBitAt p' j = heapBitAt p j :=
        heapBitAt_set_and_ne p i j hwi hji
      by_cases hz : allZero p' = true
      · have hp' : heapBitAt p' j = false := heapBitAt_of_allZero p' j hz
        have hp : heapBitAt p j = false := by
          rw [← hframe]
          exact hp'
        have hz' : allZero (p.set (i / 64)
            (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) = true := by
          simpa [p'] using hz
        simp [clearUnknowns, hu, normalizeUnknowns, hz', HeapVec.unknownBit,
          TriPlane.HeapVec.optionBit, hp]
      · have hsome : normalizeUnknowns p' = some p' := by
          simp [normalizeUnknowns, hz]
        have hsome' : normalizeUnknowns (p.set (i / 64)
            (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) =
            some (p.set (i / 64)
              (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) := by
          simpa [p'] using hsome
        have hframe' : heapBitAt (p.set (i / 64)
            (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) j = heapBitAt p j := by
          simpa [p'] using hframe
        simp [clearUnknowns, hu, hsome', HeapVec.unknownBit,
          TriPlane.HeapVec.optionBit, hframe']

theorem unknownBit_setAt_ne (h : HeapVec) (i j : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i) :
    (h.setAt i x).unknownBit j = h.unknownBit j := by
  cases x with
  | False =>
      dsimp [setAt, unknownBit]
      exact unknownBit_clearUnknowns_ne h i j hw hi hji
  | True =>
      dsimp [setAt, unknownBit]
      exact unknownBit_clearUnknowns_ne h i j hw hi hji
  | Unknown =>
      have hwi := h.wordIndex_lt_ones hw i hi
      cases hu : h.unknowns with
      | none =>
          have hz : allZero (List.replicate h.ones.length (0#64)) = true := by
            simp [allZero]
          have hbase : heapBitAt (List.replicate h.ones.length (0#64)) j = false :=
            heapBitAt_of_allZero (List.replicate h.ones.length (0#64)) j hz
          have hlt : i / 64 < (List.replicate h.ones.length (0#64)).length := by
            simpa using hwi
          have hframe : heapBitAt
              ((List.replicate h.ones.length (0#64)).set (i / 64)
                (heapWordAt (List.replicate h.ones.length (0#64)) (i / 64) |||
                  WordBits.withBit i)) j =
              heapBitAt (List.replicate h.ones.length (0#64)) j :=
            heapBitAt_set_or_ne (List.replicate h.ones.length (0#64)) i j hlt hji
          simp [setAt, unknownBit, ensureUnknowns, hu, TriPlane.HeapVec.optionBit,
            hframe, hbase]
      | some p =>
          have hp_lt := h.wordIndex_lt_unknown hw i hi p hu
          have hframe : heapBitAt
              (p.set (i / 64) (heapWordAt p (i / 64) ||| WordBits.withBit i)) j =
              heapBitAt p j :=
            heapBitAt_set_or_ne p i j hp_lt hji
          simp [setAt, unknownBit, ensureUnknowns, hu, TriPlane.HeapVec.optionBit,
            hframe]

theorem get_eq_of_bits_eq (h₁ h₂ : HeapVec) (j : Nat)
    (hu : h₁.unknownBit j = h₂.unknownBit j)
    (ho : h₁.onesBit j = h₂.onesBit j) :
    h₁.get j = h₂.get j := by
  unfold HeapVec.get
  rw [hu, ho]

theorem get_setAt_ne (h : HeapVec) (i j : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hji : j ≠ i) :
    (h.setAt i x).get j = h.get j := by
  exact get_eq_of_bits_eq (h.setAt i x) h j
    (h.unknownBit_setAt_ne i j x hw hi hji)
    (h.onesBit_setAt_ne i j x hw hi hji)

theorem get?_setAt_ne (h : HeapVec) (i j : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hji : j ≠ i) :
    (h.setAt i x).get? j = h.get? j := by
  have hlen : (h.setAt i x).len = h.len := h.setAt_len i x
  simp [HeapVec.get?, hlen, hj, h.get_setAt_ne i j x hw hi hji]

end HeapVec
end TriPlane

-- @proof-triple positive: get_eq_of_bits_eq
-- @proof-triple negative: unknownBit_setAt_ne
-- @proof-triple hardened: heapBitAt_of_allZero
