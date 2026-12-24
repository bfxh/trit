/-
trit-formal / LimitsRefines.lean

**`trit-core::limits` 的隔离 refinement 证明**
（对应 `crates/trit-core/src/limits.rs` 的 `checked_pow3`、`check_expr`、
`check_vars` 与 `Limits::default`）。

证明分四块：
- `pow3` 与 `u64` 容量：`pow3 n = 3^n`，`3^n ≤ u64::MAX ↔ n ≤ 40`，
  从而 `checkedPow3Model` 的域内值与溢出分支都对齐；
- `check_expr`：把 Rust 的显式栈循环建模为 `stepCheck` / `runSteps`，
  证明状态不变量（已弹出节点数 + 栈内剩余节点数 = 整树节点数；已见最大
  深度与栈内待处理最大深度取 max = 整树深度）在单步后保持；
- 结果契约：成功推出深度/节点数均不超预算，预算不足必返回错误，深度错误
  与节点错误各自都只在实际超限时出现；
- `check_vars` 与默认常量：按 `variablesOf.length` 判变量预算，并钉住
  `Limits::default()` 的四个值。

边界：`check_expr` 模型只观察成功/错误分类与错误原因，不把栈弹出顺序与
先报深度还是先报节点数当作语义；`checkedPow3Model` 对 `n > u32::MAX` 的
分支不建模 `u32::try_from` 截断，只证明此时一定溢出；`check_vars` 的变量
去重与首次出现顺序沿用 `EvalEnumSpec.variablesOf` 的契约。
-/
import TritFormal.Spec.LimitsSpec
import Init.Omega

namespace TritFormal
namespace LimitsRefines

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec LimitsSpec

/-! ### 基础引理 -/

theorem depth_pos (e : AExpr) : 0 < depth e := by
  cases e <;> simp [depth] <;> omega

theorem nodes_pos (e : AExpr) : 0 < nodes e := by
  cases e <;> simp [nodes] <;> omega

theorem pow3_eq (n : Nat) : pow3 n = 3 ^ n := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [pow3, ih, Nat.pow_succ]
      exact Nat.mul_comm 3 (3 ^ k)

theorem pow3_le_of_le {n m : Nat} (h : n ≤ m) : pow3 n ≤ pow3 m := by
  rw [pow3_eq, pow3_eq]
  exact Nat.pow_le_pow_right (by decide : 1 ≤ 3) h

theorem pow3_fits_iff (n : Nat) : pow3 n ≤ MaxU64 ↔ n ≤ 40 := by
  constructor
  · intro h
    by_cases hn : n ≤ 40
    · exact hn
    · have h41 : 41 ≤ n := by omega
      have hle := pow3_le_of_le h41
      have hbig : MaxU64 < pow3 41 := by decide
      omega
  · intro hn
    have hle := pow3_le_of_le hn
    have h40 : pow3 40 ≤ MaxU64 := by decide
    omega

theorem checkedPow3_refines (n : Nat) :
    CheckedPow3Refines n (checkedPow3Model n) := by
  have hb := pow3_fits_iff n
  unfold checkedPow3Model
  by_cases h : pow3 n ≤ MaxU64
  · refine ⟨?_, ?_, ?_, hb⟩
    · simp [h]
    · intro v hv
      simp [h] at hv
      exact hv.symm
    · omega
  · refine ⟨?_, ?_, ?_, hb⟩
    · simp [h]
    · intro v hv
      simp [h] at hv
    · intro _
      simp [h]

/-! ### `check_expr`：栈状态与不变量 -/

/-- 栈内所有待处理子树的节点总数（不含已弹出的节点）。 -/
def pendingNodes : List (AExpr × Nat) → Nat
  | [] => 0
  | (e, _) :: rest => nodes e + pendingNodes rest

/-- 栈内待处理子树按各自 0-based 深度偏移折算出的最大绝对深度。 -/
def pendingMax : List (AExpr × Nat) → Nat
  | [] => 0
  | (e, d) :: rest => max (d + depth e) (pendingMax rest)

theorem pendingNodes_pushChildren (e : AExpr) (d : Nat)
    (rest : List (AExpr × Nat)) :
    pendingNodes (pushChildren e d rest) + 1 =
      nodes e + pendingNodes rest := by
  cases e <;> simp [pushChildren, pendingNodes, nodes] <;> omega

