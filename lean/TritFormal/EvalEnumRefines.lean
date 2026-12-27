/-
trit-formal / EvalEnumRefines.lean

**`trit-eval` 真值表/等价枚举与赋值编号编解码的隔离 refinement 证明**
（对应 `crates/trit-eval/src/eval.rs` 的 `truth_table` / `equivalent` /
`truth_table_within` / `equivalent_within` 与 `Assignment` 编解码）。

证明分四块：
- 三进制编解码：`encodeIndex` 的逐位分解、`tryEncodeModel` 的去重/累加
  循环返回数学编号、`tryDecodeModel` 的去重与 `3^n` 域检查、`decodeEnv`
  每个变量读出对应三进制位；
- 命名变量表：`variablesOf` / `unionVars` 无重复且对应 Rust 首次出现顺序；
- 真值表：`truthTableModel` 在预算内产出 `3^n` 行，逐行等于 `evalNamed`
  在 `decodeEnv` 赋值上的值；
- 等价检查：`equivalentModel` 扫描并集变量表，返回第一条反例（含赋值与
  两侧值）或全等价。
`evalEnum_refines` 把上述契约合并为总定理。

边界：变量数 > 40 时 Rust `try_assignment_index` 的 `u64` 溢出时序不在模型内
（`EncodeRefines` 只约束 `vars.length ≤ 40`）；`check_expr` 的栈遍历次序不
进入语义，只保留 `depth` / `nodes` 预算标签；`truth_table_within` 的
`Evaluator::chunk_planes` 位并行实现用 `EvalRefines` / `EvalEntryRefines`
的标量模型承接，不重证 64 路位打包。
-/
import TritFormal.Spec.EvalEnumSpec
import TritFormal.EvalEntryRefines
import Init.Omega

namespace TritFormal
namespace EvalEnumRefines

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec

/-! ### 基础引理 -/

theorem decodeDigit_digit (t : Ternary) : decodeDigit (digit t) = t := by
  cases t <;> rfl

theorem digit_lt_three (t : Ternary) : digit t < 3 := by
  cases t <;> decide

theorem pow3_pos (n : Nat) : 0 < pow3 n := by
  induction n with
  | zero => decide
  | succ k ih =>
      simp only [pow3]
      omega

theorem nodup_filter {α : Type} (p : α → Bool) {l : List α}
    (h : l.Nodup) : (l.filter p).Nodup := by
  induction l with
  | nil => simp
  | cons x xs ih =>
      have hparts := List.nodup_cons.mp h
      simp only [List.filter]
      split
      · apply List.nodup_cons.mpr
        refine ⟨?_, ih hparts.2⟩
        intro hm
        exact hparts.1 (List.mem_filter.mp hm).1
      · exact ih hparts.2

theorem variablesOf_nodup (e : AExpr) : (variablesOf e).Nodup := by
  induction e with
  | const _ => simp [variablesOf]
  | var _ => simp [variablesOf]
  | not a ih => simpa [variablesOf] using ih
  | bin op a b iha ihb =>
      simp only [variablesOf]
      rw [List.nodup_append]
      refine ⟨iha, nodup_filter _ ihb, ?_⟩
      intro x hx y hy heq
      have hy' : ¬ y ∈ variablesOf a := by
        have h := (List.mem_filter.mp hy).2
        simpa using h
      rw [heq] at hx
      exact hy' hx

theorem unionVars_nodup (a b : AExpr) : (unionVars a b).Nodup := by
  simp only [unionVars]
  rw [List.nodup_append]
  refine ⟨variablesOf_nodup a, nodup_filter _ (variablesOf_nodup b), ?_⟩
  intro x hx y hy heq
  have hy' : ¬ y ∈ variablesOf a := by
    have h := (List.mem_filter.mp hy).2
    simpa using h
  rw [heq] at hx
  exact hy' hx

/-! ### 三进制编号：数学编号与循环模型 -/

