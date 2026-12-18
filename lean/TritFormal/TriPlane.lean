/-
trit-formal / TriPlane.lean

**位平面打包层**：`crates/trit-core/src/bulk.rs::TriVec` 的存储模型。
Rust 用 `ones` / `unknowns` 两条 `u64` 位平面承载 64 路并行，并在构造、
`not`、`and_assign` / `or_assign` 中用 `last_mask` / `mask_of` 清掉尾部
padding。这里把每个全局 bit 位置抽成 `Nat → Bool`，用 `Packed` 携带
`len` 与两条平面，并把“`len` 之后必须为 0”写成结构不变式。

已证：尾部 padding 读出为 `False`、`get` 与单 lane 公式逐位一致、
`not` 的 mask 行为、K3/B3 的 `and` / `or` 逐位一致。这样 `TriBit`
的 64 路 lifting 不再只是“同一个公式重复 64 次”，而是带边界 mask 的
位平面模型。

对应关系：
- `Packed.len` / `ones` / `unknowns` ↔ `bulk.rs::TriVec` 字段；
- `Packed.get` ↔ `TriVec::get`（有效位内；越界错误不在本模型）；
- `Packed.not` ↔ `TriVec::not`（`!(*ones | x) & mask`）；
- `Packed.andK` / `orK` ↔ `and_assign` / `or_assign @ Kleene|Lukasiewicz`；
- `Packed.andB` / `orB` ↔ `and_assign` / `or_assign @ Bochvar`。

边界：本文件不建模 `Vec<u64>` 的分字索引、`try_from_binary` 截断/报错、
`try_set` 的 unknown 平面惰性分配与规范化，也不建模 `word()` 的
`TriBit` 结构体封装；这些仍由 `verus` 的 bulk 证明承担。
-/

import TritFormal.TriBit
import TritFormal.TriVec
import TritFormal.K3
import TritFormal.B3

namespace TriPlane

/-- 一条位平面：按全局 bit 位置索引。 -/
abbrev Plane := Nat → Bool

/-- 有效位：`i < len` 时为 1，否则为 0（`last_mask` / `mask_of` 的逐位效果）。 -/
def active (len i : Nat) : Bool :=
  if i < len then true else false

@[simp]
theorem active_lt {len i : Nat} (h : i < len) : active len i = true := by
  simp [active, h]

@[simp]
theorem active_ge {len i : Nat} (h : len ≤ i) : active len i = false := by
  simp [active, Nat.not_lt_of_ge h]

/-- 带长度和尾部零不变式的位平面向量。 -/
structure Packed where
  /-- 逻辑长度。 -/
  len : Nat
  /-- 真平面。 -/
  ones : Plane
  /-- 未知平面。 -/
  unknowns : Plane
  /-- `len` 之后的 `ones` 必须为 0（尾部 mask）。 -/
  ones_padded : ∀ i, len ≤ i → ones i = false
  /-- `len` 之后的 `unknowns` 必须为 0。 -/
  unknowns_padded : ∀ i, len ≤ i → unknowns i = false

namespace Packed

/-- 读出第 `i` 位：未知优先，其次真，最后假（`TriVec::get` 的位平面部分）。 -/
def get (v : Packed) (i : Nat) : Ternary :=
  if v.unknowns i then .Unknown
  else if v.ones i then .True
  else .False

/-- 确定真位：`ones ∧ ¬unknowns`。 -/
def crispOnes (v : Packed) (i : Nat) : Bool :=
  v.ones i && !v.unknowns i

/-- 确定假位：`¬ones ∧ ¬unknowns`。 -/
def crispZeros (v : Packed) (i : Nat) : Bool :=
  !v.ones i && !v.unknowns i

/-- 标量三值的真平面位。 -/
def laneOnes : Ternary → Bool
  | .True => true
  | .False => false
  | .Unknown => false

/-- 标量三值的未知平面位。 -/
def laneUnknowns : Ternary → Bool
  | .True => false
  | .False => false
  | .Unknown => true

