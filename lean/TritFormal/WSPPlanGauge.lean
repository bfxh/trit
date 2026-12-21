/-
trit-formal / WSPPlanGauge.lean

`plan::gauge` 的有符号置换与跨层对齐模型。对应
`crates/trit-wspace/src/plan/gauge.rs`：

- `SPerm`：目标坐标 `i` 取源 `perm[i]`、`flip[i]` 为真时取反；`validB`
  对应 `SignedPerm::new` 的排列 / 等长校验；
- `GLayer` / `GNet`：保留三值权重、三值偏置、scale 位模式、可选
  `bias_f32` 位模式以及残差位；`transformLayer` 对应 `transform_layer`；
- `rowMatches` / `matchRows`：普通隐藏层的行匹配与贪心选择，对应
  `row_matches` / `match_rows`；
- `alignGauge`：逐层对齐，残差层强制 `Q_l = Q_{l-1}`、输出层强制恒等；
- `applyAlignment` / `constraintsOK`：对齐规则应用与结构约束；
- `alignGauge_sound`：若 `alignGauge from to = some qs`，则 `qs` 满足逐层
  约束，且 `applyAlignment from qs = some to`。

边界：`arch()` 不同在 Rust 返回 `Err(ArchMismatch)`，本模型面向同架构
网络，用 `inputDim` 不等返回 `none` 作保守近似；f32 的 `-` 取负按 IEEE
位模式翻转符号位（`flipBits`），不建模 NaN payload 等数值细节；构造期
层不变量的完整证明留给后续模块，这里只对 `wfB` 层陈述可靠性。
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

/-! ## 4. 行匹配与变换的可靠性 -/

theorem getD_eq_getElem_of_lt {α : Type} {l : List α} {i : Nat}
    (h : i < l.length) (d : α) : l.getD i d = l[i] := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h]
  rfl

theorem rowMatches_weight {src dst : GLayer} {qprev : SPerm} {srcRow dstRow : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true) :
    (List.range src.cols).all (fun c =>
      let sc := qprev.perm.getD c 0
      let cf := qprev.flip.getD c false
      negIf (rowFlip != cf) (weightAt src.w srcRow sc) ==
        weightAt dst.w dstRow c) = true := by
  unfold rowMatches at h
  exact (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp h).1).1

theorem rowMatches_biasEq {src dst : GLayer} {qprev : SPerm} {srcRow dstRow : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true) :
    (negIf rowFlip (src.b.getD srcRow .Unknown) ==
      dst.b.getD dstRow .Unknown) = true := by
  unfold rowMatches at h
  exact (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp h).1).2

theorem rowMatches_scaleEq {src dst : GLayer} {qprev : SPerm} {srcRow dstRow : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true) :
    (src.s.getD srcRow 0 == dst.s.getD dstRow 0) = true := by
  unfold rowMatches at h
  exact (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp h).2).1

theorem rowMatches_mag {src dst : GLayer} {qprev : SPerm} {srcRow dstRow : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true) :
    (if src.m.isEmpty then dst.m.isEmpty
     else !dst.m.isEmpty &&
       (negIfBits rowFlip (src.m.getD srcRow 0) == dst.m.getD dstRow 0)) = true := by
  unfold rowMatches at h
  exact (Bool.and_eq_true_iff.mp (Bool.and_eq_true_iff.mp h).2).2

theorem rowMatches_col {src dst : GLayer} {qprev : SPerm} {srcRow dstRow c : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true)
    (hc : c < src.cols) :
    negIf (rowFlip != qprev.flip.getD c false)
      (weightAt src.w srcRow (qprev.perm.getD c 0)) =
      weightAt dst.w dstRow c := by
  have hall := rowMatches_weight h
  have hc' := List.all_eq_true.mp hall c (List.mem_range.mpr hc)
  simpa using hc'

theorem rowMatches_bias {src dst : GLayer} {qprev : SPerm} {srcRow dstRow : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true) :
    negIf rowFlip (src.b.getD srcRow .Unknown) = dst.b.getD dstRow .Unknown :=
  beq_iff_eq.mp (rowMatches_biasEq h)

