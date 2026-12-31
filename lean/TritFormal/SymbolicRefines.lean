/-
trit-formal / SymbolicRefines.lean

**`trit-sat::symbolic` 的隔离 refinement 证明**
（对应 `crates/trit-sat/src/symbolic.rs` 的模型解码、约束追加、
`assumptions`、`minimal_counterexample` 对偶最小化循环与规模口径）。

证明口径：
- 模型解码 `decodeRail` 与导轨三值语义 `Rail.value` 逐位一致；
- `satisfiable` / `premise_counterexample` / 单条 `[t-]` 的追加约束在互斥
  导轨上精确对应 `True` / “前提真且断言非真” / “非真”；
- `assumptions` 的文字列表整体成立，当且仅当所有 `keep = true` 的条目
  被固定到给定模型值；
- 最小化循环 `greedyMinimize` 在初始约束排除“相等”时保持排除；在谓词向下
  单调时，每个保留下来的变量删掉后都会重新可满足（充分性与逐变量必要性）；
- `encoding_size` 的规模模型与 `EncoderSpec.encodingSizeModel` 一致，
  8 个代码级规模锚点由 `lean_encoder_anchor` 对拍。
-/

import Init.RCases
import Init.Omega
import TritFormal.Spec.SymbolicSpec
import TritFormal.EncoderRefines

namespace TritFormal
namespace SymbolicRefines

open EncoderSpec
open SymbolicSpec

/-! ### 模型解码 -/

theorem decode_eq_value_proof : ∀ assign r,
    decodeRail (assign r.t) (assign r.x) = Rail.value assign r := by
  intro assign r
  cases hT : assign r.t <;> cases hX : assign r.x <;>
    simp [decodeRail, Rail.value, hT, hX]

theorem decode_nodes_eq_proof : ∀ trues nodes,
    decodeNodes trues nodes =
      nodes.map (fun n => Rail.value trues ⟨n.t, n.x⟩) := by
  intro trues nodes
  unfold decodeNodes
  congr 1

theorem decodeSpec_proof : DecodeSpec :=
  ⟨decode_eq_value_proof, decode_nodes_eq_proof⟩

/-! ### 追加约束文字 -/

theorem satisfiable_exact_proof : ∀ assign n,
    Node.exclusive assign n →
    (CnfSat assign (satisfiableClauses n) = true ↔
      Rail.value assign ⟨n.t, n.x⟩ = .True) := by
  intro assign n hexcl
  cases hT : assign n.t <;> cases hX : assign n.x <;>
    simp_all [satisfiableClauses, CnfSat, ClauseSat, Lit.eval, lit, Rail.value,
      Node.exclusive]

theorem premise_exact_proof : ∀ assign p a,
    Node.exclusive assign p → Node.exclusive assign a →
    (CnfSat assign (premiseClauses p a) = true ↔
      Rail.value assign ⟨p.t, p.x⟩ = .True ∧
      Rail.value assign ⟨a.t, a.x⟩ ≠ .True) := by
  intro assign p a hp ha
  cases hpt : assign p.t <;> cases hpx : assign p.x <;>
    cases hat : assign a.t <;> cases hax : assign a.x <;>
    simp_all [premiseClauses, CnfSat, ClauseSat, Lit.eval, lit, Rail.value,
      Node.exclusive]

theorem not_true_exact_proof : ∀ assign n,
    Node.exclusive assign n →
    (CnfSat assign [[lit n.t false]] = true ↔
      Rail.value assign ⟨n.t, n.x⟩ ≠ .True) := by
  intro assign n hexcl
  cases hT : assign n.t <;> cases hX : assign n.x <;>
    simp_all [CnfSat, ClauseSat, Lit.eval, lit, Rail.value, Node.exclusive]

theorem clauseSpec_proof : ClauseSpec :=
  ⟨satisfiable_exact_proof, premise_exact_proof, not_true_exact_proof⟩

/-! ### `assumptions` 的语义 -/

theorem litsHold_append (assign : Nat → Bool) (a b : List Lit) :
    litsHold assign (a ++ b) = (litsHold assign a && litsHold assign b) := by
  induction a with
  | nil => simp [litsHold]
  | cons l ls ih =>
      change (Lit.eval assign l && litsHold assign (ls ++ b)) =
        ((Lit.eval assign l && litsHold assign ls) && litsHold assign b)
      rw [ih]
      cases Lit.eval assign l <;> simp

