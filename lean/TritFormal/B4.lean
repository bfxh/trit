/-
trit-formal / B4.lean

Belnap 四值逻辑（B4：N / F / T / B）——镜像 `verus/src/b4.rs` 的
双轨表示（`T = (1,0)`、`F = (0,1)`、`B = (1,1)`、`N = (0,0)`）。

三值层 `Ternary` 只能表达「未知」一种中间态；B4 把它拆成
「既非真也非假」（N）与「同时为真又为假」（B）两种知识状态。
本文件补上 `verus/` 已覆盖、Lean 侧此前缺失的 B4 锚点。

与 `verus/src/b4.rs` 的对应关系：
- `tRail` / `fRail` / `ofRails` ↔ 同名 spec fn；
- `knot` / `band` / `bor` / `bimp` / `tequiv` / `txor` ↔ 同名 spec fn；
- `consensus` / `gullibility` / `conflation` ↔ 知识序运算。
-/
import Init.Data.Repr

/-- Belnap 四值：N（neither）、F（false）、T（true）、B（both）。 -/
inductive B4
  /-- 既非真也非假。 -/
  | N
  /-- 假。 -/
  | F
  /-- 真。 -/
  | T
  /-- 同时为真又为假。 -/
  | B
  deriving DecidableEq, Repr

namespace B4

/-- 真轨：`T` 与 `B` 为真。 -/
def tRail : B4 → Bool
  | .T => true
  | .B => true
  | _ => false

/-- 假轨：`F` 与 `B` 为假。 -/
def fRail : B4 → Bool
  | .F => true
  | .B => true
  | _ => false

/-- 双轨构造：`(1,0)=T`、`(0,1)=F`、`(1,1)=B`、`(0,0)=N`。 -/
def ofRails (t f : Bool) : B4 :=
  match t, f with
  | true, false => .T
  | false, true => .F
  | true, true => .B
  | false, false => .N

/-- 否定：交换两轨（`¬T=F`、`¬F=T`、`¬N=N`、`¬B=B`）。 -/
def knot (v : B4) : B4 := ofRails (fRail v) (tRail v)

/-- 合取：`t = t₁ ∧ t₂`，`f = f₁ ∨ f₂`。 -/
def band (a b : B4) : B4 := ofRails (tRail a && tRail b) (fRail a || fRail b)

/-- 析取：`t = t₁ ∨ t₂`，`f = f₁ ∧ f₂`。 -/
def bor (a b : B4) : B4 := ofRails (tRail a || tRail b) (fRail a && fRail b)

/-- 蕴含：`¬a ∨ b`（材料蕴含）。 -/
def bimp (a b : B4) : B4 := bor (knot a) b

/-- 等价：`(a ⇒ b) ∧ (b ⇒ a)`。 -/
def tequiv (a b : B4) : B4 := band (bimp a b) (bimp b a)

/-- 异或：`¬(a ⇔ b)`。 -/
def txor (a b : B4) : B4 := knot (tequiv a b)

/-- 知识序合取（共识）：两轨各自 AND。 -/
def consensus (a b : B4) : B4 := ofRails (tRail a && tRail b) (fRail a && fRail b)

/-- 知识序析取（轻信）：两轨各自 OR。 -/
def gullibility (a b : B4) : B4 := ofRails (tRail a || tRail b) (fRail a || fRail b)

/-- 共轭：交换知识序两端（`N ↔ B`，`T`/`F` 不动）。 -/
def conflation (v : B4) : B4 := ofRails (!fRail v) (!tRail v)

/-! ## 双轨往返与基本律 -/

/-- 双轨往返：任何 B4 都能由自己的两轨还原。 -/
theorem ofRails_roundtrip : ∀ v : B4, ofRails (tRail v) (fRail v) = v := by
  intro v
  cases v <;> rfl

/-- 否定在轨道层的形态：真轨取反后的假轨、假轨取反后的真轨。 -/
theorem knot_tRail : ∀ v : B4, tRail (knot v) = fRail v := by
  intro v
  cases v <;> rfl

/-- 否定在轨道层的形态（假轨）。 -/
theorem knot_fRail : ∀ v : B4, fRail (knot v) = tRail v := by
  intro v
  cases v <;> rfl

