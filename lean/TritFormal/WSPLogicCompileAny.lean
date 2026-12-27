/-
trit-formal / WSPLogicCompileAny.lean

把展开式 `compile` 的**逐层行为**从固定 `max_len = 3` 的两个夹具推广到任意 DFA /
任意 `max_len`。这一层是 `compile` 的 L-C/L-D 的核心：

- `compileInit` / `compileAnd` / `compileOr` / `compileOut` 是按 `compile.rs`
  同式拆开的四种子层；
- `compileLane` 是“状态 one-hot ++ 输入 one-hot ++ 常量真”的不变式；
- `compileInit_act` / `compileAnd_act` / `compileOr_act` / `compileOut_act`
  分别给出四层在 `compileLane` 上的精确读出；
- `compile_iter` 对 `maxLen` 归纳，得到展开式在 `encode3 w maxLen` 上的
  状态轨迹；`compile_run` 接 `Dfa.run`，给出 L-C。

零依赖：只用 Lean 核心库。
-/
import TritFormal.WSPLogicCellAnyStep
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeNet

namespace TritFormal
namespace WSP
namespace Logic

/-! ## 1. `compile` 的子层与层表 -/

/-- `compile` 的常量单元数。 -/
def cOf (d : Dfa) : Nat :=
  Nat.max (maxSources d) (acceptingOf d).length - 1

/-- OR 层宽度（状态 + 输入 + 常量）。 -/
def orWOf (d : Dfa) (maxLen : Nat) : Nat :=
  d.accept.length + maxLen * 3 + cOf d

/-- AND 层宽度（3 倍状态 + 输入 + 常量）。 -/
def andWOf (d : Dfa) (maxLen : Nat) : Nat :=
  3 * d.accept.length + maxLen * 3 + cOf d

/-- `compile` 的初始化层。 -/
def compileInit (d : Dfa) (maxLen : Nat) : Layer :=
  mkLayer (orWOf d maxLen) (maxLen * 3)
    (fun i j =>
      if i < d.accept.length then .Unknown
      else if i < d.accept.length + maxLen * 3 then
        if j = i - d.accept.length then .True else .Unknown
      else .Unknown)
    (fun i =>
      if i < d.accept.length then (if i = d.start then .True else .False)
      else if d.accept.length + maxLen * 3 <= i then .True else .Unknown)

/-- `compile` 的第 `step` 个 AND 层。 -/
def compileAnd (d : Dfa) (maxLen : Nat) (step : Nat) : Layer :=
  mkLayer (andWOf d maxLen) (orWOf d maxLen)
    (fun i j =>
      if i < 3 * d.accept.length then
        if j = i / 3 ∨ j = d.accept.length + 3 * step + i % 3 then .True else .Unknown
      else if i < 3 * d.accept.length + maxLen * 3 then
        if j = d.accept.length + (i - 3 * d.accept.length) then .True else .Unknown
      else .Unknown)
    (fun i =>
      if i < 3 * d.accept.length then .False
      else if 3 * d.accept.length + maxLen * 3 <= i then .True else .Unknown)

/-- `compile` 的 OR 层。 -/
def compileOr (d : Dfa) (maxLen : Nat) : Layer :=
  mkLayer (orWOf d maxLen) (andWOf d maxLen)
    (fun i j =>
      if i < d.accept.length then
        let src := sourcesFor d i
        if src.isEmpty then .Unknown
        else if src.any (fun s => s == j) then .True
        else if 3 * d.accept.length + maxLen * 3 <= j ∧
          j < 3 * d.accept.length + maxLen * 3 + (src.length - 1) then .True
        else .Unknown
      else if i < d.accept.length + maxLen * 3 then
        if j = 3 * d.accept.length + (i - d.accept.length) then .True else .Unknown
      else .Unknown)
    (fun i =>
      if i < d.accept.length then
        if (sourcesFor d i).isEmpty then .False else .Unknown
      else if d.accept.length + maxLen * 3 <= i then .True else .Unknown)

/-- `compile` 的输出层。 -/
def compileOut (d : Dfa) (maxLen : Nat) : Layer :=
  mkLayer 1 (orWOf d maxLen)
    (fun _ j =>
      if (acceptingOf d).isEmpty then .Unknown
      else if (acceptingOf d).any (fun s => s == j) then .True
      else if d.accept.length + maxLen * 3 <= j ∧
        j < d.accept.length + maxLen * 3 + ((acceptingOf d).length - 1) then .True
      else .Unknown)
    (fun _ => if (acceptingOf d).isEmpty then .False else .Unknown)

/-- 展开式 `compile` 的层表等式。 -/
theorem compile_layers_eq (d : Dfa) (maxLen : Nat) :
    (compile d maxLen).layers =
      compileInit d maxLen ::
        (((List.range maxLen).flatMap fun step =>
          [compileAnd d maxLen step, compileOr d maxLen]) ++ [compileOut d maxLen]) := by
  rfl

/-! ## 2. 层形状 -/

theorem compileInit_rows (d : Dfa) (maxLen : Nat) :
    (compileInit d maxLen).rows = orWOf d maxLen := by simp [compileInit, mkLayer]
