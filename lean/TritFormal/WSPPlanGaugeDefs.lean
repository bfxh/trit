/-
trit-formal / WSPPlanGaugeDefs.lean

`plan::gauge` 的有符号置换与跨层对齐模型定义（对应
`crates/trit-wspace/src/plan/gauge.rs`）：

- `SPerm`：目标坐标 `i` 取源 `perm[i]`、`flip[i]` 为真时取反；`validB`
  对应 `SignedPerm::new` 的排列 / 等长校验；
- `GLayer` / `GNet`：保留三值权重、三值偏置、scale 位模式、可选
  `bias_f32` 位模式以及残差位；`transformLayer` 对应 `transform_layer`；
- `rowMatches` / `matchRows`：普通隐藏层的行匹配与贪心选择，对应
  `row_matches` / `match_rows`；
- `alignGauge`：逐层对齐，残差层强制 `Q_l = Q_{l-1}`、输出层强制恒等；
- `applyAlignment` / `constraintsOK`：对齐规则应用与结构约束。

可靠性证明在 `WSPPlanGauge`（导入本模块）。
-/

import Init.Data.List.Nat.Range
import Init.Data.List.Pairwise
import TritFormal.WSPPlanVerify
import TritFormal.WSPF32Bits
import Init.RCases
import Init.Omega

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanGauge

open Trit
open F32Bits

/-! ## 1. 带符号置换 -/

/-- 带符号置换：目标坐标 `i` 取源 `perm.getD i 0`，`flip.getD i false` 决定取反。 -/
structure SPerm where
  perm : List Nat
  flip : List Bool
  deriving DecidableEq, Repr

/-- 恒等置换。 -/
def SPerm.identity (n : Nat) : SPerm :=
  { perm := List.range n, flip := List.replicate n false }

/-- 长度检查（对应 Rust `transform_layer` 对 `q.len()` 的检查）。 -/
def SPerm.lenOK (p : SPerm) (n : Nat) : Bool :=
  p.perm.length == n && p.flip.length == n

/-- 合法带符号置换：长度正确、每个下标在界内、`perm` 无重复。 -/
def SPerm.validB (p : SPerm) (n : Nat) : Bool :=
  p.lenOK n && (p.perm.all (fun x => x < n) && decide p.perm.Nodup)

/-- 是否恒等：逐位 `perm[i] = i` 且 `flip[i] = false`。 -/
def SPerm.isIdentity (p : SPerm) : Bool :=
  (List.range p.perm.length).all (fun i =>
    p.perm.getD i 0 == i && !p.flip.getD i false)

theorem lenOK_lengths {p : SPerm} {n : Nat} (h : p.lenOK n = true) :
    p.perm.length = n ∧ p.flip.length = n := by
  unfold SPerm.lenOK at h
  simp only [Bool.and_eq_true_iff, beq_iff_eq] at h
  exact h

theorem validB_lenOK {p : SPerm} {n : Nat} (h : p.validB n = true) :
    p.lenOK n = true := by
  unfold SPerm.validB at h
  exact (Bool.and_eq_true_iff.mp h).1

theorem validB_all {p : SPerm} {n : Nat} (h : p.validB n = true) :
    p.perm.all (fun x => x < n) = true := by
  unfold SPerm.validB at h
  have h' := (Bool.and_eq_true_iff.mp h).2
  exact (Bool.and_eq_true_iff.mp h').1

theorem validB_lengths {p : SPerm} {n : Nat} (h : p.validB n = true) :
    p.perm.length = n ∧ p.flip.length = n :=
  lenOK_lengths (validB_lenOK h)

theorem validB_lt {p : SPerm} {n : Nat} (h : p.validB n = true)
    {x : Nat} (hx : x ∈ p.perm) : x < n := by
  have hall := validB_all h
  exact of_decide_eq_true (List.all_eq_true.mp hall x hx)

theorem validB_nodup {p : SPerm} {n : Nat} (h : p.validB n = true) :
    p.perm.Nodup := by
  unfold SPerm.validB at h
  have h' := (Bool.and_eq_true_iff.mp h).2
  exact of_decide_eq_true (Bool.and_eq_true_iff.mp h').2

theorem validB_getD_lt {p : SPerm} {n i : Nat} (h : p.validB n = true)
    (hi : i < n) : p.perm.getD i 0 < n := by
  have hlen := (validB_lengths h).1
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by omega : i < p.perm.length)]
  simpa using validB_lt h (List.getElem_mem (by omega : i < p.perm.length))

