/-
trit-formal / WSPLogicCompileAnyOut.lean

`WSPLogicCompileAny` 的输出层与整网语义续篇：输出层权重/偏置、整网前向等于
显式 DFA 求值、运行判决、L-C 存在程序、后缀无关性，以及任意前缀 lane 的可读性。
子层、AND 层与 OR 层留在前面的基础与 OR 续篇模块。
-/

import TritFormal.WSPLogicCompileAnyOr

namespace TritFormal
namespace WSP
namespace Logic

/-! ## 7. 输出层 -/

def compileOutW (d : Dfa) (maxLen : Nat) (j : Nat) : Trit :=
  if (acceptingOf d).isEmpty then .Unknown
  else if (acceptingOf d).any (fun s => s == j) then .True
  else if d.accept.length + maxLen * 3 ≤ j ∧
    j < d.accept.length + maxLen * 3 + ((acceptingOf d).length - 1) then .True
  else .Unknown

def compileOutB (d : Dfa) (_maxLen : Nat) : Trit :=
  if (acceptingOf d).isEmpty then .False else .Unknown

theorem compileOut_eq (d : Dfa) (maxLen : Nat) :
    compileOut d maxLen = mkLayer 1 (orWOf d maxLen)
      (fun _ j => compileOutW d maxLen j) (fun _ => compileOutB d maxLen) := by
  rfl

theorem compileOutW_true_mem (d : Dfa) (_maxLen j : Nat)
    (hmem : j ∈ acceptingOf d) :
    compileOutW d _maxLen j = .True := by
  have hne : (acceptingOf d).isEmpty = false := by
    cases h : (acceptingOf d).isEmpty with
    | false => rfl
    | true =>
        rw [List.isEmpty_iff] at h
        rw [h] at hmem
        simp at hmem
  have hany : (acceptingOf d).any (fun s => s == j) = true :=
    any_beq_true_of_mem (acceptingOf d) j hmem
  simp [compileOutW, hne, hany]

theorem compileOutW_true_const (d : Dfa) (maxLen j t : Nat)
    (hmem : (acceptingOf d).isEmpty = false)
    (hj : j = d.accept.length + maxLen * 3 + t)
    (ht : t < (acceptingOf d).length - 1) :
    compileOutW d maxLen j = .True := by
  have hnot : j ∉ acceptingOf d := by
    rw [hj]
    intro hmem
    have := acceptingOf_lt d (d.accept.length + maxLen * 3 + t) hmem
    omega
  have hany : (acceptingOf d).any (fun s => s == j) = false := by
    rw [any_beq_eq_hasTarget]
    exact hasTarget_false_of_not_mem (acceptingOf d) j hnot
  have hcond : d.accept.length + maxLen * 3 ≤ j ∧
      j < d.accept.length + maxLen * 3 + ((acceptingOf d).length - 1) := by
    rw [hj]; constructor <;> omega
  simp [compileOutW, hmem, hany, hcond]

theorem compileOutW_unknown_off (d : Dfa) (maxLen j : Nat)
    (hmem : (acceptingOf d).isEmpty = false)
    (hnot : j ∉ acceptingOf d)
    (hcond : ¬(d.accept.length + maxLen * 3 ≤ j ∧
      j < d.accept.length + maxLen * 3 + ((acceptingOf d).length - 1))) :
    compileOutW d maxLen j = .Unknown := by
  have hany : (acceptingOf d).any (fun s => s == j) = false := by
    rw [any_beq_eq_hasTarget]
    exact hasTarget_false_of_not_mem (acceptingOf d) j hnot
  simp [compileOutW, hmem, hany, hcond]

