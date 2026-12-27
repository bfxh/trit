/-
trit-formal / TriPlaneWord.lean

**`u64` 字打包层**：对应 `crates/trit-core/src/bits.rs` 的
`BitPlane(u64)` / `TriBit { ones, unknowns }` 与 `bulk.rs::TriVec::word()`。

`TriPlaneAccess` 已把 `word()` 抽象成 `WordSlice`（两条 `Fin 64 → Bool`
lane 平面），但没有建模 Rust 的 `u64` 字段。本文件补这层：

- `Word64 = BitVec 64`：`u64` 的形式化替身；
- `pack f`：把 64 个 lane 布尔打包成一个 `BitVec 64`（`ofBoolListLE`）；
- `WordBits { ones, unknowns }`：对应 `TriBit` 的两个 `u64` 字段；
- `WordBits.get`：按位取三值（unknown 优先，其次 true，最后 false）；
- `WordBits.fromBinary`：对应 `TriBit::from_binary`，`unknowns = 0`；
- `WordBits.crispOnes` / `crispZeros`：确定真 / 确定假平面；
- `WordBits.not` / `andLattice` / `orLattice` / `poisonAnd` / `poisonOr`：
  对应 `TriBit::not` / `and_lattice` / `or_lattice` / `poison_and` / `poison_or`
  的 `u64` 位运算版本；
- `WordBits.isBinary` / `asBinary?`：对应 `TriBit::is_binary` / `as_binary`；
- `WordBits.ofConstant`：对应 `TriBit::FALSE` / `TRUE` / `UNKNOWN` / `constant`；
- `WordBits.checkedGet` / `getWrapped` / `planeBit` / `checkedPlaneBit`：
  对应 `TriBit::get` / `checked_get` 与 `BitPlane::bit` / `checked_bit`
  的环绕 / 越界语义；
- `WordBits.withBit` / `checkedWithBit`：对应 `BitPlane::with_bit` /
  `checked_with_bit` 的单比特构造，`1u64 << (bit % 64)` 用 `BitVec.twoPow` 表达；
- `WordBits.packSlice`：把 `WordSlice` 的两条 lane 平面打包成两个 `u64`。

已证：打包后逐位读出等于原 lane、`from_binary` 的逐位读出、
`packSlice` 与 `WordSlice.lane` 的读出等价、lane 逐点相等则 `u64` 结构相等，
`wordAt` 打包后与全局 `get` 的读出等价，`not` / K3 与 B3 的
`and` / `or` 在字级逐位读出与 `TriBit` 语义一致，常量字、越界 `none`、
`bit % 64` 环绕读出，以及 `with_bit` 只在目标位为真、`bit % 64` 环绕与
`checked_with_bit` 的 `some` / `none` 分支。

边界：用 `BitVec 64` 替代 `u64`，位运算按纯函数 `&&&` / `|||` / `~~~`
建模；不建模 `u64` 的算术移位 / 溢出、`count_ones` 等 intrinsic，
也不建模 `Vec<u64>` 堆布局。
-/

import Init.Data.List.OfFn
import Init.Data.BitVec.Lemmas
import TritFormal.TriPlaneAccess

namespace TriPlane

/-- `u64` 的形式化替身。 -/
abbrev Word64 := BitVec 64

/-- 把 64 个 lane 布尔打包成一个 `u64`：低位在前（`ofBoolListLE`）。 -/
def pack (f : Fin 64 → Bool) : Word64 :=
  BitVec.cast (by simp) (BitVec.ofBoolListLE (List.ofFn f))

/-- 打包后第 `j` 位读出等于原 lane。 -/
theorem pack_getLsbD (f : Fin 64 → Bool) (j : Nat) (hj : j < 64) :
    (pack f).getLsbD j = f ⟨j, hj⟩ := by
  rw [pack, BitVec.getLsbD_cast, BitVec.getLsbD_ofBoolListLE,
    List.getD_eq_getElem?_getD, List.getElem?_ofFn]
  simp [hj]

/-- `getElem` 形式的打包读出。 -/
theorem pack_getElem (f : Fin 64 → Bool) (j : Nat) (hj : j < 64) :
    (pack f)[j] = f ⟨j, hj⟩ := by
  rw [← BitVec.getLsbD_eq_getElem hj]
  exact pack_getLsbD f j hj

/-- 对应 `bits.rs::TriBit` 的两个 `u64` 字段。 -/
structure WordBits where
  /-- 真平面。 -/
  ones : Word64
  /-- 未知平面。 -/
  unknowns : Word64

namespace WordBits