theorem compileInit_cols (d : Dfa) (maxLen : Nat) :
    (compileInit d maxLen).cols = maxLen * 3 := by simp [compileInit, mkLayer]
theorem compileInit_w_len (d : Dfa) (maxLen : Nat) :
    (compileInit d maxLen).w.length = (compileInit d maxLen).rows := by simp [compileInit, mkLayer]
theorem compileInit_b_len (d : Dfa) (maxLen : Nat) :
    (compileInit d maxLen).b.length = (compileInit d maxLen).rows := by simp [compileInit, mkLayer]

/-- `max_len = 0` 时 `compileInit` 的输入列数为 `0`。Lean 模型仍能构造这一层；
Rust `Layer::new` 拒绝零列，所以**实现层**的 `compile` 要求 `1 ≤ max_len`。 -/
theorem compile_zero_init_cols (d : Dfa) : (compileInit d 0).cols = 0 := by rfl

theorem compileAnd_rows (d : Dfa) (maxLen step : Nat) :
    (compileAnd d maxLen step).rows = andWOf d maxLen := by simp [compileAnd, mkLayer]
theorem compileAnd_cols (d : Dfa) (maxLen step : Nat) :
    (compileAnd d maxLen step).cols = orWOf d maxLen := by simp [compileAnd, mkLayer]
theorem compileAnd_w_len (d : Dfa) (maxLen step : Nat) :
    (compileAnd d maxLen step).w.length = (compileAnd d maxLen step).rows := by
  simp [compileAnd, mkLayer]
theorem compileAnd_b_len (d : Dfa) (maxLen step : Nat) :
    (compileAnd d maxLen step).b.length = (compileAnd d maxLen step).rows := by
  simp [compileAnd, mkLayer]

theorem compileOr_rows (d : Dfa) (maxLen : Nat) :
    (compileOr d maxLen).rows = orWOf d maxLen := by rfl
theorem compileOr_cols (d : Dfa) (maxLen : Nat) :
    (compileOr d maxLen).cols = andWOf d maxLen := by rfl
theorem compileOr_w_len (d : Dfa) (maxLen : Nat) :
    (compileOr d maxLen).w.length = (compileOr d maxLen).rows := by
  simp only [compileOr, mkLayer]
  rw [List.length_map, List.length_range]
theorem compileOr_b_len (d : Dfa) (maxLen : Nat) :
    (compileOr d maxLen).b.length = (compileOr d maxLen).rows := by
  simp only [compileOr, mkLayer]
  rw [List.length_map, List.length_range]

theorem compileOut_rows (d : Dfa) (maxLen : Nat) : (compileOut d maxLen).rows = 1 := by
  rfl
theorem compileOut_cols (d : Dfa) (maxLen : Nat) : (compileOut d maxLen).cols = orWOf d maxLen := by
  rfl
theorem compileOut_w_len (d : Dfa) (maxLen : Nat) :
    (compileOut d maxLen).w.length = (compileOut d maxLen).rows := by
  simp only [compileOut, mkLayer]
  rw [List.length_map, List.length_range]
theorem compileOut_b_len (d : Dfa) (maxLen : Nat) :
    (compileOut d maxLen).b.length = (compileOut d maxLen).rows := by
  simp only [compileOut, mkLayer]
  rw [List.length_map, List.length_range]

/-! ## 3. 列表读数工具与不变式 -/
/-- `getD` 穿过 append：左侧越界后转到右侧。 -/
theorem getD_append {α : Type} (l₁ l₂ : List α) (i : Nat) (d : α) :
    (l₁ ++ l₂).getD i d =
      if i < l₁.length then l₁.getD i d else l₂.getD (i - l₁.length) d := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_append]
  by_cases h : i < l₁.length <;> simp [h, List.getD_eq_getElem?_getD]

/-- `replicate` 的 `getD`。 -/
theorem getD_replicate {α : Type} (n i : Nat) (a d : α) :
    (List.replicate n a).getD i d = if i < n then a else d := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_replicate]
  by_cases h : i < n <;> simp [h]

/-- `signOf` 是 `toInt` 的左逆。 -/
theorem signOf_toInt (t : Trit) : signOf t.toInt = t := by
  cases t <;> rfl

/-- `encode3` 的长度恰好是 `3 * n`。 -/
theorem encode3_length (w : List Trit) (n : Nat) : (encode3 w n).length = n * 3 := by
  rw [encode3_eq_symbolsOf]
  induction n with
  | zero => simp [symbolsOf]
  | succ n ih =>
      rw [symbolsOf_succ, List.flatMap_append, List.length_append, ih]
      simp [symBits_length]
      omega