theorem encodeIndexFrom_scale3 (env : Env) (power : Nat) (vars : List String) :
    encodeIndexFrom env (3 * power) vars = 3 * encodeIndexFrom env power vars := by
  induction vars generalizing power with
  | nil => rfl
  | cons name rest ih =>
      simp only [encodeIndexFrom]
      rw [ih (3 * power)]
      simp [Nat.mul_add, Nat.mul_left_comm]

theorem encodeIndex_cons (env : Env) (name : String) (rest : List String) :
    encodeIndex env (name :: rest) =
      digit (lookup env name) + 3 * encodeIndex env rest := by
  unfold encodeIndex
  simp only [encodeIndexFrom]
  rw [encodeIndexFrom_scale3 env 1 rest]
  simp

theorem tryEncodeAux_nodup (env : Env) (vars : List String) (seen : List String)
    (power acc : Nat) (hnd : vars.Nodup)
    (hdisj : ∀ x ∈ vars, x ∉ seen) :
    tryEncodeAux env vars seen power acc =
      .ok (acc + encodeIndexFrom env power vars) := by
  induction vars generalizing seen power acc with
  | nil => rfl
  | cons name rest ih =>
      have hparts := List.nodup_cons.mp hnd
      have hnotseen : name ∉ seen := hdisj name (by simp)
      have hdisj_rest : ∀ x ∈ rest, x ∉ name :: seen := by
        intro x hx hxmem
        rcases List.mem_cons.mp hxmem with hxname | hxseen
        · subst x
          exact hparts.1 hx
        · exact hdisj x (by simp [hx]) hxseen
      simp only [tryEncodeAux, hnotseen, ↓reduceIte]
      rw [ih (name :: seen) (3 * power)
        (acc + digit (lookup env name) * power) hparts.2 hdisj_rest]
      simp only [encodeIndexFrom]
      rw [Nat.add_assoc]

theorem tryEncodeAux_error (env : Env) (vars : List String) (seen : List String)
    (power acc : Nat)
    (h : ¬ (vars.Nodup ∧ ∀ x ∈ vars, x ∉ seen)) :
    ∃ name, tryEncodeAux env vars seen power acc = .error (.duplicate name) := by
  induction vars generalizing seen power acc with
  | nil =>
      exfalso
      apply h
      exact ⟨by simp, by simp⟩
  | cons name rest ih =>
      by_cases hmem : name ∈ seen
      · refine ⟨name, ?_⟩
        simp [tryEncodeAux, hmem]
      · have hrec : ¬ (rest.Nodup ∧ ∀ x ∈ rest, x ∉ name :: seen) := by
          intro hgood
          apply h
          refine ⟨List.nodup_cons.mpr ⟨?_, hgood.1⟩, ?_⟩
          · intro hm
            exact (hgood.2 name hm) (by simp)
          · intro x hx
            rcases List.mem_cons.mp hx with rfl | hx'
            · exact hmem
            · intro hxseen
              exact hgood.2 x hx' (by simp [hxseen])
        simp only [tryEncodeAux, hmem, ↓reduceIte]
        exact ih (name :: seen) (3 * power)
          (acc + digit (lookup env name) * power) hrec

theorem tryEncode_refines (env : Env) (vars : List String) :
    EncodeRefines env vars (tryEncodeModel env vars) := by
  constructor
  · intro _ hnd
    unfold tryEncodeModel
    simpa [encodeIndex] using
      tryEncodeAux_nodup env vars [] 1 0 hnd (by simp)
  · intro _ hdup
    unfold tryEncodeModel
    exact tryEncodeAux_error env vars [] 1 0 (by
      intro hgood
      exact hdup hgood.1)

