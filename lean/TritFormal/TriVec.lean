/-
trit-formal / TriVec.lean

**TriVec 整向量层**：`crates/trit-core/src/bulk.rs::TriVec` 的语义模型。
Rust 用 `ones` / `unknowns` 两条 `u64` 位平面承载 64 路并行；这里把
“长度 `n`、逐 lane 取值”抽成 `Fin n → Ternary`，逐 lane 证明与标量
K3 / Ł3 / B3 一致。位打包与 64 路并行的实现细节不在本文件展开，
但 `n = 64` 的整向量语义已被 `Fin 64` 覆盖。

已证：逐 lane 取値、`not` 对合、K3 格运算的交换/结合/幂等/De Morgan、
B3 毒值传播、强加法/强合取交换，以及常量向量。
-/
import TritFormal.Trit
import TritFormal.K3
import TritFormal.L3
import TritFormal.B3
import Init.NotationExtra

namespace TriVec

/-- 长度 `n` 的三值向量：每个 lane 一个 `Ternary`。 -/
abbrev Vec (n : Nat) := Fin n → Ternary

/-- 向量长度（类型级）。 -/
def length {n : Nat} (_ : Vec n) : Nat := n

@[simp]
theorem length_eq {n : Nat} (v : Vec n) : length v = n := rfl

/-- 逐 lane 否定：三种三值语义共用 `Ternary.knot`。 -/
def not {n : Nat} (v : Vec n) : Vec n := fun i => Ternary.knot (v i)

/-- 逐 lane K3 合取（K3 / Ł3 的格序 `and`）。 -/
def andK {n : Nat} (a b : Vec n) : Vec n := fun i => K3.kand (a i) (b i)

/-- 逐 lane K3 析取（K3 / Ł3 的格序 `or`）。 -/
def orK {n : Nat} (a b : Vec n) : Vec n := fun i => K3.kor (a i) (b i)

/-- 逐 lane B3 合取（毒值传播）。 -/
def andB {n : Nat} (a b : Vec n) : Vec n := fun i => B3.band (a i) (b i)

/-- 逐 lane B3 析取（毒值传播）。 -/
def orB {n : Nat} (a b : Vec n) : Vec n := fun i => B3.bor (a i) (b i)

/-- 逐 lane Kleene 强加法。 -/
def strongAddK {n : Nat} (a b : Vec n) : Vec n := fun i => K3.kstrongAdd (a i) (b i)

/-- 逐 lane Łukasiewicz 强加法。 -/
def strongAddL {n : Nat} (a b : Vec n) : Vec n := fun i => L3.strongAdd (a i) (b i)

/-- 逐 lane Łukasiewicz 强合取。 -/
def strongAndL {n : Nat} (a b : Vec n) : Vec n := fun i => L3.strongAnd (a i) (b i)

/-- 常量向量：每个 lane 都是 `a`。 -/
def constant (n : Nat) (a : Ternary) : Vec n := fun _ => a

/-! ## 逐 lane 取值 -/

@[simp]
theorem get_not {n : Nat} (v : Vec n) (i : Fin n) :
    not v i = Ternary.knot (v i) := rfl

@[simp]
theorem get_andK {n : Nat} (a b : Vec n) (i : Fin n) :
    andK a b i = K3.kand (a i) (b i) := rfl

@[simp]
theorem get_orK {n : Nat} (a b : Vec n) (i : Fin n) :
    orK a b i = K3.kor (a i) (b i) := rfl

@[simp]
theorem get_andB {n : Nat} (a b : Vec n) (i : Fin n) :
    andB a b i = B3.band (a i) (b i) := rfl

@[simp]
theorem get_orB {n : Nat} (a b : Vec n) (i : Fin n) :
    orB a b i = B3.bor (a i) (b i) := rfl

@[simp]
theorem get_strongAddK {n : Nat} (a b : Vec n) (i : Fin n) :
    strongAddK a b i = K3.kstrongAdd (a i) (b i) := rfl

@[simp]
theorem get_strongAddL {n : Nat} (a b : Vec n) (i : Fin n) :
    strongAddL a b i = L3.strongAdd (a i) (b i) := rfl

@[simp]
theorem get_strongAndL {n : Nat} (a b : Vec n) (i : Fin n) :
    strongAndL a b i = L3.strongAnd (a i) (b i) := rfl

@[simp]
theorem get_constant {n : Nat} (a : Ternary) (i : Fin n) :
    constant n a i = a := rfl

/-- 向量外延：逐 lane 相等即整向量相等。 -/
theorem ext {n : Nat} {a b : Vec n} (h : ∀ i, a i = b i) : a = b :=
  funext h

/-! ## 否定 -/

/-- 双重否定在整向量上成立。 -/
theorem not_not {n : Nat} (v : Vec n) : not (not v) = v := by
  funext i
  exact Ternary.knot_knot (v i)

/-- 否定的常量向量还是常量向量。 -/
theorem not_constant {n : Nat} (a : Ternary) :
    not (constant n a) = constant n (Ternary.knot a) := by
  funext i
  rfl

/-! ## K3 格运算 -/

/-- K3 合取逐 lane 交换。 -/
theorem andK_comm {n : Nat} (a b : Vec n) : andK a b = andK b a := by
  funext i
  exact K3.kand_comm (a i) (b i)