/-- `encode3` 在位置 `step` 的三位 one-hot 上读数：第 `a` 位就是该位置的符号。 -/
theorem encode3_getD_triple (w : List Trit) (n step a : Nat)
    (hstep : step < n) (ha : a < 3) :
    (encode3 w n).getD (3 * step + a) .Unknown =
      (symBits (symbolOf w step).val).getD a .Unknown := by
  induction n with
  | zero => omega
  | succ n ih =>
      rw [encode3_succ]
      have hsym : encOf w n = symBits (symbolOf w n).val := encOf_eq_symBits w n
      change (encode3 w n ++ encOf w n).getD (3 * step + a) .Unknown =
        (symBits (symbolOf w step).val).getD a .Unknown
      rw [hsym, getD_append, encode3_length]
      by_cases hlt : step < n
      · rw [ite_eq_left (by omega)]
        exact ih hlt
      · have hstepn : step = n := by omega
        have hnot : ¬ 3 * step + a < n * 3 := by omega
        rw [ite_eq_right hnot]
        have hidx : 3 * step + a - n * 3 = a := by omega
        rw [hidx]
        have hsymstep : symbolOf w step = symbolOf w n := by rw [hstepn]
        rw [hsymstep]

/-- 在长度内，`encode3` 的每一位都是二值的（不会 `Unknown`）。 -/
theorem encode3_getD_bool (w : List Trit) (n j : Nat) (hj : j < n * 3) :
    (encode3 w n).getD j .Unknown = .True ∨
      (encode3 w n).getD j .Unknown = .False := by
  have hdiv : j / 3 < n := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 3)]
    simpa [Nat.mul_comm] using hj
  have hmod : j % 3 < 3 := Nat.mod_lt _ (by decide)
  have htriple := encode3_getD_triple w n (j / 3) (j % 3) hdiv hmod
  have hdecomp : 3 * (j / 3) + j % 3 = j := by omega
  rw [hdecomp] at htriple
  rw [htriple]
  have hs := symBits_getD_lt (symbolOf w (j / 3)).val (j % 3)
    (symbolOf w (j / 3)).isLt hmod
  rw [hs]
  by_cases h : j % 3 = (symbolOf w (j / 3)).val
  · left; simp [h]
  · right; simp [h]

/-- `compile` 的层间不变式：状态 one-hot、输入 one-hot、尾部常量真。 -/
def compileLane (d : Dfa) (maxLen q : Nat) (w : List Trit) : List Trit :=
  stateBits d.accept.length q ++ (encode3 w maxLen ++ List.replicate (cOf d) .True)

theorem compileLane_length (d : Dfa) (maxLen q : Nat) (w : List Trit) :
    (compileLane d maxLen q w).length = orWOf d maxLen := by
  simp [compileLane, stateBits_length, encode3_length, List.length_append, orWOf]
  omega

/-- 不变式在状态段上的读数。 -/
theorem compileLane_getD_state (d : Dfa) (maxLen q i : Nat) (w : List Trit)
    (hi : i < d.accept.length) :
    (compileLane d maxLen q w).getD i .Unknown =
      (stateBits d.accept.length q).getD i .Unknown := by
  rw [compileLane, getD_append, stateBits_length]
  rw [ite_eq_left hi]

/-- 不变式在输入段上的读数。 -/
theorem compileLane_getD_input (d : Dfa) (maxLen q i : Nat) (w : List Trit)
    (hlo : d.accept.length ≤ i) (hhi : i < d.accept.length + maxLen * 3) :
    (compileLane d maxLen q w).getD i .Unknown =
      (encode3 w maxLen).getD (i - d.accept.length) .Unknown := by
  rw [compileLane, getD_append, stateBits_length]
  have hnot : ¬ i < d.accept.length := by omega
  rw [ite_eq_right hnot]
  rw [getD_append, encode3_length]
  have hlt : i - d.accept.length < maxLen * 3 := by omega
  rw [ite_eq_left hlt]

/-- 不变式在常量段上的读数。 -/
theorem compileLane_getD_pad (d : Dfa) (maxLen q i : Nat) (w : List Trit)
    (hlo : d.accept.length + maxLen * 3 ≤ i) (hhi : i < orWOf d maxLen) :
    (compileLane d maxLen q w).getD i .Unknown = .True := by
  rw [compileLane, getD_append, stateBits_length]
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

/-! ## 4. 初始化层 -/