theorem litsHold_assumptionLitFor (assign : Nat → Bool) (n : Node) (v : Ternary)
    (hexcl : Node.exclusive assign n) :
    litsHold assign (assumptionLitFor n v) = true ↔
      Rail.value assign ⟨n.t, n.x⟩ = v := by
  cases hT : assign n.t <;> cases hX : assign n.x <;> cases v <;>
    simp_all [assumptionLitFor, litsHold, Lit.eval, lit, Rail.value, Node.exclusive]

theorem forall_mem_cons_iff {α : Type} (P : α → Prop) (a : α) (l : List α) :
    (∀ x, List.Mem x (a :: l) → P x) ↔ P a ∧ ∀ x, List.Mem x l → P x := by
  apply Iff.intro
  · intro h
    exact ⟨h a (List.Mem.head l), fun x hx => h x (List.Mem.tail a hx)⟩
  · intro h x hx
    cases hx with
    | head => exact h.1
    | tail _ h' => exact h.2 x h'

theorem mem_cons_iff {α : Type} (x a : α) (l : List α) :
    List.Mem x (a :: l) ↔ x = a ∨ List.Mem x l := by
  apply Iff.intro
  · intro h
    cases h with
    | head => exact Or.inl rfl
    | tail _ h' => exact Or.inr h'
  · intro h
    cases h with
    | inl he => subst he; exact List.Mem.head l
    | inr h' => exact List.Mem.tail a h'