/-- 按位取三值：未知优先，其次真，最后假。 -/
def get (w : WordBits) (j : Nat) : Ternary :=
  if w.unknowns.getLsbD j then .Unknown
  else if w.ones.getLsbD j then .True else .False

/-- 对应 `TriBit::from_binary`：`ones` 就是输入位，`unknowns = 0`。 -/
def fromBinary (ones : Word64) : WordBits :=
  { ones := ones, unknowns := 0 }

/-- `from_binary` 的逐位读出。 -/
theorem get_fromBinary (ones : Word64) (j : Nat) :
    (fromBinary ones).get j = if ones.getLsbD j then .True else .False := by
  simp [fromBinary, get]
  rfl

/-! ## 位运算 -/

/-- 确定真：`ones ∧ ¬unknowns`（`crisp_ones`）。 -/
def crispOnes (w : WordBits) : Word64 := w.ones &&& ~~~w.unknowns

/-- 确定假：`¬ones ∧ ¬unknowns`（`crisp_zeros`）。 -/
def crispZeros (w : WordBits) : Word64 := ~~~w.ones &&& ~~~w.unknowns

theorem crispOnes_getLsbD (w : WordBits) (j : Nat) (hj : j < 64) :
    (crispOnes w).getLsbD j = (w.ones.getLsbD j && !w.unknowns.getLsbD j) := by
  simp [crispOnes, hj]

theorem crispZeros_getLsbD (w : WordBits) (j : Nat) (hj : j < 64) :
    (crispZeros w).getLsbD j = (!w.ones.getLsbD j && !w.unknowns.getLsbD j) := by
  simp [crispZeros, hj]

/-- 按位取反：`¬X = X`，`ones` 改成确定假平面，`unknowns` 不变。 -/
def not (w : WordBits) : WordBits :=
  { ones := crispZeros w, unknowns := w.unknowns }

theorem get_not (w : WordBits) (j : Fin 64) :
    (not w).get j.val = Ternary.knot (w.get j.val) := by
  cases hu : w.unknowns[j.val] <;> cases ho : w.ones[j.val] <;>
    simp [not, get, crispZeros, Ternary.knot,
      BitVec.getElem_and j.isLt, BitVec.getElem_not j.isLt, hu, ho]

/-- 按位与：格序 min（K3 / Ł3）。 -/
def andLattice (a b : WordBits) : WordBits :=
  { ones := a.crispOnes &&& b.crispOnes
    unknowns := ~~~(a.crispZeros ||| b.crispZeros) &&& ~~~(a.crispOnes &&& b.crispOnes) }

/-- 按位或：格序 max（K3 / Ł3）。 -/
def orLattice (a b : WordBits) : WordBits :=
  { ones := a.crispOnes ||| b.crispOnes
    unknowns := ~~~(a.crispOnes ||| b.crispOnes) &&& ~~~(a.crispZeros &&& b.crispZeros) }

/-- Bochvar 毒值与：任一未知即未知，否则二值与。 -/
def poisonAnd (a b : WordBits) : WordBits :=
  { ones := a.crispOnes &&& b.crispOnes
    unknowns := a.unknowns ||| b.unknowns }

/-- Bochvar 毒值或：任一未知即未知，否则二值或，并扣掉未知位。 -/
def poisonOr (a b : WordBits) : WordBits :=
  { ones := (a.crispOnes ||| b.crispOnes) &&& ~~~(a.unknowns ||| b.unknowns)
    unknowns := a.unknowns ||| b.unknowns }

/-- 是否为纯二值（`TriBit::is_binary`）。 -/
def isBinary (w : WordBits) : Bool := w.unknowns = 0

/-- 若是纯二值，取出 `ones` 平面（`TriBit::as_binary`）。 -/
def asBinary? (w : WordBits) : Option Word64 :=
  if w.unknowns = 0 then some w.ones else none

theorem isBinary_iff (w : WordBits) : w.isBinary = true ↔ w.unknowns = 0 := by
  simp [isBinary]

theorem isBinary_fromBinary (ones : Word64) : (fromBinary ones).isBinary = true := by
  simp [fromBinary, isBinary]

theorem isBinary_not (w : WordBits) : (not w).isBinary = w.isBinary := by
  simp [not, isBinary]
  rfl

theorem asBinary?_fromBinary (ones : Word64) : (fromBinary ones).asBinary? = some ones := by
  simp [fromBinary, asBinary?]

/-! ## 常量与环绕索引 -/