theorem compileInit_act (d : Dfa) (maxLen : Nat) (w : List Trit) :
    (compileInit d maxLen).act (encode3 w maxLen) =
      compileLane d maxLen d.start w := by
  apply List.ext_getElem
  · rw [Layer_act_length (compileInit d maxLen) (encode3 w maxLen)
      (compileInit_w_len d maxLen) (compileInit_b_len d maxLen),
      compileInit_rows, compileLane_length]
  · intro i hi1 hi2
    have hleft : ((compileInit d maxLen).act (encode3 w maxLen))[i] =
        ((compileInit d maxLen).act (encode3 w maxLen)).getD i .Unknown :=
      List.getElem_eq_getD (l := (compileInit d maxLen).act (encode3 w maxLen)) (i := i) (h := hi1) .Unknown
    have hright : (compileLane d maxLen d.start w)[i] =
        (compileLane d maxLen d.start w).getD i .Unknown :=
      List.getElem_eq_getD (l := compileLane d maxLen d.start w) (i := i) (h := hi2) .Unknown
    rw [hleft, hright]
    have hrow : i < (compileInit d maxLen).rows := by
      have h := hi1
      rw [Layer_act_length (compileInit d maxLen) (encode3 w maxLen)
        (compileInit_w_len d maxLen) (compileInit_b_len d maxLen)] at h
      exact h
    rw [Layer.act_getD (compileInit d maxLen) (encode3 w maxLen) i
      hrow
      (compileInit_w_len d maxLen) (compileInit_b_len d maxLen)]
    change signOf (preAct ((compileInit d maxLen).w.getD i []) (encode3 w maxLen)
      ((compileInit d maxLen).b.getD i .Unknown)) =
        (compileLane d maxLen d.start w).getD i .Unknown
    simp only [compileInit]
    rw [preAct_mkLayer (rows := orWOf d maxLen) (cols := maxLen * 3)
      (wf := fun i j =>
        if i < d.accept.length then .Unknown
        else if i < d.accept.length + maxLen * 3 then
          if j = i - d.accept.length then .True else .Unknown
        else .Unknown)
      (bf := fun i =>
        if i < d.accept.length then (if i = d.start then .True else .False)
        else if d.accept.length + maxLen * 3 ≤ i then .True else .Unknown)
      (x := encode3 w maxLen) (by rw [encode3_length]) i
      (by simpa [compileInit_rows] using hrow)]
    by_cases hk : i < d.accept.length
    · have hsum : ((List.range (maxLen * 3)).map (fun j =>
          Trit.toInt (if i < d.accept.length then Ternary.Unknown
           else if i < d.accept.length + maxLen * 3 then
             if j = i - d.accept.length then Ternary.True else Ternary.Unknown
           else Ternary.Unknown) *
          ((encode3 w maxLen).getD j Ternary.Unknown).toInt)).sum = 0 := by
        apply sum_eq_zero_of_forall
        intro x hx
        simp only [List.mem_map, List.mem_range] at hx
        rcases hx with ⟨j, hj, rfl⟩
        simp [hk, Trit.toInt]
      rw [hsum]
      rw [compileLane_getD_state d maxLen d.start i w hk]
      rw [stateBits_getD_lt d.accept.length d.start i hk]
      by_cases hs : i = d.start
      · have hstartk : d.start < d.accept.length := by omega
        simp [hstartk, hs, Trit.toInt, signOf]
      · simp [hk, hs, Trit.toInt, signOf]
    · by_cases hin : i < d.accept.length + maxLen * 3
      · have hj : i - d.accept.length < maxLen * 3 := by omega
        have hsum : ((List.range (maxLen * 3)).map (fun j =>
            Trit.toInt (if i < d.accept.length then Ternary.Unknown
             else if i < d.accept.length + maxLen * 3 then
               if j = i - d.accept.length then Ternary.True else Ternary.Unknown
             else Ternary.Unknown) *
            ((encode3 w maxLen).getD j Ternary.Unknown).toInt)).sum =
            ((encode3 w maxLen).getD (i - d.accept.length) Ternary.Unknown).toInt := by
          let f : Nat → Int := fun j =>
            Trit.toInt (if i < d.accept.length then Ternary.Unknown
             else if i < d.accept.length + maxLen * 3 then
               if j = i - d.accept.length then Ternary.True else Ternary.Unknown
             else Ternary.Unknown) *
            ((encode3 w maxLen).getD j Ternary.Unknown).toInt
          let S : List Nat := [i - d.accept.length]
          have hnd : S.Nodup := by simp [S]
          have hlt : ∀ s ∈ S, s < maxLen * 3 := by
            intro s hs
            simp only [S, List.mem_singleton] at hs
            subst hs
            exact hj
          have hzero : ∀ j, j < maxLen * 3 → j ∉ S → f j = 0 := by
            intro j hjn hjs
            have hne : j ≠ i - d.accept.length := by
              intro h; exact hjs (by simp [S, h])
            simp [f, hk, hne, Trit.toInt]
          rw [sum_range_support (n := maxLen * 3) (f := f) (S := S) hnd hlt hzero]
          simp [S, f, hk, hin, Trit.toInt]
        rw [hsum]
        rw [compileLane_getD_input d maxLen d.start i w (by omega) hin]
        have hpadneg : ¬ d.accept.length + maxLen * 3 ≤ i := by omega
        simp [hk, hpadneg, Trit.toInt]
        rw [← List.getD_eq_getElem?_getD]
        change signOf (Trit.toInt ((encode3 w maxLen).getD (i - d.accept.length) .Unknown)) =
          (encode3 w maxLen).getD (i - d.accept.length) .Unknown
        rw [signOf_toInt]
      · have hpad : d.accept.length + maxLen * 3 ≤ i := by omega
        have hsum : ((List.range (maxLen * 3)).map (fun j =>
            Trit.toInt (if i < d.accept.length then Ternary.Unknown
             else if i < d.accept.length + maxLen * 3 then
               if j = i - d.accept.length then Ternary.True else Ternary.Unknown
             else Ternary.Unknown) *
            ((encode3 w maxLen).getD j Ternary.Unknown).toInt)).sum = 0 := by
          apply sum_eq_zero_of_forall
          intro x hx
          simp only [List.mem_map, List.mem_range] at hx
          rcases hx with ⟨j, hj, rfl⟩
          simp [hk, hin, Trit.toInt]
        rw [hsum]
        rw [compileLane_getD_pad d maxLen d.start i w hpad
          (by simpa [compileInit_rows] using hrow)]
        simp [hk, hpad, Trit.toInt, signOf]