theorem validB_relength {p : SPerm} {n m : Nat} (h : p.validB n = true)
    (hEq : n = m) : p.validB m = true := by
  subst hEq
  exact h

theorem identity_lenOK (n : Nat) : (SPerm.identity n).lenOK n = true := by
  unfold SPerm.lenOK SPerm.identity
  simp

theorem identity_validB (n : Nat) : (SPerm.identity n).validB n = true := by
  unfold SPerm.validB
  rw [identity_lenOK]
  simp only [Bool.and_eq_true_iff, Bool.true_and]
  constructor
  · rw [List.all_eq_true]
    intro x hx
    have := List.mem_range.mp hx
    simpa using this
  · simp [SPerm.identity, List.nodup_range]

theorem replicate_false_getD (n i : Nat) :
    (List.replicate n false).getD i false = false := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_replicate]
  by_cases h : i < n <;> simp [h]

theorem range_getD (n i : Nat) (hi : i < n) :
    (List.range n).getD i 0 = i := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by simpa using hi)]
  simp

theorem identity_isIdentity (n : Nat) : (SPerm.identity n).isIdentity = true := by
  show (List.range (List.range n).length).all (fun i =>
    (List.range n).getD i 0 == i && !(List.replicate n false).getD i false) = true
  rw [List.length_range, List.all_eq_true]
  intro i hi
  have hlt := List.mem_range.mp hi
  have h1 : (List.range n)[i]?.getD 0 = i := by
    rw [List.getElem?_eq_getElem (by simpa using hlt)]
    simp
  have h2 : (List.replicate n false)[i]?.getD false = false := by
    rw [List.getElem?_replicate]
    simp [hlt]
  simp [h1, h2]

/-- 沿 `order` 逐项取值后做符号翻转；对应 `apply_trits` / 行变换的逐列映射。 -/
def negIf (b : Bool) (t : Trit) : Trit :=
  if b then t.neg else t

/-- IEEE f32 取负 = 翻转符号位（对有限值、零、Inf、NaN 都是位模式异或）。 -/
def flipBits (b : Bits) : Bits := b ^^^ 0x80000000

def negIfBits (b : Bool) (x : Bits) : Bits :=
  if b then flipBits x else x

theorem negIf_false (t : Trit) : negIf false t = t := rfl
theorem negIf_true (t : Trit) : negIf true t = t.neg := rfl

/-! ## 2. 层与网络 -/

/-- gauge 对齐模型中的一层：行主序三值权重、三值偏置、逐行 scale 位模式、
可选逐行 `bias_f32` 位模式（空表 = `None`）、残差位。 -/
structure GLayer where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  s : List Bits
  m : List Bits
  resid : Bool
  deriving DecidableEq

/-- 模型层良构：正形状、字段长度、scale 通过现成 `checkScale`、mag 有限。 -/
def GLayer.wfB (l : GLayer) : Bool := decide (
  0 < l.rows ∧ 0 < l.cols ∧
  l.w.length = l.rows ∧
  (∀ row ∈ l.w, row.length = l.cols) ∧
  l.b.length = l.rows ∧
  l.s.length = l.rows ∧
  (∀ b ∈ l.s, checkScale b = true) ∧
  (l.m.isEmpty ∨ l.m.length = l.rows) ∧
  (∀ b ∈ l.m, isFiniteb b = true) ∧
  (!l.resid ∨ l.rows = l.cols))

theorem GLayer.wfB_pos {l : GLayer} (h : l.wfB = true) :
    0 < l.rows ∧ 0 < l.cols := by
  unfold GLayer.wfB at h
  have h' := of_decide_eq_true h
  exact ⟨h'.1, h'.2.1⟩

theorem GLayer.wfB_fields {l : GLayer} (h : l.wfB = true) :
    0 < l.rows ∧ 0 < l.cols ∧
    l.w.length = l.rows ∧
    (∀ row ∈ l.w, row.length = l.cols) ∧
    l.b.length = l.rows ∧
    l.s.length = l.rows ∧
    (∀ b ∈ l.s, checkScale b = true) ∧
    (l.m.isEmpty ∨ l.m.length = l.rows) ∧
    (∀ b ∈ l.m, isFiniteb b = true) ∧
    (!l.resid ∨ l.rows = l.cols) := by
  unfold GLayer.wfB at h
  exact of_decide_eq_true h