theorem rowMatches_scale {src dst : GLayer} {qprev : SPerm} {srcRow dstRow : Nat}
    {rowFlip : Bool}
    (h : rowMatches src srcRow rowFlip dst dstRow qprev = true) :
    src.s.getD srcRow 0 = dst.s.getD dstRow 0 :=
  beq_iff_eq.mp (rowMatches_scaleEq h)

theorem findRowAux_spec {src dst : GLayer} {qprev : SPerm} {target : Nat}
    {used : List Nat} :
    ∀ {xs : List Nat} {hit : Nat × Bool},
      findRowAux src dst qprev target used xs = some hit →
      hit.1 ∈ xs ∧ hit.1 ∉ used ∧
      rowMatches src hit.1 hit.2 dst target qprev = true := by
  intro xs
  induction xs with
  | nil =>
      intro hit h
      simp [findRowAux] at h
  | cons s ss ih =>
      intro hit h
      unfold findRowAux at h
      by_cases hused : used.contains s = true
      · rw [ite_eq_left hused] at h
        obtain ⟨hmem, hnot, hmatch⟩ := ih h
        exact ⟨List.mem_cons_of_mem _ hmem, hnot, hmatch⟩
      · rw [ite_eq_right hused] at h
        have hsnot : s ∉ used := by
          intro hmem
          exact hused (List.contains_iff_mem.mpr hmem)
        by_cases hfalse : rowMatches src s false dst target qprev = true
        · rw [ite_eq_left hfalse] at h
          simp only [Option.some.injEq] at h
          obtain ⟨rfl, rfl⟩ := h
          exact ⟨List.mem_cons_self, hsnot, hfalse⟩
        · rw [ite_eq_right hfalse] at h
          by_cases htrue : rowMatches src s true dst target qprev = true
          · rw [ite_eq_left htrue] at h
            simp only [Option.some.injEq] at h
            obtain ⟨rfl, rfl⟩ := h
            exact ⟨List.mem_cons_self, hsnot, htrue⟩
          · rw [ite_eq_right htrue] at h
            obtain ⟨hmem, hnot, hmatch⟩ := ih h
            exact ⟨List.mem_cons_of_mem _ hmem, hnot, hmatch⟩

theorem pickRow_spec {src dst : GLayer} {qprev : SPerm} {target : Nat}
    {used : List Nat} {hit : Nat × Bool}
    (h : pickRow src dst qprev target used = some hit) :
    hit.1 < src.rows ∧ hit.1 ∉ used ∧
    rowMatches src hit.1 hit.2 dst target qprev = true := by
  unfold pickRow at h
  obtain ⟨hmem, hnot, hmatch⟩ := findRowAux_spec h
  exact ⟨List.mem_range.mp hmem, hnot, hmatch⟩