/-! ## 5. AND 层 -/

/-- AND 层状态段的期望输出：只有 `3*q + a` 这一位为真。 -/
def compileAndStateOut (d : Dfa) (q a : Nat) : List Trit :=
  (List.range (3 * d.accept.length)).map fun i =>
    if i = 3 * q + a then .True else .False

/-- AND 层的完整期望输出：状态 AND 项 ++ 输入直通 ++ 常量真。 -/
def compileAndLane (d : Dfa) (maxLen q a : Nat) (w : List Trit) : List Trit :=
  compileAndStateOut d q a ++ (encode3 w maxLen ++ List.replicate (cOf d) .True)

theorem compileAndStateOut_length (d : Dfa) (q a : Nat) :
    (compileAndStateOut d q a).length = 3 * d.accept.length := by
  simp [compileAndStateOut]

theorem compileAndLane_length (d : Dfa) (maxLen q a : Nat) (w : List Trit) :
    (compileAndLane d maxLen q a w).length = andWOf d maxLen := by
  simp [compileAndLane, compileAndStateOut_length, encode3_length, List.length_append, andWOf]
  omega

theorem compileAndLane_getD_state (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hi : i < 3 * d.accept.length) :
    (compileAndLane d maxLen q a w).getD i .Unknown =
      (compileAndStateOut d q a).getD i .Unknown := by
  rw [compileAndLane, getD_append, compileAndStateOut_length]
  rw [ite_eq_left hi]

theorem compileAndLane_getD_input (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hlo : 3 * d.accept.length ≤ i) (hhi : i < 3 * d.accept.length + maxLen * 3) :
    (compileAndLane d maxLen q a w).getD i .Unknown =
      (encode3 w maxLen).getD (i - 3 * d.accept.length) .Unknown := by
  rw [compileAndLane, getD_append, compileAndStateOut_length]
  have hnot : ¬ i < 3 * d.accept.length := by omega
  rw [ite_eq_right hnot]
  rw [getD_append, encode3_length]
  have hlt : i - 3 * d.accept.length < maxLen * 3 := by omega
  rw [ite_eq_left hlt]

theorem compileAndLane_getD_pad (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hlo : 3 * d.accept.length + maxLen * 3 ≤ i) (hhi : i < andWOf d maxLen) :
    (compileAndLane d maxLen q a w).getD i .Unknown = .True := by
  rw [compileAndLane, getD_append, compileAndStateOut_length]
  have hnot : ¬ i < 3 * d.accept.length := by omega
  rw [ite_eq_right hnot]
  rw [getD_append, encode3_length]
  have hnot2 : ¬ i - 3 * d.accept.length < maxLen * 3 := by omega
  rw [ite_eq_right hnot2]
  rw [getD_replicate]
  have hlt : i - 3 * d.accept.length - maxLen * 3 < cOf d := by
    simp only [andWOf] at hhi
    omega
  rw [ite_eq_left hlt]

theorem compileAndStateOut_getD (d : Dfa) (q a i : Nat)
    (hi : i < 3 * d.accept.length) :
    (compileAndStateOut d q a).getD i .Unknown =
      if i = 3 * q + a then .True else .False := by
  rw [compileAndStateOut]
  rw [getD_map_getElem (f := fun i => if i = 3 * q + a then Ternary.True else Ternary.False)
    (l := List.range (3 * d.accept.length)) (i := i) (d := Ternary.Unknown)
    (by simpa using hi)]
  rw [List.getElem_range]

theorem compileAndLane_state_value (d : Dfa) (maxLen q a i : Nat) (w : List Trit)
    (hi : i < 3 * d.accept.length) :
    (compileAndLane d maxLen q a w).getD i .Unknown =
      if i = 3 * q + a then .True else .False := by
  rw [compileAndLane_getD_state d maxLen q a i w hi,
    compileAndStateOut_getD d q a i hi]

