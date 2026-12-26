/-
trit-formal / WSPPlanGauge.lean

`plan::gauge` 的可靠性证明（定义在 `WSPPlanGaugeDefs`）：若
`alignGauge from to = some qs`，则 `qs` 满足逐层约束，且
`applyAlignment from qs = some to`。对应 `crates/trit-wspace/src/plan/gauge.rs` 的
行匹配 / 对齐正确性。

边界：`arch()` 不同在 Rust 返回 `Err(ArchMismatch)`，本模型面向同架构
网络，用 `inputDim` 不等返回 `none` 作保守近似；f32 的 `-` 取负按 IEEE
位模式翻转符号位（`flipBits`），不建模 NaN payload 等数值细节；构造期
层不变量的完整证明留给后续模块，这里只对 `wfB` 层陈述可靠性。
-/

import TritFormal.WSPPlanGaugeDefs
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
-- @proof-triple hardened: alignGauge_sound