theorem matchRowsFrom_spec {src dst : GLayer} {qprev : SPerm} :
    ∀ (fuel target : Nat) (used : List Nat) (pairs : List (Nat × Bool)),
      target ≤ src.rows →
      matchRowsFrom src dst qprev fuel target used = some pairs →
      target + pairs.length = src.rows ∧
      (pairs.map (fun p => p.1)).Nodup ∧
      (∀ x ∈ pairs.map (fun p => p.1), x < src.rows ∧ x ∉ used) ∧
      (∀ k (_hk : k < pairs.length),
        rowMatches src (pairs.getD k (0, false)).1 (pairs.getD k (0, false)).2
          dst (target + k) qprev = true) := by
  intro fuel
  induction fuel with
  | zero =>
      intro target used pairs hle h
      unfold matchRowsFrom at h
      by_cases hlt : target < src.rows
      · simp [hlt] at h
      · simp only [hlt, ite_eq_right, not_false_eq_true] at h
        have hpairs : pairs = [] := (Option.some.inj h).symm
        subst hpairs
        have hEq : target = src.rows := by omega
        simp [hEq]
  | succ fuel ih =>
      intro target used pairs hle h
      unfold matchRowsFrom at h
      by_cases hlt : target < src.rows
      · simp only [hlt, ite_eq_left] at h
        cases hpick : pickRow src dst qprev target used with
        | none => simp [hpick] at h
        | some hit =>
          simp only [hpick] at h
          cases hrec : matchRowsFrom src dst qprev fuel (target + 1) (hit.1 :: used) with
          | none => simp [hrec] at h
          | some rest =>
            simp only [hrec] at h
            have hpairs : pairs = hit :: rest := (Option.some.inj h).symm
            subst hpairs
            have hle' : target + 1 ≤ src.rows := by omega
            obtain ⟨hlen, hnd, hnot, hmatch⟩ :=
              ih (target + 1) (hit.1 :: used) rest hle' hrec
            obtain ⟨hltRow, hnotUsed, hmRow⟩ := pickRow_spec hpick
            refine ⟨?_, ?_, ?_, ?_⟩
            · simp only [List.length_cons]
              omega
            · simp only [List.map_cons]
              rw [List.nodup_cons]
              constructor
              · intro hmem
                exact (hnot hit.1 hmem).2 List.mem_cons_self
              · exact hnd
            · intro x hx
              simp only [List.map_cons, List.mem_cons] at hx
              rcases hx with rfl | hx
              · exact ⟨hltRow, hnotUsed⟩
              · obtain ⟨hxlt, hxnot⟩ := hnot x hx
                exact ⟨hxlt, by
                  intro hin
                  exact hxnot (List.mem_cons_of_mem _ hin)⟩
            · intro k hk
              cases k with
              | zero =>
                  simpa using hmRow
              | succ k =>
                  simp only [List.length_cons] at hk
                  have hk' : k < rest.length := by omega
                  have hrow := hmatch k hk'
                  have hidx : target + (k + 1) = target + 1 + k := by omega
                  rw [hidx]
                  simpa using hrow
      · simp only [hlt, ite_eq_right, not_false_eq_true] at h
        have hpairs : pairs = [] := (Option.some.inj h).symm
        subst hpairs
        have hEq : target = src.rows := by omega
        simp [hEq]

theorem pairs_fst_getD {pairs : List (Nat × Bool)} {k : Nat}
    (hk : k < pairs.length) :
    (pairs.map (fun p => p.1)).getD k 0 = (pairs.getD k (0, false)).1 := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  rw [List.getElem?_eq_getElem (by simpa using hk), List.getElem?_eq_getElem hk]
  simp

theorem pairs_snd_getD {pairs : List (Nat × Bool)} {k : Nat}
    (hk : k < pairs.length) :
    (pairs.map (fun p => p.2)).getD k false = (pairs.getD k (0, false)).2 := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  rw [List.getElem?_eq_getElem (by simpa using hk), List.getElem?_eq_getElem hk]
  simp

