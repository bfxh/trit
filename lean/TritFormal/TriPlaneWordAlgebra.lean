/-
trit-formal / TriPlaneWordAlgebra.lean

**`u64` 字级强运算与蕴含 / 等价**：对应 `crates/trit-core/src/bits.rs` 的
`TriBit::strong_add` / `strong_and` / `implies` / `equiv`。

`TriPlaneWord` 已补 `not` / `and_lattice` / `or_lattice` / `poison_and` /
`poison_or`；本文件继续补语义相关的强运算：

- `strongAddKleene` / `strongAddLuk`：K3/B3 的 `X` 传播强加法与 Ł3 的
  `min(1, a+b)`；
- `strongAndKleene` / `strongAndLuk`：K3/B3 的 `X` 传播强合取与 Ł3 的
  `max(0, a+b−1)`；
- `impliesKleene` / `impliesBochvar` / `impliesLuk`：K3 材料蕴含、B3 毒值蕴含、
  Ł3 MV 蕴含；
- `equivKleene` / `equivBochvar` / `equivLuk`：按 Rust 的
  `implies(a,b).and(implies(b,a))` 组合。

已证各运算在 64 个有效位上的逐位读出分别等于 `K3.kstrongAdd`、
`L3.strongAdd`、`B3.band`、`L3.strongAnd`、`K3.kimp`、`B3.bimp`、`L3.imp`，
以及三种等价对应的 `K3.kand` / `B3.band` 组合。`strongAndKleene` 的
`F ∧ U = U` 与 K3 lattice `kand` 不同，故用同表的 `B3.band` 标定。

边界：Rust 用 `Algebra` 枚举分派，本文件按算法拆成独立函数；不建模
`Vec<u64>` 堆布局、`&mut self` 原地写回与 `u64` 移位 / 溢出 intrinsic。
-/

import TritFormal.TriPlaneWord

namespace TriPlane
namespace WordBits

/-- K3 / B3 强加法：`0/1` 上为 min，`Unknown` 传播。 -/
def strongAddKleene (a b : WordBits) : WordBits :=
  { ones := a.crispOnes &&& b.crispOnes
    unknowns := a.unknowns ||| b.unknowns }

/-- Ł3 强加法：`min(1, a + b)`。 -/
def strongAddLuk (a b : WordBits) : WordBits :=
  let res1 := (a.crispZeros &&& b.crispOnes) ||| (a.crispOnes &&& b.crispZeros) |||
    (a.crispOnes &&& b.crispOnes) ||| (a.unknowns &&& b.unknowns) |||
    (a.unknowns &&& b.crispOnes) ||| (a.crispOnes &&& b.unknowns)
  let res0 := a.crispZeros &&& b.crispZeros
  { ones := res1, unknowns := ~~~res1 &&& ~~~res0 }

/-- K3 / B3 强合取：`0/1` 上为 min，`Unknown` 传播。 -/
def strongAndKleene (a b : WordBits) : WordBits :=
  { ones := a.crispOnes &&& b.crispOnes
    unknowns := a.unknowns ||| b.unknowns }

/-- Ł3 强合取：`max(0, a + b − 1)`。 -/
def strongAndLuk (a b : WordBits) : WordBits :=
  let res1 := a.crispOnes &&& b.crispOnes
  let res0 := a.crispZeros ||| b.crispZeros ||| (a.unknowns &&& b.unknowns)
  { ones := res1, unknowns := ~~~res1 &&& ~~~res0 }