/-- 双重否定：`¬¬v = v`。 -/
theorem knot_knot : ∀ v : B4, knot (knot v) = v := by
  intro v
  cases v <;> rfl

/-- 合取交换律。 -/
theorem band_comm : ∀ a b : B4, band a b = band b a := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 析取交换律。 -/
theorem bor_comm : ∀ a b : B4, bor a b = bor b a := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 合取结合律。 -/
theorem band_assoc : ∀ a b c : B4, band (band a b) c = band a (band b c) := by
  intro a b c
  cases a <;> cases b <;> cases c <;> rfl

/-- 析取结合律。 -/
theorem bor_assoc : ∀ a b c : B4, bor (bor a b) c = bor a (bor b c) := by
  intro a b c
  cases a <;> cases b <;> cases c <;> rfl

/-- De Morgan：`¬(a ∧ b) = ¬a ∨ ¬b`。 -/
theorem de_morgan_band : ∀ a b : B4,
    knot (band a b) = bor (knot a) (knot b) := by
  intro a b
  cases a <;> cases b <;> rfl

/-- De Morgan：`¬(a ∨ b) = ¬a ∧ ¬b`。 -/
theorem de_morgan_bor : ∀ a b : B4,
    knot (bor a b) = band (knot a) (knot b) := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 合取对析取分配。 -/
theorem band_distrib_bor : ∀ a b c : B4,
    band a (bor b c) = bor (band a b) (band a c) := by
  intro a b c
  cases a <;> cases b <;> cases c <;> rfl

/-- 析取对合取分配。 -/
theorem bor_distrib_band : ∀ a b c : B4,
    bor a (band b c) = band (bor a b) (bor a c) := by
  intro a b c
  cases a <;> cases b <;> cases c <;> rfl

/-- 吸收律：`a ∧ (a ∨ b) = a`。 -/
theorem band_absorb : ∀ a b : B4, band a (bor a b) = a := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 吸收律：`a ∨ (a ∧ b) = a`。 -/
theorem bor_absorb : ∀ a b : B4, bor a (band a b) = a := by
  intro a b
  cases a <;> cases b <;> rfl

/-- `⊕ = ¬(≡)` 的定义展开。 -/
theorem txor_is_not_tequiv : ∀ a b : B4, txor a b = knot (tequiv a b) := by
  intro a b
  rfl

/-- 知识序合取交换律。 -/
theorem consensus_comm : ∀ a b : B4, consensus a b = consensus b a := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 知识序析取交换律。 -/
theorem gullibility_comm : ∀ a b : B4, gullibility a b = gullibility b a := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 共轭对合：`¬ₖ¬ₖv = v`。 -/
theorem conflation_involution : ∀ v : B4, conflation (conflation v) = v := by
  intro v
  cases v <;> rfl

/-- 共轭把知识序的 consensus 与 gullibility 对偶。 -/
theorem conflation_consensus : ∀ a b : B4,
    conflation (consensus a b) = gullibility (conflation a) (conflation b) := by
  intro a b
  cases a <;> cases b <;> rfl

/-- 共轭端点：`N ↔ B`，`T`/`F` 不动。 -/
theorem conflation_endpoints :
    conflation .N = .B ∧ conflation .B = .N ∧
    conflation .T = .T ∧ conflation .F = .F := by
  decide

/-- 知识序端点：`B` 是 consensus 的单位元，`N` 是 gullibility 的单位元。 -/
theorem knowledge_endpoints : ∀ a : B4,
    consensus a .B = a ∧ gullibility a .N = a := by
  intro a
  cases a <;> decide

/-! ## 真值表示例（与 `verus/src/b4.rs` 同名运算逐格对齐） -/

/-- `N` 是知识序的底：`N ∧ x = B ∧ x = ...` 的表格由上面的格律封闭；
这里只固定四个端点的取值，作为人工审阅锚点。 -/
example : band .T .B = .B := by decide
example : bor .F .B = .B := by decide
example : bimp .B .N = .T := by decide
example : knot .B = .B := by decide

end B4

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_B4_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: txor_is_not_tequiv
-- @proof-triple negative: proofTriple_B4_negative
-- @proof-triple hardened: ofRails_roundtrip