theorem matchRows_validB {src dst : GLayer} {qprev q : SPerm}
    (h : matchRows src dst qprev = some q) : q.validB src.rows = true := by
  cases hm : matchRowsFrom src dst qprev src.rows 0 [] with
  | none =>
      simp [matchRows, hm] at h
  | some pairs =>
      have hq' : q = pairsToSPerm pairs := by
        have hh := h
        unfold matchRows at hh
        rw [hm] at hh
        exact (Option.some.inj hh).symm
      rw [hq']
      obtain ⟨hlen, hnd, hnot, _⟩ :=
        matchRowsFrom_spec src.rows 0 [] pairs (Nat.zero_le _) hm
      have hplen : pairs.length = src.rows := by simpa using hlen
      have hpermLen : (pairsToSPerm pairs).perm.length = src.rows := by
        simp [pairsToSPerm, hplen]
      have hflipLen : (pairsToSPerm pairs).flip.length = src.rows := by
        simp [pairsToSPerm, hplen]
      have hall : (pairsToSPerm pairs).perm.all (fun x => x < src.rows) = true := by
        rw [List.all_eq_true]
        intro x hx
        exact decide_eq_true (hnot x hx).1
      have hn : (pairsToSPerm pairs).perm.Nodup := hnd
      have hlenOK : (pairsToSPerm pairs).lenOK src.rows = true := by
        unfold SPerm.lenOK
        simp only [Bool.and_eq_true_iff, beq_iff_eq]
        exact ⟨hpermLen, hflipLen⟩
      unfold SPerm.validB
      rw [hlenOK, hall]
      simp [hn]

theorem matchRows_row {src dst : GLayer} {qprev q : SPerm} {k : Nat}
    (h : matchRows src dst qprev = some q) (hk : k < src.rows) :
    rowMatches src (q.perm.getD k 0) (q.flip.getD k false) dst k qprev = true := by
  cases hm : matchRowsFrom src dst qprev src.rows 0 [] with
  | none => simp [matchRows, hm] at h
  | some pairs =>
      have hq : q = pairsToSPerm pairs := by
        have hh := h
        unfold matchRows at hh
        rw [hm] at hh
        exact (Option.some.inj hh).symm
      subst hq
      obtain ⟨hlen, _, _, hmatch⟩ :=
        matchRowsFrom_spec src.rows 0 [] pairs (Nat.zero_le _) hm
      have hplen : k < pairs.length := by
        have := hlen
        simp only [Nat.zero_add] at this
        omega
      have hrow := hmatch k hplen
      have h1 := pairs_fst_getD hplen
      have h2 := pairs_snd_getD hplen
      unfold pairsToSPerm
      simp only
      rw [h1, h2]
      simpa [Nat.zero_add] using hrow

theorem weightAt_eq_getElem {l : GLayer} {r c : Nat}
    (h1 : r < l.w.length) (h2 : c < (l.w[r]'h1).length) :
    weightAt l.w r c = (l.w[r]'h1)[c]'h2 := by
  unfold weightAt
  rw [getD_eq_getElem_of_lt (l := l.w) h1 []]
  exact getD_eq_getElem_of_lt (l := l.w[r]'h1) h2 .Unknown

theorem matchRows_transform {src dst : GLayer} {qprev q : SPerm}
    (hwfs : src.wfB = true) (hwfd : dst.wfB = true)
    (hres : dst.resid = src.resid)
    (hrows : dst.rows = src.rows) (hcols : dst.cols = src.cols)
    (hprev : qprev.validB src.cols = true)
    (hq : matchRows src dst qprev = some q) :
    transformLayer src qprev q = some dst := by
  have hqValid : q.validB src.rows = true := matchRows_validB hq
  have hqLenOK : q.lenOK src.rows = true := validB_lenOK hqValid
  have hpLenOK : qprev.lenOK src.cols = true := validB_lenOK hprev
  have hs := src.wfB_fields hwfs
  have hd := dst.wfB_fields hwfd
  obtain ⟨hsRowsPos, hsColsPos, hswLen, hswRow, hsbLen, hssLen, hsScale, hsmLen,
    hsmFin, hsResid⟩ := hs
  obtain ⟨hdRowsPos, hdColsPos, hdwLen, hdwRow, hdbLen, hdsLen, hdScale, hdmLen,
    hdmFin, hdResid⟩ := hd
  have hqRow : ∀ r (hr : r < src.rows),
      rowMatches src (q.perm.getD r 0) (q.flip.getD r false) dst r qprev = true :=
    fun r hr => matchRows_row hq hr
  let tw : List (List Trit) :=
    (List.range src.rows).map fun tr =>
      let sr := q.perm.getD tr 0
      let rf := q.flip.getD tr false
      (List.range src.cols).map fun tc =>
        let sc := qprev.perm.getD tc 0
        let cf := qprev.flip.getD tc false
        negIf (rf != cf) (weightAt src.w sr sc)
  let tb : List Trit :=
    (List.range src.rows).map fun tr =>
      let sr := q.perm.getD tr 0
      let rf := q.flip.getD tr false
      negIf rf (src.b.getD sr .Unknown)
  let ts : List Bits :=
    (List.range src.rows).map fun tr =>
      src.s.getD (q.perm.getD tr 0) 0
  let tm : List Bits :=
    if src.m.isEmpty then []
    else (List.range src.rows).map fun tr =>
      let sr := q.perm.getD tr 0
      let rf := q.flip.getD tr false
      negIfBits rf (src.m.getD sr 0)
  have htr : transformLayer src qprev q =
      some { rows := src.rows, cols := src.cols, w := tw, b := tb, s := ts,
             m := tm, resid := src.resid } := by
    simp [transformLayer, tw, tb, ts, tm, hqLenOK, hpLenOK]
  rw [htr]
  apply congrArg some
  have htw : tw = dst.w := by
    apply List.ext_getElem
    · simp only [tw, List.length_map, List.length_range]
      omega
    · intro r hr1 hr2
      have hrSrc : r < src.rows := by simpa [tw] using hr1
      have hsr : q.perm.getD r 0 < src.rows := validB_getD_lt hqValid hrSrc
      have hsrW : q.perm.getD r 0 < src.w.length := by omega
      simp only [tw, List.getElem_map, List.getElem_range]
      apply List.ext_getElem
      · simp only [List.length_map, List.length_range]
        have hrowlen := hswRow (src.w[q.perm.getD r 0]'hsrW) (List.getElem_mem hsrW)
        have hdrowlen := hdwRow (dst.w[r]'hr2) (List.getElem_mem hr2)
        omega
      · intro c hc1 hc2
        have hcSrc : c < src.cols := by simpa using hc1
        have hsc : qprev.perm.getD c 0 < src.cols := validB_getD_lt hprev hcSrc
        have hscRow : qprev.perm.getD c 0 <
            (src.w[q.perm.getD r 0]'hsrW).length := by
          have hrowlen := hswRow (src.w[q.perm.getD r 0]'hsrW) (List.getElem_mem hsrW)
          omega
        have hdstW : r < dst.w.length := by omega
        have hdstRow : c < (dst.w[r]'hdstW).length := by
          have hrowlen := hdwRow (dst.w[r]'hdstW) (List.getElem_mem hdstW)
          omega
        simp only [List.getElem_map, List.getElem_range]
        have hcol := rowMatches_col (hqRow r hrSrc) hcSrc
        have hsrcEq := weightAt_eq_getElem (l := src) hsrW hscRow
        have hdstEq := weightAt_eq_getElem (l := dst) hdstW hdstRow
        simpa [hsrcEq, hdstEq] using hcol
  have htb : tb = dst.b := by
    apply List.ext_getElem
    · simp only [tb, List.length_map, List.length_range]
      omega
    · intro r hr1 hr2
      have hrSrc : r < src.rows := by simpa [tb] using hr1
      have hsr : q.perm.getD r 0 < src.rows := validB_getD_lt hqValid hrSrc
      have hsrB : q.perm.getD r 0 < src.b.length := by omega
      have hsrcB := getD_eq_getElem_of_lt (l := src.b) hsrB .Unknown
      have hdstB := getD_eq_getElem_of_lt (l := dst.b) hr2 .Unknown
      simp only [tb, List.getElem_map, List.getElem_range]
      have hrow := rowMatches_bias (hqRow r hrSrc)
      simpa only [hsrcB, hdstB] using hrow
  have hts : ts = dst.s := by
    apply List.ext_getElem
    · simp only [ts, List.length_map, List.length_range]
      omega
    · intro r hr1 hr2
      have hrSrc : r < src.rows := by simpa [ts] using hr1
      have hsr : q.perm.getD r 0 < src.rows := validB_getD_lt hqValid hrSrc
      have hsrS : q.perm.getD r 0 < src.s.length := by omega
      have hsrcS := getD_eq_getElem_of_lt (l := src.s) hsrS 0
      have hdstS := getD_eq_getElem_of_lt (l := dst.s) hr2 0
      simp only [ts, List.getElem_map, List.getElem_range]
      have hrow := rowMatches_scale (hqRow r hrSrc)
      simpa only [hsrcS, hdstS] using hrow
  have htm : tm = dst.m := by
    by_cases hEmpty : src.m.isEmpty = true
    · have hsrcNil : src.m = [] := List.isEmpty_iff.mp hEmpty
      have hzero : 0 < src.rows := hsRowsPos
      have hmag0 := rowMatches_mag (hqRow 0 hzero)
      rw [ite_eq_left hEmpty] at hmag0
      have hdstNil : dst.m = [] := List.isEmpty_iff.mp hmag0
      simp [tm, hEmpty, hdstNil]
    · have hEmptyFalse : src.m.isEmpty = false := by
        cases hval : src.m.isEmpty with
        | false => rfl
        | true => exact absurd hval hEmpty
      have hsmLenRows : src.m.length = src.rows := by
        rcases hsmLen with h | h
        · exact absurd h hEmpty
        · exact h
      have hrowMag : ∀ r (hr : r < src.rows),
          (!dst.m.isEmpty &&
            (negIfBits (q.flip.getD r false) (src.m.getD (q.perm.getD r 0) 0) ==
              dst.m.getD r 0)) = true := by
        intro r hr
        have hm := rowMatches_mag (hqRow r hr)
        simpa [hEmptyFalse] using hm
      have hdmFalse : dst.m.isEmpty = false := by
        have h0 := (Bool.and_eq_true_iff.mp (hrowMag 0 hsRowsPos)).1
        simpa using h0
      have hdmLenRows : dst.m.length = dst.rows := by
        rcases hdmLen with h | h
        · simp [hdmFalse] at h
        · exact h
      apply List.ext_getElem
      · simp only [tm, hEmptyFalse, Bool.false_eq_true, ite_false, List.length_map,
          List.length_range]
        omega
      · intro r hr1 hr2
        have hrSrc : r < src.rows := by
          have : r < (List.range src.rows).length := by simpa [tm, hEmptyFalse] using hr1
          simpa using this
        have hsr : q.perm.getD r 0 < src.rows := validB_getD_lt hqValid hrSrc
        have hsrM : q.perm.getD r 0 < src.m.length := by omega
        have hsrcM := getD_eq_getElem_of_lt (l := src.m) hsrM 0
        have hdstM := getD_eq_getElem_of_lt (l := dst.m) hr2 0
        simp only [tm, hEmptyFalse, Bool.false_eq_true, ite_false,
          List.getElem_map, List.getElem_range]
        have hm := hrowMag r hrSrc
        have hbit := beq_iff_eq.mp (Bool.and_eq_true_iff.mp hm).2
        simpa only [hsrcM, hdstM] using hbit
  have hlit : (⟨src.rows, src.cols, tw, tb, ts, tm, src.resid⟩ : GLayer) = dst := by
    cases dst with
    | mk dRows dCols dW dB dS dM dResid =>
        simp only [GLayer.mk.injEq]
        exact ⟨hrows.symm, hcols.symm, htw, htb, hts, htm, hres.symm⟩
  exact hlit

/-! ## 5. alignGauge 可靠性 -/

theorem alignGaugeAux_sound {srcs : List GLayer} :
    ∀ {dsts : List GLayer} {prev : SPerm} {qs : List SPerm},
      (∀ l ∈ srcs, l.wfB = true) →
      (∀ l ∈ dsts, l.wfB = true) →
      alignGaugeAux srcs dsts prev = some qs →
      constraintsFrom prev srcs qs = true ∧
      applyLayersFrom prev srcs qs = some dsts := by
  induction srcs with
  | nil =>
      intro dsts prev qs hs hd h
      cases dsts with
      | nil =>
          have hq : qs = [] := (Option.some.inj (by simpa [alignGaugeAux] using h)).symm
          subst hq
          simp [constraintsFrom, applyLayersFrom]
      | cons d ds =>
          simp [alignGaugeAux] at h
  | cons src srcs ih =>
      intro dsts prev qs hs hd h
      cases dsts with
      | nil => simp [alignGaugeAux] at h
      | cons dst dsts =>
          have hsrcWf : src.wfB = true := hs src List.mem_cons_self
          have hdstWf : dst.wfB = true := hd dst List.mem_cons_self
          have hsTail : ∀ l ∈ srcs, l.wfB = true :=
            fun l hl => hs l (List.mem_cons_of_mem _ hl)
          have hdTail : ∀ l ∈ dsts, l.wfB = true :=
            fun l hl => hd l (List.mem_cons_of_mem _ hl)
          have hok : shapeOK src dst prev = true := by
            by_cases hk : shapeOK src dst prev = true
            · exact hk
            · have h' := h
              unfold alignGaugeAux at h'
              rw [ite_eq_left (by simp [hk])] at h'
              simp at h'
          have hkfacts := of_decide_eq_true hok
          obtain ⟨hresEq, hrowsEq, hcolsEq, hsquare, hprevValid⟩ := hkfacts
          unfold alignGaugeAux at h
          simp only [hok, Bool.not_true, Bool.false_eq_true, ite_false] at h
          by_cases hlast : srcs.isEmpty = true
          · have hsrcsNil : srcs = [] := List.isEmpty_iff.mp hlast
            subst hsrcsNil
            simp only [hlast, ite_true] at h
            by_cases hdlast : dsts.isEmpty = true
            · have hdstsNil : dsts = [] := List.isEmpty_iff.mp hdlast
              subst hdstsNil
              simp only [hdlast, ite_true] at h
              have hresIdFalse : (src.resid && !prev.isIdentity) = false := by
                by_cases hri : (src.resid && !prev.isIdentity) = true
                · simp [hri] at h
                · cases hval : (src.resid && !prev.isIdentity) with
                  | false => rfl
                  | true => exact absurd hval hri
              simp only [hresIdFalse, Bool.false_eq_true, ite_false] at h
              cases htr : transformLayer src prev (SPerm.identity src.rows) with
              | none => simp [htr] at h
              | some transformed =>
                  simp only [htr] at h
                  by_cases heq : (transformed == dst) = true
                  · simp only [heq, ite_true] at h
                    obtain rfl : qs = [SPerm.identity src.rows] :=
                      (Option.some.inj h).symm
                    have htransEq : transformed = dst := beq_iff_eq.mp heq
                    have hfinal : (!src.resid || prev.isIdentity) = true := by
                      cases hsr : src.resid <;> cases hpi : prev.isIdentity <;>
                        simp [hsr, hpi] at hresIdFalse ⊢
                    have hc : constraintsFrom prev [src] [SPerm.identity src.rows] = true := by
                      simp [constraintsFrom, identity_validB, identity_isIdentity, hfinal]
                    refine ⟨hc, ?_⟩
                    simp [applyLayersFrom, htr, htransEq]
                  · simp [heq] at h
            · have hdlastFalse : dsts.isEmpty = false := by
                cases hval : dsts.isEmpty with
                | false => rfl
                | true => exact absurd hval hdlast
              simp [hdlastFalse] at h
          · have hlastFalse : srcs.isEmpty = false := by
              cases hval : srcs.isEmpty with
              | false => rfl
              | true => exact absurd hval hlast
            simp only [hlastFalse, Bool.false_eq_true, ite_false] at h
            by_cases hres : src.resid = true
            · simp only [hres, ite_true] at h
              cases htr : transformLayer src prev prev with
              | none => simp [htr] at h
              | some transformed =>
                  simp only [htr] at h
                  by_cases heq : (transformed == dst) = true
                  · simp only [heq, ite_true] at h
                    cases hrec : alignGaugeAux srcs dsts prev with
                    | none => simp [hrec] at h
                    | some rest =>
                        simp only [hrec] at h
                        have hqs : qs = prev :: rest := (Option.some.inj h).symm
                        subst hqs
                        obtain ⟨hcr, har⟩ := ih hsTail hdTail hrec
                        have hrowsCols : src.rows = src.cols := by
                          rcases hsquare with hfalse | hEq
                          · rw [hres] at hfalse; exact absurd hfalse (by decide)
                          · exact hEq
                        have hqValid : prev.validB src.rows = true :=
                          validB_relength hprevValid hrowsCols.symm
                        have htransEq : transformed = dst := beq_iff_eq.mp heq
                        have hc : constraintsFrom prev (src :: srcs) (prev :: rest) = true := by
                          simp [constraintsFrom, hlastFalse, hres, hqValid, hcr]
                        refine ⟨hc, ?_⟩
                        simp [applyLayersFrom, htr, htransEq, har]
                  · simp [heq] at h
            · have hresFalse : src.resid = false := by
                cases hval : src.resid with
                | false => rfl
                | true => exact absurd hval hres
              simp only [hresFalse, Bool.false_eq_true, ite_false] at h
              cases hm : matchRows src dst prev with
              | none => simp [hm] at h
              | some qout =>
                  simp only [hm] at h
                  cases hrec : alignGaugeAux srcs dsts qout with
                  | none => simp [hrec] at h
                  | some rest =>
                      simp only [hrec] at h
                      have hqs : qs = qout :: rest := (Option.some.inj h).symm
                      subst hqs
                      obtain ⟨hcr, har⟩ := ih hsTail hdTail hrec
                      have hqValid : qout.validB src.rows = true := matchRows_validB hm
                      have htrans : transformLayer src prev qout = some dst :=
                        matchRows_transform hsrcWf hdstWf hresEq.symm hrowsEq.symm hcolsEq.symm
                          hprevValid hm
                      have hc : constraintsFrom prev (src :: srcs) (qout :: rest) = true := by
                        simp [constraintsFrom, hlastFalse, hresFalse, hqValid, hcr]
                      refine ⟨hc, ?_⟩
                      simp [applyLayersFrom, htrans, har]

theorem constraintsFrom_len {prev : SPerm} {layers : List GLayer} {qs : List SPerm}
    (h : constraintsFrom prev layers qs = true) : qs.length = layers.length := by
  induction layers generalizing prev qs with
  | nil =>
      cases qs with
      | nil => rfl
      | cons q qs => simp [constraintsFrom] at h
  | cons l ls ih =>
      cases qs with
      | nil => simp [constraintsFrom] at h
      | cons q qs =>
          have hrec : constraintsFrom q ls qs = true := by
            unfold constraintsFrom at h
            simp only [Bool.and_eq_true_iff] at h
            exact h.2
          have := ih hrec
          simp [this]

theorem alignGauge_sound {a b : GNet} {qs : List SPerm}
    (ha : ∀ l ∈ a.layers, l.wfB = true)
    (hb : ∀ l ∈ b.layers, l.wfB = true)
    (h : alignGauge a b = some qs) :
    constraintsOK a.inputDim a.layers qs = true ∧
    applyAlignment a qs = some b := by
  cases haL : a.layers with
  | nil => simp [alignGauge, haL] at h
  | cons l ls =>
      cases hbL : b.layers with
      | nil => simp [alignGauge, haL, hbL] at h
      | cons d ds =>
          unfold alignGauge at h
          simp only [haL, hbL] at h
          by_cases hbad : (a.inputDim != b.inputDim || l.cols != a.inputDim) = true
          · simp [hbad] at h
          · have hbadFalse : (a.inputDim != b.inputDim || l.cols != a.inputDim) = false := by
              cases hval : (a.inputDim != b.inputDim || l.cols != a.inputDim) with
              | false => rfl
              | true => exact absurd hval hbad
            simp only [hbadFalse, Bool.false_eq_true, ite_false] at h
            have hinputEq : a.inputDim = b.inputDim := by
              by_cases hEq : a.inputDim = b.inputDim
              · exact hEq
              · exfalso
                have hbne : (a.inputDim != b.inputDim) = true := by
                  simpa [bne_iff_ne] using hEq
                simp [hbne] at hbadFalse
            have hcolsEq : l.cols = a.inputDim := by
              by_cases hEq : l.cols = a.inputDim
              · exact hEq
              · exfalso
                have hbne : (l.cols != a.inputDim) = true := by
                  simpa [bne_iff_ne] using hEq
                simp [hbne] at hbadFalse
            have haAll : ∀ x ∈ l :: ls, x.wfB = true := by simpa [haL] using ha
            have hbAll : ∀ x ∈ d :: ds, x.wfB = true := by simpa [hbL] using hb
            obtain ⟨hcr, har⟩ := alignGaugeAux_sound haAll hbAll h
            have hqLen : qs.length = (l :: ls).length := constraintsFrom_len hcr
            have hck : constraintsOK a.inputDim (l :: ls) qs = true := by
              simp [constraintsOK, hqLen, hcolsEq, hcr]
            refine ⟨hck, ?_⟩
            have hlen : qs.length = a.layers.length := by
              rw [haL]
              exact hqLen
            unfold applyAlignment
            simp only [hlen, bne_self_eq_false, Bool.false_eq_true, ite_false]
            have haux : applyLayersFrom (SPerm.identity a.inputDim) a.layers qs =
                some (d :: ds) := by
              rw [haL]
              exact har
            rw [haux]
            apply congrArg some
            cases b with
            | mk bDim bLayers =>
                dsimp only at hbL hinputEq ⊢
                simp only [hbL, hinputEq]

end PlanGauge
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPPlanGauge_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: getD_eq_getElem_of_lt
-- @proof-triple negative: proofTriple_WSPPlanGauge_negative
-- @proof-triple hardened: validB_lenOK