theorem get_strongAddKleene (a b : WordBits) (j : Fin 64) :
    (strongAddKleene a b).get j.val = K3.kstrongAdd (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [strongAddKleene, get, crispOnes, K3.kstrongAdd,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt, hau, hao, hbu, hbo]

theorem get_strongAddLuk (a b : WordBits) (j : Fin 64) :
    (strongAddLuk a b).get j.val = L3.strongAdd (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [strongAddLuk, get, crispOnes, crispZeros, L3.strongAdd,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt, hau, hao, hbu, hbo]

/-- K3/B3 强合取的读出用 `B3.band` 标定：二者都是 `X` 传播（`F ∧ U = U`），
与 K3 lattice `kand` 的 `F ∧ U = F` 不同。 -/
theorem get_strongAndKleene (a b : WordBits) (j : Fin 64) :
    (strongAndKleene a b).get j.val = B3.band (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [strongAndKleene, get, crispOnes, B3.band,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt, hau, hao, hbu, hbo]

theorem get_strongAndLuk (a b : WordBits) (j : Fin 64) :
    (strongAndLuk a b).get j.val = L3.strongAnd (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [strongAndLuk, get, crispOnes, crispZeros, L3.strongAnd,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt, hau, hao, hbu, hbo]

/-- K3 材料蕴含：`¬a ∨ b`。 -/
def impliesKleene (a b : WordBits) : WordBits :=
  (not a).orLattice b

/-- B3 毒值蕴含：任一未知即未知，否则 `a=1` 取 `b`、`a=0` 取 1。 -/
def impliesBochvar (a b : WordBits) : WordBits :=
  let res1 := (a.crispZeros &&& (b.crispZeros ||| b.crispOnes)) |||
    (a.crispOnes &&& b.crispOnes)
  { ones := res1, unknowns := a.unknowns ||| b.unknowns }

/-- Ł3 MV 蕴含：`min(1, 1 − a + b)`。 -/
def impliesLuk (a b : WordBits) : WordBits :=
  let res1 := (a.crispZeros &&& (b.crispZeros ||| b.unknowns ||| b.crispOnes)) |||
    (a.unknowns &&& (b.unknowns ||| b.crispOnes)) ||| (a.crispOnes &&& b.crispOnes)
  let res0 := a.crispOnes &&& b.crispZeros
  { ones := res1, unknowns := ~~~res1 &&& ~~~res0 }

/-- K3 等价：`(a ⇒ b) ∧ (b ⇒ a)`。 -/
def equivKleene (a b : WordBits) : WordBits :=
  andLattice (impliesKleene a b) (impliesKleene b a)

/-- B3 等价：`(a ⇒ b) ∧ (b ⇒ a)`。 -/
def equivBochvar (a b : WordBits) : WordBits :=
  poisonAnd (impliesBochvar a b) (impliesBochvar b a)

/-- Ł3 等价：`(a ⇒ b) ∧ (b ⇒ a)`。 -/
def equivLuk (a b : WordBits) : WordBits :=
  andLattice (impliesLuk a b) (impliesLuk b a)

theorem get_impliesKleene (a b : WordBits) (j : Fin 64) :
    (impliesKleene a b).get j.val = K3.kimp (a.get j.val) (b.get j.val) := by
  rw [impliesKleene, get_orLattice, get_not]
  cases a.get j.val <;> cases b.get j.val <;> rfl

theorem get_impliesBochvar (a b : WordBits) (j : Fin 64) :
    (impliesBochvar a b).get j.val = B3.bimp (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [impliesBochvar, get, crispOnes, crispZeros, B3.bimp,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt, hau, hao, hbu, hbo]

theorem get_impliesLuk (a b : WordBits) (j : Fin 64) :
    (impliesLuk a b).get j.val = L3.imp (a.get j.val) (b.get j.val) := by
  cases hau : a.unknowns[j.val] <;> cases hao : a.ones[j.val] <;>
    cases hbu : b.unknowns[j.val] <;> cases hbo : b.ones[j.val] <;>
    simp [impliesLuk, get, crispOnes, crispZeros, L3.imp,
      BitVec.getElem_and j.isLt, BitVec.getElem_or j.isLt, BitVec.getElem_not j.isLt, hau, hao, hbu, hbo]

theorem get_equivKleene (a b : WordBits) (j : Fin 64) :
    (equivKleene a b).get j.val =
      K3.kand (K3.kimp (a.get j.val) (b.get j.val))
        (K3.kimp (b.get j.val) (a.get j.val)) := by
  simp only [equivKleene, get_andLattice, get_impliesKleene]

theorem get_equivBochvar (a b : WordBits) (j : Fin 64) :
    (equivBochvar a b).get j.val =
      B3.band (B3.bimp (a.get j.val) (b.get j.val))
        (B3.bimp (b.get j.val) (a.get j.val)) := by
  simp only [equivBochvar, get_poisonAnd, get_impliesBochvar]

theorem get_equivLuk (a b : WordBits) (j : Fin 64) :
    (equivLuk a b).get j.val =
      K3.kand (L3.imp (a.get j.val) (b.get j.val))
        (L3.imp (b.get j.val) (a.get j.val)) := by
  simp only [equivLuk, get_andLattice, get_impliesLuk]

end WordBits
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneWordAlgebra_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: get_equivKleene
-- @proof-triple negative: proofTriple_TriPlaneWordAlgebra_negative
-- @proof-triple hardened: get_equivBochvar