/-- 把 `TriVec.Vec n` 打包成两条位平面；`len` 之外保持 0。 -/
def ofVec {n : Nat} (v : TriVec.Vec n) : Packed where
  len := n
  ones := fun i => if h : i < n then laneOnes (v ⟨i, h⟩) else false
  unknowns := fun i => if h : i < n then laneUnknowns (v ⟨i, h⟩) else false
  ones_padded := by
    intro i hi
    have hlt : ¬ i < n := Nat.not_lt_of_ge hi
    simp [hlt]
  unknowns_padded := by
    intro i hi
    have hlt : ¬ i < n := Nat.not_lt_of_ge hi
    simp [hlt]

/-- 常量向量：只在 `len` 以内置位。 -/
def constant (len : Nat) : Ternary → Packed
  | .False =>
      { len := len
        ones := fun _ => false
        unknowns := fun _ => false
        ones_padded := by intro i _; rfl
        unknowns_padded := by intro i _; rfl }
  | .Unknown =>
      { len := len
        ones := fun _ => false
        unknowns := fun i => active len i
        ones_padded := by intro i _; rfl
        unknowns_padded := by
          intro i hi
          exact active_ge (len := len) (i := i) hi }
  | .True =>
      { len := len
        ones := fun i => active len i
        unknowns := fun _ => false
        ones_padded := by
          intro i hi
          exact active_ge (len := len) (i := i) hi
        unknowns_padded := by intro i _; rfl }

/-- 原地取反的逐位版本：有效位为 `!(ones | unknowns)`，padding 保持 0。 -/
def not (v : Packed) : Packed where
  len := v.len
  ones := fun i => if i < v.len then !(v.ones i || v.unknowns i) else false
  unknowns := v.unknowns
  ones_padded := by
    intro i hi
    have hlt : ¬ i < v.len := Nat.not_lt_of_ge hi
    simp [hlt]
  unknowns_padded := v.unknowns_padded

