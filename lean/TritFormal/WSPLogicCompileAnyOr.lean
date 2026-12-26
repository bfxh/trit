/-
trit-formal / WSPLogicCompileAnyOr.lean

`WSPLogicCompileAny` 的 OR 层与接受行续篇：OR 层权重/偏置、逐列点积与
`compileOr_act`，以及接受状态行列表 `acceptingOf` 的成员与去重性质。基础子层、
层形状、列表工具、初始化层与 AND 层留在 `TritFormal.WSPLogicCompileAny`。
-/

import TritFormal.WSPLogicCompileAny

namespace TritFormal
namespace WSP
namespace Logic

/-! ## 6. OR 层 -/

/-- OR 层权重，独立命名以便逐行证明。 -/
def compileOrW (d : Dfa) (maxLen : Nat) (i j : Nat) : Trit :=
  if i < d.accept.length then
    let src := sourcesFor d i
    if src.isEmpty then .Unknown
    else if src.any (fun s => s == j) then .True
    else if 3 * d.accept.length + maxLen * 3 ≤ j ∧
      j < 3 * d.accept.length + maxLen * 3 + (src.length - 1) then .True
    else .Unknown
  else if i < d.accept.length + maxLen * 3 then
    if j = 3 * d.accept.length + (i - d.accept.length) then .True else .Unknown
  else .Unknown

/-- OR 层偏置。 -/
def compileOrB (d : Dfa) (maxLen : Nat) (i : Nat) : Trit :=
  if i < d.accept.length then
    if (sourcesFor d i).isEmpty then .False else .Unknown
  else if d.accept.length + maxLen * 3 ≤ i then .True else .Unknown

theorem compileOr_eq (d : Dfa) (maxLen : Nat) :
    compileOr d maxLen = mkLayer (orWOf d maxLen) (andWOf d maxLen)
      (compileOrW d maxLen) (compileOrB d maxLen) := by
  rfl

/-- OR 层的完整期望输出：新状态 one-hot ++ 输入直通 ++ 常量真。 -/
def compileOrLane (d : Dfa) (maxLen q a : Nat) (w : List Trit) : List Trit :=
  stateBits d.accept.length (d.step3 q a) ++
    (encode3 w maxLen ++ List.replicate (cOf d) .True)

theorem compileOrLane_length (d : Dfa) (maxLen q a : Nat) (w : List Trit) :
    (compileOrLane d maxLen q a w).length = orWOf d maxLen := by
  simp [compileOrLane, stateBits_length, encode3_length, List.length_append, orWOf]
  omega

theorem compileOrLane_getD_state (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hi : i < d.accept.length) :
    (compileOrLane d maxLen q a w).getD i .Unknown =
      (stateBits d.accept.length (d.step3 q a)).getD i .Unknown := by
  rw [compileOrLane, getD_append, stateBits_length]
  rw [ite_eq_left hi]

theorem compileOrLane_getD_input (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hlo : d.accept.length ≤ i) (hhi : i < d.accept.length + maxLen * 3) :
    (compileOrLane d maxLen q a w).getD i .Unknown =
      (encode3 w maxLen).getD (i - d.accept.length) .Unknown := by
  rw [compileOrLane, getD_append, stateBits_length]
  have hnot : ¬ i < d.accept.length := by omega
  rw [ite_eq_right hnot]
  rw [getD_append, encode3_length]
  have hlt : i - d.accept.length < maxLen * 3 := by omega
  rw [ite_eq_left hlt]

theorem compileOrLane_getD_pad (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hlo : d.accept.length + maxLen * 3 ≤ i) (hhi : i < orWOf d maxLen) :
    (compileOrLane d maxLen q a w).getD i .Unknown = .True := by
  rw [compileOrLane, getD_append, stateBits_length]
  have hnot : ¬ i < d.accept.length := by omega
  rw [ite_eq_right hnot]
  rw [getD_append, encode3_length]
  have hnot2 : ¬ i - d.accept.length < maxLen * 3 := by omega
  rw [ite_eq_right hnot2]
  rw [getD_replicate]
  have hlt : i - d.accept.length - maxLen * 3 < cOf d := by
    simp only [orWOf] at hhi
    omega
  rw [ite_eq_left hlt]

