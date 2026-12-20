/-
trit-formal / TriPlaneSetAt.lean

**`TriVec` 的纯函数写入模型**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::try_set` / `TriVec::get`。`TriPlaneHeap` 已给出 `Vec<u64>` 堆布局与
`HeapVec { len, ones, unknowns }`；本文件补上 `&mut self` 写入的**返回值语义**：

- `normalizeUnknowns` / `clearUnknowns`：写已知值后清未知平面位，全零时折回
  `None`（对应 `cleared_last_unknown` 与 `unknowns = None` 归一）；
- `ensureUnknowns`：首次写 `Unknown` 时按 `ones.length` 惰性分配全零字列表；
- `setAt`：`False` 清 `ones` 位、`True` 置 `ones` 位，二者都清 `unknowns` 位；
  `Unknown` 分配（如需要）并置 `unknowns` 位、清 `ones` 位；
- `trySet`：`i < len` 才返回 `some (setAt ...)`，否则 `none`；
- 写后读：`get_setAt_self` / `get?_setAt_self` 证有效位写入后读出为写入值；
- 良构保持：`setAt_wellFormed` / `trySet_wellFormed` 证两条字列表长度不变；
- 惰性分配与纯二值保持：`setAt_unknown_unknowns_isSome` /
  `setAt_known_unknowns_none`。

边界：`setAt` 返回新 `HeapVec`，不建模 `&mut self` 的别名 / 借用 / 写回时序；
不建模 `Vec` 容量、扩容、`push` / `truncate` 与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneHeap
import Init.Omega

namespace TriPlane
namespace HeapVec

/-- 字列表是否全零。 -/
def allZero (p : WordVec) : Bool :=
  p.all (fun w => decide (w = 0))

/-- 写已知值后把全零未知平面折回 `None`（对应 `cleared_last_unknown`）。 -/
def normalizeUnknowns (p : WordVec) : Option WordVec :=
  if allZero p then none else some p

/-- 清掉某字的某一位；原 `unknowns = none` 时保持 `none`。 -/
def clearUnknowns (h : HeapVec) (w : Nat) (m : Word64) : Option WordVec :=
  match h.unknowns with
  | none => none
  | some p =>
      let p' := p.set w (heapWordAt p w &&& ~~~m)
      normalizeUnknowns p'

/-- 首次写 `Unknown` 时按 `ones.length` 分配全零字列表。 -/
def ensureUnknowns (h : HeapVec) : WordVec :=
  match h.unknowns with
  | none => List.replicate h.ones.length 0
  | some p => p

/-- 纯函数写入：对应 `try_set` 的 `ones` / `unknowns` 字级更新。 -/
def setAt (h : HeapVec) (i : Nat) (x : Ternary) : HeapVec :=
  let w := i / 64
  let m := WordBits.withBit i
  match x with
  | .False =>
      { h with
        ones := h.ones.set w (heapWordAt h.ones w &&& ~~~m)
        unknowns := clearUnknowns h w m }
  | .True =>
      { h with
        ones := h.ones.set w (heapWordAt h.ones w ||| m)
        unknowns := clearUnknowns h w m }
  | .Unknown =>
      let base := ensureUnknowns h
      { h with
        ones := h.ones.set w (heapWordAt h.ones w &&& ~~~m)
        unknowns := some (base.set w (heapWordAt base w ||| m)) }

/-- 越界检查版写入：`i < len` 才返回新堆布局。 -/
def trySet (h : HeapVec) (i : Nat) (x : Ternary) : Option HeapVec :=
  if i < h.len then some (setAt h i x) else none

theorem trySet_of_lt (h : HeapVec) (i : Nat) (x : Ternary) (hi : i < h.len) :
    h.trySet i x = some (h.setAt i x) := by
  simp [trySet, hi]

theorem trySet_of_ge (h : HeapVec) (i : Nat) (x : Ternary) (hi : h.len ≤ i) :
    h.trySet i x = none := by
  simp [trySet, Nat.not_lt_of_ge hi]

theorem wordIndex_lt_wordCount (len i : Nat) (hi : i < len) :
    i / 64 < wordCount len := by
  simpa [wordCount] using (show i / 64 < (len + 63) / 64 from by omega)

theorem wordIndex_lt_ones (h : HeapVec) (hw : h.WellFormed) (i : Nat) (hi : i < h.len) :
    i / 64 < h.ones.length := by
  simpa [hw.1] using wordIndex_lt_wordCount h.len i hi

theorem wordIndex_lt_unknown (h : HeapVec) (hw : h.WellFormed) (i : Nat)
    (hi : i < h.len) (p : WordVec) (hu : h.unknowns = some p) :
    i / 64 < p.length := by
  simpa [hw.2 p hu] using wordIndex_lt_wordCount h.len i hi

theorem heapBitAt_set_self (p : WordVec) (i : Nat) (hw : i / 64 < p.length)
    (a : Word64) :
    heapBitAt (p.set (i / 64) a) i = a.getLsbD (i % 64) := by
  unfold heapBitAt
  rw [List.getElem?_set_self hw]

theorem heapBitAt_set_ne (p : WordVec) (i w : Nat) (a : Word64)
    (hne : i / 64 ≠ w) :
    heapBitAt (p.set w a) i = heapBitAt p i := by
  unfold heapBitAt
  rw [List.getElem?_set_ne (Ne.symm hne)]

theorem optionBit_normalize (p : WordVec) (i : Nat)
    (hfalse : heapBitAt p i = false) :
    TriPlane.HeapVec.optionBit (normalizeUnknowns p) i = false := by
  unfold normalizeUnknowns TriPlane.HeapVec.optionBit
  by_cases hz : allZero p = true
  · simp [hz]
  · simp [hz]
    simpa using hfalse

theorem withBit_get (i : Nat) :
    (WordBits.withBit i).getLsbD (i % 64) = true := by
  simpa using WordBits.withBit_getLsbD_of_lt i (i % 64) (Nat.mod_lt i (by decide))

theorem onesBit_setAt_false (h : HeapVec) (i : Nat) (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i .False).onesBit i = false := by
  have hwlt := h.wordIndex_lt_ones hw i hi
  have hbit := withBit_get i
  dsimp [setAt, onesBit]
  rw [heapBitAt_set_self h.ones i hwlt]
  simp [BitVec.getLsbD_and, BitVec.getLsbD_not, hbit]

theorem onesBit_setAt_true (h : HeapVec) (i : Nat) (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i .True).onesBit i = true := by
  have hwlt := h.wordIndex_lt_ones hw i hi
  have hbit := withBit_get i
  dsimp [setAt, onesBit]
  rw [heapBitAt_set_self h.ones i hwlt]
  simp [BitVec.getLsbD_or, hbit]

theorem onesBit_setAt_unknown (h : HeapVec) (i : Nat) (hw : h.WellFormed)
    (hi : i < h.len) :
    (h.setAt i .Unknown).onesBit i = false := by
  have hwlt := h.wordIndex_lt_ones hw i hi
  have hbit := withBit_get i
  dsimp [setAt, onesBit]
  rw [heapBitAt_set_self h.ones i hwlt]
  simp [BitVec.getLsbD_and, BitVec.getLsbD_not, hbit]

theorem unknownBit_clearUnknowns (h : HeapVec) (i : Nat) (hw : h.WellFormed)
    (hi : i < h.len) :
    TriPlane.HeapVec.optionBit (clearUnknowns h (i / 64) (WordBits.withBit i)) i = false := by
  cases hu : h.unknowns with
  | none =>
      simp [clearUnknowns, hu, TriPlane.HeapVec.optionBit]
  | some p =>
      have hp_lt := h.wordIndex_lt_unknown hw i hi p hu
      have hfalse :
          heapBitAt (p.set (i / 64) (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) i =
            false := by
        rw [heapBitAt_set_self p i hp_lt]
        simp [BitVec.getLsbD_and, BitVec.getLsbD_not, withBit_get i]
      simp only [clearUnknowns, hu]
      exact optionBit_normalize
        (p.set (i / 64) (heapWordAt p (i / 64) &&& ~~~WordBits.withBit i)) i hfalse

theorem unknownBit_setAt_known (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hx : x ≠ .Unknown) :
    (h.setAt i x).unknownBit i = false := by
  cases x with
  | False =>
      dsimp [setAt, unknownBit]
      exact unknownBit_clearUnknowns h i hw hi
  | True =>
      dsimp [setAt, unknownBit]
      exact unknownBit_clearUnknowns h i hw hi
  | Unknown => contradiction

theorem unknownBit_setAt_unknown (h : HeapVec) (i : Nat) (hw : h.WellFormed)
    (hi : i < h.len) :
    (h.setAt i .Unknown).unknownBit i = true := by
  have hbit := withBit_get i
  have hwlt := h.wordIndex_lt_ones hw i hi
  cases hu : h.unknowns with
  | none =>
      simp only [setAt, unknownBit, ensureUnknowns, TriPlane.HeapVec.optionBit, hu]
      change heapBitAt
        ((List.replicate h.ones.length 0).set (i / 64)
          (heapWordAt (List.replicate h.ones.length 0) (i / 64) ||| WordBits.withBit i)) i =
        true
      rw [heapBitAt_set_self (List.replicate h.ones.length 0) i (by simpa using hwlt)]
      simp [BitVec.getLsbD_or, hbit]
  | some p =>
      have hp_lt := h.wordIndex_lt_unknown hw i hi p hu
      simp only [setAt, unknownBit, ensureUnknowns, TriPlane.HeapVec.optionBit, hu]
      change heapBitAt
        (p.set (i / 64) (heapWordAt p (i / 64) ||| WordBits.withBit i)) i = true
      rw [heapBitAt_set_self p i hp_lt]
      simp [BitVec.getLsbD_or, hbit]

theorem setAt_len (h : HeapVec) (i : Nat) (x : Ternary) :
    (h.setAt i x).len = h.len := by
  cases x with
  | False => simp [setAt]
  | True => simp [setAt]
  | Unknown => simp [setAt]

theorem get_setAt_self (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i x).get i = x := by
  cases x with
  | False =>
      have hone := h.onesBit_setAt_false i hw hi
      have hunk := h.unknownBit_setAt_known i .False hw hi (by decide)
      simp [HeapVec.get, hone, hunk]
  | True =>
      have hone := h.onesBit_setAt_true i hw hi
      have hunk := h.unknownBit_setAt_known i .True hw hi (by decide)
      simp [HeapVec.get, hone, hunk]
  | Unknown =>
      have hunk := h.unknownBit_setAt_unknown i hw hi
      simp [HeapVec.get, hunk]

theorem get?_setAt_self (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    (h.setAt i x).get? i = some x := by
  have hlen : (h.setAt i x).len = h.len := h.setAt_len i x
  simp [HeapVec.get?, hlen, hi, h.get_setAt_self i x hw hi]

theorem setAt_unknown_unknowns_isSome (h : HeapVec) (i : Nat) :
    (h.setAt i .Unknown).unknowns.isSome = true := by
  simp [setAt]

theorem setAt_known_unknowns_none (h : HeapVec) (i : Nat) (x : Ternary)
    (hx : x ≠ .Unknown) (hu : h.unknowns = none) :
    (h.setAt i x).unknowns = none := by
  cases x with
  | False => simp [setAt, clearUnknowns, hu]
  | True => simp [setAt, clearUnknowns, hu]
  | Unknown => contradiction

theorem normalizeUnknowns_length (p : WordVec) (q : WordVec)
    (hq : normalizeUnknowns p = some q) : q.length = p.length := by
  unfold normalizeUnknowns at hq
  by_cases hz : allZero p = true
  · simp [hz] at hq
  · simp [hz] at hq
    cases hq
    rfl

theorem clearUnknowns_length (h : HeapVec) (hw : h.WellFormed) (w : Nat) (m : Word64)
    (p : WordVec) (hp : clearUnknowns h w m = some p) :
    p.length = wordCount h.len := by
  cases hu : h.unknowns with
  | none =>
      simp [clearUnknowns, hu] at hp
  | some q =>
      have hq_len : q.length = wordCount h.len := hw.2 q hu
      let q' := q.set w (heapWordAt q w &&& ~~~m)
      have hq' : normalizeUnknowns q' = some p := by
        simpa [clearUnknowns, hu] using hp
      have hp_len : p.length = q'.length := normalizeUnknowns_length q' p hq'
      have hq'_len : q'.length = q.length := List.length_set
      exact hp_len.trans (hq'_len.trans hq_len)

theorem ensureUnknowns_length (h : HeapVec) (hw : h.WellFormed) :
    h.ensureUnknowns.length = h.ones.length := by
  cases hu : h.unknowns with
  | none =>
      simp [ensureUnknowns, hu, List.length_replicate]
  | some p =>
      simp [ensureUnknowns, hu]
      rw [hw.2 p hu, hw.1]

theorem setAt_ones_length (h : HeapVec) (i : Nat) (x : Ternary) :
    (h.setAt i x).ones.length = h.ones.length := by
  cases x with
  | False => simp [setAt, List.length_set]
  | True => simp [setAt, List.length_set]
  | Unknown => simp [setAt, List.length_set]

theorem setAt_unknowns_length (h : HeapVec) (i : Nat) (x : Ternary)
    (hw : h.WellFormed) (p : WordVec) (hp : (h.setAt i x).unknowns = some p) :
    p.length = wordCount h.len := by
  cases x with
  | False =>
      dsimp [setAt] at hp
      exact clearUnknowns_length h hw (i / 64) (WordBits.withBit i) p hp
  | True =>
      dsimp [setAt] at hp
      exact clearUnknowns_length h hw (i / 64) (WordBits.withBit i) p hp
  | Unknown =>
      dsimp [setAt] at hp
      have hlen := h.ensureUnknowns_length hw
      cases hp
      simp [List.length_set, hlen, hw.1]

theorem setAt_wellFormed (h : HeapVec) (i : Nat) (x : Ternary) (hw : h.WellFormed) :
    (h.setAt i x).WellFormed := by
  refine ⟨?_, ?_⟩
  · rw [h.setAt_ones_length i x, hw.1, h.setAt_len i x]
  · intro p hp
    rw [h.setAt_len i x]
    exact h.setAt_unknowns_length i x hw p hp

theorem trySet_wellFormed (h : HeapVec) (i : Nat) (x : Ternary) (hw : h.WellFormed) :
    ∀ p, h.trySet i x = some p → p.WellFormed := by
  intro p hp
  by_cases hi : i < h.len
  · simp [trySet, hi] at hp
    rw [← hp]
    exact h.setAt_wellFormed i x hw
  · simp [trySet, hi] at hp

end HeapVec
end TriPlane

-- @proof-triple positive: clearUnknowns_length
-- @proof-triple negative: setAt_known_unknowns_none
-- @proof-triple hardened: setAt_wellFormed