theorem assignmentIndex_refines (env : Env) (vars : List String)
    (hlen : vars.length ≤ 40) :
    AssignmentIndexRefines env vars (assignmentIndexModel env vars) := by
  constructor
  · intro _ hnd
    have h := (tryEncode_refines env vars).ok_distinct hlen hnd
    simp [assignmentIndexModel, h]
  · intro _ hdup
    obtain ⟨name, herr⟩ := (tryEncode_refines env vars).duplicate_small hlen hdup
    simp [assignmentIndexModel, herr]

/-! ### 解码模型与逐变量读出 -/

theorem lookup_decodeEnvAux_not_mem (vars : List String) (t : Nat) (env : Env)
    (name : String) (h : name ∉ vars) :
    lookup (decodeEnvAux vars t env) name = lookup env name := by
  induction vars generalizing t env with
  | nil => rfl
  | cons n ns ih =>
      have hn : n ≠ name := by
        intro heq
        exact h (by simp [heq])
      have hns : name ∉ ns := fun hm => h (by simp [hm])
      simp only [decodeEnvAux]
      rw [ih (t / 3) (setEntry env n (decodeDigit (t % 3))) hns]
      exact EvalEntryRefines.lookup_set_other env n (decodeDigit (t % 3)) name
        (fun heq => hn heq.symm)

theorem lookup_decodeEnvAux_get (vars : List String) (t : Nat) (env : Env)
    (name : String) (hnd : vars.Nodup) (hmem : name ∈ vars) :
    ∃ k, k < vars.length ∧ vars[k]? = some name ∧
      lookup (decodeEnvAux vars t env) name =
        decodeDigit ((t / pow3 k) % 3) := by
  induction vars generalizing t env with
  | nil => simp at hmem
  | cons n ns ih =>
      have hparts := List.nodup_cons.mp hnd
      rcases List.mem_cons.mp hmem with hname | hnsmem
      · subst name
        refine ⟨0, by simp, rfl, ?_⟩
        simp only [decodeEnvAux, pow3]
        rw [lookup_decodeEnvAux_not_mem ns (t / 3)
          (setEntry env n (decodeDigit (t % 3))) n hparts.1]
        simpa using EvalEntryRefines.lookup_set_same env n (decodeDigit (t % 3))
      · obtain ⟨k, hklen, hkget, hklook⟩ :=
          ih (t / 3) (setEntry env n (decodeDigit (t % 3))) hparts.2 hnsmem
        refine ⟨k + 1, by simp [hklen], ?_, ?_⟩
        · simp only [List.getElem?_cons_succ]
          exact hkget
        · simp only [decodeEnvAux]
          rw [hklook]
          have hdiv : (t / 3) / pow3 k = t / pow3 (k + 1) := by
            rw [Nat.div_div_eq_div_mul]
            rfl
          rw [hdiv]

theorem decodeEnv_refines (vars : List String) (index : Nat) :
    DecodeEnvRefines vars index (decodeEnv vars index) := by
  constructor
  intro name hnd hmem
  exact lookup_decodeEnvAux_get vars index [] name hnd hmem

theorem hasDuplicate?_none_iff (vars : List String) :
    hasDuplicate? vars = none ↔ vars.Nodup := by
  induction vars with
  | nil => simp [hasDuplicate?]
  | cons name rest ih =>
      simp only [hasDuplicate?]
      by_cases hmem : name ∈ rest
      · simp [hmem, List.nodup_cons]
      · simp [hmem, List.nodup_cons, ih]

theorem tryDecode_refines (index : Nat) (vars : List String) :
    DecodeRefines index vars (tryDecodeModel index vars) := by
  constructor
  · intro hdup
    have hne : hasDuplicate? vars ≠ none := by
      intro hnone
      exact hdup ((hasDuplicate?_none_iff vars).mp hnone)
    cases hd : hasDuplicate? vars with
    | none => exact absurd hd hne
    | some name =>
        refine ⟨name, ?_⟩
        simp [tryDecodeModel, hd]
  · intro hnd hidx
    have hnone : hasDuplicate? vars = none := (hasDuplicate?_none_iff vars).mpr hnd
    have hdiv : index / pow3 vars.length = 0 := Nat.div_eq_of_lt hidx
    simp [tryDecodeModel, hnone, hdiv]
  · intro hnd hge
    have hnone : hasDuplicate? vars = none := (hasDuplicate?_none_iff vars).mpr hnd
    have hne : index / pow3 vars.length ≠ 0 := by
      intro hzero
      have hp := pow3_pos vars.length
      have hcases := (Nat.div_eq_zero_iff (a := index) (b := pow3 vars.length)).mp hzero
      rcases hcases with h0 | hlt
      · omega
      · omega
    simp [tryDecodeModel, hnone, hne]