theorem compileOrW_true_mem (d : Dfa) (maxLen j i : Nat)
    (hj : j < d.accept.length) (hmem : i ∈ sourcesFor d j) :
    compileOrW d maxLen j i = .True := by
  have hne : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hany : (sourcesFor d j).any (fun s => s == i) = true :=
    any_beq_true_of_mem (sourcesFor d j) i hmem
  simp [compileOrW, hj, hne, hany]

theorem compileOrW_true_const (d : Dfa) (maxLen j i t : Nat)
    (hj : j < d.accept.length)
    (hi : i = 3 * d.accept.length + maxLen * 3 + t)
    (ht : t < (sourcesFor d j).length - 1) :
    compileOrW d maxLen j i = .True := by
  have hne : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hnot : i ∉ sourcesFor d j := by
    rw [hi]
    intro hmem
    have := sourcesFor_lt d j (3 * d.accept.length + maxLen * 3 + t) hmem
    omega
  have hany : (sourcesFor d j).any (fun s => s == i) = false := by
    rw [any_beq_eq_hasTarget]
    exact hasTarget_false_of_not_mem (sourcesFor d j) i hnot
  have hcond : 3 * d.accept.length + maxLen * 3 ≤ i ∧
      i < 3 * d.accept.length + maxLen * 3 + ((sourcesFor d j).length - 1) := by
    rw [hi]; constructor <;> omega
  simp [compileOrW, hj, hne, hany, hcond]

theorem compileOrW_unknown_off (d : Dfa) (maxLen j i : Nat)
    (hj : j < d.accept.length) (hnot : i ∉ sourcesFor d j)
    (hcond : ¬(3 * d.accept.length + maxLen * 3 ≤ i ∧
      i < 3 * d.accept.length + maxLen * 3 + ((sourcesFor d j).length - 1))) :
    compileOrW d maxLen j i = .Unknown := by
  have hne : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hany : (sourcesFor d j).any (fun s => s == i) = false := by
    rw [any_beq_eq_hasTarget]
    exact hasTarget_false_of_not_mem (sourcesFor d j) i hnot
  simp [compileOrW, hj, hne, hany, hcond]