/-- AND 层状态行的点积和：两个真权重分别命中状态位与符号位，偏置 `-1`。 -/
theorem compileAnd_state_sum (d : Dfa) (maxLen step q i : Nat) (w : List Trit)
    (_hq : q < d.accept.length) (hi : i < 3 * d.accept.length)
    (hstep : step < maxLen) :
    ((List.range (orWOf d maxLen)).map (fun j =>
      Trit.toInt (if i < 3 * d.accept.length then
          if j = i / 3 ∨ j = d.accept.length + 3 * step + i % 3 then .True else .Unknown
        else if i < 3 * d.accept.length + maxLen * 3 then
          if j = d.accept.length + (i - 3 * d.accept.length) then .True else .Unknown
        else .Unknown) *
      Trit.toInt ((compileLane d maxLen q w).getD j .Unknown))).sum =
      (if i / 3 = q then (1 : Int) else -1) +
        (if i % 3 = (symbolOf w step).val then (1 : Int) else -1) := by
  let k := d.accept.length
  let a := (symbolOf w step).val
  let f : Nat → Int := fun j =>
    Trit.toInt (if i < 3 * k then
        if j = i / 3 ∨ j = k + 3 * step + i % 3 then Ternary.True else Ternary.Unknown
      else if i < 3 * k + maxLen * 3 then
        if j = k + (i - 3 * k) then Ternary.True else Ternary.Unknown
      else .Unknown) *
    Trit.toInt ((compileLane d maxLen q w).getD j .Unknown)
  let S : List Nat := [i / 3, k + 3 * step + i % 3]
  have hdiv : i / 3 < k := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 3)]
    simpa [Nat.mul_comm] using hi
  have hmod : i % 3 < 3 := Nat.mod_lt _ (by decide)
  have ha : a < 3 := (symbolOf w step).isLt
  have hnd : S.Nodup := by
    simp only [S, List.nodup_cons, List.mem_cons, List.not_mem_nil,
      not_false_eq_true]
    constructor
    · have hlt : i / 3 < k + 3 * step + i % 3 := by omega
      simpa using Nat.ne_of_lt hlt
    · simp
  have hlt : ∀ s ∈ S, s < orWOf d maxLen := by
    intro s hs
    simp only [S, List.mem_cons, List.not_mem_nil, or_false] at hs
    rcases hs with rfl | rfl
    · simp only [orWOf]; omega
    · have h2 : k + 3 * step + i % 3 < k + maxLen * 3 := by omega
      simp only [orWOf]; omega
  have hzero : ∀ j, j < orWOf d maxLen → j ∉ S → f j = 0 := by
    intro j hj hjs
    have h1 : j ≠ i / 3 := by intro h; exact hjs (by simp [S, h])
    have h2 : j ≠ k + 3 * step + i % 3 := by intro h; exact hjs (by simp [S, h])
    have hnot : ¬ (j = i / 3 ∨ j = k + 3 * step + i % 3) := by
      intro h
      rcases h with h | h
      · exact h1 h
      · exact h2 h
    have hik : i < 3 * k := by simpa [k] using hi
    have hw : (if i < 3 * k then
        if j = i / 3 ∨ j = k + 3 * step + i % 3 then Ternary.True else Ternary.Unknown
      else if i < 3 * k + maxLen * 3 then
        if j = k + (i - 3 * k) then Ternary.True else Ternary.Unknown
      else Ternary.Unknown) = Ternary.Unknown := by
      rw [ite_eq_left hik, ite_eq_right hnot]
    simp [f, hw, Trit.toInt]
  rw [sum_range_support (n := orWOf d maxLen) (f := f) (S := S) hnd hlt hzero]
  simp only [S, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil, f]
  have hstate : (compileLane d maxLen q w).getD (i / 3) .Unknown =
      (if i / 3 = q then .True else .False) := by
    rw [compileLane_getD_state d maxLen q (i / 3) w hdiv, stateBits_getD_lt k q (i / 3) hdiv]
  have hinput : (compileLane d maxLen q w).getD (k + 3 * step + i % 3) .Unknown =
      (if i % 3 = a then .True else .False) := by
    rw [compileLane_getD_input d maxLen q (k + 3 * step + i % 3) w (by omega) (by omega)]
    rw [show k + 3 * step + i % 3 - k = 3 * step + i % 3 by omega]
    rw [encode3_getD_triple w maxLen step (i % 3) hstep hmod]
    rw [symBits_getD_lt a (i % 3) ha hmod]
  have hik : i < 3 * k := by simpa [k] using hi
  simp only [Trit.toInt]
  rw [hstate, hinput]
  by_cases hq' : i / 3 = q <;> by_cases ha' : i % 3 = a <;>
    simp [hik, hq', ha', a]