/-- 网络：输入维与逐层列表。 -/
structure GNet where
  inputDim : Nat
  layers : List GLayer
  deriving DecidableEq

/-- 按行主序安全取权重。 -/
def weightAt (w : List (List Trit)) (r c : Nat) : Trit :=
  (w.getD r []).getD c .Unknown

/-- 按 `q_out` / `q_prev` 重写一层：对应 Rust `transform_layer`。 -/
def transformLayer (src : GLayer) (qprev qout : SPerm) : Option GLayer :=
  if !qout.lenOK src.rows || !qprev.lenOK src.cols then none
  else
    some {
      rows := src.rows
      cols := src.cols
      w := (List.range src.rows).map fun tr =>
        let sr := qout.perm.getD tr 0
        let rf := qout.flip.getD tr false
        (List.range src.cols).map fun tc =>
          let sc := qprev.perm.getD tc 0
          let cf := qprev.flip.getD tc false
          negIf (rf != cf) (weightAt src.w sr sc)
      b := (List.range src.rows).map fun tr =>
        let sr := qout.perm.getD tr 0
        let rf := qout.flip.getD tr false
        negIf rf (src.b.getD sr .Unknown)
      s := (List.range src.rows).map fun tr =>
        src.s.getD (qout.perm.getD tr 0) 0
      m := if src.m.isEmpty then []
           else (List.range src.rows).map fun tr =>
             let sr := qout.perm.getD tr 0
             let rf := qout.flip.getD tr false
             negIfBits rf (src.m.getD sr 0)
      resid := src.resid
    }

/-- 对一条目标行按候选源行与符号位做匹配（对应 `row_matches`）。 -/
def rowMatches (src : GLayer) (srcRow : Nat) (rowFlip : Bool)
    (dst : GLayer) (dstRow : Nat) (qprev : SPerm) : Bool :=
  ((List.range src.cols).all (fun c =>
      let sc := qprev.perm.getD c 0
      let cf := qprev.flip.getD c false
      negIf (rowFlip != cf) (weightAt src.w srcRow sc) ==
        weightAt dst.w dstRow c) &&
    (negIf rowFlip (src.b.getD srcRow .Unknown) == dst.b.getD dstRow .Unknown)) &&
  ((src.s.getD srcRow 0 == dst.s.getD dstRow 0) &&
    (if src.m.isEmpty then dst.m.isEmpty
     else !dst.m.isEmpty &&
       (negIfBits rowFlip (src.m.getD srcRow 0) == dst.m.getD dstRow 0)))

/-- 在未使用源行中按“先不取反、再取反”的顺序找第一条匹配。 -/
def findRowAux (src dst : GLayer) (qprev : SPerm) (target : Nat)
    (used : List Nat) : List Nat → Option (Nat × Bool)
  | [] => none
  | source :: rest =>
      if used.contains source then
        findRowAux src dst qprev target used rest
      else if rowMatches src source false dst target qprev then
        some (source, false)
      else if rowMatches src source true dst target qprev then
        some (source, true)
      else
        findRowAux src dst qprev target used rest

def pickRow (src dst : GLayer) (qprev : SPerm) (target : Nat)
    (used : List Nat) : Option (Nat × Bool) :=
  findRowAux src dst qprev target used (List.range src.rows)

/-- 贪心行匹配：对 `target, target+1, ...` 依次选源行；`fuel` 保证终止。 -/
def matchRowsFrom (src dst : GLayer) (qprev : SPerm) :
    Nat → Nat → List Nat → Option (List (Nat × Bool))
  | 0, target, _used =>
      if target < src.rows then none else some []
  | fuel + 1, target, used =>
      if target < src.rows then
        match pickRow src dst qprev target used with
        | none => none
        | some hit =>
            match matchRowsFrom src dst qprev fuel (target + 1) (hit.1 :: used) with
            | none => none
            | some rest => some (hit :: rest)
      else some []

/-- 把逐目标的 `(源行, 符号)` 表转成带符号置换。 -/
def pairsToSPerm (pairs : List (Nat × Bool)) : SPerm :=
  { perm := pairs.map (fun p => p.1), flip := pairs.map (fun p => p.2) }

/-- 普通隐藏层的行匹配结果。 -/
def matchRows (src dst : GLayer) (qprev : SPerm) : Option SPerm :=
  match matchRowsFrom src dst qprev src.rows 0 [] with
  | none => none
  | some pairs => some (pairsToSPerm pairs)