/-- K3 / Ł3 格序与。调用方保证两个向量同长（Rust `check_shape`）。 -/
def andK (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => a.crispOnes i && b.crispOnes i
  unknowns := fun i =>
    !(a.crispZeros i || b.crispZeros i) &&
      !(a.crispOnes i && b.crispOnes i)
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha1 : a.ones i = false := a.ones_padded i hi
    have hb1 : b.ones i = false := b.ones_padded i hb
    simp [crispOnes, ha1, hb1]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha1 : a.ones i = false := a.ones_padded i hi
    have hb1 : b.ones i = false := b.ones_padded i hb
    have ha0 : a.unknowns i = false := a.unknowns_padded i hi
    have hb0 : b.unknowns i = false := b.unknowns_padded i hb
    have hza : a.crispZeros i = true := by simp [crispZeros, ha1, ha0]
    have hzb : b.crispZeros i = true := by simp [crispZeros, hb1, hb0]
    simp [hza, hzb]

/-- K3 / Ł3 格序或。调用方保证两个向量同长（Rust `check_shape`）。 -/
def orK (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => a.crispOnes i || b.crispOnes i
  unknowns := fun i =>
    !(a.crispOnes i || b.crispOnes i) &&
      !(a.crispZeros i && b.crispZeros i)
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha1 : a.ones i = false := a.ones_padded i hi
    have hb1 : b.ones i = false := b.ones_padded i hb
    simp [crispOnes, ha1, hb1]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha1 : a.ones i = false := a.ones_padded i hi
    have hb1 : b.ones i = false := b.ones_padded i hb
    have ha0 : a.unknowns i = false := a.unknowns_padded i hi
    have hb0 : b.unknowns i = false := b.unknowns_padded i hb
    have hza : a.crispZeros i = true := by simp [crispZeros, ha1, ha0]
    have hzb : b.crispZeros i = true := by simp [crispZeros, hb1, hb0]
    simp [hza, hzb]

/-- B3 毒值与。调用方保证两个向量同长（Rust `check_shape`）。 -/
def andB (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i => a.crispOnes i && b.crispOnes i
  unknowns := fun i => a.unknowns i || b.unknowns i
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha1 : a.ones i = false := a.ones_padded i hi
    have hb1 : b.ones i = false := b.ones_padded i hb
    simp [crispOnes, ha1, hb1]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha0 : a.unknowns i = false := a.unknowns_padded i hi
    have hb0 : b.unknowns i = false := b.unknowns_padded i hb
    simp [ha0, hb0]

/-- B3 毒值或。调用方保证两个向量同长（Rust `check_shape`）。 -/
def orB (a b : Packed) (_hlen : a.len = b.len) : Packed where
  len := a.len
  ones := fun i =>
    (a.crispOnes i || b.crispOnes i) && !(a.unknowns i || b.unknowns i)
  unknowns := fun i => a.unknowns i || b.unknowns i
  ones_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha1 : a.ones i = false := a.ones_padded i hi
    have hb1 : b.ones i = false := b.ones_padded i hb
    have ha0 : a.unknowns i = false := a.unknowns_padded i hi
    have hb0 : b.unknowns i = false := b.unknowns_padded i hb
    simp [crispOnes, ha1, hb1, ha0, hb0]
  unknowns_padded := by
    intro i hi
    have hb : b.len ≤ i := by simpa [_hlen] using hi
    have ha0 : a.unknowns i = false := a.unknowns_padded i hi
    have hb0 : b.unknowns i = false := b.unknowns_padded i hb
    simp [ha0, hb0]

/-! ## 尾部 padding -/

/-- 长度之后读出一律为 `False`：`last_mask` 清零后的语义。 -/
theorem get_of_padded (v : Packed) {i : Nat} (hi : v.len ≤ i) :
    v.get i = .False := by
  have ho : v.ones i = false := v.ones_padded i hi
  have hu : v.unknowns i = false := v.unknowns_padded i hi
  simp [get, ho, hu]

/-- 取反后的 padding 仍为零。 -/
theorem not_ones_of_padded (v : Packed) {i : Nat} (hi : v.len ≤ i) :
    (not v).ones i = false := by
  have hlt : ¬ i < v.len := Nat.not_lt_of_ge hi
  simp [not, hlt]

/-- 格序与后的 padding 仍为零。 -/
theorem andK_ones_of_padded (a b : Packed) (hlen : a.len = b.len)
    {i : Nat} (hi : a.len ≤ i) : (andK a b hlen).ones i = false := by
  exact (andK a b hlen).ones_padded i hi

/-- 格序或后的 padding 仍为零。 -/
theorem orK_ones_of_padded (a b : Packed) (hlen : a.len = b.len)
    {i : Nat} (hi : a.len ≤ i) : (orK a b hlen).ones i = false := by
  exact (orK a b hlen).ones_padded i hi

/-! ## 逐位语义对齐 -/

/-- 取反位 = 标量 `Ternary.knot`（只在有效位内；padding 的 `False` 不参与）。 -/
theorem get_not (v : Packed) (i : Nat) (hi : i < v.len) :
    (not v).get i = Ternary.knot (v.get i) := by
  cases hu : v.unknowns i <;> cases ho : v.ones i <;>
    simp [get, not, hi, hu, ho, Ternary.knot]

/-- 格序与的每一位 = K3 合取。 -/
theorem get_andK (a b : Packed) (hlen : a.len = b.len)
    (i : Nat) (hi : i < a.len) :
    (andK a b hlen).get i = K3.kand (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
      simp [get, andK, crispOnes, crispZeros, hau, hao, hbu, hbo, K3.kand]

/-- 格序或的每一位 = K3 析取。 -/
theorem get_orK (a b : Packed) (hlen : a.len = b.len)
    (i : Nat) (hi : i < a.len) :
    (orK a b hlen).get i = K3.kor (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
      simp [get, orK, crispOnes, crispZeros, hau, hao, hbu, hbo, K3.kor]

/-- B3 毒值与的每一位 = B3 合取。 -/
theorem get_andB (a b : Packed) (hlen : a.len = b.len)
    (i : Nat) (hi : i < a.len) :
    (andB a b hlen).get i = B3.band (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
      simp [get, andB, crispOnes, hau, hao, hbu, hbo, B3.band]

/-- B3 毒值或的每一位 = B3 析取。 -/
theorem get_orB (a b : Packed) (hlen : a.len = b.len)
    (i : Nat) (hi : i < a.len) :
    (orB a b hlen).get i = B3.bor (a.get i) (b.get i) := by
  have hbi : i < b.len := by simpa [hlen] using hi
  cases hau : a.unknowns i <;> cases hao : a.ones i <;>
    cases hbu : b.unknowns i <;> cases hbo : b.ones i <;>
      simp [get, orB, crispOnes, hau, hao, hbu, hbo, B3.bor]

/-- 打包后的长度就是原向量长度。 -/
@[simp]
theorem ofVec_len {n : Nat} (v : TriVec.Vec n) : (ofVec v).len = n := rfl

/-- 常量向量的有效位读出原值。 -/
theorem get_constant (len : Nat) (a : Ternary) (i : Nat) (hi : i < len) :
    (constant len a).get i = a := by
  cases a <;> simp [constant, get, hi]

/-- 从 `TriVec.Vec` 打包后的第 `i` 位仍读出原标量。 -/
theorem get_ofVec {n : Nat} (v : TriVec.Vec n) (i : Nat) (hi : i < n) :
    (ofVec v).get i = v ⟨i, hi⟩ := by
  cases hv : v ⟨i, hi⟩ <;>
    simp [ofVec, get, hi, hv, laneOnes, laneUnknowns]

/-- 打包与 `TriVec.not` 在有效位内交换。 -/
theorem get_ofVec_not {n : Nat} (v : TriVec.Vec n) (i : Nat) (hi : i < n) :
    (ofVec (TriVec.not v)).get i = (not (ofVec v)).get i := by
  rw [get_ofVec (TriVec.not v) i hi]
  rw [get_not (ofVec v) i (by change i < n; exact hi)]
  rw [get_ofVec v i hi]
  rfl

/-- 打包与 `TriVec.andK` 在有效位内交换。 -/
theorem get_ofVec_andK {n : Nat} (a b : TriVec.Vec n) (i : Nat) (hi : i < n) :
    (ofVec (TriVec.andK a b)).get i =
      (andK (ofVec a) (ofVec b) rfl).get i := by
  rw [get_ofVec (TriVec.andK a b) i hi]
  rw [get_andK (ofVec a) (ofVec b) rfl i (by simpa using hi)]
  rw [get_ofVec a i hi, get_ofVec b i hi]
  rfl

/-- 打包与 `TriVec.orK` 在有效位内交换。 -/
theorem get_ofVec_orK {n : Nat} (a b : TriVec.Vec n) (i : Nat) (hi : i < n) :
    (ofVec (TriVec.orK a b)).get i =
      (orK (ofVec a) (ofVec b) rfl).get i := by
  rw [get_ofVec (TriVec.orK a b) i hi]
  rw [get_orK (ofVec a) (ofVec b) rfl i (by simpa using hi)]
  rw [get_ofVec a i hi, get_ofVec b i hi]
  rfl

/-- 打包与 `TriVec.andB` 在有效位内交换。 -/
theorem get_ofVec_andB {n : Nat} (a b : TriVec.Vec n) (i : Nat) (hi : i < n) :
    (ofVec (TriVec.andB a b)).get i =
      (andB (ofVec a) (ofVec b) rfl).get i := by
  rw [get_ofVec (TriVec.andB a b) i hi]
  rw [get_andB (ofVec a) (ofVec b) rfl i (by simpa using hi)]
  rw [get_ofVec a i hi, get_ofVec b i hi]
  rfl

/-- 打包与 `TriVec.orB` 在有效位内交换。 -/
theorem get_ofVec_orB {n : Nat} (a b : TriVec.Vec n) (i : Nat) (hi : i < n) :
    (ofVec (TriVec.orB a b)).get i =
      (orB (ofVec a) (ofVec b) rfl).get i := by
  rw [get_ofVec (TriVec.orB a b) i hi]
  rw [get_orB (ofVec a) (ofVec b) rfl i (by simpa using hi)]
  rw [get_ofVec a i hi, get_ofVec b i hi]
  rfl

/-! ## 64 lane 示例 -/

/-- 64 lane 常量 `Unknown`：最后一个 lane 仍为 `Unknown`。 -/
example : (constant 64 .Unknown).get 63 = .Unknown := by
  simp [get_constant, show 63 < 64 by decide]

/-- 64 lane 位平面取反：最后一个 lane 从 `False` 变为 `True`。 -/
example : (not (constant 64 .False)).get 63 = .True := by
  have hlt : 63 < 64 := by decide
  rw [get_not (constant 64 .False) 63 hlt]
  simp [get_constant, hlt, Ternary.knot]

end Packed
end TriPlane

-- @proof-triple positive: andK_ones_of_padded
-- @proof-triple negative: get_of_padded
-- @proof-triple hardened: active_lt
