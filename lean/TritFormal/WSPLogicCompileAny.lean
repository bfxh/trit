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

end Logic
end WSP
end TritFormal

-- @proof-triple positive: mem_acceptingOf_iff
-- @proof-triple negative: compile_steps_lane_read
-- @proof-triple hardened: acceptingOf_mem_iff_accept