/-- 全 1 的 64 位字。 -/
def allOnes : Word64 := ~~~(0#64)

theorem allOnes_eq_not_zero : allOnes = ~~~(0#64) := rfl

theorem allOnes_getElem (j : Nat) (hj : j < 64) : allOnes[j] = true := by
  change (BitVec.allOnes 64)[j] = true
  rw [BitVec.getElem_allOnes]

/-- 三值常量字，对应 `TriBit::FALSE` / `TRUE` / `UNKNOWN` / `constant`。 -/
def ofConstant : Ternary → WordBits
  | .False => { ones := 0, unknowns := 0 }
  | .True => { ones := allOnes, unknowns := 0 }
  | .Unknown => { ones := 0, unknowns := allOnes }

theorem get_ofConstant (c : Ternary) (j : Fin 64) :
    (ofConstant c).get j.val = c := by
  cases c <;> simp [ofConstant, get, allOnes_getElem j.val j.isLt, BitVec.getElem_zero j.isLt]

/-- 对应 `TriBit::checked_get`：`bit < 64` 返回 `some`，否则 `none`。 -/
def checkedGet (w : WordBits) (j : Nat) : Option Ternary :=
  if j < 64 then some (w.get j) else none

theorem checkedGet_of_lt (w : WordBits) (j : Nat) (hj : j < 64) :
    w.checkedGet j = some (w.get j) := by
  simp [checkedGet, hj]

theorem checkedGet_of_ge (w : WordBits) (j : Nat) (hj : 64 ≤ j) :
    w.checkedGet j = none := by
  simp [checkedGet, Nat.not_lt_of_ge hj]

/-- 对应 `TriBit::get` 的环绕语义：位号按 `j % 64` 取模。 -/
def getWrapped (w : WordBits) (j : Nat) : Ternary :=
  w.get (j % 64)

theorem getWrapped_of_lt (w : WordBits) (j : Nat) (hj : j < 64) :
    w.getWrapped j = w.get j := by
  simp [getWrapped, Nat.mod_eq_of_lt hj]

/-- 对应 `BitPlane::bit` 的环绕语义。 -/
def planeBit (p : Word64) (j : Nat) : Bool :=
  p.getLsbD (j % 64)

/-- 对应 `BitPlane::checked_bit`。 -/
def checkedPlaneBit (p : Word64) (j : Nat) : Option Bool :=
  if j < 64 then some (p.getLsbD j) else none

theorem planeBit_of_lt (p : Word64) (j : Nat) (hj : j < 64) :
    planeBit p j = p.getLsbD j := by
  simp [planeBit, Nat.mod_eq_of_lt hj]

theorem checkedPlaneBit_of_lt (p : Word64) (j : Nat) (hj : j < 64) :
    checkedPlaneBit p j = some (p.getLsbD j) := by
  simp [checkedPlaneBit, hj]

theorem checkedPlaneBit_of_ge (p : Word64) (j : Nat) (hj : 64 ≤ j) :
    checkedPlaneBit p j = none := by
  simp [checkedPlaneBit, Nat.not_lt_of_ge hj]

theorem get_andLattice (a b : WordBits) (j : Fin 64) :
    (andLattice a b).get j.val = K3.kand (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [andLattice, get, crispOnes, crispZeros, K3.kand,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt,
      hau, hao, hbu, hbo]

theorem get_orLattice (a b : WordBits) (j : Fin 64) :
    (orLattice a b).get j.val = K3.kor (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [orLattice, get, crispOnes, crispZeros, K3.kor,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt,
      hau, hao, hbu, hbo]

theorem get_poisonAnd (a b : WordBits) (j : Fin 64) :
    (poisonAnd a b).get j.val = B3.band (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [poisonAnd, get, crispOnes, B3.band,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt,
      hau, hao, hbu, hbo]

theorem get_poisonOr (a b : WordBits) (j : Fin 64) :
    (poisonOr a b).get j.val = B3.bor (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [poisonOr, get, crispOnes, B3.bor,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt,
      hau, hao, hbu, hbo]

/-- 把 `WordSlice` 的两条 lane 平面打包成 `TriBit` 的两个 `u64` 字段。 -/
def packSlice (s : WordSlice) : WordBits :=
  { ones := pack s.ones, unknowns := pack s.unknowns }

/-- 打包后的逐位读出等于原 `WordSlice` lane 的 `TriBit.get`。 -/
theorem packSlice_get (s : WordSlice) (j : Fin 64) :
    (packSlice s).get j.val = (s.lane j).get := by
  cases hu : s.unknowns j <;> cases ho : s.ones j <;>
    simp [packSlice, get, WordSlice.lane, TriBit.TriBit.get, hu, ho,
      pack_getElem s.unknowns j.val j.isLt, pack_getElem s.ones j.val j.isLt]

/-- lane 逐点相等 → 打包后的 `ones` 结构相等。 -/
theorem packSlice_ones_eq (a b : WordSlice) (h : ∀ j, a.ones j = b.ones j) :
    (packSlice a).ones = (packSlice b).ones := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  change (pack a.ones).getLsbD i = (pack b.ones).getLsbD i
  rw [pack_getLsbD a.ones i hi, pack_getLsbD b.ones i hi, h ⟨i, hi⟩]

/-- lane 逐点相等 → 打包后的 `unknowns` 结构相等。 -/
theorem packSlice_unknowns_eq (a b : WordSlice) (h : ∀ j, a.unknowns j = b.unknowns j) :
    (packSlice a).unknowns = (packSlice b).unknowns := by
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  change (pack a.unknowns).getLsbD i = (pack b.unknowns).getLsbD i
  rw [pack_getLsbD a.unknowns i hi, pack_getLsbD b.unknowns i hi, h ⟨i, hi⟩]

/-- 两条 lane 平面都逐点相等 → `packSlice` 结构相等。 -/
theorem packSlice_eq (a b : WordSlice)
    (hones : ∀ j, a.ones j = b.ones j)
    (hunknowns : ∀ j, a.unknowns j = b.unknowns j) :
    packSlice a = packSlice b := by
  have h1 := packSlice_ones_eq a b hones
  have h2 := packSlice_unknowns_eq a b hunknowns
  simp only [packSlice] at h1 h2 ⊢
  rw [h1, h2]

/-- `wordAt` 打包后的第 `j` 位读出等于全局 `get (w*64+j)`。 -/
theorem wordAt_pack_get (v : Packed) (w : Nat) (h : w < wordCount v.len)
    (j : Fin 64) :
    (packSlice (wordAt v w h)).get j.val = v.get (w * 64 + j.val) := by
  rw [packSlice_get]
  exact lane_get v w h j

/-- `from_binary` 与打包组合：逐位读出就是原 lane 的 `True` / `False`。 -/
theorem fromBinary_pack_get (f : Fin 64 → Bool) (j : Fin 64) :
    (fromBinary (pack f)).get j.val = if f j then .True else .False := by
  rw [get_fromBinary, pack_getLsbD f j.val j.isLt]

/-- 构造仅第 `bit % 64` 位为 1 的 `u64` 平面（Rust `BitPlane::with_bit`）。 -/
def withBit (bit : Nat) : Word64 :=
  BitVec.twoPow 64 (bit % 64)

/-- `with_bit` 的越界检查版本：`bit < 64` 才返回平面。 -/
def checkedWithBit (bit : Nat) : Option Word64 :=
  if bit < 64 then some (withBit bit) else none

theorem withBit_getLsbD (bit j : Nat) :
    (withBit bit).getLsbD (j % 64) = decide (j % 64 = bit % 64) := by
  rw [withBit, BitVec.getLsbD_twoPow]
  have hltb : bit % 64 < 64 := Nat.mod_lt bit (by decide)
  simp [hltb, eq_comm]

theorem withBit_getLsbD_of_lt (bit j : Nat) (hj : j < 64) :
    (withBit bit).getLsbD j = decide (j = bit % 64) := by
  simpa [Nat.mod_eq_of_lt hj] using withBit_getLsbD bit j

theorem planeBit_withBit (bit j : Nat) :
    planeBit (withBit bit) j = decide (j % 64 = bit % 64) := by
  exact withBit_getLsbD bit j

theorem withBit_mod (bit : Nat) : withBit (bit % 64) = withBit bit := by
  simp [withBit]

theorem checkedWithBit_of_lt (bit : Nat) (h : bit < 64) :
    checkedWithBit bit = some (withBit bit) := by
  simp [checkedWithBit, h]

theorem checkedWithBit_of_ge (bit : Nat) (h : 64 ≤ bit) :
    checkedWithBit bit = none := by
  simp [checkedWithBit, Nat.not_lt_of_ge h]

/-! ## 示例 -/

/-- 全 `false` 的 64 lane 打包为 `0`。 -/
example : pack (fun _ => false) = 0#64 := by
  native_decide

/-- 全 `true` 的 64 lane 打包为全 1。 -/
example : pack (fun _ => true) = ~~~(0#64) := by
  native_decide

/-- `from_binary` 的逐位读出：0 号位为真。 -/
example : (fromBinary (1#64)).get 0 = Ternary.True := by
  native_decide

end WordBits
end TriPlane

-- @proof-triple positive: allOnes_eq_not_zero
-- @proof-triple negative: get_fromBinary
-- @proof-triple hardened: checkedGet_of_lt