theorem assumptions_exact_proof : ∀ assign entries,
    (∀ e, List.Mem e entries → Node.exclusive assign e.1) →
    (litsHold assign (assumptionLits entries) = true ↔
      ∀ e, List.Mem e entries → e.2.2 = true →
        Rail.value assign ⟨e.1.t, e.1.x⟩ = e.2.1) := by
  intro assign entries
  induction entries with
  | nil =>
      intro _hexcl
      apply Iff.intro
      · intro _h e hmem
        cases hmem
      · intro _h
        simp [assumptionLits, litsHold]
  | cons e rest ih =>
      intro hexcl
      rcases e with ⟨n, v, keep⟩
      have hexcl_n : Node.exclusive assign n := hexcl (n, v, keep) (List.Mem.head rest)
      have hexcl_rest : ∀ e, List.Mem e rest → Node.exclusive assign e.1 := by
        intro e he
        exact hexcl e (List.Mem.tail (n, v, keep) he)
      have ih' := ih hexcl_rest
      have hhead := litsHold_assumptionLitFor assign n v hexcl_n
      cases keep with
      | false =>
          simp only [assumptionLits, Bool.false_eq_true, ite_false, List.nil_append]
          rw [ih']
          apply Iff.intro
          · intro hL e hmem hkeep
            rw [mem_cons_iff] at hmem
            cases hmem with
            | inl he =>
                subst e
                change false = true at hkeep
                exact absurd hkeep (by decide)
            | inr htail => exact hL e htail hkeep
          · intro hR e htail hkeep
            exact hR e (List.Mem.tail (n, v, false) htail) hkeep
      | true =>
          simp only [assumptionLits, ite_true]
          rw [litsHold_append]
          apply Iff.intro
          · intro hboth e hmem hkeep
            have hparts : litsHold assign (assumptionLitFor n v) = true ∧
                litsHold assign (assumptionLits rest) = true := by
              simpa using hboth
            rw [mem_cons_iff] at hmem
            cases hmem with
            | inl he =>
                subst e
                have hp : Rail.value assign ⟨n.t, n.x⟩ = v :=
                  hhead.mp hparts.1
                simpa using hp
            | inr htail => exact ih'.mp hparts.2 e htail hkeep
          · intro hR
            have hp : litsHold assign (assumptionLitFor n v) = true := by
              apply hhead.mpr
              exact hR (n, v, true) (List.Mem.head rest) rfl
            have hr : litsHold assign (assumptionLits rest) = true := by
              apply ih'.mpr
              intro e htail hkeep
              exact hR e (List.Mem.tail (n, v, true) htail) hkeep
            have hparts : litsHold assign (assumptionLitFor n v) = true ∧
                litsHold assign (assumptionLits rest) = true := ⟨hp, hr⟩
            simpa using hparts

theorem assumptionSpec_proof : AssumptionSpec :=
  ⟨assumptions_exact_proof⟩

/-! ### 对偶最小化循环 -/

theorem setAt_same (keep : Nat → Bool) (i : Nat) (v : Bool) :
    setAt keep i v i = v := by
  simp [setAt]

theorem setAt_other (keep : Nat → Bool) (i : Nat) (v : Bool) (j : Nat)
    (h : j ≠ i) : setAt keep i v j = keep j := by
  simp [setAt, h]

theorem setAt_restore (keep : Nat → Bool) (i : Nat) (hi : keep i = true) :
    setAt (setAt keep i false) i true = keep := by
  funext j
  by_cases h : j = i
  · subst h
    simp [setAt, hi]
  · simp [setAt, h]

theorem greedyStep_at_other (P : (Nat → Bool) → Bool) (i : Nat)
    (keep : Nat → Bool) (j : Nat) (h : j ≠ i) :
    greedyStep P i keep j = keep j := by
  unfold greedyStep
  cases P (setAt keep i false) <;> simp [setAt, h]

theorem greedyStep_at (P : (Nat → Bool) → Bool) (i : Nat) (keep : Nat → Bool) :
    greedyStep P i keep i = true ↔ P (setAt keep i false) = true := by
  unfold greedyStep
  cases P (setAt keep i false) <;> simp [setAt]

theorem greedyStep_unsat (P : (Nat → Bool) → Bool) (i : Nat)
    (keep : Nat → Bool) (hP : P keep = false) (hi : keep i = true) :
    P (greedyStep P i keep) = false := by
  dsimp only [greedyStep]
  cases hp : P (setAt keep i false) <;>
    simp [hp, setAt_restore keep i hi, hP]

theorem greedyGo_prefix (P : (Nat → Bool) → Bool) :
    ∀ fuel i keep j, j < i → greedyGo P fuel i keep j = keep j := by
  intro fuel
  induction fuel with
  | zero =>
      intro i keep j _hj
      rfl
  | succ fuel ih =>
      intro i keep j hj
      simp only [greedyGo]
      have hj' : j < i + 1 := Nat.lt_succ_of_lt hj
      rw [ih (i + 1) (greedyStep P i keep) j hj']
      exact greedyStep_at_other P i keep j (Nat.ne_of_lt hj)

theorem greedyGo_tail (P : (Nat → Bool) → Bool) :
    ∀ fuel i keep j, i + fuel ≤ j → greedyGo P fuel i keep j = keep j := by
  intro fuel
  induction fuel with
  | zero =>
      intro i keep j _hj
      simp [greedyGo]
  | succ fuel ih =>
      intro i keep j hj
      simp only [greedyGo]
      have hle : i + 1 + fuel ≤ j := by
        have heq : i + 1 + fuel = i + (fuel + 1) := by omega
        rw [heq]
        exact hj
      rw [ih (i + 1) (greedyStep P i keep) j hle]
      apply greedyStep_at_other
      intro hji
      rw [hji] at hj
      have hlt : i < i + (fuel + 1) := Nat.lt_add_of_pos_right (Nat.succ_pos fuel)
      exact absurd hj (Nat.not_le_of_gt hlt)

theorem greedyGo_add (P : (Nat → Bool) → Bool) :
    ∀ a b i keep,
      greedyGo P (a + b) i keep =
        greedyGo P b (i + a) (greedyGo P a i keep) := by
  intro a
  induction a with
  | zero =>
      intro b i keep
      simp [greedyGo]
  | succ a ih =>
      intro b i keep
      have hfuel : a + 1 + b = (a + b) + 1 := by omega
      rw [hfuel]
      simp only [greedyGo]
      rw [ih b (i + 1) (greedyStep P i keep)]
      have hidx : i + 1 + a = i + (a + 1) := by omega
      rw [hidx]

theorem greedyGo_result_unsat (P : (Nat → Bool) → Bool) :
    ∀ fuel i keep,
      keep i = true →
      (∀ j, i ≤ j → keep j = true) →
      P keep = false →
      P (greedyGo P fuel i keep) = false := by
  intro fuel
  induction fuel with
  | zero =>
      intro i keep _hi _hall hP
      simpa [greedyGo] using hP
  | succ fuel ih =>
      intro i keep hi hall hP
      simp only [greedyGo]
      have hstepP : P (greedyStep P i keep) = false :=
        greedyStep_unsat P i keep hP hi
      have hstep_i : (greedyStep P i keep) (i + 1) = true := by
        rw [greedyStep_at_other P i keep (i + 1) (Nat.succ_ne_self i)]
        exact hall (i + 1) (Nat.le_succ i)
      have hstep_all : ∀ j, i + 1 ≤ j → (greedyStep P i keep) j = true := by
        intro j hj
        rw [greedyStep_at_other P i keep j (by
          intro h
          subst h
          exact absurd hj (Nat.not_succ_le_self j))]
        exact hall j (Nat.le_trans (Nat.le_succ i) hj)
      exact ih (i + 1) (greedyStep P i keep) hstep_i hstep_all hstepP

theorem result_unsat_proof : ∀ (n : Nat) (P : (Nat → Bool) → Bool),
    P allTrue = false → P (greedyMinimize n P) = false := by
  intro n P hP
  exact greedyGo_result_unsat P n 0 allTrue rfl (fun _ _ => rfl) hP

theorem kept_necessary_proof : ∀ (n : Nat) (P : (Nat → Bool) → Bool),
    MonotoneDown P → P allTrue = false →
    ∀ i, i < n → greedyMinimize n P i = true →
      P (setAt (greedyMinimize n P) i false) = true := by
  intro n P hmono h0 i hi hiTrue
  have hle : i ≤ n := Nat.le_of_lt hi
  rcases Nat.le.dest hle with ⟨d, hd⟩
  rw [← hd] at hi hiTrue ⊢
  cases d with
  | zero => simp at hi
  | succ e =>
      let K : Nat → Bool := greedyGo P i 0 allTrue
      let step : Nat → Bool := greedyStep P i K
      have hF : greedyMinimize (i + (e + 1)) P =
          greedyGo P e (i + 1) step := by
        unfold greedyMinimize
        rw [greedyGo_add P i (e + 1) 0 allTrue]
        simp only [Nat.zero_add, greedyGo]
        rfl
      have hF_i_step : (greedyMinimize (i + (e + 1)) P) i = step i := by
        rw [hF]
        exact greedyGo_prefix P e (i + 1) step i (Nat.lt_succ_self i)
      have hstep_i : step i = true := by
        rw [← hF_i_step]
        exact hiTrue
      have hPdrop : P (setAt K i false) = true :=
        (greedyStep_at P i K).mp hstep_i
      apply hmono (setAt K i false) (setAt (greedyMinimize (i + (e + 1)) P) i false)
      · intro j hj
        by_cases hji : j = i
        · subst j
          simp [setAt] at hj
        · have hFj : (greedyMinimize (i + (e + 1)) P) j = true := by
            simpa [setAt, hji] using hj
          have hKj : K j = true := by
            by_cases hlt : j < i
            · have hstep : (greedyMinimize (i + (e + 1)) P) j = step j := by
                rw [hF]
                exact greedyGo_prefix P e (i + 1) step j
                  (Nat.lt_trans hlt (Nat.lt_succ_self i))
              have hstep_at : step j = K j :=
                greedyStep_at_other P i K j hji
              rw [hstep, hstep_at] at hFj
              exact hFj
            · have hge : i ≤ j := Nat.le_of_not_lt hlt
              have htail : K j = allTrue j :=
                greedyGo_tail P i 0 allTrue j (by simpa using hge)
              simp [htail, allTrue]
          simpa [setAt, hji] using hKj
      · exact hPdrop

theorem minimizeSpec_proof : MinimizeSpec :=
  ⟨result_unsat_proof, kept_necessary_proof,
    by intro sat values; cases sat <;> simp [symbolicResult],
    by intro sat values hsat; cases sat <;> simp_all [symbolicResult]⟩

/-! ### 主 refinement 定理 -/

theorem symbolic_refines : SymbolicRefines :=
  ⟨decodeSpec_proof, clauseSpec_proof, assumptionSpec_proof,
    minimizeSpec_proof, fun _ _ _ _ => rfl⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：解码 True/Unknown/False、最小化保留首变量并删除冗余变量。 -/
theorem symbolic_positive :
    decodeRail true false = Ternary.True ∧
    decodeRail false true = Ternary.Unknown ∧
    decodeRail false false = Ternary.False ∧
    greedyMinimize 2 (fun keep => !(keep 0)) 0 = true ∧
    greedyMinimize 2 (fun keep => !(keep 0)) 1 = false := by
  decide

/-- 反例锚点：非互斥导轨不能套用 `satisfiable` 的“强制 True”等价。 -/
theorem symbolic_negative :
    ¬ (CnfSat (fun _ : Nat => true) (satisfiableClauses ⟨1, 2, false⟩) = true ↔
        Rail.value (fun _ : Nat => true) ⟨1, 1⟩ = .True) := by
  simp [satisfiableClauses, CnfSat, ClauseSat, Lit.eval, lit, Rail.value]

-- @proof-triple positive: symbolic_positive
-- @proof-triple negative: symbolic_negative
-- @proof-triple hardened: symbolic_refines

end SymbolicRefines
end TritFormal