/-- OR 层状态行的点积和：所有源各贡献 ±1，常量补 `L-1` 个 `+1`。 -/
theorem compileOr_state_sum (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hq : q < d.accept.length) (ha : a < 3) (hi : i < d.accept.length) :
    ((List.range (andWOf d maxLen)).map (fun j =>
      (compileOrW d maxLen i j).toInt *
      ((compileAndLane d maxLen q a w).getD j .Unknown).toInt)).sum =
      if d.step3 q a = i then (1 : Int) else -1 := by
  let k := d.accept.length
  let src := sourcesFor d i
  let L := src.length
  let target : Nat := 3 * q + a
  let consts : List Nat := (List.range (L - 1)).map (fun t => 3 * k + maxLen * 3 + t)
  let S : List Nat := src ++ consts
  let f : Nat → Int := fun j =>
    (compileOrW d maxLen i j).toInt *
    ((compileAndLane d maxLen q a w).getD j .Unknown).toInt
  have hLpos : 0 < L := by
    have hne : src ≠ [] := by
      rw [← List.isEmpty_eq_false_iff]
      exact sourcesFor_nonempty d i hi
    have hlen : 0 < src.length := by
      cases h : src with
      | nil => exact absurd h hne
      | cons x xs => simp
    simpa [L] using hlen
  have hLmax : L ≤ maxSources d := sourcesFor_length_le_maxSources2 d i hi
  have hsrcNodup : src.Nodup := sourcesFor_nodup2 d i
  have hconstNodup : consts.Nodup := by
    change List.Pairwise (fun x y => x ≠ y)
      ((List.range (L - 1)).map (fun t => 3 * k + maxLen * 3 + t))
    exact List.Pairwise.map (fun t => 3 * k + maxLen * 3 + t)
      (by intro x y hxy; omega) (range_nodup (L - 1))
  have hdisj : ∀ x ∈ src, ∀ y ∈ consts, x ≠ y := by
    intro x hx y hy
    have hxlt : x < 3 * k := sourcesFor_lt d i x hx
    simp only [consts, List.mem_map, List.mem_range] at hy
    rcases hy with ⟨t, ht, rfl⟩
    omega
  have hSnd : S.Nodup := by
    rw [List.nodup_append]
    exact ⟨hsrcNodup, hconstNodup, hdisj⟩
  have hSlt : ∀ s ∈ S, s < andWOf d maxLen := by
    intro s hs
    simp only [S, List.mem_append] at hs
    rcases hs with hsrc | hconst
    · have hsrc' := sourcesFor_lt d i s hsrc
      simp only [andWOf]; omega
    · simp only [consts, List.mem_map, List.mem_range] at hconst
      rcases hconst with ⟨t, ht, rfl⟩
      have htlt : t < maxSources d - 1 :=
        Nat.lt_of_lt_of_le ht (Nat.sub_le_sub_right hLmax 1)
      have hmaxpos : 0 < maxSources d := by omega
      have hc : maxSources d - 1 ≤ cOf d := by
        simpa [cOf] using Nat.sub_le_sub_right
          (Nat.le_max_left (maxSources d) (acceptingOf d).length) 1
      simp only [andWOf]; omega
  have hzero : ∀ i', i' < andWOf d maxLen → i' ∉ S → f i' = 0 := by
    intro i' hi' his
    have hnotSrc : i' ∉ src := by
      intro hmem
      exact his (by simp [S, hmem])
    have hcond : ¬(3 * k + maxLen * 3 ≤ i' ∧
        i' < 3 * k + maxLen * 3 + (L - 1)) := by
      intro hc
      have hmem : i' ∈ consts := by
        simp only [consts, List.mem_map, List.mem_range]
        exact ⟨i' - (3 * k + maxLen * 3), by omega, by omega⟩
      exact his (by simp [S, hmem])
    simp [f, Trit.toInt, Int.zero_mul,
      compileOrW_unknown_off d maxLen i i' hi hnotSrc (by simpa [k, L] using hcond)]
  rw [sum_range_support (n := andWOf d maxLen) (f := f) (S := S) hSnd hSlt hzero]
  rw [List.map_append, List.sum_append]
  have hsrcMap : src.map f = src.map (fun s => if s = target then (1 : Int) else -1) := by
    apply List.map_congr_left
    intro s hmem
    have hslt : s < 3 * k := sourcesFor_lt d i s hmem
    have hw := compileOrW_true_mem d maxLen i s hi hmem
    have hval := compileAndLane_state_value d maxLen q a s w hslt
    change (compileOrW d maxLen i s).toInt *
      ((compileAndLane d maxLen q a w).getD s .Unknown).toInt =
        if s = target then (1 : Int) else -1
    rw [hw, hval]
    by_cases h : s = 3 * q + a <;> simp [h, target, Trit.toInt]
  rw [hsrcMap, sum_map_has src hsrcNodup target]
  have hconstMap : consts.map f = (List.range (L - 1)).map (fun _ => (1 : Int)) := by
    change ((List.range (L - 1)).map (fun t => 3 * k + maxLen * 3 + t)).map f = _
    rw [List.map_map]
    apply List.map_congr_left
    intro t ht
    have ht' : t < L - 1 := by simpa [L] using List.mem_range.mp ht
    have hw := compileOrW_true_const d maxLen i (3 * k + maxLen * 3 + t) t hi rfl ht'
    have hpad : (compileAndLane d maxLen q a w).getD
        (3 * k + maxLen * 3 + t) .Unknown = .True := by
      apply compileAndLane_getD_pad d maxLen q a
      · omega
      · have hmemS : 3 * k + maxLen * 3 + t ∈ S := by
          simp only [S, List.mem_append, consts, List.mem_map, List.mem_range]
          exact Or.inr ⟨t, by simpa [L] using List.mem_range.mpr ht', rfl⟩
        exact hSlt (3 * k + maxLen * 3 + t) hmemS
    change (compileOrW d maxLen i (3 * k + maxLen * 3 + t)).toInt *
      ((compileAndLane d maxLen q a w).getD (3 * k + maxLen * 3 + t) .Unknown).toInt = 1
    rw [hw, hpad]
    rfl
  rw [hconstMap, sum_range_const2 (L - 1) 1]
  simp only [Int.mul_one]
  have hcast : (L : Int) = ((L - 1 : Nat) : Int) + 1 := by
    have h : L - 1 + 1 = L := Nat.sub_add_cancel hLpos
    rw [← h]
    exact Int.natCast_add (L - 1) 1
  simp only [target, src]
  by_cases hhit : hasTarget (sourcesFor d i) (3 * q + a) = true
  · have hmem : 3 * q + a ∈ sourcesFor d i :=
      mem_of_hasTarget_true (sourcesFor d i) (3 * q + a) hhit
    have hstep : d.step3 q a = i := (mem_sourcesFor_cell d i q a hq ha).mp hmem
    rw [ite_eq_left hhit, ite_eq_left hstep, hcast]
    omega
  · have hfalse : hasTarget (sourcesFor d i) (3 * q + a) = false := by
      cases hv : hasTarget (sourcesFor d i) (3 * q + a) with
      | false => rfl
      | true => exact absurd hv hhit
    have hnotmem : 3 * q + a ∉ sourcesFor d i :=
      not_mem_of_hasTarget_false (sourcesFor d i) (3 * q + a) hfalse
    have hstep : d.step3 q a ≠ i := by
      intro h
      exact hnotmem ((mem_sourcesFor_cell d i q a hq ha).mpr h)
    rw [ite_eq_right (Bool.eq_false_iff.mp hfalse), ite_eq_right hstep, hcast]
    omega

/-- OR 层输入直通行的点积和。 -/
theorem compileOr_copy_sum (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hlo : d.accept.length ≤ i) (hhi : i < d.accept.length + maxLen * 3) :
    ((List.range (andWOf d maxLen)).map (fun j =>
      (compileOrW d maxLen i j).toInt *
      ((compileAndLane d maxLen q a w).getD j .Unknown).toInt)).sum =
      Trit.toInt ((encode3 w maxLen).getD (i - d.accept.length) .Unknown) := by
  let k := d.accept.length
  let j0 := 3 * k + (i - k)
  let f : Nat → Int := fun j =>
    (compileOrW d maxLen i j).toInt *
    ((compileAndLane d maxLen q a w).getD j .Unknown).toInt
  let S : List Nat := [j0]
  have hnotState : ¬ i < k := by omega
  have hnotPad : ¬ k + maxLen * 3 ≤ i := by omega
  have hnotState' : ¬ i < d.accept.length := by simpa [k] using hnotState
  have hnotPad' : ¬ d.accept.length + maxLen * 3 ≤ i := by simpa [k] using hnotPad
  have hj0eq : j0 = 3 * d.accept.length + (i - d.accept.length) := by
    simp [j0, k]
  have hj0 : j0 < andWOf d maxLen := by
    simp only [andWOf]; omega
  have hnd : S.Nodup := by simp [S]
  have hlt : ∀ s ∈ S, s < andWOf d maxLen := by
    intro s hs
    simp only [S, List.mem_singleton] at hs
    subst hs
    exact hj0
  have hzero : ∀ j, j < andWOf d maxLen → j ∉ S → f j = 0 := by
    intro j hj hjs
    have hne : j ≠ j0 := by intro h; exact hjs (by simp [S, h])
    have hnot : j ≠ 3 * d.accept.length + (i - d.accept.length) := by
      intro h
      exact hne (by simpa [j0, k] using h)
    have hw : compileOrW d maxLen i j = .Unknown := by
      simp [compileOrW, hnotState', hnot]
    simp [f, hw, Trit.toInt]
  rw [sum_range_support (n := andWOf d maxLen) (f := f) (S := S) hnd hlt hzero]
  simp only [S, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil, f]
  simp only [Int.add_zero]
  have hw : compileOrW d maxLen i j0 = .True := by
    simp [compileOrW, hnotState', hnotPad', hj0eq]
  have hval : (compileAndLane d maxLen q a w).getD j0 .Unknown =
      (encode3 w maxLen).getD (i - d.accept.length) .Unknown := by
    rw [compileAndLane_getD_input d maxLen q a j0 w (by omega) (by omega)]
    have hidx : j0 - 3 * d.accept.length = i - d.accept.length := by
      simp only [j0, k]; omega
    rw [hidx]
  change (compileOrW d maxLen i j0).toInt *
    ((compileAndLane d maxLen q a w).getD j0 .Unknown).toInt =
      Trit.toInt ((encode3 w maxLen).getD (i - d.accept.length) .Unknown)
  rw [hw, hval]
  simp [Trit.toInt]

/-- OR 层常量行的点积和为零。 -/
theorem compileOr_pad_sum (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hlo : d.accept.length + maxLen * 3 ≤ i) (_hhi : i < orWOf d maxLen) :
    ((List.range (andWOf d maxLen)).map (fun j =>
      (compileOrW d maxLen i j).toInt *
      ((compileAndLane d maxLen q a w).getD j .Unknown).toInt)).sum = 0 := by
  apply sum_eq_zero_of_forall
  intro x hx
  simp only [List.mem_map, List.mem_range] at hx
  rcases hx with ⟨j, hj, rfl⟩
  have hnotState : ¬ i < d.accept.length := by omega
  have hnotInput : ¬ i < d.accept.length + maxLen * 3 := by omega
  have hw : compileOrW d maxLen i j = .Unknown := by
    simp [compileOrW, hnotState, hnotInput]
  simp [hw, Trit.toInt]

theorem compileOrB_state (d : Dfa) (maxLen i : Nat)
    (hi : i < d.accept.length) :
    compileOrB d maxLen i = .Unknown := by
  have hne : (sourcesFor d i).isEmpty = false := sourcesFor_nonempty d i hi
  simp [compileOrB, hi, hne]

theorem compileOrB_input (d : Dfa) (maxLen i : Nat)
    (hlo : d.accept.length ≤ i) (hhi : i < d.accept.length + maxLen * 3) :
    compileOrB d maxLen i = .Unknown := by
  have hnot : ¬ i < d.accept.length := by omega
  have hnot2 : ¬ d.accept.length + maxLen * 3 ≤ i := by omega
  simp [compileOrB, hnot, hnot2]

theorem compileOrB_pad (d : Dfa) (maxLen i : Nat)
    (hlo : d.accept.length + maxLen * 3 ≤ i) :
    compileOrB d maxLen i = .True := by
  have hnot : ¬ i < d.accept.length := by omega
  have hnot2 : ¬ i < d.accept.length + maxLen * 3 := by omega
  simp [compileOrB, hnot, hlo]

/-- OR 层精确输出：把 AND 层的 one-hot 输入推进到下一状态。 -/
theorem compileOr_act (d : Dfa) (maxLen step q : Nat) (w : List Trit)
    (hq : q < d.accept.length) (_hstep : step < maxLen) :
    (compileOr d maxLen).act (compileAndLane d maxLen q (symbolOf w step).val w) =
      compileOrLane d maxLen q (symbolOf w step).val w := by
  let k := d.accept.length
  let dim := maxLen * 3
  let a := (symbolOf w step).val
  let x := compileAndLane d maxLen q a w
  apply List.ext_getElem
  · rw [Layer_act_length (compileOr d maxLen) x
      (compileOr_w_len d maxLen) (compileOr_b_len d maxLen),
      compileOr_rows, compileOrLane_length]
  · intro i hi1 hi2
    have hrow : i < (compileOr d maxLen).rows := by
      have h := hi1
      rw [Layer_act_length (compileOr d maxLen) x
        (compileOr_w_len d maxLen) (compileOr_b_len d maxLen), compileOr_rows] at h
      exact h
    rw [List.getElem_eq_getD, List.getElem_eq_getD]
    rw [Layer.act_getD (compileOr d maxLen) x i hrow
      (compileOr_w_len d maxLen) (compileOr_b_len d maxLen)]
    change signOf (preAct ((compileOr d maxLen).w.getD i [])
      x ((compileOr d maxLen).b.getD i .Unknown)) = _
    rw [compileOr_eq]
    rw [preAct_mkLayer (rows := orWOf d maxLen) (cols := andWOf d maxLen)
      (wf := compileOrW d maxLen) (bf := compileOrB d maxLen)
      (x := x) (compileAndLane_length d maxLen q a w) i hrow]
    by_cases hi : i < d.accept.length
    · have hsum := compileOr_state_sum d maxLen q a i w hq (by omega) hi
      rw [hsum]
      have hb := compileOrB_state d maxLen i hi
      rw [hb]
      simp [Trit.toInt]
      change signOf (if d.step3 q a = i then (1 : Int) else -1) =
        (compileOrLane d maxLen q a w).getD i .Unknown
      rw [compileOrLane_getD_state d maxLen q a i w hi]
      rw [stateBits_getD_lt d.accept.length (d.step3 q a) i hi]
      by_cases hstepq : d.step3 q a = i
      · simp [hstepq, signOf]
      · have hstepq' : i ≠ d.step3 q a := by omega
        simp [hstepq, hstepq', signOf]
    · by_cases hmid : i < d.accept.length + maxLen * 3
      · have hsum := compileOr_copy_sum d maxLen q a i w (by omega) hmid
        rw [hsum]
        have hb := compileOrB_input d maxLen i (by omega) hmid
        rw [hb]
        simp [Trit.toInt]
        change signOf (Trit.toInt ((encode3 w maxLen).getD (i - d.accept.length) .Unknown)) =
          (compileOrLane d maxLen q a w).getD i .Unknown
        rw [signOf_toInt]
        rw [compileOrLane_getD_input d maxLen q a i w (by omega) hmid]
      · have hsum := compileOr_pad_sum d maxLen q a i w (by omega) hrow
        rw [hsum]
        have hb := compileOrB_pad d maxLen i (by omega)
        rw [hb]
        simp [Trit.toInt, signOf]
        change Ternary.True = (compileOrLane d maxLen q a w).getD i .Unknown
        rw [compileOrLane_getD_pad d maxLen q a i w (by omega)
          (by simpa [compileOrLane_length] using hi2)]

/-- 接受状态表是无重复的。 -/
theorem acceptingOf_nodup (d : Dfa) : (acceptingOf d).Nodup := by
  unfold acceptingOf
  exact List.Sublist.nodup List.filter_sublist (range_nodup d.accept.length)

theorem mem_acceptingOf_iff (d : Dfa) (j : Nat) :
    j ∈ acceptingOf d ↔ j < d.accept.length ∧ d.accept[j]? = some true := by
  simp only [acceptingOf, List.mem_filter, List.mem_range]
  constructor
  · rintro ⟨hj, htrue⟩
    cases h : d.accept[j]? with
    | none => simp [h] at htrue
    | some b =>
        cases b with
        | false => simp [h] at htrue
        | true => exact ⟨hj, rfl⟩
  · rintro ⟨hj, hsome⟩
    refine ⟨hj, ?_⟩
    simp [hsome]

theorem acceptingOf_lt (d : Dfa) (j : Nat) (hj : j ∈ acceptingOf d) :
    j < d.accept.length := (mem_acceptingOf_iff d j).mp hj |>.1

theorem acceptingOf_length_le (d : Dfa) :
    (acceptingOf d).length ≤ d.accept.length := by
  change (List.filter
    (fun j => match d.accept[j]? with | some true => true | _ => false)
    (List.range d.accept.length)).length ≤ d.accept.length
  simpa using List.length_filter_le
    (fun j => match d.accept[j]? with | some true => true | _ => false)
    (List.range d.accept.length)

theorem acceptingOf_mem_iff_accept (d : Dfa) (j : Nat) (hj : j < d.accept.length) :
    j ∈ acceptingOf d ↔ d.accept.getD j false = true := by
  rw [mem_acceptingOf_iff]
  constructor
  · rintro ⟨_, hsome⟩
    simp [List.getD_eq_getElem?_getD, hsome]
  · intro hget
    cases h : d.accept[j]? with
    | none => simp [List.getD_eq_getElem?_getD, h] at hget
    | some b =>
        cases b with
        | false => simp [List.getD_eq_getElem?_getD, h] at hget
        | true => exact ⟨hj, rfl⟩

theorem acceptingOf_empty_getD_false (d : Dfa)
    (hempty : (acceptingOf d).isEmpty = true) (j : Nat) (hj : j < d.accept.length) :
    d.accept.getD j false = false := by
  cases h : d.accept[j]? with
  | none => simp [List.getD_eq_getElem?_getD, h]
  | some b =>
      cases b with
      | false => simp [List.getD_eq_getElem?_getD, h]
      | true =>
          have hmem : j ∈ acceptingOf d := by
            rw [mem_acceptingOf_iff]; exact ⟨hj, h⟩
          have hlen : 0 < (acceptingOf d).length := List.length_pos_of_mem hmem
          rw [List.isEmpty_iff] at hempty
          simp [hempty] at hlen
-- @proof-triple positive: compileOr_act
-- @proof-triple negative: compileOrW_unknown_off
-- @proof-triple hardened: mem_acceptingOf_iff

end Logic
end WSP
end TritFormal
