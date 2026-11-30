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
- `WordBits.packSlice`：把 `WordSlice` 的两条 lane 平面打包成两个 `u64`。

已证：打包后逐位读出等于原 lane、`from_binary` 的逐位读出、
`packSlice` 与 `WordSlice.lane` 的读出等价、lane 逐点相等则 `u64` 结构相等，
以及 `wordAt` 打包后与全局 `get` 的读出等价。

边界：用 `BitVec 64` 替代 `u64`，不建模 `Vec<u64>` 堆布局、`u64` 位运算
指令、`count_ones` / `leading_zeros` 等 intrinsic。
-/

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
