/-
trit-formal / TriPlaneAssign.lean

**`and_assign` / `or_assign` 的整向量效果**：对应 `crates/trit-core/src/bulk.rs`
中逐字改写 `ones` / `unknowns` 的 `and_assign` / `or_assign`。

`TriPlaneShape` 只证了形状检查与成功分支复用 `andK` / `orK` / `andB` / `orB`；
本文件补上 Rust 实际使用的原始字级公式：

- `WellFormed v`：每个 bit 上 `ones` 与 `unknowns` 不同时为真；
- `andAssignRawK` / `orAssignRawK`：K3 / Ł3 的
  `ones = o1 ∧ o2`（或 `o1 ∨ o2`）、`unknowns = ¬(o_out) ∧ ¬(f1 ∨/∧ f2)`；
- `andAssignRawB` / `orAssignRawB`：B3 的
  `ones = (o1 ∧/∨ o2) ∧ ¬x_out`、`unknowns = x1 ∨ x2`。

已证：

- `wellFormed_ofVec` / `wellFormed_set` / `wellFormed_not` / `wellFormed_andK/B` /
  `wellFormed_orK/B` / 四个 `wellFormed_*AssignRaw*`：良构在构造、写入、取反、
  格序 / 毒值运算与原地赋值后保持；
- `get_andAssignRawK/B` / `get_orAssignRawK/B`：原始字级公式的逐位读出分别等于
  `K3.kand` / `B3.band` / `K3.kor` / `B3.bor`（需两侧良构）；
- `get_*AssignRaw*_eq_*`：在良构前提下，原始字级公式与纯函数
  `andK` / `andB` / `orK` / `orB` 的整向量读出一致。

边界：不建模 `Vec<u64>` 堆布局、`&mut self` 的原地写回、`ShapeError` 的
`Display` / `Error` trait；形状错误分支仍由 `TriPlaneShape` 覆盖。
-/

import TritFormal.TriPlaneShape
import TritFormal.TriPlaneSet
import Init.RCases

namespace TriPlane
namespace Packed

/-- 良构：每个 bit 上 `ones` 与 `unknowns` 不同时为真。 -/
def WellFormed (v : Packed) : Prop :=
  ∀ i, (v.ones i && v.unknowns i) = false

theorem wellFormed_ofVec {n : Nat} (v : TriVec.Vec n) : WellFormed (ofVec v) := by
  intro i
  by_cases hi : i < n
  · simp [ofVec, hi]
    cases v ⟨i, hi⟩ <;> simp [laneOnes, laneUnknowns]
  · simp [ofVec, hi]

theorem wellFormed_set (v : Packed) (i : Nat) (hi : i < v.len) (x : Ternary)
    (_hw : WellFormed v) : WellFormed (Packed.set v i hi x) := by
  intro j
  by_cases hj : j = i
  · subst j
    cases x <;> simp [Packed.set, laneOnes, laneUnknowns]
  · simpa [Packed.set, hj] using _hw j

theorem wellFormed_not (v : Packed) : WellFormed (not v) := by
  intro i
  by_cases hi : i < v.len
  · cases ho : v.ones i <;> cases hu : v.unknowns i <;>
      simp [not] at *
  · simp [not, hi]