theorem pendingMax_step (e : AExpr) (d : Nat) (rest : List (AExpr × Nat)) :
    max (d + 1) (pendingMax (pushChildren e d rest)) =
      pendingMax ((e, d) :: rest) := by
  cases e with
  | const v => simp [pushChildren, pendingMax, depth]
  | var n => simp [pushChildren, pendingMax, depth]
  | not a =>
      simp only [pushChildren, pendingMax, depth]
      omega
  | bin op a b =>
      simp only [pushChildren, pendingMax, depth]
      omega

theorem pendingNodes_eq_zero_iff (stack : List (AExpr × Nat)) :
    pendingNodes stack = 0 ↔ stack = [] := by
  cases stack with
  | nil => simp [pendingNodes]
  | cons p rest =>
      obtain ⟨e, d⟩ := p
      have hp := nodes_pos e
      simp [pendingNodes]
      omega

/-- 证明用状态不变量：节点守恒 + 整树深度分解。 -/
def Inv (orig : AExpr) (stack : List (AExpr × Nat)) (counted seenMax : Nat) : Prop :=
  counted + pendingNodes stack = nodes orig ∧
  max seenMax (pendingMax stack) = depth orig

theorem inv_push (orig : AExpr) (e : AExpr) (d : Nat)
    (rest : List (AExpr × Nat)) (counted seenMax : Nat)
    (h : Inv orig ((e, d) :: rest) counted seenMax) :
    Inv orig (pushChildren e d rest) (counted + 1) (max seenMax (d + 1)) := by
  unfold Inv at h ⊢
  constructor
  · have hp := pendingNodes_pushChildren e d rest
    have h1 := h.1
    simp [pendingNodes] at h1
    omega
  · have hm := pendingMax_step e d rest
    have h2 := h.2
    rw [← hm] at h2
    rw [Nat.max_assoc]
    exact h2

theorem runSteps_failure (limits : CoreLimits) (s : CheckState)
    (err : LimitsError) (h : s.failure = some err) (n : Nat) :
    runSteps limits n s = s := by
  induction n with
  | zero => rfl
  | succ k _ =>
      simp [runSteps, h]