/-- 输出层单行的点积和加上偏置，等于接受状态指示（`1` 接受，`-1` 拒绝）。 -/
theorem compileOut_pre_eq (d : Dfa) (maxLen q : Nat) (w : List Trit)
    (hq : q < d.accept.length) :
    ((List.range (orWOf d maxLen)).map (fun j =>
      (compileOutW d maxLen j).toInt *
      ((compileLane d maxLen q w).getD j .Unknown).toInt)).sum +
      (compileOutB d maxLen).toInt =
      if d.accept.getD q false then (1 : Int) else -1 := by
  let k := d.accept.length
  let src := acceptingOf d
  let L := src.length
  let consts : List Nat := (List.range (L - 1)).map (fun t => k + maxLen * 3 + t)
  let S : List Nat := src ++ consts
  let f : Nat → Int := fun j =>
    (compileOutW d maxLen j).toInt *
    ((compileLane d maxLen q w).getD j .Unknown).toInt
  by_cases hempty : (acceptingOf d).isEmpty = true
  · have hb : compileOutB d maxLen = .False := by simp [compileOutB, hempty]
    have hacc : d.accept.getD q false = false :=
      acceptingOf_empty_getD_false d hempty q hq
    have hsum : ((List.range (orWOf d maxLen)).map f).sum = 0 := by
      apply sum_eq_zero_of_forall
      intro x hx
      simp only [List.mem_map, List.mem_range] at hx
      rcases hx with ⟨j, hj, rfl⟩
      have hw : compileOutW d maxLen j = .Unknown := by
        simp [compileOutW, hempty]
      simp [f, hw, Trit.toInt]
    rw [hsum, hb, hacc]
    simp [Trit.toInt]
  · have hemptyFalse : (acceptingOf d).isEmpty = false := by
      cases h : (acceptingOf d).isEmpty with
      | false => rfl
      | true => exact absurd h hempty
    have hne : src ≠ [] := by
      simpa [src] using (List.isEmpty_eq_false_iff.mp hemptyFalse)
    have hLpos : 0 < L := by
      have hlen : 0 < src.length := by
        cases h : src with
        | nil => exact absurd h hne
        | cons x xs => simp
      simpa [L] using hlen
    have hLle : L ≤ k := by simpa [src, k, L] using acceptingOf_length_le d
    have hsrcNodup : src.Nodup := acceptingOf_nodup d
    have hconstNodup : consts.Nodup := by
      change List.Pairwise (fun x y => x ≠ y)
        ((List.range (L - 1)).map (fun t => k + maxLen * 3 + t))
      exact List.Pairwise.map (fun t => k + maxLen * 3 + t)
        (by intro x y hxy; omega) (range_nodup (L - 1))
    have hdisj : ∀ x ∈ src, ∀ y ∈ consts, x ≠ y := by
      intro x hx y hy
      have hxlt : x < k := acceptingOf_lt d x hx
      simp only [consts, List.mem_map, List.mem_range] at hy
      rcases hy with ⟨t, ht, rfl⟩
      omega
    have hSnd : S.Nodup := by
      rw [List.nodup_append]
      exact ⟨hsrcNodup, hconstNodup, hdisj⟩
    have hSlt : ∀ s ∈ S, s < orWOf d maxLen := by
      intro s hs
      simp only [S, List.mem_append] at hs
      rcases hs with hsrc | hconst
      · have hsrc' := acceptingOf_lt d s hsrc
        simp only [orWOf]; omega
      · simp only [consts, List.mem_map, List.mem_range] at hconst
        rcases hconst with ⟨t, ht, rfl⟩
        have htlt : t < L - 1 := by simpa [L] using ht
        have hLc : L - 1 ≤ cOf d := by
          have hc : (acceptingOf d).length - 1 ≤
              Nat.max (maxSources d) (acceptingOf d).length - 1 :=
            Nat.sub_le_sub_right (Nat.le_max_right _ _) 1
          simpa [cOf, src, L] using hc
        simp only [orWOf]; omega
    have hzero : ∀ j, j < orWOf d maxLen → j ∉ S → f j = 0 := by
      intro j hj hjs
      have hnotSrc : j ∉ src := by
        intro hmem; exact hjs (by simp [S, hmem])
      have hcond : ¬(k + maxLen * 3 ≤ j ∧
          j < k + maxLen * 3 + (L - 1)) := by
        intro hc
        have hmem : j ∈ consts := by
          simp only [consts, List.mem_map, List.mem_range]
          exact ⟨j - (k + maxLen * 3), by omega, by omega⟩
        exact hjs (by simp [S, hmem])
      simp [f, Trit.toInt, Int.zero_mul,
        compileOutW_unknown_off d maxLen j hemptyFalse hnotSrc (by simpa [k, L] using hcond)]
    rw [sum_range_support (n := orWOf d maxLen) (f := f) (S := S) hSnd hSlt hzero]
    rw [List.map_append, List.sum_append]
    have hsrcMap : src.map f = src.map (fun s => if s = q then (1 : Int) else -1) := by
      apply List.map_congr_left
      intro s hmem
      have hslt : s < k := acceptingOf_lt d s hmem
      have hw := compileOutW_true_mem d maxLen s hmem
      have hval := compileLane_getD_state d maxLen q s w hslt
      change (compileOutW d maxLen s).toInt *
        ((compileLane d maxLen q w).getD s .Unknown).toInt =
          if s = q then (1 : Int) else -1
      rw [hw, hval]
      simp only [Trit.toInt]
      rw [Int.one_mul]
      change Trit.toInt ((stateBits d.accept.length q).getD s .Unknown) =
        if s = q then (1 : Int) else -1
      rw [stateBits_getD_lt d.accept.length q s (by simpa [k] using hslt)]
      by_cases h : s = q <;> simp [h, Trit.toInt]
    rw [hsrcMap, sum_map_has src hsrcNodup q]
    have hconstMap : consts.map f = (List.range (L - 1)).map (fun _ => (1 : Int)) := by
      change ((List.range (L - 1)).map (fun t => k + maxLen * 3 + t)).map f = _
      rw [List.map_map]
      apply List.map_congr_left
      intro t ht
      have ht' : t < L - 1 := by simpa [L] using List.mem_range.mp ht
      have hw := compileOutW_true_const d maxLen (k + maxLen * 3 + t) t hemptyFalse rfl ht'
      have hpad : (compileLane d maxLen q w).getD (k + maxLen * 3 + t) .Unknown = .True := by
        apply compileLane_getD_pad d maxLen q
        · omega
        · have hmemS : k + maxLen * 3 + t ∈ S := by
            simp only [S, List.mem_append, consts, List.mem_map, List.mem_range]
            exact Or.inr ⟨t, by simpa [L] using List.mem_range.mpr ht', rfl⟩
          exact hSlt (k + maxLen * 3 + t) hmemS
      change (compileOutW d maxLen (k + maxLen * 3 + t)).toInt *
        ((compileLane d maxLen q w).getD (k + maxLen * 3 + t) .Unknown).toInt = 1
      rw [hw, hpad]
      rfl
    rw [hconstMap, sum_range_const2 (L - 1) 1]
    simp only [Int.mul_one]
    have hcast : (L : Int) = ((L - 1 : Nat) : Int) + 1 := by
      have h : L - 1 + 1 = L := Nat.sub_add_cancel hLpos
      rw [← h]
      exact Int.natCast_add (L - 1) 1
    have hb : compileOutB d maxLen = .Unknown := by simp [compileOutB, hempty]
    rw [hb]
    simp only [Trit.toInt, Int.add_zero, src]
    by_cases hhit : hasTarget (acceptingOf d) q = true
    · have hmem : q ∈ acceptingOf d := mem_of_hasTarget_true (acceptingOf d) q hhit
      have hacc : d.accept.getD q false = true :=
        (acceptingOf_mem_iff_accept d q hq).mp hmem
      rw [ite_eq_left hhit, ite_eq_left hacc, hcast]
      omega
    · have hfalse : hasTarget (acceptingOf d) q = false := by
        cases hv : hasTarget (acceptingOf d) q with
        | false => rfl
        | true => exact absurd hv hhit
      have hnotmem : q ∉ acceptingOf d :=
        not_mem_of_hasTarget_false (acceptingOf d) q hfalse
      have hacc : d.accept.getD q false = false := by
        cases h : d.accept.getD q false with
        | false => rfl
        | true => exact absurd ((acceptingOf_mem_iff_accept d q hq).mpr h) hnotmem
      have hacc' : d.accept[q]?.getD false = false := by
        simpa [List.getD_eq_getElem?_getD] using hacc
      rw [ite_eq_right (Bool.eq_false_iff.mp hfalse), ite_eq_right (by simp [hacc']), hcast]
      omega

def compileOutLane (d : Dfa) (q : Nat) : List Trit :=
  [if d.accept.getD q false then .True else .False]

theorem compileOutLane_length (d : Dfa) (q : Nat) : (compileOutLane d q).length = 1 := rfl

/-- 输出层的精确输出：单行 `1`，值 = 当前状态是否接受。 -/
theorem compileOut_act (d : Dfa) (maxLen q : Nat) (w : List Trit)
    (hq : q < d.accept.length) :
    (compileOut d maxLen).act (compileLane d maxLen q w) = compileOutLane d q := by
  let x := compileLane d maxLen q w
  apply List.ext_getElem
  · rw [Layer_act_length (compileOut d maxLen) x
      (compileOut_w_len d maxLen) (compileOut_b_len d maxLen),
      compileOut_rows, compileOutLane_length]
  · intro i hi1 hi2
    have hrow : i < (compileOut d maxLen).rows := by
      have h := hi1
      rw [Layer_act_length (compileOut d maxLen) x
        (compileOut_w_len d maxLen) (compileOut_b_len d maxLen), compileOut_rows] at h
      exact h
    have hi0 : i = 0 := by
      have h := hi2
      rw [compileOutLane_length] at h
      omega
    have hrow0 : 0 < (compileOut d maxLen).rows := by simpa [hi0] using hrow
    simp only [hi0]
    rw [List.getElem_eq_getD, List.getElem_eq_getD]
    rw [Layer.act_getD (compileOut d maxLen) x 0 hrow0
      (compileOut_w_len d maxLen) (compileOut_b_len d maxLen)]
    change signOf (preAct ((compileOut d maxLen).w.getD 0 [])
      x ((compileOut d maxLen).b.getD 0 .Unknown)) =
        (compileOutLane d q).getD 0 .Unknown
    rw [compileOut_eq]
    rw [preAct_mkLayer (rows := 1) (cols := orWOf d maxLen)
      (wf := fun _ j => compileOutW d maxLen j)
      (bf := fun _ => compileOutB d maxLen)
      (x := x) (compileLane_length d maxLen q w) 0 (by simp)]
    rw [Int.add_comm]
    rw [compileOut_pre_eq d maxLen q w hq]
    by_cases hacc : d.accept.getD q false
    · have hacc' : d.accept[q]?.getD false = true := by
        simpa [List.getD_eq_getElem?_getD] using hacc
      simp [hacc', signOf, compileOutLane]
    · have hacc' : d.accept[q]?.getD false = false := by
        simpa [List.getD_eq_getElem?_getD] using hacc
      simp [hacc', signOf, compileOutLane]

/-- `Dfa.WF` 直接给出 `step3` 的状态闭合。 -/
theorem Dfa.wf_step3_closed (d : Dfa) (hwf : d.WF) :
    ∀ q, q < d.accept.length → ∀ a : Fin 3, d.step3 q a.val < d.accept.length := by
  intro q hq a
  have hq' := hwf.2 q hq
  have ha : a.val = 0 ∨ a.val = 1 ∨ a.val = 2 := by
    have := a.isLt
    omega
  rcases ha with h0 | h1 | h2
  · rw [h0]
    simpa [Dfa.step3] using hq'.1
  · rw [h1]
    simpa [Dfa.step3] using hq'.2
  · rw [h2]
    simpa [Dfa.step3]

theorem forwardLayers_append (l₁ l₂ : List Layer) (x : List Trit) :
    forwardLayers (l₁ ++ l₂) x = forwardLayers l₂ (forwardLayers l₁ x) := by
  induction l₁ generalizing x with
  | nil => rfl
  | cons l ls ih => simp [forwardLayers, ih]

/-- 前缀 `n` 对 `[AND, OR]` 层后，状态正好是 DFA 走前 `n` 个符号后的 one-hot lane。 -/
theorem compile_steps_lane (d : Dfa) (maxLen : Nat) (w : List Trit)
    (q n : Nat) (hwf : d.WF) (hq : q < d.accept.length) (hn : n ≤ maxLen) :
    forwardLayers
      (((List.range n).flatMap fun step => [compileAnd d maxLen step, compileOr d maxLen]))
      (compileLane d maxLen q w) =
      compileLane d maxLen (lastStep d q (symbolsOf w n)) w := by
  induction n generalizing q with
  | zero => rfl
  | succ n ih =>
      have hn' : n ≤ maxLen := by omega
      have hstep : n < maxLen := by omega
      rw [List.range_succ, List.flatMap_append, forwardLayers_append]
      rw [ih q hq hn']
      have hcl := Dfa.wf_step3_closed d hwf
      have hqn : lastStep d q (symbolsOf w n) < d.accept.length :=
        lastStep_bound d hcl q hq (symbolsOf w n)
      change (compileOr d maxLen).act
        ((compileAnd d maxLen n).act
          (compileLane d maxLen (lastStep d q (symbolsOf w n)) w)) =
        compileLane d maxLen (lastStep d q (symbolsOf w (n + 1))) w
      rw [compileAnd_act d maxLen n (lastStep d q (symbolsOf w n)) w hqn hstep]
      rw [compileOr_act d maxLen n (lastStep d q (symbolsOf w n)) w hqn hstep]
      simp [compileOrLane, compileLane, symbolsOf_succ, lastStep_append]

/-- `compile` 的整网输出：前 `max_len` 步后读接受状态。 -/
theorem compile_forward_eq (d : Dfa) (maxLen : Nat) (w : List Trit)
    (hwf : d.WF) (hbin : ∀ t ∈ w, t = .False ∨ t = .True) :
    Net.forward (compile d maxLen) (encode3 w maxLen) =
      [if d.run (w.take maxLen) then .True else .False] := by
  let pairs := (List.range maxLen).flatMap fun step =>
    [compileAnd d maxLen step, compileOr d maxLen]
  have hcl := Dfa.wf_step3_closed d hwf
  have hlast : lastStep d d.start (symbolsOf w maxLen) < d.accept.length :=
    lastStep_bound d hcl d.start hwf.1 (symbolsOf w maxLen)
  have hq : d.stateOf (w.take maxLen) < d.accept.length := by
    simpa [lastStep_symbolsOf_stateOf d w hbin maxLen] using hlast
  change forwardLayers ((compile d maxLen).layers) (encode3 w maxLen) = _
  rw [compile_layers_eq]
  change forwardLayers
    (compileInit d maxLen :: (pairs ++ [compileOut d maxLen]))
    (encode3 w maxLen) = _
  change forwardLayers (pairs ++ [compileOut d maxLen])
    ((compileInit d maxLen).act (encode3 w maxLen)) = _
  rw [compileInit_act d maxLen w]
  rw [forwardLayers_append]
  rw [compile_steps_lane d maxLen w d.start maxLen hwf hwf.1 (by omega)]
  rw [lastStep_symbolsOf_stateOf d w hbin maxLen]
  change forwardLayers [compileOut d maxLen]
    (compileLane d maxLen (d.stateOf (w.take maxLen)) w) = _
  change (compileOut d maxLen).act
    (compileLane d maxLen (d.stateOf (w.take maxLen)) w) = _
  rw [compileOut_act d maxLen (d.stateOf (w.take maxLen)) w hq]
  simp [compileOutLane, Dfa.run]

/-- `compile` 的布尔读数（对应 Rust `compile::run`）。 -/
def compileRun (d : Dfa) (maxLen : Nat) (w : List Trit) : Bool :=
  match (Net.forward (compile d maxLen) (encode3 w maxLen)).head? with
  | some .True => true
  | _ => false

theorem compile_run_eq (d : Dfa) (maxLen : Nat) (w : List Trit)
    (hwf : d.WF) (hbin : ∀ t ∈ w, t = .False ∨ t = .True) :
    compileRun d maxLen w = d.run (w.take maxLen) := by
  unfold compileRun
  rw [compile_forward_eq d maxLen w hwf hbin]
  by_cases h : d.run (w.take maxLen) <;> simp [h]

/-- **`compile` 的 L-C（声明域）**：存在显式 DFA `P`，使 `compile` 网络在 `allWords maxLen`
上与 `P.run` 逐串一致。 -/
theorem compile_LC_program_exists (d : Dfa) (maxLen : Nat) (hwf : d.WF) :
    ∃ P : Dfa, P.WF ∧ ∀ w, w ∈ allWords maxLen →
      compileRun d maxLen w = P.run w := by
  refine ⟨fromAccepts maxLen (fun u => d.run u), fromAccepts_wf maxLen _, ?_⟩
  intro w hw
  rw [compile_run_eq d maxLen w hwf (mem_allWords_binary hw)]
  rw [fromAccepts_run_eq maxLen (fun u => d.run u) w hw]
  rw [List.take_of_length_le (mem_allWords_length hw)]

theorem symbolOf_drop (w : List Trit) (start t : Nat) :
    symbolOf (w.drop start) t = symbolOf w (start + t) := by
  unfold symbolOf
  rw [List.getElem?_drop]

/-- 从任意中间状态 `q` 重置后，跑 `start` 之后的 `n` 组 `[AND, OR]` 层：
轨迹恰好是从 `q` 出发、在 `w.drop start` 上前进 `n` 步的 DFA 状态 lane。 -/
theorem compile_suffix_lane (d : Dfa) (maxLen : Nat) (w : List Trit)
    (start n q : Nat) (hwf : d.WF) (hq : q < d.accept.length)
    (hbound : start + n ≤ maxLen) :
    forwardLayers
      (((List.range n).flatMap fun t =>
        [compileAnd d maxLen (start + t), compileOr d maxLen]))
      (compileLane d maxLen q w) =
      compileLane d maxLen (lastStep d q (symbolsOf (w.drop start) n)) w := by
  induction n generalizing q with
  | zero => rfl
  | succ n ih =>
      have hn : start + n ≤ maxLen := by omega
      have hstep : start + n < maxLen := by omega
      rw [List.range_succ, List.flatMap_append, forwardLayers_append]
      rw [ih q hq hn]
      have hcl := Dfa.wf_step3_closed d hwf
      have hqn : lastStep d q (symbolsOf (w.drop start) n) < d.accept.length :=
        lastStep_bound d hcl q hq (symbolsOf (w.drop start) n)
      change (compileOr d maxLen).act
        ((compileAnd d maxLen (start + n)).act
          (compileLane d maxLen (lastStep d q (symbolsOf (w.drop start) n)) w)) =
        compileLane d maxLen
          (lastStep d q (symbolsOf (w.drop start) (n + 1))) w
      rw [compileAnd_act d maxLen (start + n)
        (lastStep d q (symbolsOf (w.drop start) n)) w hqn hstep]
      rw [compileOr_act d maxLen (start + n)
        (lastStep d q (symbolsOf (w.drop start) n)) w hqn hstep]
      simp [compileOrLane, compileLane, symbolsOf_succ, lastStep_append, symbolOf_drop]

def Dfa.stateOfFrom (d : Dfa) (q : Nat) (w : List Trit) : Nat :=
  w.foldl (fun s t => d.step s t) q

def Dfa.runFrom (d : Dfa) (q : Nat) (w : List Trit) : Bool :=
  d.accept.getD (d.stateOfFrom q w) false

theorem lastStep_symbolsOf_stateOf_from (d : Dfa) (q : Nat) (w : List Trit)
    (hw : ∀ t ∈ w, t = .False ∨ t = .True) (n : Nat) :
    lastStep d q (symbolsOf w n) = d.stateOfFrom q (w.take n) := by
  induction n generalizing q with
  | zero => rfl
  | succ n ih =>
      rw [symbolsOf_succ, lastStep_append, ih]
      rw [List.take_add_one]
      simp only [Dfa.stateOfFrom, List.foldl_append]
      cases h : w[n]? with
      | none =>
          rw [symbolOf_none w n h]
          simp [Dfa.step3]
      | some t =>
          have hb : t = .False ∨ t = .True := hw t (List.mem_of_getElem? h)
          rw [symbolOf_some_bool w n t h hb]
          rcases hb with rfl | rfl <;> simp [Dfa.step3, Dfa.step]

/-- 任意前缀 `n ≤ max_len` 的中间 lane 都可读，且状态就是 `d.stateOf`。 -/
theorem compile_steps_lane_read (d : Dfa) (maxLen : Nat) (w : List Trit) (n : Nat)
    (hwf : d.WF) (hbin : ∀ t ∈ w, t = .False ∨ t = .True) (hn : n ≤ maxLen) :
    forwardLayers
      (((List.range n).flatMap fun step => [compileAnd d maxLen step, compileOr d maxLen]))
      (compileLane d maxLen d.start w) =
      compileLane d maxLen (d.stateOf (w.take n)) w := by
  rw [compile_steps_lane d maxLen w d.start n hwf hwf.1 hn]
  rw [lastStep_symbolsOf_stateOf d w hbin n]

/-- **`compile` 的 L-D（可干预 + 可承重）**：在任意 `start ≤ max_len` 处把状态重置为任意
`q < k`，再跑剩余层，输出等于显式 `runFrom q` 在剩余串上的判决。 -/
theorem compile_suffix_forward (d : Dfa) (maxLen : Nat) (w : List Trit)
    (start q : Nat) (hwf : d.WF) (hq : q < d.accept.length)
    (hbin : ∀ t ∈ w, t = .False ∨ t = .True) (hstart : start ≤ maxLen) :
    forwardLayers
      ((((List.range (maxLen - start)).flatMap fun t =>
        [compileAnd d maxLen (start + t), compileOr d maxLen])) ++
        [compileOut d maxLen])
      (compileLane d maxLen q w) =
      [if d.runFrom q ((w.drop start).take (maxLen - start)) then .True else .False] := by
  let m := maxLen - start
  let suffix := (List.range m).flatMap fun t =>
    [compileAnd d maxLen (start + t), compileOr d maxLen]
  have hcl := Dfa.wf_step3_closed d hwf
  have hbinDrop : ∀ t ∈ w.drop start, t = .False ∨ t = .True :=
    fun t ht => hbin t (List.mem_of_mem_drop ht)
  have hlast : lastStep d q (symbolsOf (w.drop start) m) < d.accept.length :=
    lastStep_bound d hcl q hq (symbolsOf (w.drop start) m)
  have hqout : d.stateOfFrom q ((w.drop start).take m) < d.accept.length := by
    simpa [lastStep_symbolsOf_stateOf_from d q (w.drop start) hbinDrop m] using hlast
  change forwardLayers (suffix ++ [compileOut d maxLen]) (compileLane d maxLen q w) = _
  rw [forwardLayers_append]
  rw [compile_suffix_lane d maxLen w start m q hwf hq (by omega)]
  rw [lastStep_symbolsOf_stateOf_from d q (w.drop start) hbinDrop m]
  change forwardLayers [compileOut d maxLen]
    (compileLane d maxLen (d.stateOfFrom q ((w.drop start).take m)) w) = _
  change (compileOut d maxLen).act
    (compileLane d maxLen (d.stateOfFrom q ((w.drop start).take m)) w) = _
  rw [compileOut_act d maxLen (d.stateOfFrom q ((w.drop start).take m)) w hqout]
  simp [compileOutLane, Dfa.runFrom, m]

/-- **负结果（长度边界）**：`compile` 只读前 `max_len` 个符号；当 `w` 已不短于
`max_len` 时，追加任意后缀都不改变输出。不能把 `compile` 冒充任意长度 DFA。 -/
theorem compile_ignores_suffix (d : Dfa) (maxLen : Nat) (w extra : List Trit)
    (hwf : d.WF) (hbinW : ∀ t ∈ w, t = .False ∨ t = .True)
    (hbinE : ∀ t ∈ extra, t = .False ∨ t = .True)
    (hlen : maxLen ≤ w.length) :
    compileRun d maxLen (w ++ extra) = compileRun d maxLen w := by
  have hbinAll : ∀ t ∈ w ++ extra, t = .False ∨ t = .True := by
    intro t ht
    rcases List.mem_append.mp ht with hw | he
    · exact hbinW t hw
    · exact hbinE t he
  rw [compile_run_eq d maxLen (w ++ extra) hwf hbinAll]
  rw [compile_run_eq d maxLen w hwf hbinW]
  rw [List.take_append_of_le_length hlen]
-- @proof-triple positive: compile_forward_eq
-- @proof-triple negative: compileOutW_unknown_off
-- @proof-triple hardened: compile_run_eq

end Logic
end WSP
end TritFormal