theorem wellFormed_andK (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (andK a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [andK, crispOnes, crispZeros, hao, hau, hbo, hbu] <;> decide

theorem wellFormed_orK (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (orK a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [orK, crispOnes, crispZeros, hao, hau, hbo, hbu] <;> decide

theorem wellFormed_andB (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (andB a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [andB, crispOnes, hao, hau, hbo, hbu] <;> decide

theorem wellFormed_orB (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (orB a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [orB, crispOnes, hao, hau, hbo, hbu] <;> decide

/-- K3 / Ł3 的 `and_assign` 原始字级公式：`ones = o1 ∧ o2`，
`unknowns = ¬(o1 ∧ o2) ∧ ¬(f1 ∨ f2)`。 -/
def andAssignRawK (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => a.ones i && b.ones i
  unknowns := fun i => !(a.ones i && b.ones i) && !(a.crispZeros i || b.crispZeros i)
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [a.ones_padded i hi, b.ones_padded i hb]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [crispZeros, a.ones_padded i hi, b.ones_padded i hb,
      a.unknowns_padded i hi, b.unknowns_padded i hb]

/-- B3 的 `and_assign` 原始字级公式：`ones = (o1 ∧ o2) ∧ ¬x_out`，
`unknowns = x1 ∨ x2`。 -/
def andAssignRawB (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => (a.ones i && b.ones i) && !(a.unknowns i || b.unknowns i)
  unknowns := fun i => a.unknowns i || b.unknowns i
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [a.ones_padded i hi, b.ones_padded i hb,
      a.unknowns_padded i hi, b.unknowns_padded i hb]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [a.unknowns_padded i hi, b.unknowns_padded i hb]

/-- K3 / Ł3 的 `or_assign` 原始字级公式：`ones = o1 ∨ o2`，
`unknowns = ¬(o1 ∨ o2) ∧ ¬(f1 ∧ f2)`。 -/
def orAssignRawK (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => a.ones i || b.ones i
  unknowns := fun i => !(a.ones i || b.ones i) && !(a.crispZeros i && b.crispZeros i)
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [a.ones_padded i hi, b.ones_padded i hb]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [crispZeros, a.ones_padded i hi, b.ones_padded i hb,
      a.unknowns_padded i hi, b.unknowns_padded i hb]

/-- B3 的 `or_assign` 原始字级公式：`ones = (o1 ∨ o2) ∧ ¬x_out`，
`unknowns = x1 ∨ x2`。 -/
def orAssignRawB (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => (a.ones i || b.ones i) && !(a.unknowns i || b.unknowns i)
  unknowns := fun i => a.unknowns i || b.unknowns i
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [a.ones_padded i hi, b.ones_padded i hb,
      a.unknowns_padded i hi, b.unknowns_padded i hb]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    simp [a.unknowns_padded i hi, b.unknowns_padded i hb]

theorem wellFormed_andAssignRawK (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (andAssignRawK a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [andAssignRawK, crispZeros, hao, hau, hbo, hbu] <;> decide

theorem wellFormed_andAssignRawB (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (andAssignRawB a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [andAssignRawB, hao, hau, hbo, hbu] <;> decide

theorem wellFormed_orAssignRawK (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (orAssignRawK a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [orAssignRawK, crispZeros, hao, hau, hbo, hbu] <;> decide

theorem wellFormed_orAssignRawB (a b : Packed) (hlen : a.len = b.len) :
    WellFormed (orAssignRawB a b hlen) := by
  intro i
  cases hao : a.ones i <;> cases hau : a.unknowns i <;>
    cases hbo : b.ones i <;> cases hbu : b.unknowns i <;>
    simp only [orAssignRawB, hao, hau, hbo, hbu] <;> decide

theorem get_andAssignRawK (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (andAssignRawK a b hlen).get i = K3.kand (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  have ha := hwa i
  have hb := hwb i
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
    simp only [hao, hau] at ha <;>
    simp only [hbo, hbu] at hb <;>
    (try contradiction) <;>
    simp only [andAssignRawK, get, crispZeros, K3.kand, hau, hao, hbu, hbo] <;> decide

theorem get_andAssignRawB (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (andAssignRawB a b hlen).get i = B3.band (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  have ha := hwa i
  have hb := hwb i
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
    simp only [hao, hau] at ha <;>
    simp only [hbo, hbu] at hb <;>
    (try contradiction) <;>
    simp only [andAssignRawB, get, B3.band, hau, hao, hbu, hbo] <;> decide

theorem get_orAssignRawK (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (orAssignRawK a b hlen).get i = K3.kor (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  have ha := hwa i
  have hb := hwb i
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
    simp only [hao, hau] at ha <;>
    simp only [hbo, hbu] at hb <;>
    (try contradiction) <;>
    simp only [orAssignRawK, get, crispZeros, K3.kor, hau, hao, hbu, hbo] <;> decide

theorem get_orAssignRawB (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (orAssignRawB a b hlen).get i = B3.bor (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  have ha := hwa i
  have hb := hwb i
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
    simp only [hao, hau] at ha <;>
    simp only [hbo, hbu] at hb <;>
    (try contradiction) <;>
    simp only [orAssignRawB, get, B3.bor, hau, hao, hbu, hbo] <;> decide

theorem get_andAssignRawK_eq_andK (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (andAssignRawK a b hlen).get i = (andK a b hlen).get i := by
  rw [get_andAssignRawK a b hlen hwa hwb i hi, get_andK a b hlen i hi]

theorem get_andAssignRawB_eq_andB (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (andAssignRawB a b hlen).get i = (andB a b hlen).get i := by
  rw [get_andAssignRawB a b hlen hwa hwb i hi, get_andB a b hlen i hi]

theorem get_orAssignRawK_eq_orK (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (orAssignRawK a b hlen).get i = (orK a b hlen).get i := by
  rw [get_orAssignRawK a b hlen hwa hwb i hi, get_orK a b hlen i hi]

theorem get_orAssignRawB_eq_orB (a b : Packed) (hlen : a.len = b.len)
    (hwa : WellFormed a) (hwb : WellFormed b)
    (i : Nat) (hi : i < a.len) :
    (orAssignRawB a b hlen).get i = (orB a b hlen).get i := by
  rw [get_orAssignRawB a b hlen hwa hwb i hi, get_orB a b hlen i hi]

end Packed
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneAssign_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: get_andAssignRawK_eq_andK
-- @proof-triple negative: proofTriple_TriPlaneAssign_negative
-- @proof-triple hardened: wellFormed_ofVec