theorem runSteps_correct (limits : CoreLimits) (orig : AExpr) :
    ∀ (fuel : Nat) (s : CheckState) (seenMax : Nat),
      fuel = pendingNodes s.stack →
      s.failure = none →
      Inv orig s.stack s.counted seenMax →
      seenMax ≤ limits.maxDepth →
      s.counted ≤ limits.maxNodes →
      (finalize (runSteps limits fuel s) = .ok () →
        depth orig ≤ limits.maxDepth ∧ nodes orig ≤ limits.maxNodes) ∧
      (∀ l, finalize (runSteps limits fuel s) = .error (.depth l) →
        depth orig > limits.maxDepth) ∧
      (∀ l, finalize (runSteps limits fuel s) = .error (.nodes l) →
        nodes orig > limits.maxNodes) ∧
      (depth orig ≤ limits.maxDepth → nodes orig ≤ limits.maxNodes →
        finalize (runSteps limits fuel s) = .ok ()) := by
  intro fuel
  induction fuel with
  | zero =>
      intro s seenMax hfuel hfail hinv hseen hcount
      have hnil : s.stack = [] := by
        apply (pendingNodes_eq_zero_iff s.stack).mp
        rw [← hfuel]
      have hfin : finalize s = .ok () := by simp [finalize, hfail]
      have hnodes : s.counted = nodes orig := by
        have h := hinv.1
        rw [hnil] at h
        simpa [pendingNodes] using h
      have hdepth : seenMax = depth orig := by
        have h := hinv.2
        rw [hnil] at h
        simpa [pendingMax] using h
      refine ⟨?_, ?_, ?_, ?_⟩
      · intro _
        rw [hdepth] at hseen
        rw [hnodes] at hcount
        exact ⟨hseen, hcount⟩
      · intro l herr
        simp [runSteps, hfin] at herr
      · intro l herr
        simp [runSteps, hfin] at herr
      · intro _ _
        simpa [runSteps] using hfin
  | succ k ih =>
      intro s seenMax hfuel hfail hinv hseen hcount
      cases hs : s.stack with
      | nil =>
          simp [hs, pendingNodes] at hfuel
      | cons p rest =>
          obtain ⟨e, d⟩ := p
          have hinv_cons : Inv orig ((e, d) :: rest) s.counted seenMax := by
            simpa [hs] using hinv
          have hrun : runSteps limits (k + 1) s =
              runSteps limits k (stepCheck limits s) := by
            simp [runSteps, hfail]
          by_cases hd : d + 1 > limits.maxDepth
          · have hstep : stepCheck limits s =
                { s with failure := some (.depth limits.maxDepth) } := by
              simp [stepCheck, hs, hd]
            have hfail_st : (stepCheck limits s).failure =
                some (.depth limits.maxDepth) := by simp [hstep]
            have hrf : runSteps limits k (stepCheck limits s) = stepCheck limits s :=
              runSteps_failure limits (stepCheck limits s)
                (.depth limits.maxDepth) hfail_st k
            have hfinal : finalize (runSteps limits (k + 1) s) =
                .error (.depth limits.maxDepth) := by
              rw [hrun, hrf]
              simp [hstep, finalize]
            have hdepth_orig : depth orig > limits.maxDepth := by
              have hp := depth_pos e
              have hpm : d + depth e ≤ pendingMax ((e, d) :: rest) := by
                simp only [pendingMax]
                exact Nat.le_max_left _ _
              have hpend_le : pendingMax ((e, d) :: rest) ≤ depth orig := by
                have hmax := hinv_cons.2
                have hle : pendingMax ((e, d) :: rest) ≤
                    max seenMax (pendingMax ((e, d) :: rest)) :=
                  Nat.le_max_right _ _
                omega
              omega
            refine ⟨?_, ?_, ?_, ?_⟩
            · intro hok
              rw [hfinal] at hok
              simp at hok
            · intro l _
              exact hdepth_orig
            · intro l herr
              rw [hfinal] at herr
              cases herr
            · intro hallow _
              omega
          · by_cases hn : s.counted + 1 > limits.maxNodes
            · have hstep : stepCheck limits s =
                  { s with failure := some (.nodes limits.maxNodes) } := by
                simp [stepCheck, hs, hd, hn]
              have hfail_st : (stepCheck limits s).failure =
                  some (.nodes limits.maxNodes) := by simp [hstep]
              have hrf : runSteps limits k (stepCheck limits s) = stepCheck limits s :=
                runSteps_failure limits (stepCheck limits s)
                  (.nodes limits.maxNodes) hfail_st k
              have hfinal : finalize (runSteps limits (k + 1) s) =
                  .error (.nodes limits.maxNodes) := by
                rw [hrun, hrf]
                simp [hstep, finalize]
              have hnodes_orig : nodes orig > limits.maxNodes := by
                have hp := nodes_pos e
                have hnodes_eq := hinv_cons.1
                simp [pendingNodes] at hnodes_eq
                omega
              refine ⟨?_, ?_, ?_, ?_⟩
              · intro hok
                rw [hfinal] at hok
                simp at hok
              · intro l herr
                rw [hfinal] at herr
                cases herr
              · intro l _
                exact hnodes_orig
              · intro _ hallow
                omega
            · let s' : CheckState :=
                { stack := pushChildren e d rest
                  counted := s.counted + 1
                  failure := none }
              have hstep : stepCheck limits s = s' := by
                simp [stepCheck, hs, hd, hn, s']
              have hfuel' : k = pendingNodes s'.stack := by
                have hp := pendingNodes_pushChildren e d rest
                rw [hs] at hfuel
                simp [pendingNodes] at hfuel
                simp [s']
                omega
              have hinv' : Inv orig s'.stack s'.counted (max seenMax (d + 1)) := by
                simpa [s'] using inv_push orig e d rest s.counted seenMax hinv_cons
              have hfail' : s'.failure = none := rfl
              have hseen' : max seenMax (d + 1) ≤ limits.maxDepth := by
                have hd' : d + 1 ≤ limits.maxDepth := by omega
                exact Nat.max_le.mpr ⟨hseen, hd'⟩
              have hcount' : s'.counted ≤ limits.maxNodes := by
                simp [s']
                omega
              have hres := ih s' (max seenMax (d + 1)) hfuel' hfail' hinv' hseen' hcount'
              rcases hres with ⟨ihok, ihdep, ihnode, ihallow⟩
              have hrun2 : runSteps limits (k + 1) s =
                  runSteps limits k s' := by
                rw [hrun, hstep]
              refine ⟨?_, ?_, ?_, ?_⟩
              · intro hok
                rw [hrun2] at hok
                exact ihok hok
              · intro l herr
                rw [hrun2] at herr
                exact ihdep l herr
              · intro l herr
                rw [hrun2] at herr
                exact ihnode l herr
              · intro hdallow hnallow
                rw [hrun2]
                exact ihallow hdallow hnallow

theorem checkExpr_refines (limits : CoreLimits) (e : AExpr) :
    CheckExprRefines limits e (checkExprModel limits e) := by
  unfold checkExprModel
  have hinv : Inv e [(e, 0)] 0 0 := by
    unfold Inv
    constructor
    · simp [pendingNodes]
    · simp [pendingMax]
  have hres := runSteps_correct limits e (nodes e)
    { stack := [(e, 0)], counted := 0, failure := none } 0
    (by simp [pendingNodes]) rfl hinv (Nat.zero_le _) (Nat.zero_le _)
  rcases hres with ⟨hok, hdep, hnode, hallow⟩
  refine ⟨?_, ?_, ?_, ?_⟩
  · constructor
    · intro h
      exact hok h
    · intro h
      exact hallow h.1 h.2
  · intro l h
    exact hdep l h
  · intro l h
    exact hnode l h
  · intro hnot
    cases hmodel : finalize (runSteps limits (nodes e)
      { stack := [(e, 0)], counted := 0, failure := none }) with
    | ok u =>
        cases u
        have h := hok hmodel
        exact False.elim (hnot h)
    | error err =>
        exact ⟨err, rfl⟩

/-! ### `check_vars` 与默认常量 -/

theorem varCount_eq_variables_length (e : AExpr) :
    varCount e = (variablesOf e).length := rfl

theorem checkVars_refines (limits : CoreLimits) (e : AExpr) :
    CheckVarsRefines limits e (checkVarsModel limits e) := by
  unfold checkVarsModel
  by_cases h : varCount e > limits.maxVars
  · simp only [if_pos h]
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · intro hh
        simp at hh
      · intro hh
        omega
    · intro _; rfl
    · intro l _
      exact h
  · simp only [if_neg h]
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · intro _; omega
      · intro _; rfl
    · intro hh
      omega
    · intro l herr
      simp at herr

theorem defaultLimits_refines : DefaultLimitsRefines defaultLimits := by
  exact ⟨rfl⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：小表达式在宽预算下通过，小幂在域内，`check_vars` 对重复变量去重后通过。 -/
theorem limits_positive :
    checkExprPass (CoreLimits.mk 3 3 1 10)
      (.not (.var "a")) = true ∧
    checkVarsPass (CoreLimits.mk 3 3 1 10)
      (.bin .and (.var "a") (.var "a")) = true ∧
    checkedPow3Pass 2 = true := by
  decide

/-- 反例锚点：超深度/超节点数都拒绝，`3^41` 溢出 `u64`。 -/
theorem limits_negative :
    checkExprPass (CoreLimits.mk 2 10 1 10)
      (.not (.not (.var "a"))) ≠ true ∧
    checkExprPass (CoreLimits.mk 2 2 1 10)
      (.bin .and (.var "a") (.var "a")) ≠ true ∧
    checkedPow3Pass 41 ≠ true := by
  decide

/-- 三件套加固定理：四个接口的 refinement 契约合并。 -/
theorem limits_refines :
    (∀ limits e, CheckExprRefines limits e (checkExprModel limits e)) ∧
    (∀ limits e, CheckVarsRefines limits e (checkVarsModel limits e)) ∧
    (∀ n, CheckedPow3Refines n (checkedPow3Model n)) ∧
    DefaultLimitsRefines defaultLimits := by
  refine ⟨?_, ?_, ?_, defaultLimits_refines⟩
  · intro limits e
    exact checkExpr_refines limits e
  · intro limits e
    exact checkVars_refines limits e
  · intro n
    exact checkedPow3_refines n

-- @proof-triple positive: limits_positive
-- @proof-triple negative: limits_negative
-- @proof-triple hardened: limits_refines

end LimitsRefines
end TritFormal