/-- AND 层输入直通行的点积和：单个真权重命中输入位。 -/
theorem compileAnd_copy_sum (d : Dfa) (maxLen step q i : Nat) (w : List Trit)
    (hlo : 3 * d.accept.length ≤ i)
    (hhi : i < 3 * d.accept.length + maxLen * 3) :
    ((List.range (orWOf d maxLen)).map (fun j =>
      Trit.toInt (if i < 3 * d.accept.length then
          if j = i / 3 ∨ j = d.accept.length + 3 * step + i % 3 then .True else .Unknown
        else if i < 3 * d.accept.length + maxLen * 3 then
          if j = d.accept.length + (i - 3 * d.accept.length) then .True else .Unknown
        else .Unknown) *
      Trit.toInt ((compileLane d maxLen q w).getD j .Unknown))).sum =
      Trit.toInt ((encode3 w maxLen).getD (i - 3 * d.accept.length) .Unknown) := by
  let k := d.accept.length
  let j0 := k + (i - 3 * k)
  let f : Nat → Int := fun j =>
    Trit.toInt (if i < 3 * k then
        if j = i / 3 ∨ j = k + 3 * step + i % 3 then .True else .Unknown
      else if i < 3 * k + maxLen * 3 then
        if j = k + (i - 3 * k) then .True else .Unknown
      else .Unknown) *
    Trit.toInt ((compileLane d maxLen q w).getD j .Unknown)
  let S : List Nat := [j0]
  have hk : ¬ i < 3 * k := by omega
  have hj0 : j0 < orWOf d maxLen := by
    simp only [orWOf]; omega
  have hnd : S.Nodup := by simp [S]
  have hlt : ∀ s ∈ S, s < orWOf d maxLen := by
    intro s hs
    simp only [S, List.mem_singleton] at hs
    subst hs
    exact hj0
  have hzero : ∀ j, j < orWOf d maxLen → j ∉ S → f j = 0 := by
    intro j hj hjs
    have hne : j ≠ j0 := by intro h; exact hjs (by simp [S, h])
    have hnot : ¬ (j = k + (i - 3 * k)) := by simpa [j0] using hne
    have hw : (if i < 3 * k then
        if j = i / 3 ∨ j = k + 3 * step + i % 3 then Ternary.True else Ternary.Unknown
      else if i < 3 * k + maxLen * 3 then
        if j = k + (i - 3 * k) then Ternary.True else Ternary.Unknown
      else Ternary.Unknown) = Ternary.Unknown := by
      rw [ite_eq_right hk, ite_eq_left (by omega), ite_eq_right hnot]
    simp [f, hw, Trit.toInt]
  rw [sum_range_support (n := orWOf d maxLen) (f := f) (S := S) hnd hlt hzero]
  simp only [S, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil, f]
  have hval : (compileLane d maxLen q w).getD j0 .Unknown =
      (encode3 w maxLen).getD (i - 3 * k) .Unknown := by
    rw [compileLane_getD_input d maxLen q j0 w (by omega) (by omega)]
    have hidx : j0 - k = i - 3 * k := by omega
    rw [hidx]
  have hw : (if i < 3 * k then
      if j0 = i / 3 ∨ j0 = k + 3 * step + i % 3 then Ternary.True else Ternary.Unknown
    else if i < 3 * k + maxLen * 3 then
      if j0 = k + (i - 3 * k) then Ternary.True else Ternary.Unknown
    else Ternary.Unknown) = Ternary.True := by
    rw [ite_eq_right hk, ite_eq_left (by omega), ite_eq_left (by simp [j0])]
  rw [hval, hw]
  simp [Trit.toInt, k]

/-- AND 层常量行的点积和为零（该行没有真权重）。 -/
theorem compileAnd_pad_sum (d : Dfa) (maxLen step q i : Nat) (w : List Trit)
    (hlo : 3 * d.accept.length + maxLen * 3 ≤ i)
    (_hhi : i < andWOf d maxLen) :
    ((List.range (orWOf d maxLen)).map (fun j =>
      Trit.toInt (if i < 3 * d.accept.length then
          if j = i / 3 ∨ j = d.accept.length + 3 * step + i % 3 then .True else .Unknown
        else if i < 3 * d.accept.length + maxLen * 3 then
          if j = d.accept.length + (i - 3 * d.accept.length) then .True else .Unknown
        else .Unknown) *
      Trit.toInt ((compileLane d maxLen q w).getD j .Unknown))).sum = 0 := by
  apply sum_eq_zero_of_forall
  intro x hx
  simp only [List.mem_map, List.mem_range] at hx
  rcases hx with ⟨j, hj, rfl⟩
  have hk : ¬ i < 3 * d.accept.length := by omega
  have hmid : ¬ i < 3 * d.accept.length + maxLen * 3 := by omega
  simp [hk, hmid, Trit.toInt]

