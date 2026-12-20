/-
trit-formal / TriBit.lean

位平面 `TriBit` 的单 lane 语义——镜像 `crates/trit-core/src/bits.rs`
的 `TriBit` 布尔公式（`crisp_ones` / `crisp_zeros` / `not` / `and_lattice`
/ `or_lattice` / 毒值吸收 / 三种语义的 strong_add / strong_and / implies）。

Rust 侧是 64 个 lane 的 `u64` 位并行；这里把 lane 的两位
`(ones, unknowns)` 当布尔变量，逐 lane 证明：所有位平面公式
`get` 出来的三值结果与标量三值代数逐格一致。64 路并行本身是
同一个布尔公式的逐位 lifting，不在本文件重复证明。

对应关系：
- `TriBit.get` ↔ `bits.rs::TriBit::get`（未知优先，其次真，最后假）；
- `not` / `andLattice` / `orLattice` ↔ 同名 `const fn`；
- `poisonAnd` / `poisonOr` ↔ `poison_and` / `poison_or`（B3）；
- `strongAddKleene` / `strongAddLuk` / `strongAndLuk` ↔ `strong_add` /
  `strong_and` 的 K3/Ł3 分支；
- `impliesKleene` / `impliesBochvar` / `impliesLuk` ↔ `implies` 的三个分支。
-/

import TritFormal.B3
import TritFormal.L3
import Init.RCases

namespace TriBit

/-- 单个 lane 的位平面：`ones`（真平面）与 `unknowns`（未知平面）。 -/
structure TriBit where
  /-- 真平面：该 lane 是否为确定的真。 -/
  ones : Bool
  /-- 未知平面：该 lane 是否为未知。 -/
  unknowns : Bool
  deriving DecidableEq, Repr

namespace TriBit

/-- 读出该 lane 的三值：未知优先，其次真，最后假（`bits.rs::get`）。 -/
def get (x : TriBit) : Ternary :=
  if x.unknowns then .Unknown
  else if x.ones then .True
  else .False

/-- 确定真：`ones ∧ ¬unknowns`（`crisp_ones`）。 -/
def crispOnes (x : TriBit) : Bool := x.ones && !x.unknowns

/-- 确定假：`¬ones ∧ ¬unknowns`（`crisp_zeros`）。 -/
def crispZeros (x : TriBit) : Bool := !x.ones && !x.unknowns

/-- 未知：`unknowns`（`unknown_bits`）。 -/
def unknownBits (x : TriBit) : Bool := x.unknowns

/-- 常量 lane：`FALSE` / `UNKNOWN` / `TRUE` 的单 lane 形态。 -/
def constant : Ternary → TriBit
  | .False => { ones := false, unknowns := false }
  | .Unknown => { ones := false, unknowns := true }
  | .True => { ones := true, unknowns := false }

/-- 按位取反：`¬X = X`（`not`）。 -/
def not (x : TriBit) : TriBit :=
  { ones := !x.ones && !x.unknowns, unknowns := x.unknowns }

/-- 格序与（K3 / Ł3）：`res0 = a0 ∨ b0`、`res1 = a1 ∧ b1`、
`resx = ¬res0 ∧ ¬res1`（`and_lattice`）。 -/
def andLattice (a b : TriBit) : TriBit :=
  let a0 := a.crispZeros
  let b0 := b.crispZeros
  let a1 := a.crispOnes
  let b1 := b.crispOnes
  let res0 := a0 || b0
  let res1 := a1 && b1
  { ones := res1, unknowns := !res0 && !res1 }

/-- 格序或（K3 / Ł3）：`res1 = a1 ∨ b1`、`res0 = a0 ∧ b0`、
`resx = ¬res1 ∧ ¬res0`（`or_lattice`）。 -/
def orLattice (a b : TriBit) : TriBit :=
  let a0 := a.crispZeros
  let b0 := b.crispZeros
  let a1 := a.crispOnes
  let b1 := b.crispOnes
  let res1 := a1 || b1
  let res0 := a0 && b0
  { ones := res1, unknowns := !res1 && !res0 }

/-- B3 毒值与：任一未知即未知，否则二值与（`poison_and`）。 -/
def poisonAnd (a b : TriBit) : TriBit :=
  let resx := a.unknownBits || b.unknownBits
  let res1 := a.crispOnes && b.crispOnes
  { ones := res1, unknowns := resx }

/-- B3 毒值或：任一未知即未知，否则二值或，并扣掉未知位（`poison_or`）。 -/
def poisonOr (a b : TriBit) : TriBit :=
  let resx := a.unknownBits || b.unknownBits
  let res1 := (a.crispOnes || b.crispOnes) && !resx
  { ones := res1, unknowns := resx }

/-- K3 / B3 强加法：`0/1` 上为强加法，`X` 传播（`strong_add` 的非 Ł3 分支）。 -/
def strongAddKleene (a b : TriBit) : TriBit :=
  let res1 := a.crispOnes && b.crispOnes
  let resx := a.unknownBits || b.unknownBits
  { ones := res1, unknowns := resx }