/-! ### 真值表模型 -/

theorem checkExprTag_none_iff (limits : EvalLimits) (e : AExpr) :
    checkExprTag limits e = none ↔ exprAllowed limits e := by
  unfold checkExprTag exprAllowed
  by_cases hd : depth e > limits.maxDepth
  · have hle : ¬ depth e ≤ limits.maxDepth := by omega
    simp [hd, hle]
  · have hle : depth e ≤ limits.maxDepth := by omega
    by_cases hn : nodes e > limits.maxNodes
    · have hle' : ¬ nodes e ≤ limits.maxNodes := by omega
      simp [hd, hn, hle, hle']
    · have hle' : nodes e ≤ limits.maxNodes := by omega
      simp [hd, hn, hle, hle']

theorem truthTableValues_length (alg : Alg) (e : AExpr) (vars : List String) :
    (truthTableValues alg e vars).length = pow3 vars.length := by
  simp [truthTableValues]

theorem truthTableValues_get? (alg : Alg) (e : AExpr) (vars : List String)
    (i : Nat) (hi : i < pow3 vars.length) :
    (truthTableValues alg e vars)[i]? =
      some (evalNamed alg (decodeEnv vars i) e) := by
  simp [truthTableValues, List.getElem?_map, List.getElem?_range hi]

theorem truthTableModel_ok_iff_allowed (alg : Alg) (limits : EvalLimits)
    (e : AExpr) :
    (∃ table, truthTableModel alg limits e = .ok table) ↔
      truthTableAllowed limits e := by
  unfold truthTableModel truthTableAllowed
  by_cases hc : checkExprTag limits e = none
  · have hexpr := (checkExprTag_none_iff limits e).mp hc
    simp only [hc]
    by_cases hv : (variablesOf e).length > limits.maxVars
    · constructor
      · rintro ⟨table, h⟩
        simp [hv] at h
      · intro hall
        have hle := hall.2.1
        omega
    · by_cases hr : pow3 (variablesOf e).length > limits.maxRows
      · constructor
        · rintro ⟨table, h⟩
          simp [hv, hr] at h
        · intro hall
          have hle := hall.2.2
          omega
      · constructor
        · intro _
          exact ⟨hexpr, by omega, by omega⟩
        · intro _
          refine ⟨{ variables := variablesOf e
                    values := truthTableValues alg e (variablesOf e) }, ?_⟩
          simp [hv, hr]
  · have hne : checkExprTag limits e ≠ none := hc
    cases htag : checkExprTag limits e with
    | none => exact absurd htag hne
    | some tag =>
        constructor
        · rintro ⟨table, h⟩
          simp at h
        · intro hall
          have hnone := (checkExprTag_none_iff limits e).mpr hall.1
          rw [htag] at hnone
          cases hnone

theorem truthTableModel_ok_eq (alg : Alg) (limits : EvalLimits) (e : AExpr)
    (table : TruthTableModel)
    (h : truthTableModel alg limits e = .ok table) :
    table.variables = variablesOf e ∧
    table.values = truthTableValues alg e (variablesOf e) := by
  unfold truthTableModel at h
  cases hc : checkExprTag limits e with
  | some tag => simp [hc] at h
  | none =>
      simp only [hc] at h
      by_cases hv : (variablesOf e).length > limits.maxVars
      · simp [hv] at h
      · by_cases hr : pow3 (variablesOf e).length > limits.maxRows
        · simp [hv, hr] at h
        · simp [hv, hr] at h
          cases h
          exact ⟨rfl, rfl⟩

theorem truthTableModel_refines (alg : Alg) (limits : EvalLimits) (e : AExpr) :
    TruthTableRefines alg limits e (truthTableModel alg limits e) := by
  have hok := truthTableModel_ok_iff_allowed alg limits e
  constructor
  · exact hok
  · intro hnot
    cases hres : truthTableModel alg limits e with
    | error tag => exact ⟨tag, rfl⟩
    | ok table => exact absurd (hok.mp ⟨table, hres⟩) hnot
  · intro table htable
    exact (truthTableModel_ok_eq alg limits e table htable).1
  · intro table htable
    have hshape := truthTableModel_ok_eq alg limits e table htable
    rw [hshape.2]
    exact truthTableValues_length alg e (variablesOf e)
  · intro table htable i hi
    have hshape := truthTableModel_ok_eq alg limits e table htable
    rw [hshape.2]
    exact truthTableValues_get? alg e (variablesOf e) i hi

/-! ### 等价检查：首个反例扫描 -/

theorem firstMismatchFrom_none (alg : Alg) (a b : AExpr) (vars : List String)
    (start count : Nat)
    (h : firstMismatchFrom alg a b vars start count = none) :
    ∀ j, start ≤ j → j < start + count →
      evalNamed alg (decodeEnv vars j) a = evalNamed alg (decodeEnv vars j) b := by
  induction count generalizing start with
  | zero =>
      intro j h1 h2
      omega
  | succ c ih =>
      by_cases heq : evalNamed alg (decodeEnv vars start) a =
          evalNamed alg (decodeEnv vars start) b
      · simp only [firstMismatchFrom, heq, ↓reduceIte] at h
        intro j h1 h2
        by_cases hj : j = start
        · subst j
          exact heq
        · exact ih (start + 1) h j (by omega) (by omega)
      · simp only [firstMismatchFrom, heq, ↓reduceIte] at h
        cases h

theorem firstMismatchFrom_some (alg : Alg) (a b : AExpr) (vars : List String)
    (start count k : Nat)
    (h : firstMismatchFrom alg a b vars start count = some k) :
    start ≤ k ∧ k < start + count ∧
    evalNamed alg (decodeEnv vars k) a ≠ evalNamed alg (decodeEnv vars k) b ∧
    ∀ j, start ≤ j → j < k →
      evalNamed alg (decodeEnv vars j) a = evalNamed alg (decodeEnv vars j) b := by
  induction count generalizing start with
  | zero =>
      simp [firstMismatchFrom] at h
  | succ c ih =>
      by_cases heq : evalNamed alg (decodeEnv vars start) a =
          evalNamed alg (decodeEnv vars start) b
      · simp only [firstMismatchFrom, heq, ↓reduceIte] at h
        obtain ⟨h1, h2, h3, h4⟩ := ih (start + 1) h
        refine ⟨by omega, by omega, h3, ?_⟩
        intro j hj1 hjk
        by_cases hje : j = start
        · subst j
          exact heq
        · exact h4 j (by omega) hjk
      · simp only [firstMismatchFrom, heq, ↓reduceIte] at h
        have hk : k = start := by
          injection h with hk
          exact hk.symm
        subst k
        exact ⟨by omega, by omega, heq, by intro j h1 h2; omega⟩

theorem firstMismatch_none (alg : Alg) (a b : AExpr) (vars : List String)
    (h : firstMismatch alg a b vars = none) :
    AllAgree alg a b vars := by
  intro i hi
  exact firstMismatchFrom_none alg a b vars 0 (pow3 vars.length) h i (by omega) (by omega)

theorem firstMismatch_some (alg : Alg) (a b : AExpr) (vars : List String)
    (k : Nat) (h : firstMismatch alg a b vars = some k) :
    IsFirstMismatch alg a b vars k := by
  unfold firstMismatch at h
  obtain ⟨h1, h2, h3, h4⟩ :=
    firstMismatchFrom_some alg a b vars 0 (pow3 vars.length) k h
  exact ⟨by omega, h3, fun j hj => h4 j (by omega) hj⟩

theorem equivalentModel_ok_shape (alg : Alg) (limits : EvalLimits)
    (a b : AExpr) (r : EquivalenceResultModel)
    (h : equivalentModel alg limits a b = .ok r) :
    equivalentAllowed limits a b ∧
      r = mkEquivResult alg a b (unionVars a b) := by
  unfold equivalentModel at h
  cases ha : checkExprTag limits a with
  | some tag =>
      simp [ha] at h
  | none =>
      cases hb : checkExprTag limits b with
      | some tag =>
          simp [ha, hb] at h
      | none =>
          have hexpa := (checkExprTag_none_iff limits a).mp ha
          have hexpb := (checkExprTag_none_iff limits b).mp hb
          simp only [ha, hb] at h
          by_cases hv : (unionVars a b).length > limits.maxVars
          · simp [hv] at h
          · by_cases hr : pow3 (unionVars a b).length > limits.maxRows
            · simp [hv, hr] at h
            · simp [hv, hr] at h
              exact ⟨⟨hexpa, hexpb, by omega, by omega⟩, h.symm⟩

theorem equivalentModel_refines (alg : Alg) (limits : EvalLimits)
    (a b : AExpr) :
    EquivalentRefines alg limits a b (equivalentModel alg limits a b) := by
  constructor
  · constructor
    · rintro ⟨r, hr⟩
      exact (equivalentModel_ok_shape alg limits a b r hr).1
    · intro hall
      refine ⟨mkEquivResult alg a b (unionVars a b), ?_⟩
      unfold equivalentModel
      have ha : checkExprTag limits a = none :=
        (checkExprTag_none_iff limits a).mpr hall.1
      have hb : checkExprTag limits b = none :=
        (checkExprTag_none_iff limits b).mpr hall.2.1
      have htab := hall.2.2
      unfold tableAllowed at htab
      have hv : ¬ (unionVars a b).length > limits.maxVars := by omega
      have hr : ¬ pow3 (unionVars a b).length > limits.maxRows := by omega
      simp [ha, hb, hv, hr]
  · intro hnot
    cases hres : equivalentModel alg limits a b with
    | error tag => exact ⟨tag, rfl⟩
    | ok r => exact absurd (equivalentModel_ok_shape alg limits a b r hres).1 hnot
  · intro r hr
    have hshape := (equivalentModel_ok_shape alg limits a b r hr).2
    rw [hshape]
    unfold mkEquivResult
    cases hfm : firstMismatch alg a b (unionVars a b) <;> rfl
  · intro r hr
    have hshape := (equivalentModel_ok_shape alg limits a b r hr).2
    rw [hshape]
    unfold mkEquivResult
    cases hfm : firstMismatch alg a b (unionVars a b) with
    | some k =>
        have hm := firstMismatch_some alg a b (unionVars a b) k hfm
        constructor
        · intro htrue
          cases htrue
        · intro hall
          exact False.elim (hm.2.1 (hall k hm.1))
    | none =>
        have hm := firstMismatch_none alg a b (unionVars a b) hfm
        simp [hm]
  · intro r k hr hk
    have hshape := (equivalentModel_ok_shape alg limits a b r hr).2
    rw [hshape] at hk
    unfold mkEquivResult at hk
    cases hfm : firstMismatch alg a b (unionVars a b) with
    | none => simp [hfm] at hk
    | some j =>
        simp [hfm] at hk
        have hkjeq : k = j := hk.symm
        subst k
        refine ⟨firstMismatch_some alg a b (unionVars a b) j hfm, ?_, ?_⟩
        · rw [hshape]
          simp [mkEquivResult, hfm]
        · rw [hshape]
          simp [mkEquivResult, hfm]
  · intro r hr hnone
    have hshape := (equivalentModel_ok_shape alg limits a b r hr).2
    rw [hshape] at hnone
    unfold mkEquivResult at hnone
    cases hfm : firstMismatch alg a b (unionVars a b) with
    | some k => simp [hfm] at hnone
    | none =>
        simp [hfm] at hnone
        refine ⟨firstMismatch_none alg a b (unionVars a b) hfm, ?_⟩
        rw [hshape]
        simp [mkEquivResult, hfm]

/-! ### 总契约与正反例锚点 -/

/-- **真值表 / 等价枚举 / 赋值编号编解码总 refinement**。 -/
theorem evalEnum_refines (alg : Alg) (limits : EvalLimits) :
    (∀ e,
      (∃ t, truthTableModel alg limits e = .ok t) ↔ truthTableAllowed limits e) ∧
    (∀ e, ¬ truthTableAllowed limits e →
      ∃ tag, truthTableModel alg limits e = .error tag) ∧
    (∀ a b,
      (∃ r, equivalentModel alg limits a b = .ok r) ↔
        equivalentAllowed limits a b) ∧
    (∀ a b, ¬ equivalentAllowed limits a b →
      ∃ tag, equivalentModel alg limits a b = .error tag) ∧
    (∀ env vars, EncodeRefines env vars (tryEncodeModel env vars)) ∧
    (∀ env vars, vars.length ≤ 40 →
      AssignmentIndexRefines env vars (assignmentIndexModel env vars)) ∧
    (∀ vars index, DecodeEnvRefines vars index (decodeEnv vars index)) ∧
    (∀ index vars, DecodeRefines index vars (tryDecodeModel index vars)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro e
    exact (truthTableModel_refines alg limits e).ok_iff_allowed
  · intro e hnot
    exact (truthTableModel_refines alg limits e).error_of_disallowed hnot
  · intro a b
    exact (equivalentModel_refines alg limits a b).ok_iff_allowed
  · intro a b hnot
    exact (equivalentModel_refines alg limits a b).error_of_disallowed hnot
  · intro env vars
    exact tryEncode_refines env vars
  · intro env vars hlen
    exact assignmentIndex_refines env vars hlen
  · intro vars index
    exact decodeEnv_refines vars index
  · intro index vars
    exact tryDecode_refines index vars

/-- 默认预算夹具（对齐 `trit-eval` 的默认 Limits）。 -/
def evalEnumDefaultLimits : EvalLimits :=
  { maxDepth := 256, maxNodes := 100000, maxVars := 12, maxRows := 1000000 }

/-- 行预算为零的拒绝夹具。 -/
def evalEnumZeroRowLimits : EvalLimits :=
  { maxDepth := 256, maxNodes := 100000, maxVars := 12, maxRows := 0 }

/-- 零变量常量 `False` 的真值表。 -/
def evalEnumFalseTable : TruthTableModel :=
  { variables := [], values := [.False] }

/-- 正例锚点：`const 0` 在零变量真值表上只有一行 `False`。 -/
theorem evalEnum_positive :
    truthTableModel Alg.k3 evalEnumDefaultLimits (.const 0) =
      .ok evalEnumFalseTable := by
  rfl

/-- 反例锚点：行预算为 0 时 `const 0` 真值表必须被拒绝，不能返回成功。 -/
theorem evalEnum_negative :
    truthTableModel Alg.k3 evalEnumZeroRowLimits (.const 0) ≠
      .ok evalEnumFalseTable := by
  intro h
  cases h


end EvalEnumRefines
end TritFormal

-- @proof-triple positive: evalEnum_positive
-- @proof-triple negative: evalEnum_negative
-- @proof-triple hardened: evalEnum_refines