/-- AND 层在不变式上的精确输出。 -/
theorem compileAnd_act (d : Dfa) (maxLen step q : Nat) (w : List Trit)
    (hq : q < d.accept.length) (hstep : step < maxLen) :
    (compileAnd d maxLen step).act (compileLane d maxLen q w) =
      compileAndLane d maxLen q (symbolOf w step).val w := by
  apply List.ext_getElem
  · rw [Layer_act_length (compileAnd d maxLen step) (compileLane d maxLen q w)
      (compileAnd_w_len d maxLen step) (compileAnd_b_len d maxLen step),
      compileAnd_rows, compileAndLane_length]
  · intro i hi1 hi2
    rw [List.getElem_eq_getD (l := (compileAnd d maxLen step).act (compileLane d maxLen q w))
        (i := i) (h := hi1) .Unknown,
      List.getElem_eq_getD (l := compileAndLane d maxLen q (symbolOf w step).val w)
        (i := i) (h := hi2) .Unknown]
    have hrow : i < (compileAnd d maxLen step).rows := by
      have h := hi1
      rw [Layer_act_length (compileAnd d maxLen step) (compileLane d maxLen q w)
        (compileAnd_w_len d maxLen step) (compileAnd_b_len d maxLen step)] at h
      exact h
    rw [Layer.act_getD (compileAnd d maxLen step) (compileLane d maxLen q w) i hrow
      (compileAnd_w_len d maxLen step) (compileAnd_b_len d maxLen step)]
    change signOf (preAct ((compileAnd d maxLen step).w.getD i [])
      (compileLane d maxLen q w) ((compileAnd d maxLen step).b.getD i .Unknown)) =
        (compileAndLane d maxLen q (symbolOf w step).val w).getD i .Unknown
    simp only [compileAnd]
    rw [preAct_mkLayer (rows := andWOf d maxLen) (cols := orWOf d maxLen)
      (wf := fun i j =>
        if i < 3 * d.accept.length then
          if j = i / 3 ∨ j = d.accept.length + 3 * step + i % 3 then .True else .Unknown
        else if i < 3 * d.accept.length + maxLen * 3 then
          if j = d.accept.length + (i - 3 * d.accept.length) then .True else .Unknown
        else .Unknown)
      (bf := fun i =>
        if i < 3 * d.accept.length then .False
        else if 3 * d.accept.length + maxLen * 3 ≤ i then .True else .Unknown)
      (x := compileLane d maxLen q w) (compileLane_length d maxLen q w) i
      (by simpa [compileAnd_rows] using hrow)]
    by_cases hi : i < 3 * d.accept.length
    · rw [compileAnd_state_sum d maxLen step q i w hq hi hstep]
      simp [hi, Trit.toInt]
      rw [show (-1 : Int) +
          ((if i / 3 = q then (1 : Int) else -1) +
           (if i % 3 = (symbolOf w step).val then (1 : Int) else -1)) =
          ((if i / 3 = q then (1 : Int) else -1) +
           (if i % 3 = (symbolOf w step).val then (1 : Int) else -1)) - 1 by omega]
      rw [l1_row_sign2 d.accept.length q (symbolOf w step).val i hq
        (symbolOf w step).isLt hi]
      change (if i = 3 * q + (symbolOf w step).val then Ternary.True else Ternary.False) =
        (compileAndLane d maxLen q (symbolOf w step).val w).getD i .Unknown
      rw [compileAndLane_state_value d maxLen q (symbolOf w step).val i w hi]
    · by_cases hmid : i < 3 * d.accept.length + maxLen * 3
      · have hsum := compileAnd_copy_sum d maxLen step q i w (by omega) hmid
        rw [hsum]
        have hpadneg : ¬ 3 * d.accept.length + maxLen * 3 ≤ i := by omega
        simp [hi, hpadneg, Trit.toInt]
        have hbool := encode3_getD_bool w maxLen (i - 3 * d.accept.length) (by omega)
        change signOf (Trit.toInt ((encode3 w maxLen).getD (i - 3 * d.accept.length) .Unknown)) =
          (compileAndLane d maxLen q (symbolOf w step).val w).getD i .Unknown
        rw [signOf_toInt]
        rw [compileAndLane_getD_input d maxLen q (symbolOf w step).val i w (by omega) hmid]
      · have hsum := compileAnd_pad_sum d maxLen step q i w (by omega)
          (by simpa [compileAnd_rows] using hrow)
        rw [hsum]
        have hpad : 3 * d.accept.length + maxLen * 3 ≤ i := by omega
        simp [hi, hpad, Trit.toInt, signOf]
        change signOf (Trit.toInt Ternary.True) =
          (compileAndLane d maxLen q (symbolOf w step).val w).getD i .Unknown
        rw [signOf_toInt, compileAndLane_getD_pad d maxLen q (symbolOf w step).val i w hpad
          (by simpa [compileAndLane_length] using hi2)]

/-- `List.any` 的 `==` 与递归 `hasTarget` 一致（避免 `Classical.choice`）。 -/
theorem any_beq_eq_hasTarget (l : List Nat) (t : Nat) :
    (l.any (fun s => s == t)) = hasTarget l t := by
  by_cases h : l.any (fun s => s == t)
  · have htrue : hasTarget l t = true := by
      rcases (List.any_eq_true).mp h with ⟨s, hs, hbeq⟩
      have hst : s = t := eq_of_beq_true s t hbeq
      have hstmem : t ∈ l := hst ▸ hs
      exact hasTarget_true_of_mem l t hstmem
    rw [htrue]
    exact h
  · have hfalseAny : l.any (fun s => s == t) = false := by
      cases hany : l.any (fun s => s == t) with
      | false => rfl
      | true => exact absurd hany h
    have hfalse : hasTarget l t = false := by
      have hnot : t ∉ l := by
        intro ht
        have hany := any_beq_true_of_mem l t ht
        rw [hfalseAny] at hany
        cases hany
      exact hasTarget_false_of_not_mem l t hnot
    rw [hfalse]
    exact hfalseAny

/-- 反例锚点：两状态 one-hot 编码的 0 号与 1 号状态读数不相等。 -/
private theorem stateBits_two_zero_ne_one : stateBits 2 0 ≠ stateBits 2 1 := by decide

-- @proof-triple positive: compileAnd_act
-- @proof-triple negative: stateBits_two_zero_ne_one
-- @proof-triple hardened: compileAnd_state_sum

end Logic
end WSP
end TritFormal