/-- K3 析取逐 lane 交换。 -/
theorem orK_comm {n : Nat} (a b : Vec n) : orK a b = orK b a := by
  funext i
  exact K3.kor_comm (a i) (b i)

/-- K3 合取逐 lane 结合。 -/
theorem andK_assoc {n : Nat} (a b c : Vec n) :
    andK (andK a b) c = andK a (andK b c) := by
  funext i
  exact K3.kand_assoc (a i) (b i) (c i)

/-- K3 析取逐 lane 结合。 -/
theorem orK_assoc {n : Nat} (a b c : Vec n) :
    orK (orK a b) c = orK a (orK b c) := by
  funext i
  exact K3.kor_assoc (a i) (b i) (c i)

/-- K3 合取逐 lane 幂等。 -/
theorem andK_idem {n : Nat} (a : Vec n) : andK a a = a := by
  funext i
  exact K3.kand_idem (a i)

/-- K3 析取逐 lane 幂等。 -/
theorem orK_idem {n : Nat} (a : Vec n) : orK a a = a := by
  funext i
  exact K3.kor_idem (a i)

/-- De Morgan 在整向量上逐 lane 成立。 -/
theorem de_morgan_andK {n : Nat} (a b : Vec n) :
    not (andK a b) = orK (not a) (not b) := by
  funext i
  exact K3.de_morgan_and (a i) (b i)

/-- De Morgan 的析取版本。 -/
theorem de_morgan_orK {n : Nat} (a b : Vec n) :
    not (orK a b) = andK (not a) (not b) := by
  funext i
  exact K3.de_morgan_or (a i) (b i)

/-- `True` 是 K3 合取的左单位。 -/
theorem andK_true {n : Nat} (a : Vec n) :
    andK (constant n .True) a = a := by
  funext i
  exact K3.kand_top (a i)

/-- `False` 是 K3 析取的左单位。 -/
theorem orK_false {n : Nat} (a : Vec n) :
    orK (constant n .False) a = a := by
  funext i
  exact K3.kor_bot (a i)

/-! ## B3 毒值 -/

/-- B3 合取逐 lane 交换（`band` 的模式本身对称，逐格封闭）。 -/
theorem band_comm (a b : Ternary) : B3.band a b = B3.band b a := by
  cases a <;> cases b <;> rfl

/-- B3 析取逐 lane 交换。 -/
theorem bor_comm (a b : Ternary) : B3.bor a b = B3.bor b a := by
  cases a <;> cases b <;> rfl

/-- Kleene 强加法的逐格交换（K3 文件未单列，此处在向量层补锚点）。 -/
theorem kstrongAdd_comm (a b : Ternary) :
    K3.kstrongAdd a b = K3.kstrongAdd b a := by
  cases a <;> cases b <;> rfl

/-- B3 合取逐 lane 交换。 -/
theorem andB_comm {n : Nat} (a b : Vec n) : andB a b = andB b a := by
  funext i
  exact band_comm (a i) (b i)

/-- B3 析取逐 lane 交换。 -/
theorem orB_comm {n : Nat} (a b : Vec n) : orB a b = orB b a := by
  funext i
  exact bor_comm (a i) (b i)

/-- 毒值在整向量合取上左吸收。 -/
theorem andB_unknown {n : Nat} (a : Vec n) :
    andB (constant n .Unknown) a = constant n .Unknown := by
  funext i
  exact B3.band_poison_left (a i)

/-- 毒值在整向量析取上左吸收。 -/
theorem orB_unknown {n : Nat} (a : Vec n) :
    orB (constant n .Unknown) a = constant n .Unknown := by
  funext i
  exact B3.bor_poison_left (a i)

/-- B3 的 De Morgan 在整向量上成立。 -/
theorem de_morgan_andB {n : Nat} (a b : Vec n) :
    not (andB a b) = orB (not a) (not b) := by
  funext i
  exact B3.de_morgan_and (a i) (b i)

/-- B3 的 De Morgan 析取版本。 -/
theorem de_morgan_orB {n : Nat} (a b : Vec n) :
    not (orB a b) = andB (not a) (not b) := by
  funext i
  exact B3.de_morgan_or (a i) (b i)

/-! ## 强运算 -/

/-- Kleene 强加法逐 lane 交换。 -/
theorem strongAddK_comm {n : Nat} (a b : Vec n) :
    strongAddK a b = strongAddK b a := by
  funext i
  exact kstrongAdd_comm (a i) (b i)

/-- Łukasiewicz 强加法逐 lane 交换。 -/
theorem strongAddL_comm {n : Nat} (a b : Vec n) :
    strongAddL a b = strongAddL b a := by
  funext i
  exact L3.strongAdd_comm (a i) (b i)

/-- Łukasiewicz 强合取逐 lane 交换。 -/
theorem strongAndL_comm {n : Nat} (a b : Vec n) :
    strongAndL a b = strongAndL b a := by
  funext i
  exact L3.strongAnd_comm (a i) (b i)

/-! ## 64 lane 与常量示例 -/

/-- 64 lane 常量向量：Rust `TriVec` 的一个字宽。 -/
example : (constant 64 .Unknown) 63 = .Unknown := rfl

/-- 64 lane 否定在最后一个 lane 上是 `knot`。 -/
example : (not (constant 64 .False)) 63 = .True := rfl

end TriVec

-- @proof-triple positive: length_eq
-- @proof-triple negative: orK_false
-- @proof-triple hardened: get_not