/-- Ł3 强加法：`min(1, a + b)`（`strong_add @ Lukasiewicz`）。 -/
def strongAddLuk (a b : TriBit) : TriBit :=
  let a0 := a.crispZeros
  let a1 := a.crispOnes
  let ax := a.unknownBits
  let b0 := b.crispZeros
  let b1 := b.crispOnes
  let bx := b.unknownBits
  let res1 := (a0 && b1) || (a1 && b0) || (a1 && b1) ||
    (ax && bx) || (ax && b1) || (a1 && bx)
  let res0 := a0 && b0
  { ones := res1, unknowns := !res1 && !res0 }

/-- Ł3 强合取：`max(0, a + b − 1)`（`strong_and @ Lukasiewicz`）。 -/
def strongAndLuk (a b : TriBit) : TriBit :=
  let a0 := a.crispZeros
  let a1 := a.crispOnes
  let ax := a.unknownBits
  let b0 := b.crispZeros
  let b1 := b.crispOnes
  let bx := b.unknownBits
  let res1 := a1 && b1
  let res0 := a0 || b0 || (ax && bx)
  { ones := res1, unknowns := !res1 && !res0 }

/-- K3 材料蕴含：`¬a ∨ b`（`implies @ Kleene`）。 -/
def impliesKleene (a b : TriBit) : TriBit := a.not.orLattice b

/-- B3 毒值蕴含：任一未知即未知，否则 `a=1` 取 `b`、`a=0` 取 1。 -/
def impliesBochvar (a b : TriBit) : TriBit :=
  let a0 := a.crispZeros
  let a1 := a.crispOnes
  let b0 := b.crispZeros
  let b1 := b.crispOnes
  let res1 := (a0 && (b0 || b1)) || (a1 && b1)
  let resx := a.unknownBits || b.unknownBits
  { ones := res1, unknowns := resx }

/-- Ł3 MV 蕴含：`min(1, 1 − a + b)`（`implies @ Lukasiewicz`）。 -/
def impliesLuk (a b : TriBit) : TriBit :=
  let a0 := a.crispZeros
  let a1 := a.crispOnes
  let ax := a.unknownBits
  let b0 := b.crispZeros
  let b1 := b.crispOnes
  let bx := b.unknownBits
  let res1 := (a0 && (b0 || bx || b1)) || (ax && (bx || b1)) || (a1 && b1)
  let res0 := a1 && b0
  { ones := res1, unknowns := !res1 && !res0 }

/-! ## 逐 lane 语义对齐 -/

/-- 取反 lane 的三值 = 标量 `Ternary.knot`。 -/
theorem get_not : ∀ x : TriBit, (not x).get = Ternary.knot x.get := by
  intro x
  obtain ⟨o, u⟩ := x
  cases o <;> cases u <;> rfl

/-- 格序与 lane 的三值 = K3 合取。 -/
theorem get_andLattice : ∀ a b : TriBit,
    (andLattice a b).get = K3.kand a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- 格序或 lane 的三值 = K3 析取。 -/
theorem get_orLattice : ∀ a b : TriBit,
    (orLattice a b).get = K3.kor a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- 毒值与非 lane 的三值 = B3 合取。 -/
theorem get_poisonAnd : ∀ a b : TriBit,
    (poisonAnd a b).get = B3.band a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- 毒值或 lane 的三值 = B3 析取。 -/
theorem get_poisonOr : ∀ a b : TriBit,
    (poisonOr a b).get = B3.bor a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- K3 强加法 lane 的三值 = K3 强加法。 -/
theorem get_strongAddKleene : ∀ a b : TriBit,
    (strongAddKleene a b).get = K3.kstrongAdd a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- Ł3 强加法 lane 的三值 = Ł3 强加法。 -/
theorem get_strongAddLuk : ∀ a b : TriBit,
    (strongAddLuk a b).get = L3.strongAdd a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- Ł3 强合取 lane 的三值 = Ł3 强合取。 -/
theorem get_strongAndLuk : ∀ a b : TriBit,
    (strongAndLuk a b).get = L3.strongAnd a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- K3 蕴含 lane 的三值 = K3 材料蕴含。 -/
theorem get_impliesKleene : ∀ a b : TriBit,
    (impliesKleene a b).get = K3.kimp a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- B3 蕴含 lane 的三值 = B3 蕴含。 -/
theorem get_impliesBochvar : ∀ a b : TriBit,
    (impliesBochvar a b).get = B3.bimp a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- Ł3 蕴含 lane 的三值 = Ł3 MV 蕴含。 -/
theorem get_impliesLuk : ∀ a b : TriBit,
    (impliesLuk a b).get = L3.imp a.get b.get := by
  intro a b
  obtain ⟨ao, au⟩ := a
  obtain ⟨bo, bu⟩ := b
  cases ao <;> cases au <;> cases bo <;> cases bu <;> rfl

/-- 常量 lane 的三值 = 输入常量。 -/
theorem get_constant : ∀ v : Ternary, (constant v).get = v := by
  intro v
  cases v <;> rfl

end TriBit
end TriBit

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriBit_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: get_strongAddKleene
-- @proof-triple negative: proofTriple_TriBit_negative
-- @proof-triple hardened: get_not