/-! ## 3. 对齐搜寻与应用 -/

/-- 单层对齐前的前置形状检查：残差位 / 行列一致、残差层方阵、输入置换合法。 -/
def shapeOK (src dst : GLayer) (prev : SPerm) : Bool := decide (
  src.resid = dst.resid ∧
  src.rows = dst.rows ∧
  src.cols = dst.cols ∧
  (src.resid = false ∨ src.rows = src.cols) ∧
  prev.validB src.cols = true)

/-- 逐层对齐（对应 `align_gauge` 的循环体）。 -/
def alignGaugeAux : List GLayer → List GLayer → SPerm → Option (List SPerm)
  | [], [], _ => some []
  | src :: srcs, dst :: dsts, prev =>
      if !shapeOK src dst prev then
        none
      else if srcs.isEmpty then
        if dsts.isEmpty then
          let qout := SPerm.identity src.rows
          if src.resid && !prev.isIdentity then none
          else
            match transformLayer src prev qout with
            | none => none
            | some transformed => if transformed == dst then some [qout] else none
        else none
      else if src.resid then
        let qout := prev
        match transformLayer src prev qout with
        | none => none
        | some transformed =>
            if transformed == dst then
              match alignGaugeAux srcs dsts qout with
              | none => none
              | some rest => some (qout :: rest)
            else none
      else
        match matchRows src dst prev with
        | none => none
        | some qout =>
            match alignGaugeAux srcs dsts qout with
            | none => none
            | some rest => some (qout :: rest)
  | _, _, _ => none

/-- 两个同架构网络间的 gauge 搜寻。 -/
def alignGauge (a b : GNet) : Option (List SPerm) :=
  match a.layers, b.layers with
  | l :: ls, d :: ds =>
      if a.inputDim != b.inputDim || l.cols != a.inputDim then none
      else alignGaugeAux (l :: ls) (d :: ds) (SPerm.identity a.inputDim)
  | _, _ => none

/-- 从给定输入置换开始，逐层施加对齐规则。 -/
def applyLayersFrom : SPerm → List GLayer → List SPerm → Option (List GLayer)
  | _, [], [] => some []
  | prev, src :: srcs, q :: qs =>
      match transformLayer src prev q with
      | none => none
      | some transformed =>
          match applyLayersFrom q srcs qs with
          | none => none
          | some rest => some (transformed :: rest)
  | _, _, _ => none

/-- 把整条对齐规则作用到网络（对应 `GaugeAlignment::apply`）。 -/
def applyAlignment (a : GNet) (qs : List SPerm) : Option GNet :=
  if qs.length != a.layers.length then none
  else
    match applyLayersFrom (SPerm.identity a.inputDim) a.layers qs with
    | none => none
    | some layers => some { inputDim := a.inputDim, layers := layers }

/-- `GaugeAlignment::verify` 的模型：应用后逐字段相等。 -/
def verifyAlignment (a b : GNet) (qs : List SPerm) : Bool :=
  decide (applyAlignment a qs = some b)

/-- 对齐规则的结构约束：合法置换；非末残差层 `Q_l = Q_{l-1}`；
残差末层还要求 `Q_{l-1}` 恒等；输出层 `Q = 恒等`。 -/
def constraintsFrom : SPerm → List GLayer → List SPerm → Bool
  | _, [], [] => true
  | prev, l :: ls, q :: qs =>
      q.validB l.rows &&
      (if ls.isEmpty then
         q.isIdentity && (!l.resid || prev.isIdentity)
       else if l.resid then q == prev else true) &&
      constraintsFrom q ls qs
  | _, _, _ => false

/-- 整条对齐规则的约束（含首层输入维与层数一致）。 -/
def constraintsOK (inputDim : Nat) (layers : List GLayer) (qs : List SPerm) : Bool :=
  match layers with
  | [] => false
  | l :: _ =>
      qs.length == layers.length && l.cols == inputDim &&
      constraintsFrom (SPerm.identity inputDim) layers qs

/-- 反例锚点：长度不足的置换不是合法带符号置换。 -/
theorem validB_short_ne_true :
    (SPerm.mk [0] [false]).validB 2 ≠ true := by decide

end PlanGauge
end WSP
end TritFormal

-- @proof-triple positive: validB_lenOK
-- @proof-triple negative: validB_short_ne_true
-- @proof-triple hardened: validB_nodup
